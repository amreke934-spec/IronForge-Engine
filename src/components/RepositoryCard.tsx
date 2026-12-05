import { memo, useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Download,
  GitBranch,
  ImagePlus,
  Loader2,
  RefreshCw,
} from 'lucide-react';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import {
  formatRepoDisplaySlug,
  type BuildStatus,
  type RepositoryItem,
} from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';

interface RepositoryCardProps {
  repository: RepositoryItem;
  latestApkEntry?: BuildLogEntry;
  onTriggerBuild: (repository: RepositoryItem) => void;
  onUploadIcon: (repository: RepositoryItem, file: File) => void;
  onDownloadApk?: (entry: BuildLogEntry) => void;
  isUploadingIcon?: boolean;
  isDownloadingApk?: boolean;
}

export const RepositoryCard = memo(function RepositoryCard({
  repository,
  latestApkEntry,
  onTriggerBuild,
  onUploadIcon,
  onDownloadApk,
  isUploadingIcon = false,
  isDownloadingApk = false,
}: RepositoryCardProps) {
  const { t } = useLocale();
  const isRunning = repository.status === 'running';
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [imgFailed, setImgFailed] = useState(false);

  const statusMeta = useMemo<
    Record<
      BuildStatus,
      { label: string; colorClass: string; Icon: typeof CheckCircle2; spin?: boolean }
    >
  >(
    () => ({
      succeeded: {
        label: t.statusSucceeded,
        colorClass: 'text-[#4ADE80]',
        Icon: CheckCircle2,
      },
      running: {
        label: t.statusRunning,
        colorClass: 'text-[#E88642]',
        Icon: RefreshCw,
        spin: true,
      },
      failed: {
        label: t.statusFailed,
        colorClass: 'text-[#F87171]',
        Icon: AlertCircle,
      },
    }),
    [t.statusFailed, t.statusRunning, t.statusSucceeded]
  );

  const meta = statusMeta[repository.status];
  const StatusIcon = meta.Icon;
  const initials = repository.name.slice(0, 2).toUpperCase() || 'FC';
  const accentText =
    repository.stack === 'flutter' ? 'text-[#38BDF8]' : 'text-[#3DDC84]';
  const showIconImage = Boolean(repository.appIconUrl) && !imgFailed;
  const canDownloadApk = Boolean(
    latestApkEntry?.artifactId && latestApkEntry?.repoUrl && onDownloadApk
  );

  const handleOpenFilePicker = () => {
    if (isUploadingIcon) return;
    fileInputRef.current?.click();
  };

  return (
    <article className="rounded-[16px] border border-white/8 bg-[#12161F] p-4 transition-colors duration-150 hover:border-white/14">
      <input
        ref={fileInputRef}
        type="file"
        accept="image/png,image/jpeg,image/webp"
        className="hidden"
        onChange={(event) => {
          const file = event.target.files?.[0];
          event.target.value = '';
          if (file) {
            setImgFailed(false);
            onUploadIcon(repository, file);
          }
        }}
      />

      <div className="flex items-center justify-between gap-3">
        <div className="flex min-w-0 items-center gap-3">
          <button
            type="button"
            onClick={handleOpenFilePicker}
            title={
              repository.appIconUrl ? t.changeIconAction : t.uploadIconAction
            }
            aria-label={
              repository.appIconUrl ? t.changeIconAction : t.uploadIconAction
            }
            className="flex h-[42px] w-[42px] shrink-0 cursor-pointer items-center justify-center overflow-hidden rounded-[11px] border border-white/12 bg-[#181D28] transition-colors duration-150 hover:border-[#E88642]/60 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
          >
            {showIconImage ? (
              <img
                src={repository.appIconUrl}
                alt={repository.name}
                loading="lazy"
                decoding="async"
                referrerPolicy="no-referrer"
                onError={() => setImgFailed(true)}
                className="h-full w-full object-cover"
              />
            ) : (
              <span
                className={`font-['Plus_Jakarta_Sans',sans-serif] text-[13px] font-bold ${accentText}`}
              >
                {initials}
              </span>
            )}
          </button>

          <div className="min-w-0">
            <h3 className="truncate font-['Plus_Jakarta_Sans',sans-serif] text-[15.5px] font-semibold tracking-[-0.015em] text-[#F4F6F9]">
              {repository.name}
            </h3>
            <p dir="ltr" className="truncate text-[12px] text-[#7D899C]">
              {formatRepoDisplaySlug(repository.repoUrl)}
            </p>
          </div>
        </div>

        <div className={`flex shrink-0 items-center gap-1.5 ${meta.colorClass}`}>
          <StatusIcon
            className={`h-3.5 w-3.5 shrink-0 ${meta.spin ? 'animate-spin' : ''}`}
            aria-hidden="true"
          />
          <span className="whitespace-nowrap text-[12.5px] font-semibold">
            {meta.label}
          </span>
        </div>
      </div>

      <div className="mt-2.5 flex flex-wrap items-center gap-x-1.5 gap-y-1 text-[12.5px] text-[#7D899C]">
        <span className="inline-flex items-center gap-1 text-[#94A0B2]">
          <GitBranch className="h-3.5 w-3.5 shrink-0 text-[#7D899C]" aria-hidden="true" />
          <span dir="ltr">{repository.branch}</span>
        </span>
        <span aria-hidden="true">·</span>
        <span className="tabular-nums">{t.formatRelativeTime(repository.lastRunAgo)}</span>
        <span aria-hidden="true">·</span>
        <span dir="ltr" className="tabular-nums">
          {repository.buildDuration}
        </span>
      </div>

      <div className="mt-3.5 flex items-center justify-between gap-2">
        <span dir="ltr" className="min-w-0 flex-1 truncate text-[12.5px] text-[#94A0B2]">
          {repository.workflowName}
        </span>

        {canDownloadApk && latestApkEntry && (
          <button
            type="button"
            onClick={() => onDownloadApk?.(latestApkEntry)}
            disabled={isDownloadingApk}
            title={t.downloadApkAction}
            aria-label={t.downloadApkAction}
            className="flex h-[40px] w-[40px] shrink-0 cursor-pointer items-center justify-center rounded-[10px] border border-[#4ADE80]/30 bg-[#4ADE80]/10 text-[#4ADE80] transition-colors duration-150 hover:border-[#4ADE80]/55 hover:bg-[#4ADE80]/18 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#4ADE80] disabled:cursor-default disabled:opacity-60"
          >
            {isDownloadingApk ? (
              <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
            ) : (
              <Download className="h-4 w-4" aria-hidden="true" />
            )}
          </button>
        )}

        <button
          type="button"
          onClick={handleOpenFilePicker}
          disabled={isUploadingIcon}
          title={
            repository.appIconUrl ? t.changeIconAction : t.uploadIconAction
          }
          aria-label={
            repository.appIconUrl ? t.changeIconAction : t.uploadIconAction
          }
          className="flex h-[40px] w-[40px] shrink-0 cursor-pointer items-center justify-center rounded-[10px] border border-white/10 bg-[#181D28] text-[#94A0B2] transition-colors duration-150 hover:border-white/24 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] disabled:cursor-default disabled:opacity-60"
        >
          {isUploadingIcon ? (
            <Loader2 className="h-4 w-4 animate-spin text-[#E88642]" aria-hidden="true" />
          ) : (
            <ImagePlus className="h-4 w-4" aria-hidden="true" />
          )}
        </button>

        <button
          type="button"
          onClick={() => onTriggerBuild(repository)}
          disabled={isRunning}
          className="flex h-[40px] shrink-0 cursor-pointer items-center justify-center rounded-[10px] border border-white/14 bg-[#181D28] px-4 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[13px] font-semibold text-[#F4F6F9] transition-all duration-150 hover:border-white/24 hover:bg-[#1F2634] active:scale-[0.97] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] disabled:cursor-default disabled:border-white/8 disabled:text-[#7D899C] disabled:opacity-75"
        >
          <span className="whitespace-nowrap">
            {isRunning ? t.buildingAction : t.buildApkAction}
          </span>
        </button>
      </div>
    </article>
  );
});
