import { deleteUser, reauthenticateWithPopup, type User } from 'firebase/auth';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
  type DocumentReference,
} from 'firebase/firestore/lite';

export type Unsubscribe = () => void;
import {
  deleteObject,
  getDownloadURL,
  listAll,
  ref,
  uploadBytes,
} from 'firebase/storage';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import {
  isValidGitHubRepoUrl,
  type BuildStatus,
  type RepositoryItem,
  type TechStack,
  type UserProfile,
} from '../data/mockRepositories';
import { fetchGitHubSyncBundle, isValidGitHubRunUrl } from './githubApi';
import {
  auth,
  db,
  githubProvider,
  googleProvider,
  handleFirestoreError,
  OperationType,
  storage,
} from '../firebase';
import type { RelativeTimeToken } from '../i18n/translations';

// Validation constants synchronized verbatim with firebase-blueprint.json & firestore.rules
export const BLUEPRINT_CONSTRAINTS = {
  ID_PATTERN: /^[a-zA-Z0-9_-]+$/,
  GITHUB_URL_PATTERN:
    /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/?$/,
  HTTPS_URL_PATTERN: /^https:\/\/[^\s]+$/,
  MAX_HANDLE_LEN: 60,
  MAX_NAME_LEN: 120,
  MAX_URL_LEN: 256,
  MAX_BRANCH_LEN: 100,
  MAX_WORKFLOW_LEN: 120,
  MAX_DURATION_LEN: 32,
  MAX_ICON_URL_LEN: 1024,
  MAX_STEPS: 20,
  MAX_STEP_LEN: 200,
} as const;

const LEGACY_MOCK_REPO_IDS = new Set([
  'fl-1',
  'fl-2',
  'fl-3',
  'fl-4',
  'kt-1',
  'kt-2',
  'kt-3',
  'kt-4',
]);

const LEGACY_MOCK_LOG_IDS = new Set([
  'log-144',
  'log-145',
  'log-146',
  'log-147',
  'log-148',
]);

const ALLOWED_ICON_TYPES = new Set(['image/png', 'image/jpeg', 'image/webp']);
const MAX_ICON_BYTES = 2 * 1024 * 1024;

function clampString(value: string, maxLen: number): string {
  return value.trim().slice(0, maxLen);
}

function toRelativeTime(ts?: unknown): RelativeTimeToken {
  if (ts instanceof Timestamp) {
    const diffMs = Date.now() - ts.toMillis();
    const mins = Math.max(0, Math.floor(diffMs / 60000));
    if (mins < 1) return { unit: 'justNow' };
    if (mins < 60) return { unit: 'minutes', value: mins };
    const hours = Math.floor(mins / 60);
    if (hours < 24) return { unit: 'hours', value: hours };
    return { unit: 'days', value: Math.floor(hours / 24) };
  }
  return { unit: 'justNow' };
}

function sanitizeHandleFromUser(user: User, loginOverride?: string): string {
  const base =
    loginOverride?.trim() ||
    user.displayName?.trim() ||
    user.email?.split('@')[0]?.trim() ||
    'github-user';
  const normalized = base.startsWith('@') ? base : `@${base}`;
  return clampString(normalized, BLUEPRINT_CONSTRAINTS.MAX_HANDLE_LEN) || '@github-user';
}

type WorkspaceScope = 'profile' | 'repositories' | 'buildLogs';
const scopeListeners = new Map<string, Set<() => void>>();

function scopeKey(userId: string, scope: WorkspaceScope): string {
  return `${userId}:${scope}`;
}

function addScopeListener(
  userId: string,
  scope: WorkspaceScope,
  listener: () => void
): Unsubscribe {
  const key = scopeKey(userId, scope);
  let listeners = scopeListeners.get(key);
  if (!listeners) {
    listeners = new Set();
    scopeListeners.set(key, listeners);
  }
  listeners.add(listener);
  return () => {
    const current = scopeListeners.get(key);
    if (!current) return;
    current.delete(listener);
    if (current.size === 0) {
      scopeListeners.delete(key);
    }
  };
}

function emitScopeChange(userId: string, scopes: WorkspaceScope[]): void {
  for (const scope of scopes) {
    const listeners = scopeListeners.get(scopeKey(userId, scope));
    if (!listeners) continue;
    listeners.forEach((cb) => cb());
  }
}

function isTransientNetworkError(error: unknown): boolean {
  const code =
    typeof error === 'object' && error !== null && 'code' in error
      ? String((error as { code?: unknown }).code)
      : '';
  const msg = error instanceof Error ? error.message : String(error);
  return (
    code === 'unavailable' ||
    code === 'deadline-exceeded' ||
    msg.includes('the client is offline') ||
    msg.includes('Failed to fetch') ||
    msg.includes('is not valid JSON') ||
    msg.includes('Unexpected token') ||
    msg.includes('UNAVAILABLE') ||
    msg.includes('network')
  );
}

async function withTransientRetry<T>(operation: () => Promise<T>): Promise<T> {
  const backoffsMs = [450, 1100];
  let lastError: unknown;
  for (let attempt = 0; attempt <= backoffsMs.length; attempt++) {
    try {
      return await operation();
    } catch (error) {
      lastError = error;
      if (!isTransientNetworkError(error) || attempt === backoffsMs.length) {
        throw error;
      }
      await new Promise((resolve) =>
        window.setTimeout(resolve, backoffsMs[attempt])
      );
    }
  }
  throw lastError;
}

export async function ensureFirebaseUserWorkspace(
  user: User,
  preferredLocale: 'en' | 'ar'
): Promise<void> {
  const userPath = `users/${user.uid}`;
  const userRef = doc(db, 'users', user.uid);

  let existingSnap;
  try {
    existingSnap = await withTransientRetry(() => getDoc(userRef));
  } catch (error) {
    handleFirestoreError(error, OperationType.GET, userPath);
  }

  if (existingSnap.exists()) {
    return;
  }

  const profilePayload: Record<string, unknown> = {
    uid: user.uid,
    displayHandle: sanitizeHandleFromUser(user),
    subscriptionTier: 'free',
    preferredLocale,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };

  if (user.email && user.email.length <= 254) {
    profilePayload.email = user.email;
  }
  if (
    user.photoURL &&
    BLUEPRINT_CONSTRAINTS.HTTPS_URL_PATTERN.test(user.photoURL) &&
    user.photoURL.length <= 512
  ) {
    profilePayload.avatarUrl = user.photoURL;
  }

  try {
    await withTransientRetry(() => setDoc(userRef, profilePayload));
    emitScopeChange(user.uid, ['profile']);
  } catch (error) {
    handleFirestoreError(error, OperationType.CREATE, userPath);
  }
}

export async function syncGitHubWorkspace(
  user: User,
  preferredLocale: 'en' | 'ar',
  githubAccessToken?: string | null
): Promise<number> {
  await ensureFirebaseUserWorkspace(user, preferredLocale);

  const userId = user.uid;
  const userRef = doc(db, 'users', userId);

  const reposCollectionPath = `users/${userId}/repositories`;
  const buildLogsCollectionPath = `users/${userId}/buildLogs`;
  const userDocPath = `users/${userId}`;

  // 1. Clean up any legacy seeded demo repositories or mock build logs if present.
  let existingReposSnap;
  try {
    existingReposSnap = await withTransientRetry(() =>
      getDocs(
        query(
          collection(db, 'users', userId, 'repositories'),
          where('ownerId', '==', userId),
          limit(100)
        )
      )
    );
  } catch (error) {
    handleFirestoreError(error, OperationType.LIST, reposCollectionPath);
  }

  let existingLogsSnap;
  try {
    existingLogsSnap = await withTransientRetry(() =>
      getDocs(
        query(
          collection(db, 'users', userId, 'buildLogs'),
          where('ownerId', '==', userId),
          limit(100)
        )
      )
    );
  } catch (error) {
    handleFirestoreError(error, OperationType.LIST, buildLogsCollectionPath);
  }

  let userSnap;
  try {
    userSnap = await withTransientRetry(() => getDoc(userRef));
  } catch (error) {
    handleFirestoreError(error, OperationType.GET, userDocPath);
  }

  const staleRefs: DocumentReference[] = [];
  const existingRepoMap = new Map<string, Record<string, unknown>>();
  for (const docSnap of existingReposSnap.docs) {
    const data = docSnap.data();
    const repoUrl = typeof data.repoUrl === 'string' ? data.repoUrl : '';
    if (
      LEGACY_MOCK_REPO_IDS.has(docSnap.id) ||
      repoUrl.startsWith('https://github.com/alex-chen/')
    ) {
      staleRefs.push(docSnap.ref);
    } else {
      existingRepoMap.set(docSnap.id, data);
    }
  }

  const existingLogIds = new Set<string>();
  for (const docSnap of existingLogsSnap.docs) {
    if (LEGACY_MOCK_LOG_IDS.has(docSnap.id)) {
      staleRefs.push(docSnap.ref);
    } else {
      existingLogIds.add(docSnap.id);
    }
  }

  if (staleRefs.length > 0) {
    try {
      await deleteRefsInBatches(staleRefs);
      emitScopeChange(userId, ['repositories', 'buildLogs']);
    } catch (error) {
      handleFirestoreError(
        error,
        OperationType.DELETE,
        staleRefs[0]?.path ?? reposCollectionPath
      );
    }
  }

  // 2. Fetch real GitHub profile, repositories, and GitHub Actions workflow runs.
  const bundle = await fetchGitHubSyncBundle(user, githubAccessToken);

  if (bundle.profile && userSnap.exists()) {
    const currentData = userSnap.data();
    const nextHandle = sanitizeHandleFromUser(user, bundle.profile.login);
    const nextAvatar =
      bundle.profile.avatarUrl &&
      BLUEPRINT_CONSTRAINTS.HTTPS_URL_PATTERN.test(bundle.profile.avatarUrl) &&
      bundle.profile.avatarUrl.length <= 512
        ? bundle.profile.avatarUrl
        : undefined;

    const profileUpdates: Record<string, unknown> = {};
    if (currentData.displayHandle !== nextHandle) {
      profileUpdates.displayHandle = nextHandle;
    }
    if (nextAvatar && currentData.avatarUrl !== nextAvatar) {
      profileUpdates.avatarUrl = nextAvatar;
    }
    if (Object.keys(profileUpdates).length > 0) {
      profileUpdates.updatedAt = serverTimestamp();
      try {
        await withTransientRetry(() => updateDoc(userRef, profileUpdates));
        emitScopeChange(userId, ['profile']);
      } catch (error) {
        handleFirestoreError(error, OperationType.UPDATE, userDocPath);
      }
    }
  }

  if (bundle.repositories.length === 0) {
    return 0;
  }

  // 3. Upsert real repositories into Firestore cleanly adhering to firestore.rules.
  for (const repo of bundle.repositories) {
    if (
      !BLUEPRINT_CONSTRAINTS.ID_PATTERN.test(repo.docId) ||
      repo.docId.length > 128
    ) {
      continue;
    }
    const safeUrl = repo.repoUrl.trim();
    if (
      !isValidGitHubRepoUrl(safeUrl) ||
      safeUrl.length < 19 ||
      safeUrl.length > BLUEPRINT_CONSTRAINTS.MAX_URL_LEN
    ) {
      continue;
    }

    const repoPath = `users/${userId}/repositories/${repo.docId}`;
    const repoRef = doc(db, 'users', userId, 'repositories', repo.docId);
    const existing = existingRepoMap.get(repo.docId);

    const safeName =
      clampString(repo.name, BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN) || 'repository';
    const safeBranch =
      clampString(repo.branch, BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN) || 'main';
    const safeWorkflow =
      clampString(repo.workflowName, BLUEPRINT_CONSTRAINTS.MAX_WORKFLOW_LEN) ||
      'GitHub Repository';
    const safeDuration =
      clampString(repo.buildDuration, BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN) ||
      '—';

    if (!existing) {
      try {
        await withTransientRetry(() =>
          setDoc(repoRef, {
            id: repo.docId,
            ownerId: userId,
            name: safeName,
            repoUrl: safeUrl,
            branch: safeBranch,
            stack: repo.stack,
            workflowName: safeWorkflow,
            status: repo.status,
            buildDuration: safeDuration,
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          })
        );
      } catch (error) {
        handleFirestoreError(error, OperationType.CREATE, repoPath);
      }
    } else {
      if (
        existing.name !== safeName ||
        existing.repoUrl !== safeUrl ||
        existing.branch !== safeBranch ||
        existing.workflowName !== safeWorkflow
      ) {
        try {
          await withTransientRetry(() =>
            updateDoc(repoRef, {
              name: safeName,
              repoUrl: safeUrl,
              branch: safeBranch,
              workflowName: safeWorkflow,
              updatedAt: serverTimestamp(),
            })
          );
        } catch (error) {
          handleFirestoreError(error, OperationType.UPDATE, repoPath);
        }
      }
      if (
        existing.status !== repo.status ||
        existing.buildDuration !== safeDuration
      ) {
        try {
          await withTransientRetry(() =>
            updateDoc(repoRef, {
              status: repo.status,
              buildDuration: safeDuration,
              updatedAt: serverTimestamp(),
            })
          );
        } catch (error) {
          handleFirestoreError(error, OperationType.UPDATE, repoPath);
        }
      }
    }
  }

  // 4. Create newly observed GitHub Actions build runs cleanly.
  for (const run of bundle.buildLogs) {
    if (existingLogIds.has(run.docId)) continue;
    if (
      !BLUEPRINT_CONSTRAINTS.ID_PATTERN.test(run.docId) ||
      run.docId.length > 128 ||
      !BLUEPRINT_CONSTRAINTS.ID_PATTERN.test(run.repositoryId) ||
      run.repositoryId.length > 128
    ) {
      continue;
    }

    const boundedSteps = run.steps
      .slice(0, BLUEPRINT_CONSTRAINTS.MAX_STEPS)
      .map((s) => clampString(s, BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN))
      .filter(Boolean);
    if (boundedSteps.length === 0) continue;

    const safeBuildNumber =
      Number.isInteger(run.buildNumber) && run.buildNumber >= 1
        ? run.buildNumber
        : Math.max(1, Math.floor(run.buildNumber || 1));
    const logPath = `users/${userId}/buildLogs/${run.docId}`;

    try {
      const logPayload: Record<string, unknown> = {
        id: run.docId,
        ownerId: userId,
        buildNumber: safeBuildNumber,
        repositoryId: run.repositoryId,
        repositoryName:
          clampString(
            run.repositoryName,
            BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN
          ) || 'repository',
        branch:
          clampString(run.branch, BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN) || 'main',
        stack: run.stack,
        status: run.status,
        duration:
          clampString(run.duration, BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN) ||
          '—',
        steps: boundedSteps,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      };
      if (
        run.repoUrl &&
        isValidGitHubRepoUrl(run.repoUrl) &&
        run.repoUrl.length >= 19 &&
        run.repoUrl.length <= BLUEPRINT_CONSTRAINTS.MAX_URL_LEN
      ) {
        logPayload.repoUrl = run.repoUrl;
      }
      if (typeof run.githubRunId === 'number' && run.githubRunId >= 1) {
        logPayload.githubRunId = Math.floor(run.githubRunId);
      }
      if (isValidGitHubRunUrl(run.runUrl)) {
        logPayload.runUrl = run.runUrl;
      }
      if (typeof run.artifactId === 'number' && run.artifactId >= 1) {
        logPayload.artifactId = Math.floor(run.artifactId);
      }
      if (run.artifactName?.trim()) {
        logPayload.artifactName = clampString(
          run.artifactName,
          BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN
        );
      }
      if (
        typeof run.artifactSizeBytes === 'number' &&
        run.artifactSizeBytes >= 0
      ) {
        logPayload.artifactSizeBytes = Math.floor(run.artifactSizeBytes);
      }

      await withTransientRetry(() =>
        setDoc(doc(db, 'users', userId, 'buildLogs', run.docId), logPayload)
      );
    } catch (error) {
      handleFirestoreError(error, OperationType.CREATE, logPath);
    }
  }

  emitScopeChange(userId, ['repositories', 'buildLogs']);
  return bundle.repositories.length;
}

export function subscribeFirebaseProfile(
  userId: string,
  onProfile: (profile: UserProfile) => void
): Unsubscribe {
  const path = `users/${userId}`;
  let disposed = false;

  const refresh = () => {
    if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
    void withTransientRetry(() => getDoc(doc(db, 'users', userId)))
      .then((snapshot) => {
        if (disposed || !snapshot.exists()) return;
        const data = snapshot.data();
        onProfile({
          id: (data.uid as string) || userId,
          githubUsername: (data.displayHandle as string) || '@developer',
          avatarUrl: (data.avatarUrl as string | undefined) ?? undefined,
          subscriptionTier: data.subscriptionTier === 'vip' ? 'vip' : 'free',
          preferredLocale: data.preferredLocale === 'ar' ? 'ar' : 'en',
        });
      })
      .catch((error) => {
        if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
        try {
          handleFirestoreError(error, OperationType.GET, path);
        } catch {
          // Structured error already logged by handleFirestoreError
        }
      });
  };

  refresh();
  const unsubScope = addScopeListener(userId, 'profile', refresh);

  return () => {
    disposed = true;
    unsubScope();
  };
}

export function subscribeFirebaseRepositories(
  userId: string,
  onRepositories: (repos: RepositoryItem[]) => void
): Unsubscribe {
  const path = `users/${userId}/repositories`;
  let disposed = false;

  const refresh = () => {
    if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
    const q = query(
      collection(db, 'users', userId, 'repositories'),
      where('ownerId', '==', userId),
      limit(100)
    );
    void withTransientRetry(() => getDocs(q))
      .then((snapshot) => {
        if (disposed) return;
        const docs = snapshot.docs.map((docSnap) => {
          const data = docSnap.data();
          const createdAtTs =
            data.createdAt instanceof Timestamp
              ? data.createdAt.toMillis()
              : 0;
          const item: RepositoryItem & { _sortMs: number } = {
            id: (data.id as string) || docSnap.id,
            name: (data.name as string) || 'unnamed-repo',
            repoUrl:
              (data.repoUrl as string) ||
              'https://github.com/owner/repository',
            branch: (data.branch as string) || 'main',
            stack: data.stack === 'kotlin' ? 'kotlin' : 'flutter',
            status:
              data.status === 'running' || data.status === 'failed'
                ? data.status
                : 'succeeded',
            lastRunAgo: toRelativeTime(data.updatedAt),
            buildDuration: (data.buildDuration as string) || '1m 42s',
            workflowName: (data.workflowName as string) || 'Release Build',
            appIconUrl: (data.appIconUrl as string | undefined) ?? undefined,
            _sortMs: createdAtTs,
          };
          return item;
        });
        docs.sort((a, b) => b._sortMs - a._sortMs);
        onRepositories(docs.map(({ _sortMs: _unused, ...repo }) => repo));
      })
      .catch((error) => {
        if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
        try {
          handleFirestoreError(error, OperationType.LIST, path);
        } catch {
          // Structured error already logged by handleFirestoreError
        }
      });
  };

  refresh();
  const unsubScope = addScopeListener(userId, 'repositories', refresh);

  return () => {
    disposed = true;
    unsubScope();
  };
}

export function subscribeFirebaseBuildLogs(
  userId: string,
  onBuildLogs: (logs: BuildLogEntry[]) => void
): Unsubscribe {
  const path = `users/${userId}/buildLogs`;
  let disposed = false;

  const refresh = () => {
    if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
    const q = query(
      collection(db, 'users', userId, 'buildLogs'),
      where('ownerId', '==', userId),
      limit(100)
    );
    void withTransientRetry(() => getDocs(q))
      .then((snapshot) => {
        if (disposed) return;
        const docs = snapshot.docs.map((docSnap) => {
          const data = docSnap.data();
          const entry: BuildLogEntry = {
            id: (data.id as string) || docSnap.id,
            buildNumber:
              typeof data.buildNumber === 'number' ? data.buildNumber : 1,
            repositoryName: (data.repositoryName as string) || 'repository',
            branch: (data.branch as string) || 'main',
            stack: data.stack === 'kotlin' ? 'kotlin' : 'flutter',
            status:
              data.status === 'running' || data.status === 'failed'
                ? data.status
                : 'succeeded',
            timestamp: toRelativeTime(data.updatedAt),
            duration: (data.duration as string) || '0m 01s',
            steps: Array.isArray(data.steps)
              ? data.steps.filter((s): s is string => typeof s === 'string')
              : ['Pipeline queued'],
            repoUrl:
              typeof data.repoUrl === 'string' ? data.repoUrl : undefined,
            githubRunId:
              typeof data.githubRunId === 'number'
                ? data.githubRunId
                : undefined,
            runUrl: typeof data.runUrl === 'string' ? data.runUrl : undefined,
            artifactId:
              typeof data.artifactId === 'number' ? data.artifactId : undefined,
            artifactName:
              typeof data.artifactName === 'string'
                ? data.artifactName
                : undefined,
            artifactSizeBytes:
              typeof data.artifactSizeBytes === 'number'
                ? data.artifactSizeBytes
                : undefined,
          };
          return entry;
        });
        docs.sort((a, b) => b.buildNumber - a.buildNumber);
        onBuildLogs(docs);
      })
      .catch((error) => {
        if (disposed || !auth.currentUser || auth.currentUser.uid !== userId) return;
        try {
          handleFirestoreError(error, OperationType.LIST, path);
        } catch {
          // Structured error already logged by handleFirestoreError
        }
      });
  };

  refresh();
  const unsubScope = addScopeListener(userId, 'buildLogs', refresh);

  return () => {
    disposed = true;
    unsubScope();
  };
}

export async function updateFirebasePreferredLocale(
  userId: string,
  locale: 'en' | 'ar'
): Promise<void> {
  const path = `users/${userId}`;
  try {
    await withTransientRetry(() =>
      updateDoc(doc(db, 'users', userId), {
        preferredLocale: locale,
        updatedAt: serverTimestamp(),
      })
    );
    emitScopeChange(userId, ['profile']);
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function createFirebaseRepository(
  userId: string,
  input: {
    name: string;
    repoUrl: string;
    branch: string;
    stack: TechStack;
    iconFile?: File | null;
  }
): Promise<RepositoryItem> {
  const trimmedUrl = clampString(
    input.repoUrl,
    BLUEPRINT_CONSTRAINTS.MAX_URL_LEN
  );
  if (!isValidGitHubRepoUrl(trimmedUrl)) {
    throw new Error('INVALID_GITHUB_URL');
  }

  const trimmedName = clampString(
    input.name,
    BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN
  );
  if (!trimmedName) {
    throw new Error('INVALID_REPO_NAME');
  }

  const trimmedBranch =
    clampString(input.branch, BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN) || 'main';
  const workflowName =
    input.stack === 'flutter'
      ? 'Release AppBundle & IPA'
      : 'Gradle Assemble Release';

  const repoId = `repo_${Date.now()}`;
  const path = `users/${userId}/repositories/${repoId}`;

  let uploadedIconUrl: string | undefined;
  if (input.iconFile) {
    uploadedIconUrl = await uploadIconFileToFirebaseStorage(
      userId,
      repoId,
      input.iconFile
    );
  }

  const payload: Record<string, unknown> = {
    id: repoId,
    ownerId: userId,
    name: trimmedName,
    repoUrl: trimmedUrl,
    branch: trimmedBranch,
    stack: input.stack,
    workflowName,
    status: 'succeeded',
    buildDuration: '0m 45s',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };

  if (
    uploadedIconUrl &&
    BLUEPRINT_CONSTRAINTS.HTTPS_URL_PATTERN.test(uploadedIconUrl) &&
    uploadedIconUrl.length <= BLUEPRINT_CONSTRAINTS.MAX_ICON_URL_LEN
  ) {
    payload.appIconUrl = uploadedIconUrl;
  }

  try {
    await withTransientRetry(() =>
      setDoc(doc(db, 'users', userId, 'repositories', repoId), payload)
    );
    emitScopeChange(userId, ['repositories']);
  } catch (error) {
    handleFirestoreError(error, OperationType.CREATE, path);
  }

  return {
    id: repoId,
    name: trimmedName,
    repoUrl: trimmedUrl,
    branch: trimmedBranch,
    stack: input.stack,
    status: 'succeeded',
    lastRunAgo: { unit: 'justNow' },
    buildDuration: '0m 45s',
    workflowName,
    appIconUrl: uploadedIconUrl,
  };
}

async function uploadIconFileToFirebaseStorage(
  userId: string,
  repoId: string,
  file: File
): Promise<string> {
  if (!ALLOWED_ICON_TYPES.has(file.type)) {
    throw new Error('INVALID_ICON_TYPE');
  }
  if (file.size > MAX_ICON_BYTES) {
    throw new Error('ICON_TOO_LARGE');
  }

  const ext =
    file.type === 'image/jpeg'
      ? 'jpg'
      : file.type === 'image/webp'
        ? 'webp'
        : 'png';
  const storageRef = ref(storage, `users/${userId}/app-icons/${repoId}.${ext}`);
  await uploadBytes(storageRef, file, { contentType: file.type });
  return getDownloadURL(storageRef);
}

export async function updateFirebaseRepositoryIcon(
  userId: string,
  repository: RepositoryItem,
  file: File
): Promise<string> {
  const downloadUrl = await uploadIconFileToFirebaseStorage(
    userId,
    repository.id,
    file
  );

  if (
    !BLUEPRINT_CONSTRAINTS.HTTPS_URL_PATTERN.test(downloadUrl) ||
    downloadUrl.length > BLUEPRINT_CONSTRAINTS.MAX_ICON_URL_LEN
  ) {
    throw new Error('INVALID_ICON_URL');
  }

  const path = `users/${userId}/repositories/${repository.id}`;
  try {
    await withTransientRetry(() =>
      updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
        appIconUrl: downloadUrl,
        updatedAt: serverTimestamp(),
      })
    );
    emitScopeChange(userId, ['repositories']);
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }

  return downloadUrl;
}

export async function startFirebaseBuildRun(
  userId: string,
  repository: RepositoryItem,
  buildNumber: number,
  initialSteps?: string[]
): Promise<string> {
  const logId = `log_${buildNumber}_${Date.now()}`;
  const repoPath = `users/${userId}/repositories/${repository.id}`;
  const logPath = `users/${userId}/buildLogs/${logId}`;
  const rawSteps = initialSteps && initialSteps.length > 0
    ? initialSteps
    : [
        `Checked out ${repository.branch}`,
        `Dispatching GitHub Actions APK pipeline (${repository.workflowName})…`,
      ];
  const steps = rawSteps
    .slice(0, BLUEPRINT_CONSTRAINTS.MAX_STEPS)
    .map((s) => clampString(s, BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN))
    .filter(Boolean);

  try {
    await withTransientRetry(() =>
      updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
        status: 'running',
        buildDuration: '0m 01s',
        updatedAt: serverTimestamp(),
      })
    );
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, repoPath);
  }

  const logPayload: Record<string, unknown> = {
    id: logId,
    ownerId: userId,
    buildNumber,
    repositoryId: repository.id,
    repositoryName:
      clampString(repository.name, BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN) ||
      'repository',
    branch:
      clampString(repository.branch, BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN) ||
      'main',
    stack: repository.stack,
    status: 'running',
    duration: '0m 01s',
    steps: steps.length > 0 ? steps : ['Pipeline queued'],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };

  if (
    isValidGitHubRepoUrl(repository.repoUrl) &&
    repository.repoUrl.length >= 19 &&
    repository.repoUrl.length <= BLUEPRINT_CONSTRAINTS.MAX_URL_LEN
  ) {
    logPayload.repoUrl = repository.repoUrl;
  }

  try {
    await withTransientRetry(() =>
      setDoc(doc(db, 'users', userId, 'buildLogs', logId), logPayload)
    );
    emitScopeChange(userId, ['repositories', 'buildLogs']);
  } catch (error) {
    handleFirestoreError(error, OperationType.CREATE, logPath);
  }

  return logId;
}

export async function completeFirebaseBuildRun(
  userId: string,
  repository: RepositoryItem,
  logId: string,
  finalStatus: BuildStatus,
  duration: string,
  steps: string[],
  metadata?: {
    githubRunId?: number;
    runUrl?: string;
    artifactId?: number;
    artifactName?: string;
    artifactSizeBytes?: number;
  }
): Promise<void> {
  const repoPath = `users/${userId}/repositories/${repository.id}`;
  const logPath = `users/${userId}/buildLogs/${logId}`;
  const safeDuration =
    clampString(duration, BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN) || '0m 01s';
  const boundedSteps = steps
    .slice(0, BLUEPRINT_CONSTRAINTS.MAX_STEPS)
    .map((s) => clampString(s, BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN))
    .filter(Boolean);

  try {
    await withTransientRetry(() =>
      updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
        status: finalStatus,
        buildDuration: safeDuration,
        updatedAt: serverTimestamp(),
      })
    );
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, repoPath);
  }

  const logUpdate: Record<string, unknown> = {
    status: finalStatus,
    duration: safeDuration,
    steps: boundedSteps.length > 0 ? boundedSteps : ['Pipeline running'],
    updatedAt: serverTimestamp(),
  };

  if (metadata?.githubRunId && metadata.githubRunId >= 1) {
    logUpdate.githubRunId = Math.floor(metadata.githubRunId);
  }
  if (isValidGitHubRunUrl(metadata?.runUrl)) {
    logUpdate.runUrl = metadata!.runUrl;
  }
  if (metadata?.artifactId && metadata.artifactId >= 1) {
    logUpdate.artifactId = Math.floor(metadata.artifactId);
  }
  if (metadata?.artifactName?.trim()) {
    logUpdate.artifactName = clampString(
      metadata.artifactName,
      BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN
    );
  }
  if (
    typeof metadata?.artifactSizeBytes === 'number' &&
    metadata.artifactSizeBytes >= 0
  ) {
    logUpdate.artifactSizeBytes = Math.floor(metadata.artifactSizeBytes);
  }

  try {
    await withTransientRetry(() =>
      updateDoc(doc(db, 'users', userId, 'buildLogs', logId), logUpdate)
    );
    emitScopeChange(userId, ['repositories', 'buildLogs']);
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, logPath);
  }
}

async function deleteRefsInBatches(refs: DocumentReference[]): Promise<void> {
  const BATCH_LIMIT = 400;
  for (let i = 0; i < refs.length; i += BATCH_LIMIT) {
    const chunk = refs.slice(i, i + BATCH_LIMIT);
    const batch = writeBatch(db);
    chunk.forEach((docRef) => batch.delete(docRef));
    await batch.commit();
  }
}

const RECENT_LOGIN_WINDOW_MS = 4 * 60 * 1000;

function getReauthProviderForUser(user: User) {
  const providerIds = user.providerData.map((p) => p.providerId);
  if (providerIds.includes('github.com')) {
    return githubProvider;
  }
  if (providerIds.includes('google.com')) {
    return googleProvider;
  }
  return githubProvider;
}

function isSessionPossiblyStale(user: User): boolean {
  const lastSignInMs = user.metadata.lastSignInTime
    ? Date.parse(user.metadata.lastSignInTime)
    : Number.NaN;
  if (!Number.isFinite(lastSignInMs)) return false;
  return Date.now() - lastSignInMs > RECENT_LOGIN_WINDOW_MS;
}

export async function deleteFirebaseAccountAndData(user: User): Promise<void> {
  const userId = user.uid;

  // 1. Proactively refresh stale sessions BEFORE deleting Storage or Firestore data
  if (isSessionPossiblyStale(user)) {
    await reauthenticateWithPopup(user, getReauthProviderForUser(user));
  }

  // 2. Clean up uploaded app icons in Firebase Storage (best-effort if folder is empty)
  try {
    const iconsFolderRef = ref(storage, `users/${userId}/app-icons`);
    const listed = await listAll(iconsFolderRef);
    if (listed.items.length > 0) {
      await Promise.allSettled(listed.items.map((itemRef) => deleteObject(itemRef)));
    }
  } catch {
    // Ignore if Storage folder does not exist or has no uploaded icons.
  }

  // 3. Delete all user repositories & build logs in chunked Firestore batches
  try {
    const [reposSnap, logsSnap] = await Promise.all([
      getDocs(
        query(
          collection(db, 'users', userId, 'repositories'),
          where('ownerId', '==', userId)
        )
      ),
      getDocs(
        query(
          collection(db, 'users', userId, 'buildLogs'),
          where('ownerId', '==', userId)
        )
      ),
    ]);

    const docRefs = [
      ...reposSnap.docs.map((d) => d.ref),
      ...logsSnap.docs.map((d) => d.ref),
    ];
    if (docRefs.length > 0) {
      await deleteRefsInBatches(docRefs);
    }
  } catch (error) {
    handleFirestoreError(
      error,
      OperationType.DELETE,
      `users/${userId}/repositories`
    );
  }

  // 4. Delete root user profile document
  try {
    await deleteDoc(doc(db, 'users', userId));
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, `users/${userId}`);
  }

  // 5. Delete Firebase Auth user (retry with provider-matched reauth if session still expired)
  try {
    await deleteUser(user);
  } catch (error) {
    const code =
      typeof error === 'object' && error !== null && 'code' in error
        ? String((error as { code?: unknown }).code)
        : '';
    if (code === 'auth/requires-recent-login') {
      await reauthenticateWithPopup(user, getReauthProviderForUser(user));
      await deleteUser(user);
      return;
    }
    throw error;
  }
}
