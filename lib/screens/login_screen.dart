import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/locale_controller.dart';
import '../l10n/l10n_helpers.dart';
import '../services/firebase_workspace_service.dart';
import '../theme/forge_theme.dart';
import '../widgets/forge_logo.dart';
import '../widgets/github_sign_in_button.dart';
import '../widgets/legal_modal_sheet.dart';
import 'dashboard_screen.dart';

/// Clean, single-viewport mobile login screen for Forge Command.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.localeController,
    this.accountDeleted = false,
  });

  final LocaleController localeController;
  final bool accountDeleted;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isAuthorizing = false;
  Timer? _authTimer;
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();

    if (FirebaseWorkspaceService.isReady) {
      _authSubscription = FirebaseWorkspaceService.authStateChanges().listen(
        (user) {
          if (!mounted) return;
          if (user != null) {
            setState(() => _isAuthorizing = false);
            _navigateToDashboard();
          }
        },
        onError: (Object error) {
          if (!mounted) return;
          setState(() => _isAuthorizing = false);
          _showSyncError(context.l10n.firebaseSyncError, error);
        },
      );
    }

    if (widget.accountDeleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.accountDeletedMessage),
            backgroundColor: ForgeColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _authTimer?.cancel();
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  void _navigateToDashboard() {
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DashboardScreen(
            localeController: widget.localeController,
          ),
        ),
      ),
    );
  }

  void _showSyncError(String baseMessage, Object error) {
    if (!mounted) return;
    final detailedMessage = FirebaseWorkspaceService.formatSyncErrorMessage(
      baseMessage,
      error,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(detailedMessage),
        duration: const Duration(seconds: 8),
        backgroundColor: ForgeColors.surfaceElevated,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleGitHubSignIn() async {
    if (_isAuthorizing) return;
    setState(() => _isAuthorizing = true);

    if (!FirebaseWorkspaceService.isReady &&
        FirebaseWorkspaceService.initializationError != null) {
      setState(() => _isAuthorizing = false);
      _showSyncError(
        context.l10n.firebaseSyncError,
        FirebaseWorkspaceService.initializationError!,
      );
      return;
    }

    if (FirebaseWorkspaceService.isReady) {
      try {
        await FirebaseWorkspaceService.signInWithGitHub();
      } on FirebaseAuthException catch (error) {
        if (!mounted) return;
        if (error.code != 'popup-closed-by-user' &&
            error.code != 'cancelled-popup-request') {
          final baseMessage = error.code == 'operation-not-allowed'
              ? context.l10n.githubProviderDisabledError
              : context.l10n.firebaseSyncError;
          _showSyncError(baseMessage, error);
        }
      } on FirebaseException catch (error) {
        if (!mounted) return;
        _showSyncError(context.l10n.firebaseSyncError, error);
      } on PlatformException catch (error) {
        if (!mounted) return;
        _showSyncError(context.l10n.firebaseSyncError, error);
      } catch (error) {
        if (!mounted) return;
        _showSyncError(context.l10n.firebaseSyncError, error);
      } finally {
        if (mounted && FirebaseWorkspaceService.currentUser == null) {
          setState(() => _isAuthorizing = false);
        }
      }
      return;
    }

    _authTimer?.cancel();
    _authTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      setState(() => _isAuthorizing = false);
      _navigateToDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: ForgeColors.canvas,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.18),
                  radius: 0.85,
                  colors: [
                    const Color(0x14E88642),
                    ForgeColors.canvas,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      const Spacer(flex: 3),
                      const ForgeLogo(size: 76),
                      const SizedBox(height: 24),
                      Text(
                        l10n.appTitle,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(
                          l10n.loginTagline,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      const Spacer(flex: 4),
                      GitHubSignInButton(
                        isLoading: _isAuthorizing,
                        onPressed: _handleGitHubSignIn,
                      ),
                      const SizedBox(height: 18),
                      const _LegalFooter(),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalFooter extends StatelessWidget {
  const _LegalFooter();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _LegalLink(
          label: l10n.termsOfService,
          onTap: () => unawaited(
            showLegalModalSheet(
              context,
              type: LegalDocumentType.terms,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '·',
            style: TextStyle(
              color: ForgeColors.textMuted,
              fontSize: 13,
            ),
          ),
        ),
        _LegalLink(
          label: l10n.privacyPolicy,
          onTap: () => unawaited(
            showLegalModalSheet(
              context,
              type: LegalDocumentType.privacy,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Text(
            label,
            style: const TextStyle(
              color: ForgeColors.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
