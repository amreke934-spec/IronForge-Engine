import 'package:flutter/material.dart';
import '../l10n/l10n_helpers.dart';
import '../theme/forge_theme.dart';

/// Confirmation bottom sheet that executes full account & data deletion with loading and error feedback.
Future<bool> showDeleteAccountSheet(
  BuildContext context, {
  required Future<String?> Function() onConfirmDelete,
}) async {
  final deleted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: ForgeColors.surface,
    barrierColor: const Color(0xB8000000),
    builder: (_) => _DeleteAccountSheetContent(
      onConfirmDelete: onConfirmDelete,
    ),
  );
  return deleted ?? false;
}

class _DeleteAccountSheetContent extends StatefulWidget {
  const _DeleteAccountSheetContent({required this.onConfirmDelete});

  final Future<String?> Function() onConfirmDelete;

  @override
  State<_DeleteAccountSheetContent> createState() =>
      _DeleteAccountSheetContentState();
}

class _DeleteAccountSheetContentState
    extends State<_DeleteAccountSheetContent> {
  bool _isDeleting = false;
  String? _errorMessage;

  Future<void> _handleConfirm() async {
    if (_isDeleting) return;
    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    final error = await widget.onConfirmDelete();
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isDeleting = false;
      _errorMessage = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return PopScope(
      canPop: !_isDeleting,
      child: SafeArea(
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
                  const Icon(
                    Icons.delete_forever_rounded,
                    size: 22,
                    color: Color(0xFFF87171),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.deleteAccountConfirmTitle,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: ForgeColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.deleteAccountConfirmBody,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: ForgeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ForgeColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ForgeColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DeletionScopeLine(text: l10n.deleteBulletSession),
                    const SizedBox(height: 8),
                    _DeletionScopeLine(text: l10n.deleteBulletPrefs),
                    const SizedBox(height: 8),
                    _DeletionScopeLine(text: l10n.deleteBulletHistory),
                  ],
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x1AF87171),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0x4DF87171)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFF87171),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _isDeleting ? null : _handleConfirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    disabledBackgroundColor: const Color(0x99DC2626),
                    foregroundColor: ForgeColors.textPrimary,
                    disabledForegroundColor: ForgeColors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isDeleting
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: ForgeColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              l10n.deletingAccountAction,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          l10n.confirmDeleteAccount,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                child: TextButton(
                  onPressed: _isDeleting
                      ? null
                      : () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: ForgeColors.textSecondary,
                  ),
                  child: Text(l10n.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeletionScopeLine extends StatelessWidget {
  const _DeletionScopeLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.remove_circle_outline_rounded,
          size: 16,
          color: Color(0xFFF87171),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: ForgeColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
