import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/locale_controller.dart';
import '../l10n/l10n_helpers.dart';
import '../models/build_log_entry.dart';
import '../models/repository_item.dart';
import '../models/user_profile.dart';
import '../services/firebase_workspace_service.dart';
import '../services/github_api_service.dart';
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

/// Main mobile dashboard screen for Forge Command synced with Firebase Auth, GitHub API, Cloud Firestore, and Firebase Storage.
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
  UserProfile _profile = UserProfile.empty;
  List<RepositoryItem> _repositories = const <RepositoryItem>[];
  List<RepositoryItem> _filteredRepositories = const <RepositoryItem>[];
  List<BuildLogEntry> _buildHistory = const <BuildLogEntry>[];
  final Set<Timer> _activeTimers = <Timer>{};
  int _nextBuildNumber = 1;
  bool _isLoadingRepos = false;
  bool _isSyncingGithub = false;
  bool _hasAutoSelectedStack = false;
  String? _uploadingRepoId;

  @override
  void initState() {
    super.initState();
    final user = FirebaseWorkspaceService.currentUser;
    if (user != null) {
      final rawName = user.displayName?.trim() ?? '';
      final emailPrefix = user.email?.split('@').first.trim() ?? '';
      final handleBase = rawName.isNotEmpty
          ? rawName
          : (emailPrefix.isNotEmpty ? emailPrefix : 'github-user');
      _profile = UserProfile(
        id: user.uid,
        githubUsername: handleBase.startsWith('@') ? handleBase : '@$handleBase',
        subscriptionTier: SubscriptionTier.free,
        avatarUrl: user.photoURL,
        preferredLocale: widget.localeController.locale.languageCode,
      );
    }
    if (FirebaseWorkspaceService.isReady && user != null) {
      _isLoadingRepos = true;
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

  Future<void> _loadFirebaseWorkspace(
    User user, {
    bool reauthenticateIfMissingToken = false,
  }) async {
    try {
      await FirebaseWorkspaceService.syncGitHubWorkspace(
        user,
        preferredLocale: widget.localeController.locale.languageCode,
        reauthenticateIfMissingToken: reauthenticateIfMissingToken,
      );
      final profile = await FirebaseWorkspaceService.fetchCurrentProfile();
      final repos = await FirebaseWorkspaceService.fetchRepositories();
      final logs = await FirebaseWorkspaceService.fetchBuildLogs();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _repositories = repos;
        if (!_hasAutoSelectedStack && repos.isNotEmpty) {
          _hasAutoSelectedStack = true;
          final hasFlutter = repos.any((r) => r.stack == TechStack.flutter);
          final hasKotlin = repos.any((r) => r.stack == TechStack.kotlin);
          if (!hasFlutter && hasKotlin) {
            _selectedStack = TechStack.kotlin;
          }
        }
        _rebuildFilteredRepositories();
        _buildHistory = logs;
        _nextBuildNumber = logs.isNotEmpty ? logs.first.buildNumber + 1 : 1;
        _isLoadingRepos = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingRepos = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              context.l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleSyncGithub({bool reauthenticateIfMissing = false}) async {
    final user = FirebaseWorkspaceService.currentUser;
    if (user == null || _isSyncingGithub) return;

    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

    setState(() => _isSyncingGithub = true);
    try {
      final syncedCount = await FirebaseWorkspaceService.syncGitHubWorkspace(
        user,
        preferredLocale: widget.localeController.locale.languageCode,
        reauthenticateIfMissingToken: reauthenticateIfMissing,
      );
      final profile = await FirebaseWorkspaceService.fetchCurrentProfile();
      final repos = await FirebaseWorkspaceService.fetchRepositories();
      final logs = await FirebaseWorkspaceService.fetchBuildLogs();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _repositories = repos;
        _rebuildFilteredRepositories();
        _buildHistory = logs;
        _nextBuildNumber = logs.isNotEmpty ? logs.first.buildNumber + 1 : 1;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.githubSyncedMessage(syncedCount)),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      if (error.code == 'popup-blocked') {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.popupBlockedError),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (error.code != 'popup-closed-by-user' &&
          error.code != 'cancelled-popup-request') {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              FirebaseWorkspaceService.formatSyncErrorMessage(
                l10n.firebaseSyncError,
                error,
              ),
            ),
            duration: const Duration(seconds: 8),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on FirebaseException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSyncingGithub = false);
      }
    }
  }

  Future<void> _handleLinkRepository() async {
    final payload = await showLinkRepositorySheet(
      context,
      initialStack: _selectedStack,
    );
    if (payload == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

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
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.repoLinkedMessage),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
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

    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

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
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.iconUploadedMessage),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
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

    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

    var token = FirebaseWorkspaceService.githubAccessToken;
    if (token == null || token.isEmpty) {
      try {
        token = await FirebaseWorkspaceService.refreshGitHubAccessToken();
      } on FirebaseAuthException catch (error) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'popup-blocked'
                  ? l10n.popupBlockedError
                  : l10n.githubTokenRequiredError,
            ),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      } catch (_) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.githubTokenRequiredError),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    if (token == null || token.isEmpty) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.githubTokenRequiredError),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    var activeToken = token;

    Future<DispatchedApkBuildInfo> runDispatch(String dispatchToken) {
      return FirebaseWorkspaceService.dispatchApkBuildWorkflow(
        repository,
        accessTokenOverride: dispatchToken,
      );
    }

    DispatchedApkBuildInfo dispatched;
    try {
      dispatched = await runDispatch(activeToken);
    } on GitHubApiException catch (firstError) {
      if (firstError.code == 'GITHUB_WORKFLOW_SCOPE_REQUIRED' ||
          firstError.code == 'GITHUB_TOKEN_EXPIRED') {
        try {
          final refreshedToken =
              await FirebaseWorkspaceService.refreshGitHubAccessToken();
          if (refreshedToken == null || refreshedToken.isEmpty) {
            if (!mounted) return;
            messenger.showSnackBar(
              SnackBar(
                content: Text(l10n.githubWorkflowScopeError),
                backgroundColor: ForgeColors.surfaceElevated,
                behavior: SnackBarBehavior.floating,
              ),
            );
            return;
          }
          activeToken = refreshedToken;
          dispatched = await runDispatch(activeToken);
        } on GitHubApiException catch (retryError) {
          if (!mounted) return;
          final message = switch (retryError.code) {
            'GITHUB_TOKEN_REQUIRED' => l10n.githubTokenRequiredError,
            'GITHUB_WORKFLOW_SCOPE_REQUIRED' => l10n.githubWorkflowScopeError,
            'GITHUB_WORKFLOW_PERMISSION_DENIED' =>
              l10n.githubWorkflowPermissionError,
            'GITHUB_ACTIONS_DISABLED' => l10n.githubActionsDisabledError,
            _ => FirebaseWorkspaceService.formatSyncErrorMessage(
                l10n.firebaseSyncError,
                retryError,
              ),
          };
          messenger.showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(seconds: 8),
              backgroundColor: ForgeColors.surfaceElevated,
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        } on FirebaseAuthException catch (authError) {
          if (!mounted) return;
          final baseMsg = authError.code == 'popup-blocked'
              ? l10n.popupBlockedError
              : l10n.githubWorkflowScopeError;
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                FirebaseWorkspaceService.formatSyncErrorMessage(
                  baseMsg,
                  authError,
                ),
              ),
              duration: const Duration(seconds: 8),
              backgroundColor: ForgeColors.surfaceElevated,
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        } catch (error) {
          if (!mounted) return;
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                FirebaseWorkspaceService.formatSyncErrorMessage(
                  l10n.firebaseSyncError,
                  error,
                ),
              ),
              duration: const Duration(seconds: 8),
              backgroundColor: ForgeColors.surfaceElevated,
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
      } else {
        if (!mounted) return;
        final message = switch (firstError.code) {
          'GITHUB_TOKEN_REQUIRED' => l10n.githubTokenRequiredError,
          'GITHUB_WORKFLOW_PERMISSION_DENIED' =>
            l10n.githubWorkflowPermissionError,
          'GITHUB_ACTIONS_DISABLED' => l10n.githubActionsDisabledError,
          _ => FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              firstError,
            ),
        };
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 8),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            FirebaseWorkspaceService.formatSyncErrorMessage(
              l10n.firebaseSyncError,
              error,
            ),
          ),
          duration: const Duration(seconds: 8),
          backgroundColor: ForgeColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          dispatched.workflowAutoInstalled
              ? l10n.workflowAutoConfiguredMessage
              : l10n.workflowDispatchedMessage,
        ),
        backgroundColor: ForgeColors.surfaceElevated,
        behavior: SnackBarBehavior.floating,
      ),
    );

    final buildNum = _nextBuildNumber++;
    final entryId = 'log-$buildNum';
    final initialSteps = <String>[
      'Workflow: ${dispatched.workflowName}',
      'Branch: ${dispatched.branch}',
      dispatched.workflowAutoInstalled
          ? 'Installed cached APK build workflow (.github/workflows/forge-apk-build.yml)'
          : 'Dispatched APK build on GitHub Actions',
      'Waiting for GitHub Actions runner…',
    ];

    setState(() {
      _repositories = _repositories.map((item) {
        if (item.id == repository.id) {
          return item.copyWith(
            status: BuildStatus.running,
            lastRunAgo: const RelativeTime.justNow(),
            buildDuration: 'Running…',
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
          duration: 'Running…',
          steps: initialSteps,
          repoUrl: repository.repoUrl,
        ),
        ..._buildHistory,
      ];
    });

    String? remoteLogId;
    try {
      remoteLogId = await FirebaseWorkspaceService.startBuildRun(
        repository: repository,
        buildNumber: buildNum,
        initialSteps: initialSteps,
      );
    } catch (_) {
      // Keep optimistic UI running if Firebase sync fails transiently.
    }

    if (!mounted) return;

    int? knownRunId;
    var lastSignature = '';
    var pollAttempts = 0;
    const maxPolls = 165;
    Timer? periodicTimer;

    Future<void> pollTick() async {
      pollAttempts += 1;
      if (!mounted || pollAttempts > maxPolls) {
        if (periodicTimer != null) {
          periodicTimer!.cancel();
          _activeTimers.remove(periodicTimer);
        }
        return;
      }

      try {
        final snapshot = await GitHubApiService.pollGitHubWorkflowRun(
          owner: dispatched.owner,
          repo: dispatched.repo,
          branch: dispatched.branch,
          workflowName: dispatched.workflowName,
          dispatchedAtMs: dispatched.dispatchedAtMs,
          knownRunId: knownRunId,
          accessToken: activeToken,
        );
        if (!mounted) return;

        if (snapshot.githubRunId != null) {
          knownRunId = snapshot.githubRunId;
        }

        final sig =
            '${snapshot.status.dbValue}|${snapshot.done}|${snapshot.steps.join(';')}|${snapshot.artifact?.id ?? ''}';
        if (snapshot.found && (sig != lastSignature || snapshot.done)) {
          lastSignature = sig;
          setState(() {
            _repositories = _repositories.map((item) {
              if (item.id == repository.id) {
                return item.copyWith(
                  status: snapshot.status,
                  lastRunAgo: const RelativeTime.justNow(),
                  buildDuration: snapshot.duration,
                );
              }
              return item;
            }).toList(growable: false);
            _rebuildFilteredRepositories();

            _buildHistory = _buildHistory.map((entry) {
              if (entry.id == entryId) {
                return entry.copyWith(
                  status: snapshot.status,
                  duration: snapshot.duration,
                  steps: snapshot.steps,
                  githubRunId: snapshot.githubRunId,
                  runUrl: snapshot.runUrl,
                  artifactId: snapshot.artifact?.id,
                  artifactName: snapshot.artifact?.name,
                  artifactSizeBytes: snapshot.artifact?.sizeInBytes,
                );
              }
              return entry;
            }).toList(growable: false);
          });

          unawaited(
            FirebaseWorkspaceService.completeBuildRun(
              repository: repository,
              logId: remoteLogId,
              finalStatus: snapshot.status,
              duration: snapshot.duration,
              steps: snapshot.steps,
              githubRunId: snapshot.githubRunId,
              runUrl: snapshot.runUrl,
              artifactId: snapshot.artifact?.id,
              artifactName: snapshot.artifact?.name,
              artifactSizeBytes: snapshot.artifact?.sizeInBytes,
            ).catchError((Object _) {}),
          );
        }

        if (snapshot.done) {
          if (periodicTimer != null) {
            periodicTimer!.cancel();
            _activeTimers.remove(periodicTimer);
          }
          if (snapshot.status == BuildStatus.succeeded &&
              snapshot.artifact != null) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(l10n.apkReadyToast(snapshot.artifact!.name)),
                backgroundColor: ForgeColors.surfaceElevated,
                behavior: SnackBarBehavior.floating,
              ),
            );
          } else if (snapshot.status == BuildStatus.failed) {
            final failText = snapshot.failedStep != null
                ? '${l10n.buildFailedMessage(repository.name)}: ${snapshot.failedStep}'
                : l10n.buildFailedMessage(repository.name);
            messenger.showSnackBar(
              SnackBar(
                content: Text(failText),
                backgroundColor: ForgeColors.surfaceElevated,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } catch (_) {
        // Keep polling on transient network blips until maxPolls.
      }
    }

    periodicTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => unawaited(pollTick()),
    );
    _activeTimers.add(periodicTimer);

    late final Timer initialDelayTimer;
    initialDelayTimer = Timer(const Duration(milliseconds: 2500), () {
      _activeTimers.remove(initialDelayTimer);
      unawaited(pollTick());
    });
    _activeTimers.add(initialDelayTimer);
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
                    _DashboardTopBar(
                      handle: _profile.displayHandle,
                      onAccountPressed: _handleAccountMenu,
                    ),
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
                            isLoading: _isLoadingRepos,
                            isSyncing: _isSyncingGithub,
                            hasGithubToken:
                                FirebaseWorkspaceService.hasGithubAccessToken,
                            uploadingRepoId: _uploadingRepoId,
                            onStackChanged: (stack) => setState(() {
                              _selectedStack = stack;
                              _rebuildFilteredRepositories();
                            }),
                            onSyncGithub: ({bool reauth = false}) =>
                                unawaited(_handleSyncGithub(
                              reauthenticateIfMissing: reauth,
                            )),
                            onLinkRepository: _handleLinkRepository,
                            onUploadIcon: _handleUploadIcon,
                            onTriggerBuild: _handleTriggerBuild,
                          ),
                          HistoryTab(entries: _buildHistory),
                          SettingsTab(
                            localeController: widget.localeController,
                            profile: _profile,
                            canPreviewSubscriptionTier: false,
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
    required this.selectedStack,
    required this.repositories,
    required this.isLoading,
    required this.isSyncing,
    required this.hasGithubToken,
    required this.uploadingRepoId,
    required this.onStackChanged,
    required this.onSyncGithub,
    required this.onLinkRepository,
    required this.onUploadIcon,
    required this.onTriggerBuild,
  });

  final TechStack selectedStack;
  final List<RepositoryItem> repositories;
  final bool isLoading;
  final bool isSyncing;
  final bool hasGithubToken;
  final String? uploadingRepoId;
  final ValueChanged<TechStack> onStackChanged;
  final void Function({bool reauth}) onSyncGithub;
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
          padding: const EdgeInsets.fromLTRB(22, 0, 14, 10),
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
                onPressed: isSyncing
                    ? null
                    : () => onSyncGithub(reauth: !hasGithubToken),
                icon: Icon(
                  Icons.sync_rounded,
                  size: 16,
                  color: isSyncing
                      ? ForgeColors.accent
                      : ForgeColors.textSecondary,
                ),
                label: Text(
                  isSyncing ? l10n.syncingGithubAction : l10n.syncGithubAction,
                ),
                style: TextButton.styleFrom(
                  foregroundColor: ForgeColors.textSecondary,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onLinkRepository,
                icon: const Icon(Icons.add_link_rounded, size: 17),
                label: Text(l10n.linkRepositoryAction),
                style: TextButton.styleFrom(
                  foregroundColor: ForgeColors.accent,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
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
            child: isLoading
                ? ListView(
                    key: const ValueKey<String>('loading'),
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 100),
                    children: const [
                      _RepoSkeletonCard(),
                      SizedBox(height: 12),
                      _RepoSkeletonCard(),
                    ],
                  )
                : repositories.isEmpty
                    ? SingleChildScrollView(
                        key: ValueKey<String>('empty_${selectedStack.name}'),
                        padding: const EdgeInsets.fromLTRB(20, 2, 20, 100),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: ForgeColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ForgeColors.border),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: ForgeColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: ForgeColors.borderStrong,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.folder_open_rounded,
                                  color: ForgeColors.textSecondary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                l10n.emptyReposTitle(
                                  selectedStack == TechStack.flutter
                                      ? l10n.flutterStack
                                      : l10n.kotlinStack,
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ForgeColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l10n.emptyReposSubtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: ForgeColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                alignment: WrapAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: isSyncing
                                        ? null
                                        : () => onSyncGithub(reauth: true),
                                    icon: const Icon(Icons.sync_rounded,
                                        size: 16),
                                    label: Text(
                                      !hasGithubToken
                                          ? l10n.refreshPrivateReposAction
                                          : l10n.syncGithubAction,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: ForgeColors.textPrimary,
                                      side: const BorderSide(
                                        color: ForgeColors.borderStrong,
                                      ),
                                      minimumSize: const Size(0, 42),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: onLinkRepository,
                                    icon: const Icon(Icons.add_rounded,
                                        size: 17),
                                    label: Text(l10n.linkRepositoryAction),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: ForgeColors.textPrimary,
                                      foregroundColor: ForgeColors.canvas,
                                      minimumSize: const Size(0, 42),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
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

class _RepoSkeletonCard extends StatelessWidget {
  const _RepoSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 118,
      decoration: BoxDecoration(
        color: ForgeColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ForgeColors.border),
      ),
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({
    required this.handle,
    required this.onAccountPressed,
  });

  final String handle;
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              handle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: ForgeColors.textSecondary,
              ),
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
