import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/locale_controller.dart';
import '../l10n/l10n_helpers.dart';
import '../models/build_log_entry.dart';
import '../models/repository_item.dart';
import '../models/user_profile.dart';
import '../services/firebase_workspace_service.dart';
import '../theme/forge_theme.dart';
import '../widgets/account_menu_sheet.dart';
import '../widgets/build_trigger_sheet.dart';
import '../widgets/floating_bottom_nav.dart';
import '../widgets/forge_logo.dart';
import '../widgets/link_repository_sheet.dart';
import '../widgets/repository_card.dart';
import '../widgets/stack_circular_selector.dart';
import 'login_screen.dart';
import 'tabs/history_tab.dart';
import 'tabs/settings_tab.dart';

/// Main mobile dashboard screen for Forge Command synced with Firebase Auth, Cloud Firestore, and Firebase Storage.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.localeController,
  });

  final LocaleController localeController;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardTab _activeTab = DashboardTab.home;
  TechStack _selectedStack = TechStack.flutter;
  UserProfile _profile = UserProfile.previewDefault;
  late List<RepositoryItem> _repositories;
  late List<RepositoryItem> _filteredRepositories;
  late List<BuildLogEntry> _buildHistory;
  final Set<Timer> _activeTimers = <Timer>{};
  int _nextBuildNumber = 149;
  String? _uploadingRepoId;

  @override
  void initState() {
    super.initState();
    _repositories = List<RepositoryItem>.of(initialMockRepositories);
    _rebuildFilteredRepositories();
    _buildHistory = List<BuildLogEntry>.of(initialBuildHistory);
    final user = FirebaseWorkspaceService.currentUser;
    if (FirebaseWorkspaceService.isReady && user != null) {
      unawaited(_loadFirebaseWorkspace(user));
    }
  }

  @override
  void dispose() {
    for (final timer in _activeTimers) {
      timer.cancel();
    }
    _activeTimers.clear();
    super.dispose();
  }

  void _rebuildFilteredRepositories() {
    _filteredRepositories = _repositories
        .where((repo) => repo.stack == _selectedStack)
        .toList(growable: false);
  }

  Future<void> _loadFirebaseWorkspace(User user) async {
    try {
      await FirebaseWorkspaceService.ensureUserWorkspace(
        user,
        preferredLocale: widget.localeController.locale.languageCode,
      );
      final profile = await FirebaseWorkspaceService.fetchCurrentProfile();
      final repos = await FirebaseWorkspaceService.fetchRepositories();
      final logs = await FirebaseWorkspaceService.fetchBuildLogs();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        if (repos.isNotEmpty) {
          _repositories = repos;
          _rebuildFilteredRepositories();
        }
        if (logs.isNotEmpty) {
          _buildHistory = logs;
          _nextBuildNumber = logs.first.buildNumber + 1;
        }
      });
    } catch (_) {
      // Retain graceful fallback state if transient network error occurs.
    }
  }

  Future<void> _handleLinkRepository() async {
    final payload = await showLinkRepositorySheet(
      context,
      initialStack: _selectedStack,
    );
    if (payload == null || !mounted) return;

    try {
      final created = await FirebaseWorkspaceService.linkRepository(
        name: payload.name,
        repoUrl: payload.repoUrl,
        branch: payload.branch,
        stack: payload.stack,
        iconBytes: payload.iconBytes,
        iconExtension: payload.iconExtension,
      );
      if (!mounted) return;
      setState(() {
        _repositories = [created, ..._repositories];
        _selectedStack = created.stack;
        _rebuildFilteredRepositories();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.repoLinkedMessage),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.firebaseSyncError),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleUploadIcon(RepositoryItem repository) async {
    if (_uploadingRepoId != null) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 90,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingRepoId = repository.id);
    try {
      final bytes = await picked.readAsBytes();
      final dotIndex = picked.name.lastIndexOf('.');
      final ext = dotIndex >= 0 ? picked.name.substring(dotIndex + 1) : 'png';
      final updated = await FirebaseWorkspaceService.uploadAppIcon(
        repository: repository,
        bytes: bytes,
        fileExtension: ext,
      );
      if (!mounted) return;
      setState(() {
        _repositories = _repositories
            .map((item) => item.id == repository.id ? updated : item)
            .toList(growable: false);
        _rebuildFilteredRepositories();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.iconUploadedMessage),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.firebaseSyncError),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _uploadingRepoId = null);
      }
    }
  }

  Future<void> _handleTriggerBuild(RepositoryItem repository) async {
    final confirmed = await showBuildTriggerSheet(
      context,
      repository: repository,
    );
    if (!confirmed || !mounted) return;

    final buildNum = _nextBuildNumber++;
    final entryId = 'log-$buildNum';
    final initialSteps = <String>[
      'Checked out ${repository.branch}',
      'Initialized ${repository.stack.label} toolchain',
      'Running ${repository.workflowName}…',
    ];

    setState(() {
      _repositories = _repositories.map((item) {
        if (item.id == repository.id) {
          return item.copyWith(
            status: BuildStatus.running,
            lastRunAgo: const RelativeTime.justNow(),
            buildDuration: '0m 01s',
          );
        }
        return item;
      }).toList(growable: false);
      _rebuildFilteredRepositories();

      _buildHistory = [
        BuildLogEntry(
          id: entryId,
          buildNumber: buildNum,
          repositoryName: repository.name,
          branch: repository.branch,
          stack: repository.stack,
          status: BuildStatus.running,
          timestamp: const RelativeTime.justNow(),
          duration: '0m 01s',
          steps: initialSteps,
        ),
        ..._buildHistory,
      ];
    });

    String? remoteLogId;
    try {
      remoteLogId = await FirebaseWorkspaceService.startBuildRun(
        repository: repository,
        buildNumber: buildNum,
      );
    } catch (_) {
      // Keep optimistic UI running if Firebase sync fails transiently.
    }

    if (!mounted) return;

    late final Timer timer;
    timer = Timer(const Duration(milliseconds: 2000), () {
      _activeTimers.remove(timer);
      if (!mounted) return;
      final completedSteps = <String>[
        ...initialSteps,
        'Completed ${repository.workflowName} cleanly',
      ];

      setState(() {
        _repositories = _repositories.map((item) {
          if (item.id == repository.id) {
            return item.copyWith(
              status: BuildStatus.succeeded,
              lastRunAgo: const RelativeTime.justNow(),
              buildDuration: '1m 42s',
            );
          }
          return item;
        }).toList(growable: false);
        _rebuildFilteredRepositories();

        _buildHistory = _buildHistory.map((entry) {
          if (entry.id == entryId) {
            return entry.copyWith(
              status: BuildStatus.succeeded,
              duration: '1m 42s',
              steps: completedSteps,
            );
          }
          return entry;
        }).toList(growable: false);
      });

      unawaited(
        FirebaseWorkspaceService.completeBuildRun(
          repository: repository,
          logId: remoteLogId,
          finalStatus: BuildStatus.succeeded,
          duration: '1m 42s',
          steps: completedSteps,
        ),
      );
    });

    _activeTimers.add(timer);
  }

  Future<void> _handleAccountMenu() async {
    final action = await showAccountMenuSheet(context, profile: _profile);
    if (action == null || !mounted) return;

    await FirebaseWorkspaceService.signOut();
    if (!mounted) return;

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          localeController: widget.localeController,
        ),
      ),
    );
  }

  void _handleAccountDeleted() {
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginScreen(
            localeController: widget.localeController,
            accountDeleted: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLiveFirebase = FirebaseWorkspaceService.isReady &&
        FirebaseWorkspaceService.currentUser != null;

    return Scaffold(
      backgroundColor: ForgeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Stack(
              children: [
                Column(
                  children: [
                    _DashboardTopBar(onAccountPressed: _handleAccountMenu),
                    Expanded(
                      child: IndexedStack(
                        index: switch (_activeTab) {
                          DashboardTab.home => 0,
                          DashboardTab.history => 1,
                          DashboardTab.settings => 2,
                        },
                        children: [
                          _HomeTabContent(
                            selectedStack: _selectedStack,
                            repositories: _filteredRepositories,
                            uploadingRepoId: _uploadingRepoId,
                            onStackChanged: (stack) => setState(() {
                              _selectedStack = stack;
                              _rebuildFilteredRepositories();
                            }),
                            onLinkRepository: _handleLinkRepository,
                            onUploadIcon: _handleUploadIcon,
                            onTriggerBuild: _handleTriggerBuild,
                          ),
                          HistoryTab(entries: _buildHistory),
                          SettingsTab(
                            localeController: widget.localeController,
                            profile: _profile,
                            canPreviewSubscriptionTier: !isLiveFirebase,
                            onPreviewTierChanged: (tier) => setState(
                              () => _profile =
                                  _profile.copyWith(subscriptionTier: tier),
                            ),
                            onAccountAction: _handleAccountMenu,
                            onAccountDeleted: _handleAccountDeleted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: FloatingBottomNav(
                      activeTab: _activeTab,
                      onTabSelected: (tab) => setState(() => _activeTab = tab),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTabContent extends StatelessWidget {
  const _HomeTabContent({
    super.key,
    required this.selectedStack,
    required this.repositories,
    required this.uploadingRepoId,
    required this.onStackChanged,
    required this.onLinkRepository,
    required this.onUploadIcon,
    required this.onTriggerBuild,
  });

  final TechStack selectedStack;
  final List<RepositoryItem> repositories;
  final String? uploadingRepoId;
  final ValueChanged<TechStack> onStackChanged;
  final VoidCallback onLinkRepository;
  final ValueChanged<RepositoryItem> onUploadIcon;
  final ValueChanged<RepositoryItem> onTriggerBuild;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sectionTitle = selectedStack == TechStack.flutter
        ? l10n.flutterRepositories
        : l10n.kotlinRepositories;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          child: StackCircularSelector(
            selectedStack: selectedStack,
            onChanged: onStackChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sectionTitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: ForgeColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      l10n.repositoriesCount(repositories.length),
                      style: const TextStyle(
                        fontSize: 12,
                        color: ForgeColors.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onLinkRepository,
                icon: const Icon(Icons.add_link_rounded, size: 17),
                label: Text(l10n.linkRepositoryAction),
                style: TextButton.styleFrom(
                  foregroundColor: ForgeColors.accent,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            child: ListView.separated(
              key: ValueKey(selectedStack),
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 100),
              itemCount: repositories.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final repo = repositories[index];
                return RepositoryCard(
                  repository: repo,
                  isUploadingIcon: uploadingRepoId == repo.id,
                  onUploadIcon: () => onUploadIcon(repo),
                  onTriggerBuild: () => onTriggerBuild(repo),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({required this.onAccountPressed});

  final VoidCallback onAccountPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: ForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          const ForgeLogo(size: 32),
          const SizedBox(width: 10),
          Text(
            l10n.appTitle,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: ForgeColors.textPrimary,
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.link_rounded,
            size: 15,
            color: Color(0xFF4ADE80),
          ),
          const SizedBox(width: 5),
          Text(
            l10n.githubLabel,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: ForgeColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onAccountPressed,
            tooltip: l10n.accountAndSignOutTooltip,
            icon: const Icon(
              Icons.logout_rounded,
              size: 19,
              color: ForgeColors.textSecondary,
            ),
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          ),
        ],
      ),
    );
  }
}
