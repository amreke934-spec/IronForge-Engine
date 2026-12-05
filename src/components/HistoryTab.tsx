import { memo, useMemo, useState } from 'react';
import {
  AlertCircle,
  CheckCircle2,
  Download,
  ExternalLink,
  History,
  Loader2,
  PackageCheck,
  RefreshCw,
} from 'lucide-react';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import type { BuildStatus } from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';
import { BottomSheet } from './BottomSheet';

interface HistoryTabProps {
  entries: BuildLogEntry[];
  downloadingEntryId?: string | null;
  onDownloadApk?: (entry: BuildLogEntry) => void;
}

export const HistoryTab = memo(function HistoryTab({
  entries,
  downloadingEntryId,
  onDownloadApk,
}: HistoryTabProps) {
  const { t } = useLocale();
  const [selectedEntryId, setSelectedEntryId] = useState<string | null>(null);

  const selectedEntry = useMemo(
    () =>
      selectedEntryId
        ? entries.find((entry) => entry.id === selectedEntryId) ?? null
        : null,
    [entries, selectedEntryId]
  );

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

  return (
    <div className="flex h-full flex-col">
      <div className="flex shrink-0 items-center justify-between px-5 pb-3 pt-4">
        <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[18px] font-bold tracking-[-0.02em] text-[#F4F6F9]">
          {t.buildHistory}
        </h2>
        <span className="text-[12.5px] tabular-nums text-[#7D899C]">
          {t.runsCount(entries.length)}
        </span>
      </div>

      <div className="flex-1 overflow-y-auto px-5 pb-24">
        {entries.length === 0 ? (
          <div className="mt-2 rounded-[16px] border border-white/8 bg-[#12161F] p-6 text-center">
            <div className="mx-auto flex h-11 w-11 items-center justify-center rounded-[12px] border border-white/10 bg-[#181D28] text-[#94A0B2]">
              <History className="h-5 w-5" aria-hidden="true" />
            </div>
            <h3 className="mt-3.5 text-[15px] font-semibold text-[#F4F6F9]">
              {t.emptyHistoryTitle}
            </h3>
            <p className="mt-1.5 text-[13px] leading-[1.5] text-[#7D899C]">
              {t.emptyHistorySubtitle}
            </p>
          </div>
        ) : (
          <div className="flex flex-col gap-2.5">
            {entries.map((entry) => {
              const meta = statusMeta[entry.status];
              const StatusIcon = meta.Icon;
              const hasApk = Boolean(entry.artifactId && entry.repoUrl);

              return (
                <button
                  key={entry.id}
                  type="button"
                  onClick={() => setSelectedEntryId(entry.id)}
                  className="w-full cursor-pointer rounded-[16px] border border-white/8 bg-[#12161F] p-4 text-start transition-colors duration-150 hover:border-white/16 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
                >
                  <div className="flex items-center justify-between gap-3">
                    <div className="flex min-w-0 items-center gap-2">
                      <span
                        dir="ltr"
                        className="shrink-0 text-[12.5px] font-semibold tabular-nums text-[#7D899C]"
                      >
                        #{entry.buildNumber}
                      </span>
                      <span className="truncate font-['Plus_Jakarta_Sans',sans-serif] text-[15px] font-semibold text-[#F4F6F9]">
                        {entry.repositoryName}
                      </span>
                    </div>

                    <div
                      className={`flex shrink-0 items-center gap-1.5 ${meta.colorClass}`}
                    >
                      <StatusIcon
                        className={`h-3.5 w-3.5 shrink-0 ${meta.spin ? 'animate-spin' : ''}`}
                        aria-hidden="true"
                      />
                      <span className="whitespace-nowrap text-[12.5px] font-semibold">
                        {meta.label}
                      </span>
                    </div>
                  </div>

                  <div className="mt-2 flex flex-wrap items-center justify-between gap-2 text-[12.5px] text-[#7D899C]">
                    <div className="flex flex-wrap items-center gap-x-1.5 gap-y-1">
                      <span className="text-[#94A0B2]">
                        {entry.stack === 'flutter'
                          ? t.flutterStack
                          : t.kotlinStack}
                      </span>
                      <span aria-hidden="true">·</span>
                      <span dir="ltr">{entry.branch}</span>
                      <span aria-hidden="true">·</span>
                      <span className="tabular-nums">
                        {t.formatRelativeTime(entry.timestamp)}
                      </span>
                      <span aria-hidden="true">·</span>
                      <span dir="ltr" className="tabular-nums">
                        {entry.duration}
                      </span>
                    </div>

                    {hasApk && (
                      <span className="inline-flex items-center gap-1 text-[12px] font-semibold text-[#4ADE80]">
                        <PackageCheck className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>APK</span>
                      </span>
                    )}
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </div>

      <BottomSheet
        isOpen={selectedEntry !== null}
        onClose={() => setSelectedEntryId(null)}
        title={selectedEntry ? `#${selectedEntry.buildNumber}` : t.buildHistory}
      >
        {selectedEntry && (
          <div>
            <h3
              dir="ltr"
              className="font-['Plus_Jakarta_Sans',sans-serif] text-[18px] font-bold text-[#F4F6F9]"
            >
              #{selectedEntry.buildNumber} · {selectedEntry.repositoryName}
            </h3>
            <p className="mt-1 text-[13px] tabular-nums text-[#94A0B2]">
              {selectedEntry.stack === 'flutter'
                ? t.flutterStack
                : t.kotlinStack}{' '}
              · <span dir="ltr">{selectedEntry.branch}</span> ·{' '}
              <span dir="ltr">{selectedEntry.duration}</span>
            </p>

            <div
              dir="ltr"
              className="mt-4 max-h-[240px] space-y-2 overflow-y-auto rounded-[14px] border border-white/8 bg-[#0A0D12] p-3.5 text-left"
            >
              {selectedEntry.steps.map((step, idx) => (
                <p
                  key={idx}
                  className="text-[13px] leading-[1.45] text-[#94A0B2]"
                >
                  {step}
                </p>
              ))}
            </div>

            <div className="mt-5 flex flex-col gap-2.5">
              {selectedEntry.artifactId &&
                selectedEntry.repoUrl &&
                onDownloadApk && (
                  <button
                    type="button"
                    disabled={downloadingEntryId === selectedEntry.id}
                    onClick={() => onDownloadApk(selectedEntry)}
                    className="flex h-[48px] w-full cursor-pointer items-center justify-center gap-2 rounded-[12px] bg-[#4ADE80] font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14.5px] font-semibold text-[#0A0D12] transition-opacity duration-150 hover:opacity-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#4ADE80] disabled:opacity-65"
                  >
                    {downloadingEntryId === selectedEntry.id ? (
                      <Loader2
                        className="h-4 w-4 animate-spin"
                        aria-hidden="true"
                      />
                    ) : (
                      <Download className="h-4 w-4" aria-hidden="true" />
                    )}
                    <span>
                      {downloadingEntryId === selectedEntry.id
                        ? t.downloadingApkAction
                        : t.downloadApkAction}
                    </span>
                  </button>
                )}

              {selectedEntry.runUrl && (
                <a
                  href={selectedEntry.runUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="flex h-[46px] w-full items-center justify-center gap-2 rounded-[12px] border border-white/14 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
                >
                  <ExternalLink className="h-4 w-4" aria-hidden="true" />
                  <span>{t.viewOnGithubAction}</span>
                </a>
              )}

              <button
                type="button"
                onClick={() => setSelectedEntryId(null)}
                className="flex h-[46px] w-full cursor-pointer items-center justify-center rounded-[12px] text-[14px] font-medium text-[#94A0B2] transition-colors duration-150 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                {t.close}
              </button>
            </div>
          </div>
        )}
      </BottomSheet>
    </div>
  );
});
