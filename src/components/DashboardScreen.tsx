import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { FolderGit2, Link2, LogOut, Plus, RefreshCw } from 'lucide-react';
import { AnimatePresence, motion } from 'motion/react';
import { useFirebaseAuth } from '../contexts/FirebaseContext';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import {
  createProfileFromFirebaseUser,
  getHandleInitials,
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
  syncGitHubWorkspace,
  updateFirebaseRepositoryIcon,
} from '../services/firebaseWorkspace';
import {
  dispatchApkBuildWorkflow,
  downloadGitHubApkArtifact,
  pollGitHubWorkflowRun,
} from '../services/githubApi';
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
  const {
    user: firebaseUser,
    isAuthReady,
    githubAccessToken,
    refreshGithubAccessToken,
  } = useFirebaseAuth();
  const { locale, t, isRtl } = useLocale();
  const [activeTab, setActiveTab] = useState<DashboardTab>('home');
  const [selectedStack, setSelectedStack] = useState<TechStack>('flutter');
  const [profile, setProfile] = useState<UserProfile>(() =>
    createProfileFromFirebaseUser(firebaseUser, locale)
  );
  const [repositories, setRepositories] = useState<RepositoryItem[]>([]);
  const [buildHistory, setBuildHistory] = useState<BuildLogEntry[]>([]);
  const [isLoadingRepos, setIsLoadingRepos] = useState(true);
  const [isSyncingGithub, setIsSyncingGithub] = useState(false);
  const [pendingBuildRepo, setPendingBuildRepo] =
    useState<RepositoryItem | null>(null);
  const [linkRepoSheetOpen, setLinkRepoSheetOpen] = useState(false);
  const [isLinkingRepo, setIsLinkingRepo] = useState(false);
  const [uploadingRepoId, setUploadingRepoId] = useState<string | null>(null);
  const [downloadingEntryId, setDownloadingEntryId] = useState<string | null>(
    null
  );
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [accountSheetOpen, setAccountSheetOpen] = useState(false);
  const nextBuildNumberRef = useRef(1);
  const hasAutoSelectedStackRef = useRef(false);
  const timeoutsRef = useRef<Set<number>>(new Set());
  const pollIntervalsRef = useRef<Set<number>>(new Set());

  useEffect(() => {
    const timers = timeoutsRef.current;
    const intervals = pollIntervalsRef.current;
    return () => {
      timers.forEach((id) => window.clearTimeout(id));
      timers.clear();
      intervals.forEach((id) => window.clearInterval(id));
      intervals.clear();
    };
  }, []);

  // Real-time Firestore listeners (only attached once Firebase Auth is ready & authenticated)
  useEffect(() => {
    if (!isAuthReady || !firebaseUser) return;

    setProfile(createProfileFromFirebaseUser(firebaseUser, locale));
    setIsLoadingRepos(true);

    const unsubProfile = subscribeFirebaseProfile(firebaseUser.uid, (nextProfile) => {
      setProfile(nextProfile);
    });
    const unsubRepos = subscribeFirebaseRepositories(
      firebaseUser.uid,
      (nextRepos) => {
        setRepositories(nextRepos);
        setIsLoadingRepos(false);
        if (!hasAutoSelectedStackRef.current && nextRepos.length > 0) {
          hasAutoSelectedStackRef.current = true;
          const hasFlutter = nextRepos.some((repo) => repo.stack === 'flutter');
          const hasKotlin = nextRepos.some((repo) => repo.stack === 'kotlin');
          if (!hasFlutter && hasKotlin) {
            setSelectedStack('kotlin');
          }
        }
      }
    );
    const unsubLogs = subscribeFirebaseBuildLogs(firebaseUser.uid, (nextLogs) => {
      setBuildHistory(nextLogs);
      const maxNum = nextLogs.reduce(
        (acc, item) => Math.max(acc, item.buildNumber),
        0
      );
      nextBuildNumberRef.current = Math.max(1, maxNum + 1);
    });

    return () => {
      unsubProfile();
      unsubRepos();
      unsubLogs();
    };
  }, [isAuthReady, firebaseUser, locale]);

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

  const latestApkByRepoName = useMemo(() => {
    const map = new Map<string, BuildLogEntry>();
    for (const entry of buildHistory) {
      if (
        entry.status === 'succeeded' &&
        entry.artifactId &&
        entry.repoUrl &&
        !map.has(entry.repositoryName)
      ) {
        map.set(entry.repositoryName, entry);
      }
    }
    return map;
  }, [buildHistory]);

  const handleSyncGithub = useCallback(
    async (withReauth = false) => {
      if (!firebaseUser || isSyncingGithub) return;
      setIsSyncingGithub(true);
      try {
        let token = githubAccessToken;
        if (withReauth && !token) {
          token = await refreshGithubAccessToken();
        }
        const syncedCount = await syncGitHubWorkspace(firebaseUser, locale, token);
        showToast(t.githubSyncedMessage(syncedCount));
      } catch (error) {
        const code =
          typeof error === 'object' && error !== null && 'code' in error
            ? String((error as { code?: unknown }).code)
            : '';
        if (code === 'auth/popup-blocked') {
          showToast(t.popupBlockedError);
        } else if (
          code !== 'auth/popup-closed-by-user' &&
          code !== 'auth/cancelled-popup-request'
        ) {
          showToast(t.firebaseSyncError);
        }
      } finally {
        setIsSyncingGithub(false);
      }
    },
    [
      firebaseUser,
      githubAccessToken,
      isSyncingGithub,
      locale,
      refreshGithubAccessToken,
      showToast,
      t,
    ]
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

  const handleDownloadApk = useCallback(
    async (entry: BuildLogEntry) => {
      if (!entry.artifactId || !entry.repoUrl || downloadingEntryId) return;
      setDownloadingEntryId(entry.id);
      try {
        let token = githubAccessToken;
        if (!token) {
          token = await refreshGithubAccessToken();
        }
        if (!token) {
          showToast(t.githubTokenRequiredError);
          return;
        }
        const filename = await downloadGitHubApkArtifact({
          repoUrl: entry.repoUrl,
          artifactId: entry.artifactId,
          artifactName: entry.artifactName,
          accessToken: token,
        });
        showToast(t.apkDownloadedMessage(filename));
      } catch (error) {
        const msg = error instanceof Error ? error.message : String(error);
        if (msg === 'GITHUB_TOKEN_REQUIRED') {
          showToast(t.githubTokenRequiredError);
        } else if (msg === 'GITHUB_WORKFLOW_PERMISSION_DENIED') {
          showToast(t.githubWorkflowPermissionError);
        } else {
          showToast(t.firebaseSyncError);
        }
      } finally {
        setDownloadingEntryId(null);
      }
    },
    [
      downloadingEntryId,
      githubAccessToken,
      refreshGithubAccessToken,
      showToast,
      t,
    ]
  );

  const handleConfirmBuild = useCallback(async () => {
    if (!pendingBuildRepo || !firebaseUser) return;
    const targetRepo = pendingBuildRepo;
    const buildNum = nextBuildNumberRef.current++;
    setPendingBuildRepo(null);

    let token = githubAccessToken;
    if (!token) {
      try {
        token = await refreshGithubAccessToken();
      } catch (error) {
        const code =
          typeof error === 'object' && error !== null && 'code' in error
            ? String((error as { code?: unknown }).code)
            : '';
        if (code === 'auth/popup-blocked') {
          showToast(t.popupBlockedError);
        } else {
          showToast(t.githubTokenRequiredError);
        }
        return;
      }
    }

    if (!token) {
      showToast(t.githubTokenRequiredError);
      return;
    }

    const runDispatch = (activeToken: string) =>
      dispatchApkBuildWorkflow({
        repoUrl: targetRepo.repoUrl,
        branch: targetRepo.branch,
        stack: targetRepo.stack,
        accessToken: activeToken,
      });

    let dispatched;
    try {
      dispatched = await runDispatch(token);
    } catch (firstError) {
      const firstMsg =
        firstError instanceof Error ? firstError.message : String(firstError);
      if (
        firstMsg === 'GITHUB_WORKFLOW_SCOPE_REQUIRED' ||
        firstMsg === 'GITHUB_TOKEN_EXPIRED'
      ) {
        try {
          const refreshedToken = await refreshGithubAccessToken();
          if (!refreshedToken) {
            showToast(t.githubWorkflowScopeError);
            return;
          }
          token = refreshedToken;
          dispatched = await runDispatch(token);
        } catch (retryError) {
          const retryCode =
            typeof retryError === 'object' &&
            retryError !== null &&
            'code' in retryError
              ? String((retryError as { code?: unknown }).code)
              : '';
          const retryMsg =
            retryError instanceof Error ? retryError.message : String(retryError);
          if (retryCode === 'auth/popup-blocked') {
            showToast(t.popupBlockedError);
          } else if (retryMsg === 'GITHUB_WORKFLOW_SCOPE_REQUIRED') {
            showToast(t.githubWorkflowScopeError);
          } else if (retryMsg === 'GITHUB_WORKFLOW_PERMISSION_DENIED') {
            showToast(t.githubWorkflowPermissionError);
          } else if (retryMsg === 'GITHUB_ACTIONS_DISABLED') {
            showToast(t.githubActionsDisabledError);
          } else if (retryMsg === 'GITHUB_TOKEN_REQUIRED') {
            showToast(t.githubTokenRequiredError);
          } else {
            showToast(t.firebaseSyncError);
          }
          return;
        }
      } else if (firstMsg === 'GITHUB_TOKEN_REQUIRED') {
        showToast(t.githubTokenRequiredError);
        return;
      } else if (firstMsg === 'GITHUB_WORKFLOW_PERMISSION_DENIED') {
        showToast(t.githubWorkflowPermissionError);
        return;
      } else if (firstMsg === 'GITHUB_ACTIONS_DISABLED') {
        showToast(t.githubActionsDisabledError);
        return;
      } else {
        showToast(t.firebaseSyncError);
        return;
      }
    }

    showToast(
      dispatched.workflowAutoInstalled
        ? t.workflowAutoConfiguredMessage
        : t.workflowDispatchedMessage
    );

    const initialSteps = [
      `Workflow: ${dispatched.workflowName}`,
      `Branch: ${dispatched.branch}`,
      dispatched.workflowAutoInstalled
        ? 'Installed cached APK build workflow (.github/workflows/forge-apk-build.yml)'
        : 'Dispatched APK build on GitHub Actions',
      'Waiting for GitHub Actions runner…',
    ];

    let createdLogId: string;
    try {
      createdLogId = await startFirebaseBuildRun(
        firebaseUser.uid,
        targetRepo,
        buildNum,
        initialSteps
      );
    } catch {
      showToast(t.firebaseSyncError);
      return;
    }

    let knownRunId: number | undefined;
    let lastSignature = '';
    let pollAttempts = 0;
    const maxPolls = 180; // Up to ~16.5 minutes of real CI monitoring

    const stopPolling = (intervalId: number) => {
      window.clearInterval(intervalId);
      pollIntervalsRef.current.delete(intervalId);
    };

    const runPollTick = async (intervalId: number) => {
      pollAttempts += 1;
      if (pollAttempts > maxPolls) {
        stopPolling(intervalId);
        return;
      }

      try {
        const snapshot = await pollGitHubWorkflowRun({
          owner: dispatched.owner,
          repo: dispatched.repo,
          branch: dispatched.branch,
          workflowName: dispatched.workflowName,
          dispatchedAtMs: dispatched.dispatchedAtMs,
          knownRunId,
          accessToken: token,
        });

        if (snapshot.githubRunId) {
          knownRunId = snapshot.githubRunId;
        }

        const sig = `${snapshot.status}|${snapshot.done}|${snapshot.steps.join(';')}|${snapshot.artifact?.id ?? ''}`;
        if (snapshot.found && (sig !== lastSignature || snapshot.done)) {
          lastSignature = sig;
          await completeFirebaseBuildRun(
            firebaseUser.uid,
            targetRepo,
            createdLogId,
            snapshot.status,
            snapshot.duration,
            snapshot.steps,
            {
              githubRunId: snapshot.githubRunId,
              runUrl: snapshot.runUrl,
              artifactId: snapshot.artifact?.id,
              artifactName: snapshot.artifact?.name,
              artifactSizeBytes: snapshot.artifact?.sizeInBytes,
            }
          );
        }

        if (snapshot.done) {
          stopPolling(intervalId);
          if (snapshot.status === 'succeeded' && snapshot.artifact) {
            showToast(t.apkReadyToast(snapshot.artifact.name));
          } else if (snapshot.status === 'failed') {
            showToast(
              snapshot.failedStep
                ? `${t.buildFailedMessage(targetRepo.name)}: ${snapshot.failedStep}`
                : t.buildFailedMessage(targetRepo.name)
            );
          }
        }
      } catch {
        // Keep polling on transient network blips until maxPolls.
      }
    };

    const intervalId = window.setInterval(() => {
      void runPollTick(intervalId);
    }, 5500);
    pollIntervalsRef.current.add(intervalId);

    const initialDelayId = window.setTimeout(() => {
      timeoutsRef.current.delete(initialDelayId);
      void runPollTick(intervalId);
    }, 2500);
    timeoutsRef.current.add(initialDelayId);
  }, [
    firebaseUser,
    githubAccessToken,
    pendingBuildRepo,
    refreshGithubAccessToken,
    showToast,
    t,
  ]);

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
            title={t.githubAccountConnected}
          >
            <Link2 className="h-3.5 w-3.5 text-[#4ADE80]" aria-hidden="true" />
            <span dir="ltr" className="max-w-[110px] truncate whitespace-nowrap">
              {displayHandle}
            </span>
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

              <div className="flex shrink-0 items-center gap-1">
                <button
                  type="button"
                  disabled={isSyncingGithub}
                  onClick={() => {
                    void handleSyncGithub(!githubAccessToken);
                  }}
                  title={t.syncGithubAction}
                  aria-label={t.syncGithubAction}
                  className="flex min-h-[40px] cursor-pointer items-center gap-1.5 rounded-xl px-2.5 text-[12.5px] font-semibold text-[#94A0B2] transition-colors duration-150 hover:bg-white/5 hover:text-[#F4F6F9] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#E88642] disabled:cursor-default disabled:opacity-60"
                >
                  <RefreshCw
                    className={`h-3.5 w-3.5 ${isSyncingGithub ? 'animate-spin text-[#E88642]' : ''}`}
                    aria-hidden="true"
                  />
                  <span className="whitespace-nowrap">
                    {isSyncingGithub ? t.syncingGithubAction : t.syncGithubAction}
                  </span>
                </button>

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
                {isLoadingRepos ? (
                  <div className="space-y-3" aria-busy="true">
                    <div className="h-[118px] w-full animate-pulse rounded-[16px] border border-white/8 bg-[#12161F]" />
                    <div className="h-[118px] w-full animate-pulse rounded-[16px] border border-white/8 bg-[#12161F]" />
                  </div>
                ) : filteredRepositories.length === 0 ? (
                  <div className="rounded-[16px] border border-white/8 bg-[#12161F] p-6 text-center">
                    <div className="mx-auto flex h-11 w-11 items-center justify-center rounded-[12px] border border-white/10 bg-[#181D28] text-[#94A0B2]">
                      <FolderGit2 className="h-5 w-5" aria-hidden="true" />
                    </div>
                    <h3 className="mt-3.5 text-[15px] font-semibold text-[#F4F6F9]">
                      {t.emptyReposTitle(
                        selectedStack === 'flutter'
                          ? t.flutterStack
                          : t.kotlinStack
                      )}
                    </h3>
                    <p className="mt-1.5 text-[13px] leading-[1.5] text-[#7D899C]">
                      {t.emptyReposSubtitle}
                    </p>
                    <div className="mt-4 flex flex-wrap items-center justify-center gap-2.5">
                      <button
                        type="button"
                        disabled={isSyncingGithub}
                        onClick={() => {
                          void handleSyncGithub(true);
                        }}
                        className="flex h-[42px] cursor-pointer items-center justify-center gap-2 rounded-[12px] border border-white/14 bg-[#181D28] px-4 text-[13px] font-semibold text-[#F4F6F9] transition-colors duration-150 hover:bg-[#1F2634] disabled:opacity-60"
                      >
                        <RefreshCw
                          className={`h-3.5 w-3.5 ${isSyncingGithub ? 'animate-spin' : ''}`}
                          aria-hidden="true"
                        />
                        <span>
                          {!githubAccessToken
                            ? t.refreshPrivateReposAction
                            : t.syncGithubAction}
                        </span>
                      </button>
                      <button
                        type="button"
                        onClick={() => setLinkRepoSheetOpen(true)}
                        className="flex h-[42px] cursor-pointer items-center justify-center gap-1.5 rounded-[12px] bg-[#F4F6F9] px-4 text-[13px] font-semibold text-[#0A0D12] transition-colors duration-150 hover:bg-white"
                      >
                        <Plus className="h-4 w-4" aria-hidden="true" />
                        <span>{t.linkRepositoryAction}</span>
                      </button>
                    </div>
                  </div>
                ) : (
                  filteredRepositories.map((repo) => {
                    const latestApk = latestApkByRepoName.get(repo.name);
                    return (
                      <RepositoryCard
                        key={repo.id}
                        repository={repo}
                        latestApkEntry={latestApk}
                        isUploadingIcon={uploadingRepoId === repo.id}
                        isDownloadingApk={
                          Boolean(latestApk) &&
                          downloadingEntryId === latestApk?.id
                        }
                        onDownloadApk={(entry) => {
                          void handleDownloadApk(entry);
                        }}
                        onUploadIcon={(target, file) => {
                          void handleUploadRepoIcon(target, file);
                        }}
                        onTriggerBuild={setPendingBuildRepo}
                      />
                    );
                  })
                )}
              </motion.div>
            </AnimatePresence>
          </main>
        </div>

        <div
          aria-hidden={activeTab !== 'history'}
          className={activeTab === 'history' ? 'h-full' : 'hidden'}
        >
          <HistoryTab
            entries={buildHistory}
            downloadingEntryId={downloadingEntryId}
            onDownloadApk={(entry) => {
              void handleDownloadApk(entry);
            }}
          />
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
                {t.startApkBuild}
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
        title="GitHub"
      >
        <div className="flex items-center gap-3.5">
          <div className="flex h-11 w-11 shrink-0 items-center justify-center overflow-hidden rounded-[12px] border border-white/14 bg-[#181D28] font-['Plus_Jakarta_Sans',sans-serif] text-[14px] font-bold text-[#F4F6F9]">
            {profile.avatarUrl ? (
              <img
                src={profile.avatarUrl}
                alt={displayHandle}
                referrerPolicy="no-referrer"
                className="h-full w-full object-cover"
              />
            ) : (
              getHandleInitials(profile.githubUsername)
            )}
          </div>
          <div>
            <p
              dir="ltr"
              className="font-['Plus_Jakarta_Sans',sans-serif] text-[16px] font-semibold text-[#F4F6F9]"
            >
              {displayHandle}
            </p>
            <p className="text-[13px] text-[#94A0B2]">
              {t.githubAccountConnected} ·{' '}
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
