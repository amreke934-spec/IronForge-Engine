import 'package:flutter/material.dart';
import '../l10n/l10n_helpers.dart';
import '../theme/forge_theme.dart';

enum LegalDocumentType {
  terms,
  privacy,
}

/// Interactive bottom sheet displaying Terms of Service or Privacy Policy.
Future<void> showLegalModalSheet(
  BuildContext context, {
  required LegalDocumentType type,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ForgeColors.surface,
    barrierColor: const Color(0xB8000000),
    builder: (context) => _LegalSheetContent(type: type),
  );
}

class _LegalSheetContent extends StatelessWidget {
  const _LegalSheetContent({required this.type});

  final LegalDocumentType type;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isTerms = type == LegalDocumentType.terms;
    final title = isTerms ? l10n.termsOfService : l10n.privacyPolicy;
    final summary = isTerms ? l10n.termsSummary : l10n.privacySummary;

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
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: ForgeColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              summary,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: ForgeColors.textSecondary,
                    height: 1.55,
                  ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ForgeColors.textPrimary,
                  side: const BorderSide(color: ForgeColors.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(l10n.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
