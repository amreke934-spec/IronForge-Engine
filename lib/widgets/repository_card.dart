import 'package:flutter/material.dart';
import '../l10n/l10n_helpers.dart';
import '../models/repository_item.dart';
import '../theme/forge_theme.dart';

/// Clean mobile repository card displaying app icon, linked repo URL, build status, and actions.
class RepositoryCard extends StatelessWidget {
  const RepositoryCard({
    super.key,
    required this.repository,
    required this.onTriggerBuild,
    this.onUploadIcon,
    this.isUploadingIcon = false,
  });

  final RepositoryItem repository;
  final VoidCallback onTriggerBuild;
  final VoidCallback? onUploadIcon;
  final bool isUploadingIcon;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRunning = repository.status == BuildStatus.running;
    final localizedAgo = repository.lastRunAgo.localized(l10n);
    final hasCustomIcon =
        (repository.appIconUrl != null && repository.appIconUrl!.isNotEmpty) ||
            repository.localIconBytes != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ForgeColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ForgeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AppIconAvatar(
                repository: repository,
                isUploading: isUploadingIcon,
                onTap: onUploadIcon,
                tooltip: hasCustomIcon
                    ? l10n.changeIconAction
                    : l10n.uploadIconAction,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      repository.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: ForgeColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      repository.displaySlug,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ForgeColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _StatusLabel(status: repository.status),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.call_split_rounded,
                size: 14,
                color: ForgeColors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                repository.branch,
                style: const TextStyle(
                  fontSize: 13,
                  color: ForgeColors.textSecondary,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '·',
                  style: TextStyle(color: ForgeColors.textMuted, fontSize: 13),
                ),
              ),
              Expanded(
                child: Text(
                  '$localizedAgo · ${repository.buildDuration}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ForgeColors.textMuted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  repository.workflowName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ForgeColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (onUploadIcon != null)
                IconButton(
                  onPressed: isUploadingIcon ? null : onUploadIcon,
                  tooltip: hasCustomIcon
                      ? l10n.changeIconAction
                      : l10n.uploadIconAction,
                  icon: isUploadingIcon
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: ForgeColors.accent,
                          ),
                        )
                      : const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 18,
                          color: ForgeColors.textSecondary,
                        ),
                  style: IconButton.styleFrom(
                    backgroundColor: ForgeColors.surfaceElevated,
                    side: const BorderSide(color: ForgeColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    minimumSize: const Size(40, 40),
                    fixedSize: const Size(40, 40),
                  ),
                ),
              if (onUploadIcon != null) const SizedBox(width: 8),
              SizedBox(
                height: 40,
                child: FilledButton(
                  onPressed: isRunning ? null : onTriggerBuild,
                  style: FilledButton.styleFrom(
                    backgroundColor: ForgeColors.surfaceElevated,
                    disabledBackgroundColor: ForgeColors.surfaceElevated,
                    foregroundColor: ForgeColors.textPrimary,
                    disabledForegroundColor: ForgeColors.textMuted,
                    side: const BorderSide(color: ForgeColors.borderStrong),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    isRunning ? l10n.buildingAction : l10n.buildApkAction,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppIconAvatar extends StatelessWidget {
  const _AppIconAvatar({
    required this.repository,
    required this.isUploading,
    required this.tooltip,
    this.onTap,
  });

  final RepositoryItem repository;
  final bool isUploading;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fallbackColor = repository.stack == TechStack.flutter
        ? const Color(0xFF38BDF8)
        : const Color(0xFF3DDC84);
    final initials = repository.name.isNotEmpty
        ? repository.name.substring(0, repository.name.length >= 2 ? 2 : 1).toUpperCase()
        : 'FC';

    Widget content;
    if (repository.localIconBytes != null) {
      content = Image.memory(
        repository.localIconBytes!,
        width: 42,
        height: 42,
        cacheWidth: 126,
        cacheHeight: 126,
        fit: BoxFit.cover,
      );
    } else if (repository.appIconUrl != null && repository.appIconUrl!.isNotEmpty) {
      content = Image.network(
        repository.appIconUrl!,
        width: 42,
        height: 42,
        cacheWidth: 126,
        cacheHeight: 126,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _FallbackGlyph(
          initials: initials,
          accentColor: fallbackColor,
        ),
      );
    } else {
      content = _FallbackGlyph(
        initials: initials,
        accentColor: fallbackColor,
      );
    }

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: isUploading ? null : onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: ForgeColors.surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: ForgeColors.borderStrong),
          ),
          clipBehavior: Clip.antiAlias,
          child: content,
        ),
      ),
    );
  }
}

class _FallbackGlyph extends StatelessWidget {
  const _FallbackGlyph({
    required this.initials,
    required this.accentColor,
  });

  final String initials;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: accentColor,
        ),
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status});

  final BuildStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (Color color, IconData icon) = switch (status) {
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

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Text(
          status.localizedLabel(l10n),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
