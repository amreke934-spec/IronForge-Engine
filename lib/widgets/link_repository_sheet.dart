import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../l10n/l10n_helpers.dart';
import '../models/repository_item.dart';
import '../theme/forge_theme.dart';

class LinkRepositoryPayload {
  const LinkRepositoryPayload({
    required this.name,
    required this.repoUrl,
    required this.branch,
    required this.stack,
    this.iconBytes,
    this.iconExtension,
  });

  final String name;
  final String repoUrl;
  final String branch;
  final TechStack stack;
  final Uint8List? iconBytes;
  final String? iconExtension;
}

/// Modal bottom sheet for linking a GitHub repository URL and picking an optional app icon.
Future<LinkRepositoryPayload?> showLinkRepositorySheet(
  BuildContext context, {
  required TechStack initialStack,
}) {
  return showModalBottomSheet<LinkRepositoryPayload>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ForgeColors.surface,
    barrierColor: const Color(0xB8000000),
    builder: (context) => _LinkRepositorySheetContent(
      initialStack: initialStack,
    ),
  );
}

class _LinkRepositorySheetContent extends StatefulWidget {
  const _LinkRepositorySheetContent({required this.initialStack});

  final TechStack initialStack;

  @override
  State<_LinkRepositorySheetContent> createState() =>
      _LinkRepositorySheetContentState();
}

class _LinkRepositorySheetContentState
    extends State<_LinkRepositorySheetContent> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _branchController =
      TextEditingController(text: 'main');
  late TechStack _stack;
  Uint8List? _iconBytes;
  String? _iconExtension;
  String? _errorText;
  bool _pickingIcon = false;

  @override
  void initState() {
    super.initState();
    _stack = widget.initialStack;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _branchController.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    if (_pickingIcon) return;
    setState(() => _pickingIcon = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 90,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final dotIndex = picked.name.lastIndexOf('.');
      final ext = dotIndex >= 0 ? picked.name.substring(dotIndex + 1) : 'png';
      if (!mounted) return;
      setState(() {
        _iconBytes = bytes;
        _iconExtension = ext;
      });
    } finally {
      if (mounted) {
        setState(() => _pickingIcon = false);
      }
    }
  }

  void _submit() {
    final l10n = context.l10n;
    final name = _nameController.text.trim();
    final url = _urlController.text.trim();
    final branch = _branchController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorText = l10n.invalidRepoNameError);
      return;
    }

    if (!RepositoryItem.isValidGitHubRepoUrl(url)) {
      setState(() => _errorText = l10n.invalidGithubUrlError);
      return;
    }

    Navigator.of(context).pop(
      LinkRepositoryPayload(
        name: name,
        repoUrl: url,
        branch: branch.isEmpty ? 'main' : branch,
        stack: _stack,
        iconBytes: _iconBytes,
        iconExtension: _iconExtension,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomInset),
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
            const SizedBox(height: 20),
            Text(
              l10n.linkRepositoryTitle,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: ForgeColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _SheetFieldLabel(text: l10n.repositoryNameLabel),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: ForgeColors.textPrimary, fontSize: 14),
              decoration: _inputDecoration(l10n.repositoryNameHint),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            _SheetFieldLabel(text: l10n.repositoryUrlLabel),
            const SizedBox(height: 6),
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              style: const TextStyle(color: ForgeColors.textPrimary, fontSize: 14),
              decoration: _inputDecoration(l10n.repositoryUrlHint),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            _SheetFieldLabel(text: l10n.defaultBranchLabel),
            const SizedBox(height: 6),
            TextField(
              controller: _branchController,
              style: const TextStyle(color: ForgeColors.textPrimary, fontSize: 14),
              decoration: _inputDecoration('main'),
            ),
            const SizedBox(height: 14),
            _SheetFieldLabel(text: l10n.techStackLabel),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _StackChip(
                    label: l10n.flutterStack,
                    selected: _stack == TechStack.flutter,
                    onTap: () => setState(() => _stack = TechStack.flutter),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StackChip(
                    label: l10n.kotlinStack,
                    selected: _stack == TechStack.kotlin,
                    onTap: () => setState(() => _stack = TechStack.kotlin),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SheetFieldLabel(text: l10n.appIconLabel),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ForgeColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ForgeColors.borderStrong),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _iconBytes != null
                      ? Image.memory(_iconBytes!, fit: BoxFit.cover)
                      : const Icon(
                          Icons.apps_rounded,
                          color: ForgeColors.textMuted,
                          size: 22,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _pickingIcon ? null : _pickIcon,
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: Text(
                        _iconBytes != null
                            ? l10n.changeIconAction
                            : l10n.uploadIconAction,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ForgeColors.textPrimary,
                        side: const BorderSide(color: ForgeColors.borderStrong),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFFF87171),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: ForgeColors.buttonPrimaryBg,
                  foregroundColor: ForgeColors.buttonPrimaryFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.saveRepositoryAction,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 46,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: ForgeColors.textSecondary,
                ),
                child: Text(l10n.cancel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: ForgeColors.textMuted, fontSize: 13.5),
      filled: true,
      fillColor: ForgeColors.surfaceElevated,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ForgeColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ForgeColors.accent),
      ),
    );
  }
}

class _SheetFieldLabel extends StatelessWidget {
  const _SheetFieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: ForgeColors.textSecondary,
      ),
    );
  }
}

class _StackChip extends StatelessWidget {
  const _StackChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected
              ? ForgeColors.surfaceElevated
              : ForgeColors.canvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? ForgeColors.accent : ForgeColors.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? ForgeColors.textPrimary : ForgeColors.textMuted,
          ),
        ),
      ),
    );
  }
}
