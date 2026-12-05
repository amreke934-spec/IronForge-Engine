import 'package:flutter/material.dart';
import '../l10n/l10n_helpers.dart';
import '../models/repository_item.dart';
import '../theme/forge_theme.dart';

/// Confirmation bottom sheet for simulating a workflow build trigger.
Future<bool> showBuildTriggerSheet(
  BuildContext context, {
  required RepositoryItem repository,
}) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ForgeColors.surface,
    barrierColor: const Color(0xB8000000),
    builder: (context) => _BuildTriggerSheetContent(repository: repository),
  );
  return confirmed ?? false;
}

class _BuildTriggerSheetContent extends StatelessWidget {
  const _BuildTriggerSheetContent({required this.repository});

  final RepositoryItem repository;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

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
              l10n.triggerWorkflow,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: ForgeColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.triggerWorkflowSubtitle(repository.stack.label),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: ForgeColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ForgeColors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ForgeColors.border),
              ),
              child: Column(
                children: [
                  _DetailRow(label: l10n.repositoryLabel, value: repository.name),
                  const SizedBox(height: 10),
                  _DetailRow(label: l10n.branchLabel, value: repository.branch),
                  const SizedBox(height: 10),
                  _DetailRow(
                    label: l10n.pipelineLabel,
                    value: repository.workflowName,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: ForgeColors.buttonPrimaryBg,
                  foregroundColor: ForgeColors.buttonPrimaryFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.startApkBuild,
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
                onPressed: () => Navigator.of(context).pop(false),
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
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: ForgeColors.textMuted,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: ForgeColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
