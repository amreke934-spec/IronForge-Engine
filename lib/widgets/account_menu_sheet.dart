import 'package:flutter/material.dart';
import '../l10n/l10n_helpers.dart';
import '../models/user_profile.dart';
import '../theme/forge_theme.dart';

enum AccountAction {
  switchAccount,
  signOut,
}

/// Modal sheet for managing the connected Firebase session.
Future<AccountAction?> showAccountMenuSheet(
  BuildContext context, {
  UserProfile profile = UserProfile.previewDefault,
}) {
  return showModalBottomSheet<AccountAction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ForgeColors.surface,
    barrierColor: const Color(0xB8000000),
    builder: (context) => _AccountMenuContent(profile: profile),
  );
}

class _AccountMenuContent extends StatelessWidget {
  const _AccountMenuContent({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tierLabel = profile.subscriptionTier == SubscriptionTier.vip
        ? l10n.tierVip
        : l10n.tierFree;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: ForgeColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ForgeColors.borderStrong),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    profile.initials,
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
                        profile.displayHandle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ForgeColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${l10n.firebaseAccountConnected} · $tierLabel',
                        style: const TextStyle(
                          fontSize: 13,
                          color: ForgeColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).pop(AccountAction.switchAccount),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ForgeColors.textPrimary,
                  side: const BorderSide(color: ForgeColors.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  l10n.switchGithubAccount,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(AccountAction.signOut),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFF87171),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  l10n.signOut,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
