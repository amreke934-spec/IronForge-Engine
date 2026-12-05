import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/l10n_helpers.dart';
import '../../models/build_log_entry.dart';
import '../../models/repository_item.dart';
import '../../theme/forge_theme.dart';

/// Clean Build History & Logs tab view.
class HistoryTab extends StatelessWidget {
  const HistoryTab({
    super.key,
    required this.entries,
  });

  final List<BuildLogEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.buildHistory,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: ForgeColors.textPrimary,
                ),
              ),
              Text(
                l10n.runsCount(entries.length),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ForgeColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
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
                            border: Border.all(color: ForgeColors.borderStrong),
                          ),
                          child: const Icon(
                            Icons.history_rounded,
                            color: ForgeColors.textSecondary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.emptyHistoryTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ForgeColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.emptyHistorySubtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: ForgeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return _BuildHistoryRow(
                      entry: entry,
                      onTap: () => _showLogSheet(context, entry),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showLogSheet(BuildContext rootContext, BuildLogEntry entry) {
    final l10n = rootContext.l10n;
    final messenger = ScaffoldMessenger.maybeOf(rootContext);

    showModalBottomSheet<void>(
      context: rootContext,
      isScrollControlled: true,
      backgroundColor: ForgeColors.surface,
      barrierColor: const Color(0xB8000000),
      builder: (sheetContext) => SafeArea(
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
              const SizedBox(height: 20),
              Text(
                '#${entry.buildNumber} · ${entry.repositoryName}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ForgeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${entry.stack.label} · ${entry.branch} · ${entry.duration}',
                style: const TextStyle(
                  fontSize: 13,
                  color: ForgeColors.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (entry.artifactName != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.android_rounded,
                      size: 16,
                      color: Color(0xFF4ADE80),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        entry.artifactName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4ADE80),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Container(
                constraints: const BoxConstraints(maxHeight: 280),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ForgeColors.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ForgeColors.border),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: entry.steps
                          .map(
                            (step) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                step,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: ForgeColors.textSecondary,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
              if (entry.runUrl != null && entry.runUrl!.isNotEmpty) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: entry.runUrl!),
                      );
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      messenger?.showSnackBar(
                        SnackBar(
                          content: Text(l10n.runUrlCopiedMessage),
                          backgroundColor: ForgeColors.surfaceElevated,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: Text(l10n.viewOnGithubAction),
                    style: FilledButton.styleFrom(
                      backgroundColor: ForgeColors.surfaceElevated,
                      foregroundColor: ForgeColors.textPrimary,
                      side: const BorderSide(color: ForgeColors.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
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
      ),
    );
  }
}

class _BuildHistoryRow extends StatelessWidget {
  const _BuildHistoryRow({
    required this.entry,
    required this.onTap,
  });

  final BuildLogEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localizedTime = entry.timestamp.localized(l10n);

    final (Color color, IconData icon) = switch (entry.status) {
      BuildStatus.succeeded => (
          const Color(0xFF4ADE80),
          Icons.check_circle_outline_rounded,
        ),
      BuildStatus.running => (ForgeColors.accent, Icons.sync_rounded),
      BuildStatus.failed => (
          const Color(0xFFF87171),
          Icons.error_outline_rounded,
        ),
    };

    return Material(
      color: ForgeColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '#${entry.buildNumber}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ForgeColors.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.repositoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ForgeColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (entry.artifactId != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1A4ADE80),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0x4D4ADE80)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.android_rounded,
                            size: 12,
                            color: Color(0xFF4ADE80),
                          ),
                          SizedBox(width: 3),
                          Text(
                            'APK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF4ADE80),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 5),
                  Text(
                    entry.status.localizedLabel(l10n),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${entry.stack.label} · ${entry.branch} · $localizedTime · ${entry.duration}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ForgeColors.textMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
