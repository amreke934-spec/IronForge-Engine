import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link2, LogOut, Plus } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { useFirebaseAuth } from '../contexts/FirebaseContext';
import {
  INITIAL_BUILD_HISTORY,
  type BuildLogEntry,
} from '../data/mockBuildHistory';
import {
  getHandleInitials,
  INITIAL_MOCK_REPOSITORIES,
  PREVIEW_DEFAULT_PROFILE,
  type RepositoryItem,
  type TechStack,
  type UserProfile,
} from '../data/mockRepositories';
import { useLocale } from '../i18n/LocaleContext';
import {
  completeFirebaseBuildRun,
  createFirebaseRepository,
  startFirebaseBuildRun,
  subscribeFirebaseBuildLogs,
  subscribeFirebaseProfile,
  subscribeFirebaseRepositories,
  updateFirebaseRepositoryIcon,
} from '../services/firebaseWorkspace';
import { BottomSheet } from './BottomSheet';
import {
  type DashboardTab,
  FloatingBottomNav,
} from './FloatingBottomNav';
import { ForgeLogo } from './ForgeLogo';
import { HistoryTab } from './HistoryTab';
import {
  LinkRepositorySheet,
  type LinkRepositoryFormValues,
} from './LinkRepositorySheet';
import { RepositoryCard } from './RepositoryCard';
import { SettingsTab } from './SettingsTab';
import { StackSelector } from './StackSelector';

interface DashboardScreenProps {
  onSignOut: () => void;
  onAccountDeleted: () => void;
}

export function DashboardScreen({
  onSignOut,
  onAccountDeleted,
}: DashboardScreenProps) {
  const { user: firebaseUser, isAuthReady } = useFirebaseAuth();
  const { t, isRtl } = useLocale();
  const [activeTab, setActiveTab] = useState<DashboardTab>('home');
  const [selectedStack, setSelectedStack] = useState<TechStack>('flutter');
  const [profile, setProfile] = useState<UserProfile>(PREVIEW_DEFAULT_PROFILE);
  const [repositories, setRepositories] = useState<RepositoryItem[]>(
    INITIAL_MOCK_REPOSITORIES
  );
  const [buildHistory, setBuildHistory] = useState<BuildLogEntry[]>(
    INITIAL_BUILD_HISTORY
  );
  const [pendingBuildRepo, setPendingBuildRepo] = useState<RepositoryItem | null>(null);
  const [linkRepoSheetOpen, setLinkRepoSheetOpen] = useState(false);
  const [isLinkingRepo, setIsLinkingRepo] = useState(false);
  const [uploadingRepoId, setUploadingRepoId] = useState<string | null>(null);
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [accountSheetOpen, setAccountSheetOpen] = useState(false);
  const nextBuildNumberRef = useRef(149);
  const timeoutsRef = useRef<Set<number>>(new Set());

  useEffect(() => {
    const timers = timeoutsRef.current;
    return () => {
      timers.forEach((id) => window.clearTimeout(id));
      timers.clear();
    };
  }, []);

  // Real-time Firestore listeners (only attached once Firebase Auth is ready & authenticated)
  useEffect(() => {
    if (!isAuthReady || !firebaseUser) return;

    const unsubProfile = subscribeFirebaseProfile(firebaseUser.uid, (nextProfile) => {
      setProfile(nextProfile);
    });
    const unsubRepos = subscribeFirebaseRepositories(
      firebaseUser.uid,
      (nextRepos) => {
        setRepositories(nextRepos);
      }
    );
    const unsubLogs = subscribeFirebaseBuildLogs(firebaseUser.uid, (nextLogs) => {
      if (nextLogs.length > 0) {
        setBuildHistory(nextLogs);
        const maxNum = nextLogs.reduce(
          (acc, item) => Math.max(acc, item.buildNumber),
          148
        );
        nextBuildNumberRef.current = Math.max(nextBuildNumberRef.current, maxNum + 1);
      }
    });

    return () => {
      unsubProfile();
      unsubRepos();
      unsubLogs();
    };
  }, [isAuthReady, firebaseUser]);

  const showToast = useCallback((message: string) => {
    setToastMessage(message);
    const id = window.setTimeout(() => {
      timeoutsRef.current.delete(id);
      setToastMessage((curr) => (curr === message ? null : curr));
    }, 3000);
    timeoutsRef.current.add(id);
  }, []);

  const filteredRepositories = useMemo(
    () => repositories.filter((repo) => repo.stack === selectedStack),
    [repositories, selectedStack]
  );

  const handleCreateLinkedRepo = useCallback(
    async (values: LinkRepositoryFormValues) => {
      if (!firebaseUser) return;
      setIsLinkingRepo(true);
      try {
        const created = await createFirebaseRepository(firebaseUser.uid, values);
        setSelectedStack(created.stack);
        setLinkRepoSheetOpen(false);
        showToast(t.repoLinkedMessage);
      } finally {
        setIsLinkingRepo(false);
      }
    },
    [firebaseUser, showToast, t.repoLinkedMessage]
  );

  const handleUploadRepoIcon = useCallback(
    async (repository: RepositoryItem, file: File) => {
      if (!firebaseUser || uploadingRepoId) return;
      setUploadingRepoId(repository.id);
      try {
        await updateFirebaseRepositoryIcon(firebaseUser.uid, repository, file);
        showToast(t.iconUploadedMessage);
      } catch {
        showToast(t.firebaseSyncError);
      } finally {
        setUploadingRepoId(null);
      }
    },
    [firebaseUser, showToast, t.firebaseSyncError, t.iconUploadedMessage, uploadingRepoId]
  );

  const handleConfirmBuild = useCallback(async () => {
    if (!pendingBuildRepo || !firebaseUser) return;
    const targetRepo = pendingBuildRepo;
    const buildNum = nextBuildNumberRef.current++;
    setPendingBuildRepo(null);

    let createdLogId: string;
    try {
      createdLogId = await startFirebaseBuildRun(
        firebaseUser.uid,
        targetRepo,
        buildNum
      );
    } catch {
      showToast(t.firebaseSyncError);
      return;
    }

    const initialSteps = [
      `Checked out ${targetRepo.branch}`,
      `Initialized ${targetRepo.stack === 'flutter' ? 'Flutter' : 'Kotlin'} toolchain`,
      `Running ${targetRepo.workflowName}…`,
    ];

    const timerId = window.setTimeout(() => {
      timeoutsRef.current.delete(timerId);
      void completeFirebaseBuildRun(
        firebaseUser.uid,
        targetRepo,
        createdLogId,
        'succeeded',
        '1m 42s',
        [...initialSteps, `Completed ${targetRepo.workflowName} cleanly`]
      ).catch((err) => console.error(err));
    }, 2000);

    timeoutsRef.current.add(timerId);
  }, [firebaseUser, pendingBuildRepo, showToast, t.firebaseSyncError]);

  const handleSignOutAction = useCallback(() => {
    setAccountSheetOpen(false);
    onSignOut();
  }, [onSignOut]);

  const handleOpenAccountSheet = useCallback(() => {
    setAccountSheetOpen(true);
  }, []);

  const displayHandle = profile.githubUsername.startsWith('@')
    ? profile.githubUsername
    : `@${profile.githubUsername}`;

  return (
    <div
      dir={isRtl ? 'rtl' : 'ltr'}
      className="relative flex h-full w-full flex-col overflow-hidden bg-[#0A0D12] text-[#F4F6F9]"
    >
      {toastMessage && (
        <div
          role="status"
          className="pointer-events-none absolute inset-x-5 top-16 z-40 rounded-[14px] border border-white/14 bg-[#181D28] px-4 py-2.5 text-center text-[13px] font-medium text-[#F4F6F9] shadow-lg"
        >
          {toastMessage}
        </div>
      )}

      {/* Simulated mobile safe-area status bar on desktop preview frame */}
      <div
        dir="ltr"
        className="relative z-10 hidden h-10 shrink-0 items-center justify-between px-7 pt-2 text-[13px] font-semibold tracking-tight text-[#F4F6F9]/90 sm:flex"
        aria-hidden="true"
      >
        <span className="tabular-nums">9:41</span>
        <div className="flex items-center gap-1.5">
          <svg width="16" height="11" viewBox="0 0 16 11" fill="currentColor">
            <rect x="0" y="7" width="2.5" height="4" rx="0.8" />
            <rect x="4.2" y="5" width="2.5" height="6" rx="0.8" />
            <rect x="8.4" y="2.8" width="2.5" height="8.2" rx="0.8" />
            <rect x="12.6" y="0.5" width="2.5" height="10.5" rx="0.8" />
          </svg>
          <svg width="23" height="11" viewBox="0 0 23 11" fill="none">
            <rect x="0.5" y="0.5" width="19" height="10" rx="2.6" stroke="currentColor" strokeOpacity="0.45" />
            <rect x="2" y="2" width="16" height="7" rx="1.4" fill="currentColor" />
            <path d="M21 3.75V7.25C21.8 6.9 22.25 6.25 22.25 5.5C22.25 4.75 21.8 4.1 21 3.75Z" fill="currentColor" fillOpacity="0.45" />
          </svg>
        </div>
      </div>

      {/* Compact Top App Bar */}
      <header className="relative z-10 flex h-[56px] shrink-0 items-center justify-between border-b border-white/8 px-5">
        <div className="flex min-w-0 items-center gap-2.5">
          <ForgeLogo size={32} />
          <span className="truncate font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[17px] font-bold tracking-[-0.02em] text-[#F4F6F9]">
            {t.appTitle}
          </span>
        </div>

        <div className="flex shrink-0 items-center gap-1.5">
          <div
            className="flex items-center gap-1.5 px-2 text-[12.5px] font-medium text-[#94A0B2]"
            title={t.firebaseAccountConnected}
          >
            <Link2 className="h-3.5 w-3.5 text-[#4ADE80]" aria-hidden="true" />
            <span className="whitespace-nowrap">Firebase</span>
          </div>

          <button
            type="button"
            onClick={handleOpenAccountSheet}
            aria-label={t.accountAndSignOutTooltip}
            title={t.accountAndSignOutTooltip}
            className="flex min-h-[44px] min-w-[44px] cursor-pointer items-center justify-center rounded-xl text-[#94A0B2] transition-colors duration-150 hover:bg-white/6 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
          >
            <LogOut className="h-[18px] w-[18px]" aria-hidden="true" />
          </button>
        </div>
      </header>

      {/* Persistent Tab Panels for instant, lag-free switching and preserved scroll state */}
      <div className="relative z-10 flex-1 overflow-hidden">
        <div
          aria-hidden={activeTab !== 'home'}
          className={activeTab === 'home' ? 'flex h-full flex-col' : 'hidden'}
        >
          <div className="shrink-0 px-5 pb-3 pt-5">
            <StackSelector
              selectedStack={selectedStack}
              onChange={setSelectedStack}
            />

            <div className="mt-5 flex items-center justify-between gap-2 px-0.5">
              <div className="min-w-0">
                <h2 className="truncate text-[13.5px] font-semibold text-[#94A0B2]">
                  {selectedStack === 'flutter'
                    ? t.flutterRepositories
                    : t.kotlinRepositories}
                </h2>
                <span className="text-[12px] tabular-nums text-[#7D899C]">
                  {t.repositoriesCount(filteredRepositories.length)}
                </span>
              </div>

              <button
                type="button"
                onClick={() => setLinkRepoSheetOpen(true)}
                className="flex min-h-[40px] shrink-0 cursor-pointer items-center gap-1.5 rounded-xl px-2.5 text-[13px] font-semibold text-[#E88642] transition-colors duration-150 hover:bg-white/5 hover:text-[#F4A268] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                <Plus className="h-4 w-4" aria-hidden="true" />
                <span className="whitespace-nowrap">{t.linkRepositoryAction}</span>
              </button>
            </div>
          </div>

          <main className="flex-1 overflow-y-auto px-5 pb-24">
            <AnimatePresence mode="wait">
              <motion.div
                key={selectedStack}
                initial={{ opacity: 0, y: 4 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -4 }}
                transition={{ duration: 0.14, ease: [0.16, 1, 0.3, 1] }}
                className="flex flex-col gap-3"
              >
                {filteredRepositories.map((repo) => (
                  <RepositoryCard
                    key={repo.id}
                    repository={repo}
                    isUploadingIcon={uploadingRepoId === repo.id}
                    onUploadIcon={(target, file) => {
                      void handleUploadRepoIcon(target, file);
                    }}
                    onTriggerBuild={setPendingBuildRepo}
                  />
                ))}
              </motion.div>
            </AnimatePresence>
          </main>
        </div>

        <div
          aria-hidden={activeTab !== 'history'}
          className={activeTab === 'history' ? 'h-full' : 'hidden'}
        >
          <HistoryTab entries={buildHistory} />
        </div>

        <div
          aria-hidden={activeTab !== 'settings'}
          className={activeTab === 'settings' ? 'h-full' : 'hidden'}
        >
          <SettingsTab
            profile={profile}
            onManageAccount={handleOpenAccountSheet}
            onAccountDeleted={onAccountDeleted}
          />
        </div>
      </div>

      {/* Floating Rounded Card Bottom Navigation Bar */}
      <FloatingBottomNav activeTab={activeTab} onSelectTab={setActiveTab} />

      {/* Bottom home indicator on desktop frame */}
      <div
        className="relative z-10 hidden h-4 shrink-0 items-center justify-center sm:flex"
        aria-hidden="true"
      >
        <div className="h-[4px] w-32 rounded-full bg-white/18" />
      </div>

      {/* Link GitHub Repository + App Icon Sheet */}
      <LinkRepositorySheet
        isOpen={linkRepoSheetOpen}
        initialStack={selectedStack}
        isSubmitting={isLinkingRepo}
        onClose={() => setLinkRepoSheetOpen(false)}
        onSubmit={handleCreateLinkedRepo}
      />

      {/* Interactive Build Trigger Confirmation Bottom Sheet */}
      <BottomSheet
        isOpen={pendingBuildRepo !== null}
        onClose={() => setPendingBuildRepo(null)}
        title={t.triggerWorkflow}
      >
        {pendingBuildRepo && (
          <div>
            <h2 className="font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[20px] font-bold text-[#F4F6F9]">
              {t.triggerWorkflow}
            </h2>
            <p className="mt-1.5 text-[14px] text-[#94A0B2]">
              {t.triggerWorkflowSubtitle(
                pendingBuildRepo.stack === 'flutter'
                  ? t.flutterStack
                  : t.kotlinStack
              )}
            </p>

            <div className="mt-4 space-y-2.5 rounded-[14px] border border-white/8 bg-[#181D28] p-4">
              <div className="flex items-center justify-between gap-3">
                <span className="text-[13px] text-[#7D899C]">
                  {t.repositoryLabel}
                </span>
                <span className="truncate text-[13.5px] font-semibold text-[#F4F6F9]">
                  {pendingBuildRepo.name}
                </span>
              </div>
              <div className="flex items-center justify-between gap-3">
                <span className="text-[13px] text-[#7D899C]">{t.branchLabel}</span>
                <span dir="ltr" className="truncate text-[13.5px] font-semibold text-[#F4F6F9]">
                  {pendingBuildRepo.branch}
                </span>
              </div>
              <div className="flex items-center justify-between gap-3">
                <span className="text-[13px] text-[#7D899C]">
                  {t.pipelineLabel}
                </span>
                <span dir="ltr" className="truncate text-[13.5px] font-semibold text-[#F4F6F9]">
                  {pendingBuildRepo.workflowName}
                </span>
              </div>
            </div>

            <div className="mt-5 flex flex-col gap-2.5">
              <button
                type="button"
                onClick={() => {
                  void handleConfirmBuild();
                }}
                className="flex h-[50px] w-full cursor-pointer items-center justify-center rounded-[14px] bg-[#F4F6F9] font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[15px] font-semibold text-[#0A0D12] transition-all duration-150 hover:bg-white active:scale-[0.985] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                {t.startBuild}
              </button>
              <button
                type="button"
                onClick={() => setPendingBuildRepo(null)}
                className="flex h-[46px] w-full cursor-pointer items-center justify-center rounded-[14px] text-[14px] font-medium text-[#94A0B2] transition-colors duration-150 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
              >
                {t.cancel}
              </button>
            </div>
          </div>
        )}
      </BottomSheet>

      {/* Interactive Account / Sign Out Sheet */}
      <BottomSheet
        isOpen={accountSheetOpen}
        onClose={() => setAccountSheetOpen(false)}
        title="Firebase"
      >
        <div className="flex items-center gap-3.5">
          <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-[12px] border border-white/14 bg-[#181D28] font-['Plus_Jakarta_Sans',sans-serif] text-[14px] font-bold text-[#F4F6F9]">
            {getHandleInitials(profile.githubUsername)}
          </div>
          <div>
            <p
              dir="ltr"
              className="font-['Plus_Jakarta_Sans',sans-serif] text-[16px] font-semibold text-[#F4F6F9]"
            >
              {displayHandle}
            </p>
            <p className="text-[13px] text-[#94A0B2]">
              {t.firebaseAccountConnected} ·{' '}
              {profile.subscriptionTier === 'vip' ? t.tierVip : t.tierFree}
            </p>
          </div>
        </div>

        <div className="mt-5 flex flex-col gap-2.5">
          <button
            type="button"
            onClick={handleSignOutAction}
            className="flex h-[48px] w-full cursor-pointer items-center justify-center rounded-[12px] border border-white/14 font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14.5px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
          >
            {t.switchGithubAccount}
          </button>
          <button
            type="button"
            onClick={handleSignOutAction}
            className="flex h-[48px] w-full cursor-pointer items-center justify-center rounded-[12px] font-['Plus_Jakarta_Sans','IBM_Plex_Sans_Arabic',sans-serif] text-[14.5px] font-semibold text-[#F87171] transition-colors duration-150 hover:bg-[#F87171]/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642]"
          >
            {t.signOut}
          </button>
        </div>
      </BottomSheet>
    </div>
  );
}
