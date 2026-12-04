import { memo, useMemo, useState } from 'react';
import { AlertCircle, CheckCircle2, RefreshCw } from 'lucide-react';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import type { BuildStatus } from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';
import { BottomSheet } from './BottomSheet';

interface HistoryTabProps {
  entries: BuildLogEntry[];
}

export const HistoryTab = memo(function HistoryTab({ entries }: HistoryTabProps) {
  const { t } = useLocale();
  const [selectedEntry, setSelectedEntry] = useState<BuildLogEntry | null>(null);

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
        <div className="flex flex-col gap-2.5">
          {entries.map((entry) => {
            const meta = statusMeta[entry.status];
            const StatusIcon = meta.Icon;

            return (
              <button
                key={entry.id}
                type="button"
                onClick={() => setSelectedEntry(entry)}
                className="w-full cursor-pointer rounded-[16px] border border-white/8 bg-[#12161F] p-4 text-start transition-colors duration-150 hover:border-white/16 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                <div className="flex items-center justify-between gap-3">
                  <div className="flex min-w-0 items-center gap-2">
                    <span dir="ltr" className="shrink-0 text-[12.5px] font-semibold tabular-nums text-[#7D899C]">
                      #{entry.buildNumber}
                    </span>
                    <span className="truncate font-['Plus_Jakarta_Sans',sans-serif] text-[15px] font-semibold text-[#F4F6F9]">
                      {entry.repositoryName}
                    </span>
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

                <div className="mt-2 flex flex-wrap items-center gap-x-1.5 gap-y-1 text-[12.5px] text-[#7D899C]">
                  <span className="text-[#94A0B2]">
                    {entry.stack === 'flutter' ? t.flutterStack : t.kotlinStack}
                  </span>
                  <span aria-hidden="true">·</span>
                  <span dir="ltr">{entry.branch}</span>
                  <span aria-hidden="true">·</span>
                  <span className="tabular-nums">{t.formatRelativeTime(entry.timestamp)}</span>
                  <span aria-hidden="true">·</span>
                  <span dir="ltr" className="tabular-nums">
                    {entry.duration}
                  </span>
                </div>
              </button>
            );
          })}
        </div>
      </div>

      <BottomSheet
        isOpen={selectedEntry !== null}
        onClose={() => setSelectedEntry(null)}
        title={selectedEntry ? `#${selectedEntry.buildNumber}` : t.buildHistory}
      >
        {selectedEntry && (
          <div>
            <h3 dir="ltr" className="font-['Plus_Jakarta_Sans',sans-serif] text-[18px] font-bold text-[#F4F6F9]">
              #{selectedEntry.buildNumber} · {selectedEntry.repositoryName}
            </h3>
            <p className="mt-1 text-[13px] tabular-nums text-[#94A0B2]">
              {selectedEntry.stack === 'flutter' ? t.flutterStack : t.kotlinStack} ·{' '}
              <span dir="ltr">{selectedEntry.branch}</span> ·{' '}
              <span dir="ltr">{selectedEntry.duration}</span>
            </p>

            <div
              dir="ltr"
              className="mt-4 space-y-2 rounded-[14px] border border-white/8 bg-[#0A0D12] p-3.5 text-left"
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

            <button
              type="button"
              onClick={() => setSelectedEntry(null)}
              className="mt-5 flex h-[48px] w-full cursor-pointer items-center justify-center rounded-[12px] border border-white/14 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
            >
              {t.close}
            </button>
          </div>
        )}
      </BottomSheet>
    </div>
  );
});
