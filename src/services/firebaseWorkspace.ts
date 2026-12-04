import { deleteUser, reauthenticateWithPopup, type User } from 'firebase/auth';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  onSnapshot,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
  type DocumentReference,
  type Unsubscribe,
} from 'firebase/firestore';
import {
  deleteObject,
  getDownloadURL,
  listAll,
  ref,
  uploadBytes,
} from 'firebase/storage';
import type { BuildLogEntry } from '../data/mockBuildHistory';
import {
  INITIAL_MOCK_REPOSITORIES,
  isValidGitHubRepoUrl,
  type BuildStatus,
  type RepositoryItem,
  type TechStack,
  type UserProfile,
} from '../data/mockRepositories';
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

function sanitizeHandleFromUser(user: User): string {
  const base =
    user.displayName?.trim() ||
    user.email?.split('@')[0]?.trim() ||
    'developer';
  const normalized = base.startsWith('@') ? base : `@${base}`;
  return clampString(normalized, BLUEPRINT_CONSTRAINTS.MAX_HANDLE_LEN) || '@developer';
}

export async function ensureFirebaseUserWorkspace(
  user: User,
  preferredLocale: 'en' | 'ar'
): Promise<void> {
  const userPath = `users/${user.uid}`;
  const userRef = doc(db, 'users', user.uid);

  let existingSnap;
  try {
    existingSnap = await getDoc(userRef);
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
    await setDoc(userRef, profilePayload);
  } catch (error) {
    handleFirestoreError(error, OperationType.CREATE, userPath);
  }

  // Seed initial starter Flutter & Kotlin repositories on first login
  const batch = writeBatch(db);
  for (const repo of INITIAL_MOCK_REPOSITORIES.slice(0, 4)) {
    const repoDocId = repo.id.replace(/[^a-zA-Z0-9_-]/g, '_');
    const repoRef = doc(db, 'users', user.uid, 'repositories', repoDocId);
    batch.set(repoRef, {
      id: repoDocId,
      ownerId: user.uid,
      name: clampString(repo.name, BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN),
      repoUrl: clampString(repo.repoUrl, BLUEPRINT_CONSTRAINTS.MAX_URL_LEN),
      branch: clampString(repo.branch, BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN),
      stack: repo.stack,
      workflowName: clampString(
        repo.workflowName,
        BLUEPRINT_CONSTRAINTS.MAX_WORKFLOW_LEN
      ),
      status: repo.status,
      buildDuration: clampString(
        repo.buildDuration,
        BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN
      ),
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  }

  try {
    await batch.commit();
  } catch (error) {
    handleFirestoreError(
      error,
      OperationType.WRITE,
      `users/${user.uid}/repositories`
    );
  }
}

export function subscribeFirebaseProfile(
  userId: string,
  onProfile: (profile: UserProfile) => void
): Unsubscribe {
  const path = `users/${userId}`;
  return onSnapshot(
    doc(db, 'users', userId),
    (snapshot) => {
      if (!snapshot.exists()) return;
      const data = snapshot.data();
      onProfile({
        id: (data.uid as string) || userId,
        githubUsername: (data.displayHandle as string) || '@developer',
        avatarUrl: (data.avatarUrl as string | undefined) ?? undefined,
        subscriptionTier: data.subscriptionTier === 'vip' ? 'vip' : 'free',
        preferredLocale: data.preferredLocale === 'ar' ? 'ar' : 'en',
      });
    },
    (error) => {
      if (!auth.currentUser || auth.currentUser.uid !== userId) return;
      handleFirestoreError(error, OperationType.GET, path);
    }
  );
}

export function subscribeFirebaseRepositories(
  userId: string,
  onRepositories: (repos: RepositoryItem[]) => void
): Unsubscribe {
  const path = `users/${userId}/repositories`;
  const q = query(
    collection(db, 'users', userId, 'repositories'),
    where('ownerId', '==', userId)
  );

  return onSnapshot(
    q,
    (snapshot) => {
      const docs = snapshot.docs.map((docSnap) => {
        const data = docSnap.data();
        const createdAtTs = data.createdAt instanceof Timestamp
          ? data.createdAt.toMillis()
          : 0;
        const item: RepositoryItem & { _sortMs: number } = {
          id: (data.id as string) || docSnap.id,
          name: (data.name as string) || 'unnamed-repo',
          repoUrl:
            (data.repoUrl as string) || 'https://github.com/owner/repository',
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
      onRepositories(
        docs.map(({ _sortMs: _unused, ...repo }) => repo)
      );
    },
    (error) => {
      if (!auth.currentUser || auth.currentUser.uid !== userId) return;
      handleFirestoreError(error, OperationType.LIST, path);
    }
  );
}

export function subscribeFirebaseBuildLogs(
  userId: string,
  onBuildLogs: (logs: BuildLogEntry[]) => void
): Unsubscribe {
  const path = `users/${userId}/buildLogs`;
  const q = query(
    collection(db, 'users', userId, 'buildLogs'),
    where('ownerId', '==', userId)
  );

  return onSnapshot(
    q,
    (snapshot) => {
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
        };
        return entry;
      });
      docs.sort((a, b) => b.buildNumber - a.buildNumber);
      onBuildLogs(docs);
    },
    (error) => {
      if (!auth.currentUser || auth.currentUser.uid !== userId) return;
      handleFirestoreError(error, OperationType.LIST, path);
    }
  );
}

export async function updateFirebasePreferredLocale(
  userId: string,
  locale: 'en' | 'ar'
): Promise<void> {
  const path = `users/${userId}`;
  try {
    await updateDoc(doc(db, 'users', userId), {
      preferredLocale: locale,
      updatedAt: serverTimestamp(),
    });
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
    await setDoc(doc(db, 'users', userId, 'repositories', repoId), payload);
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
    await updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
      appIconUrl: downloadUrl,
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }

  return downloadUrl;
}

export async function startFirebaseBuildRun(
  userId: string,
  repository: RepositoryItem,
  buildNumber: number
): Promise<string> {
  const logId = `log_${buildNumber}_${Date.now()}`;
  const repoPath = `users/${userId}/repositories/${repository.id}`;
  const logPath = `users/${userId}/buildLogs/${logId}`;
  const steps = [
    clampString(
      `Checked out ${repository.branch}`,
      BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN
    ),
    clampString(
      `Initialized ${repository.stack === 'flutter' ? 'Flutter' : 'Kotlin'} toolchain`,
      BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN
    ),
    clampString(
      `Running ${repository.workflowName}…`,
      BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN
    ),
  ];

  try {
    await updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
      status: 'running',
      buildDuration: '0m 01s',
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, repoPath);
  }

  try {
    await setDoc(doc(db, 'users', userId, 'buildLogs', logId), {
      id: logId,
      ownerId: userId,
      buildNumber,
      repositoryId: repository.id,
      repositoryName: clampString(
        repository.name,
        BLUEPRINT_CONSTRAINTS.MAX_NAME_LEN
      ),
      branch: clampString(
        repository.branch,
        BLUEPRINT_CONSTRAINTS.MAX_BRANCH_LEN
      ),
      stack: repository.stack,
      status: 'running',
      duration: '0m 01s',
      steps,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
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
  steps: string[]
): Promise<void> {
  const repoPath = `users/${userId}/repositories/${repository.id}`;
  const logPath = `users/${userId}/buildLogs/${logId}`;
  const boundedSteps = steps
    .slice(0, BLUEPRINT_CONSTRAINTS.MAX_STEPS)
    .map((s) => clampString(s, BLUEPRINT_CONSTRAINTS.MAX_STEP_LEN))
    .filter(Boolean);

  try {
    await updateDoc(doc(db, 'users', userId, 'repositories', repository.id), {
      status: finalStatus,
      buildDuration: clampString(duration, BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN),
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, repoPath);
  }

  try {
    await updateDoc(doc(db, 'users', userId, 'buildLogs', logId), {
      status: finalStatus,
      duration: clampString(duration, BLUEPRINT_CONSTRAINTS.MAX_DURATION_LEN),
      steps: boundedSteps.length > 0 ? boundedSteps : ['Completed cleanly'],
      updatedAt: serverTimestamp(),
    });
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
