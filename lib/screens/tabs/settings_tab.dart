import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/locale_controller.dart';
import '../../l10n/l10n_helpers.dart';
import '../../models/user_profile.dart';
import '../../services/firebase_workspace_service.dart';
import '../../theme/forge_theme.dart';
import '../../widgets/delete_account_sheet.dart';

/// Clean App & Account Settings tab view with subscription status, language switcher, and account deletion.
class SettingsTab extends StatefulWidget {
  const SettingsTab({
    super.key,
    required this.localeController,
    required this.onAccountAction,
    required this.onAccountDeleted,
    this.profile = UserProfile.empty,
    this.canPreviewSubscriptionTier = false,
    this.onPreviewTierChanged,
  });

  final LocaleController localeController;
  final VoidCallback onAccountAction;
  final VoidCallback onAccountDeleted;
  final UserProfile profile;
  final bool canPreviewSubscriptionTier;
  final ValueChanged<SubscriptionTier>? onPreviewTierChanged;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  bool _buildAlertsEnabled = true;
  bool _autoRefreshEnabled = true;
  bool _compactLogsEnabled = false;

  Future<void> _changeLocale(Locale locale) async {
    await widget.localeController.setLocale(locale);
    await FirebaseWorkspaceService.updatePreferredLocale(locale.languageCode);
  }

  Future<void> _handleDeleteAccountFlow() async {
    final deleted = await showDeleteAccountSheet(
      context,
      onConfirmDelete: _executeAccountDeletion,
    );
    if (!deleted || !mounted) return;
    widget.onAccountDeleted();
  }

  Future<String?> _executeAccountDeletion() async {
    final l10n = context.l10n;
    try {
      await FirebaseWorkspaceService.deleteAccountAndData();
      await widget.localeController.clearAllUserData();
      return null;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'popup-closed-by-user' ||
          error.code == 'cancelled-popup-request' ||
          error.code == 'requires-recent-login' ||
          error.code == 'user-mismatch') {
        return l10n.reauthCancelledError;
      }
      if (error.code == 'popup-blocked') {
        return l10n.popupBlockedError;
      }
      if (error.code == 'operation-not-allowed') {
        return l10n.githubProviderDisabledError;
      }
      return FirebaseWorkspaceService.formatSyncErrorMessage(
        l10n.firebaseSyncError,
        error,
      );
    } on FirebaseException catch (error) {
      return FirebaseWorkspaceService.formatSyncErrorMessage(
        l10n.firebaseSyncError,
        error,
      );
    } on PlatformException catch (error) {
      return FirebaseWorkspaceService.formatSyncErrorMessage(
        l10n.firebaseSyncError,
        error,
      );
    } catch (error) {
      return FirebaseWorkspaceService.formatSyncErrorMessage(
        l10n.firebaseSyncError,
        error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currentCode = widget.localeController.locale.languageCode;
    final isVip = widget.profile.subscriptionTier == SubscriptionTier.vip;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 12),
          child: Text(
            l10n.settingsTitle,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: ForgeColors.textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ForgeColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ForgeColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ForgeColors.borderStrong),
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: widget.profile.avatarUrl != null &&
                        widget.profile.avatarUrl!.isNotEmpty
                    ? Image.network(
                        widget.profile.avatarUrl!,
                        width: 44,
                        height: 44,
                        cacheWidth: 132,
                        cacheHeight: 132,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Text(
                          widget.profile.initials,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: ForgeColors.textPrimary,
                          ),
                        ),
                      )
                    : Text(
                        widget.profile.initials,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ForgeColors.textPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.profile.displayHandle,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: ForgeColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.firebaseAccountConnected,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: ForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: widget.onAccountAction,
                style: TextButton.styleFrom(
                  foregroundColor: ForgeColors.accent,
                  minimumSize: const Size(44, 44),
                ),
                child: Text(
                  l10n.manageAccount,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
          child: Text(
            l10n.subscriptionSection,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ForgeColors.textSecondary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ForgeColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isVip ? const Color(0x55E88642) : ForgeColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isVip
                        ? Icons.workspace_premium_rounded
                        : Icons.layers_outlined,
                    size: 20,
                    color:
                        isVip ? ForgeColors.accent : ForgeColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.subscriptionTierLabel,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: ForgeColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    isVip ? l10n.tierVip : l10n.tierFree,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color:
                          isVip ? ForgeColors.accent : ForgeColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isVip ? l10n.tierVipDescription : l10n.tierFreeDescription,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ForgeColors.textMuted,
                ),
              ),
              if (widget.canPreviewSubscriptionTier &&
                  widget.onPreviewTierChanged != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ForgeColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ForgeColors.border),
                  ),
                  child: Row(
                    children: [
                      _SegmentOption(
                        label: l10n.tierFree,
                        selected: !isVip,
                        onTap: () =>
                            widget.onPreviewTierChanged!(SubscriptionTier.free),
                      ),
                      const SizedBox(width: 4),
                      _SegmentOption(
                        label: l10n.tierVip,
                        selected: isVip,
                        onTap: () =>
                            widget.onPreviewTierChanged!(SubscriptionTier.vip),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
          child: Text(
            l10n.languageSection,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ForgeColors.textSecondary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ForgeColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.appLanguageTitle,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: ForgeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.appLanguageSubtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ForgeColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: ForgeColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ForgeColors.border),
                ),
                child: Row(
                  children: [
                    _SegmentOption(
                      label: l10n.languageEnglish,
                      selected: currentCode == 'en',
                      onTap: () => unawaited(_changeLocale(const Locale('en'))),
                    ),
                    const SizedBox(width: 4),
                    _SegmentOption(
                      label: l10n.languageArabic,
                      selected: currentCode == 'ar',
                      onTap: () => unawaited(_changeLocale(const Locale('ar'))),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
          child: Text(
            l10n.workflowPreferences,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ForgeColors.textSecondary,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: ForgeColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.border),
          ),
          child: Column(
            children: [
              _SettingToggleRow(
                title: l10n.buildNotificationsTitle,
                subtitle: l10n.buildNotificationsSubtitle,
                value: _buildAlertsEnabled,
                onChanged: (v) => setState(() => _buildAlertsEnabled = v),
              ),
              const Divider(height: 1, color: ForgeColors.border),
              _SettingToggleRow(
                title: l10n.autoRefreshTitle,
                subtitle: l10n.autoRefreshSubtitle,
                value: _autoRefreshEnabled,
                onChanged: (v) => setState(() => _autoRefreshEnabled = v),
              ),
              const Divider(height: 1, color: ForgeColors.border),
              _SettingToggleRow(
                title: l10n.compactLogsTitle,
                subtitle: l10n.compactLogsSubtitle,
                value: _compactLogsEnabled,
                onChanged: (v) => setState(() => _compactLogsEnabled = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
          child: Text(
            l10n.accountAndDataSection,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ForgeColors.textSecondary,
            ),
          ),
        ),
        Material(
          color: ForgeColors.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: _handleDeleteAccountFlow,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x40F87171)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: Color(0xFFF87171),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.deleteAccountTitle,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFF87171),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.deleteAccountSubtitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: ForgeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: ForgeColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          height: 44,
          decoration: BoxDecoration(
            color:
                selected ? ForgeColors.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? ForgeColors.borderStrong : Colors.transparent,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color:
                  selected ? ForgeColors.textPrimary : ForgeColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingToggleRow extends StatelessWidget {
  const _SettingToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: ForgeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ForgeColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(
            value: value,
            activeTrackColor: ForgeColors.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
