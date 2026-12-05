import type { User } from 'firebase/auth';
import type { BuildStatus, TechStack } from '../data/mockRepositories';

export interface GitHubProfileSnapshot {
  login: string;
  avatarUrl?: string;
}

export interface GitHubSyncedRepo {
  docId: string;
  name: string;
  fullName: string;
  repoUrl: string;
  branch: string;
  stack: TechStack;
  workflowName: string;
  status: BuildStatus;
  buildDuration: string;
  pushedAtIso?: string;
}

export interface GitHubArtifactInfo {
  id: number;
  name: string;
  sizeInBytes: number;
}

export interface GitHubSyncedRun {
  docId: string;
  buildNumber: number;
  repositoryId: string;
  repositoryName: string;
  repoUrl?: string;
  branch: string;
  stack: TechStack;
  status: BuildStatus;
  duration: string;
  steps: string[];
  githubRunId?: number;
  runUrl?: string;
  artifactId?: number;
  artifactName?: string;
  artifactSizeBytes?: number;
}

export interface GitHubSyncBundle {
  profile: GitHubProfileSnapshot | null;
  repositories: GitHubSyncedRepo[];
  buildLogs: GitHubSyncedRun[];
  usedAccessToken: boolean;
}

export interface DispatchedApkBuildInfo {
  owner: string;
  repo: string;
  branch: string;
  workflowName: string;
  workflowAutoInstalled: boolean;
  dispatchedAtMs: number;
}

export interface PolledRunSnapshot {
  found: boolean;
  done: boolean;
  status: BuildStatus;
  duration: string;
  steps: string[];
  githubRunId?: number;
  runUrl?: string;
  artifact?: GitHubArtifactInfo;
}

interface RawGitHubUser {
  login?: string;
  avatar_url?: string;
}

interface RawGitHubRepo {
  id: number;
  name?: string;
  full_name?: string;
  html_url?: string;
  default_branch?: string;
  language?: string | null;
  topics?: string[];
  description?: string | null;
  pushed_at?: string;
  updated_at?: string;
  private?: boolean;
}

interface RawGitHubWorkflowRun {
  id: number;
  name?: string;
  run_number?: number;
  head_branch?: string;
  status?: string;
  conclusion?: string | null;
  event?: string;
  html_url?: string;
  created_at?: string;
  run_started_at?: string;
  updated_at?: string;
  head_sha?: string;
  head_commit?: {
    message?: string;
  } | null;
}

interface RawGitHubWorkflow {
  id: number;
  name?: string;
  path?: string;
  state?: string;
}

interface RawGitHubJobStep {
  name?: string;
  status?: string;
  conclusion?: string | null;
  number?: number;
}

interface RawGitHubJob {
  id: number;
  name?: string;
  status?: string;
  conclusion?: string | null;
  steps?: RawGitHubJobStep[];
}

interface RawGitHubArtifact {
  id: number;
  name?: string;
  size_in_bytes?: number;
  expired?: boolean;
}

const GITHUB_API_BASE = 'https://api.github.com';
const STRICT_HTTPS_REPO_REGEX =
  /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/?$/;
const STRICT_GITHUB_RUN_URL_REGEX =
  /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/actions\/runs\/[0-9]+\/?$/;
const FORGE_WORKFLOW_PATH = '.github/workflows/forge-apk-build.yml';

function buildHeaders(accessToken?: string | null): HeadersInit {
  const headers: Record<string, string> = {
    Accept: 'application/vnd.github+json',
  };
  if (accessToken) {
    headers.Authorization = `Bearer ${accessToken}`;
  }
  return headers;
}

async function fetchJson<T>(
  url: string,
  accessToken?: string | null
): Promise<T | null> {
  const response = await fetch(url, {
    headers: buildHeaders(accessToken),
  });
  if (!response.ok) {
    if (
      response.status === 401 ||
      response.status === 403 ||
      response.status === 404
    ) {
      return null;
    }
    throw new Error(`GITHUB_API_${response.status}`);
  }
  return (await response.json()) as T;
}

export function parseGitHubOwnerRepo(
  repoUrl: string
): { owner: string; repo: string } | null {
  const parsed =
    /^https:\/\/github\.com\/([A-Za-z0-9_.-]+)\/([A-Za-z0-9_.-]+)\/?$/.exec(
      repoUrl.trim()
    );
  if (!parsed) return null;
  return { owner: parsed[1], repo: parsed[2] };
}

export function isValidGitHubRunUrl(url?: string | null): url is string {
  return Boolean(
    url &&
      url.length >= 34 &&
      url.length <= 512 &&
      STRICT_GITHUB_RUN_URL_REGEX.test(url)
  );
}

export function classifyRepositoryStack(repo: {
  language?: string | null;
  topics?: string[];
  name?: string;
  description?: string | null;
}): TechStack {
  const lang = (repo.language ?? '').toLowerCase();
  const topics = (repo.topics ?? []).map((t) => t.toLowerCase());
  const haystack = `${repo.name ?? ''} ${repo.description ?? ''}`.toLowerCase();

  if (
    lang === 'kotlin' ||
    lang === 'java' ||
    topics.some((t) =>
      ['kotlin', 'android', 'jetpack-compose', 'gradle'].includes(t)
    ) ||
    /\b(kotlin|android|compose|wearos|gradle)\b/.test(haystack)
  ) {
    return 'kotlin';
  }

  return 'flutter';
}

function mapRunStatus(
  status?: string,
  conclusion?: string | null
): BuildStatus {
  if (
    status === 'queued' ||
    status === 'in_progress' ||
    status === 'waiting' ||
    status === 'requested' ||
    status === 'pending'
  ) {
    return 'running';
  }
  if (
    conclusion === 'failure' ||
    conclusion === 'timed_out' ||
    conclusion === 'cancelled' ||
    conclusion === 'action_required' ||
    conclusion === 'startup_failure'
  ) {
    return 'failed';
  }
  return 'succeeded';
}

function formatRunDuration(startIso?: string, endIso?: string): string {
  if (!startIso || !endIso) return '—';
  const startMs = Date.parse(startIso);
  const endMs = Date.parse(endIso);
  if (!Number.isFinite(startMs) || !Number.isFinite(endMs) || endMs < startMs) {
    return '—';
  }
  const totalSec = Math.max(1, Math.round((endMs - startMs) / 1000));
  const mins = Math.floor(totalSec / 60);
  const secs = totalSec % 60;
  return `${mins}m ${String(secs).padStart(2, '0')}s`;
}

function formatElapsedMs(elapsedMs: number): string {
  const totalSec = Math.max(1, Math.round(elapsedMs / 1000));
  const mins = Math.floor(totalSec / 60);
  const secs = totalSec % 60;
  return `${mins}m ${String(secs).padStart(2, '0')}s`;
}

export function extractGithubNumericUid(user: User): string | null {
  const githubEntry = user.providerData.find(
    (entry) => entry.providerId === 'github.com'
  );
  const rawUid = githubEntry?.uid?.trim();
  if (rawUid && /^\d+$/.test(rawUid)) {
    return rawUid;
  }
  return null;
}

export async function fetchGitHubProfile(
  user: User,
  accessToken?: string | null
): Promise<GitHubProfileSnapshot | null> {
  if (accessToken) {
    const authedUser = await fetchJson<RawGitHubUser>(
      `${GITHUB_API_BASE}/user`,
      accessToken
    );
    if (authedUser?.login) {
      return {
        login: authedUser.login,
        avatarUrl: authedUser.avatar_url,
      };
    }
  }

  const numericUid = extractGithubNumericUid(user);
  if (numericUid) {
    const publicUser = await fetchJson<RawGitHubUser>(
      `${GITHUB_API_BASE}/user/${encodeURIComponent(numericUid)}`
    );
    if (publicUser?.login) {
      return {
        login: publicUser.login,
        avatarUrl: publicUser.avatar_url,
      };
    }
  }

  return null;
}

function pickApkArtifact(
  artifacts?: RawGitHubArtifact[]
): GitHubArtifactInfo | undefined {
  if (!artifacts || artifacts.length === 0) return undefined;
  const active = artifacts.filter((a) => !a.expired && typeof a.id === 'number');
  if (active.length === 0) return undefined;
  const preferred =
    active.find((a) => /apk|forge|android|release/i.test(a.name ?? '')) ??
    active[0];
  return {
    id: preferred.id,
    name: (preferred.name?.trim() || 'app-release-apk').slice(0, 120),
    sizeInBytes:
      typeof preferred.size_in_bytes === 'number' && preferred.size_in_bytes >= 0
        ? Math.floor(preferred.size_in_bytes)
        : 0,
  };
}

export async function fetchGitHubSyncBundle(
  user: User,
  accessToken?: string | null
): Promise<GitHubSyncBundle> {
  const profile = await fetchGitHubProfile(user, accessToken);

  let rawRepos: RawGitHubRepo[] | null = null;
  if (accessToken) {
    rawRepos = await fetchJson<RawGitHubRepo[]>(
      `${GITHUB_API_BASE}/user/repos?per_page=100&sort=updated&affiliation=owner,collaborator,organization_member`,
      accessToken
    );
  } else if (profile?.login) {
    rawRepos = await fetchJson<RawGitHubRepo[]>(
      `${GITHUB_API_BASE}/users/${encodeURIComponent(profile.login)}/repos?per_page=100&sort=updated&type=owner`
    );
  }

  if (!rawRepos || rawRepos.length === 0) {
    return {
      profile,
      repositories: [],
      buildLogs: [],
      usedAccessToken: Boolean(accessToken),
    };
  }

  const validRepos = rawRepos.filter(
    (repo) =>
      typeof repo.id === 'number' &&
      Boolean(repo.name?.trim()) &&
      Boolean(repo.html_url) &&
      repo.html_url!.length >= 19 &&
      repo.html_url!.length <= 256 &&
      STRICT_HTTPS_REPO_REGEX.test(repo.html_url!)
  );

  // Enrich the top 12 recently updated repositories with real GitHub Actions runs.
  const enrichedLimit = Math.min(validRepos.length, 12);
  const runsByRepoId = new Map<number, RawGitHubWorkflowRun[]>();
  const artifactByRunId = new Map<number, GitHubArtifactInfo>();

  await Promise.all(
    validRepos.slice(0, enrichedLimit).map(async (repo) => {
      if (!repo.full_name) return;
      try {
        const data = await fetchJson<{ workflow_runs?: RawGitHubWorkflowRun[] }>(
          `${GITHUB_API_BASE}/repos/${repo.full_name}/actions/runs?per_page=3`,
          accessToken
        );
        if (data?.workflow_runs && data.workflow_runs.length > 0) {
          runsByRepoId.set(repo.id, data.workflow_runs);
          const latestSuccess = data.workflow_runs.find(
            (r) => r.status === 'completed' && r.conclusion === 'success'
          );
          if (latestSuccess) {
            const artifactsRes = await fetchJson<{
              artifacts?: RawGitHubArtifact[];
            }>(
              `${GITHUB_API_BASE}/repos/${repo.full_name}/actions/runs/${latestSuccess.id}/artifacts?per_page=5`,
              accessToken
            );
            const artifact = pickApkArtifact(artifactsRes?.artifacts);
            if (artifact) {
              artifactByRunId.set(latestSuccess.id, artifact);
            }
          }
        }
      } catch {
        // Ignore per-repo workflow fetch issues (e.g., Actions disabled or rate limited).
      }
    })
  );

  const repositories: GitHubSyncedRepo[] = [];
  const buildLogs: GitHubSyncedRun[] = [];

  for (const repo of validRepos) {
    const docId = `gh_${repo.id}`;
    const stack = classifyRepositoryStack(repo);
    const repoName = (repo.name ?? 'repository').trim().slice(0, 120);
    const branch =
      (repo.default_branch ?? 'main').trim().slice(0, 100) || 'main';
    const runs = runsByRepoId.get(repo.id) ?? [];
    const latestRun = runs[0];

    const fallbackWorkflow = repo.language
      ? `${repo.language} · GitHub Actions`
      : repo.private
        ? 'Private Repository'
        : 'GitHub Actions APK';

    const status = latestRun
      ? mapRunStatus(latestRun.status, latestRun.conclusion)
      : 'succeeded';
    const duration = latestRun
      ? formatRunDuration(latestRun.run_started_at, latestRun.updated_at)
      : '—';
    const workflowName = (
      latestRun?.name?.trim() || fallbackWorkflow
    ).slice(0, 120);

    repositories.push({
      docId,
      name: repoName,
      fullName: repo.full_name ?? repoName,
      repoUrl: repo.html_url!,
      branch,
      stack,
      workflowName,
      status,
      buildDuration: duration,
      pushedAtIso: repo.pushed_at ?? repo.updated_at,
    });

    for (const run of runs) {
      if (typeof run.id !== 'number') continue;
      const runNumber =
        typeof run.run_number === 'number' && run.run_number >= 1
          ? Math.floor(run.run_number)
          : 1;
      const commitSummary =
        run.head_commit?.message?.split('\n')[0]?.trim() ||
        run.head_sha?.slice(0, 7) ||
        'HEAD';
      const artifact = artifactByRunId.get(run.id);
      const steps = [
        `Workflow: ${run.name?.trim() || workflowName} (#${runNumber})`,
        `Branch: ${run.head_branch?.trim() || branch}`,
        `Commit: ${commitSummary}`,
        `Status: ${run.conclusion ?? run.status ?? 'completed'}`,
      ];
      if (artifact) {
        steps.push(`APK Artifact: ${artifact.name}`);
      }

      buildLogs.push({
        docId: `gh_run_${run.id}`,
        buildNumber: runNumber,
        repositoryId: docId,
        repositoryName: repoName,
        repoUrl: repo.html_url!,
        branch: (run.head_branch?.trim() || branch).slice(0, 100),
        stack,
        status: mapRunStatus(run.status, run.conclusion),
        duration: formatRunDuration(run.run_started_at, run.updated_at),
        steps: steps.map((line) => line.slice(0, 200)),
        githubRunId: run.id,
        runUrl: isValidGitHubRunUrl(run.html_url) ? run.html_url : undefined,
        artifactId: artifact?.id,
        artifactName: artifact?.name,
        artifactSizeBytes: artifact?.sizeInBytes,
      });
    }
  }

  return {
    profile,
    repositories,
    buildLogs,
    usedAccessToken: Boolean(accessToken),
  };
}

function buildOptimizedApkWorkflowYaml(stack: TechStack): string {
  if (stack === 'flutter') {
    return `name: Build Android APK

on:
  workflow_dispatch:
    inputs:
      build_mode:
        description: Android APK build mode
        required: false
        default: release
        type: choice
        options:
          - release
          - debug

concurrency:
  group: \${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  build_apk:
    name: Assemble Android APK
    runs-on: ubuntu-latest
    timeout-minutes: 20

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 1

      - name: Set up JDK 17 with Gradle cache
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
          cache: gradle

      - name: Set up Flutter SDK (cached)
        uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Resolve Flutter packages
        run: flutter pub get

      - name: Build Android APK
        run: |
          if [ "\${{ inputs.build_mode }}" = "debug" ]; then
            flutter build apk --debug
          else
            flutter build apk --release
          fi

      - name: Collect APK artifact
        shell: bash
        run: |
          mkdir -p apk-output
          find build/app/outputs -type f -name "*.apk" -exec cp {} apk-output/ \\;
          ls -lh apk-output

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: forge-command-apk
          path: apk-output/*.apk
          if-no-files-found: error
          retention-days: 14
`;
  }

  return `name: Build Android APK

on:
  workflow_dispatch:
    inputs:
      build_mode:
        description: Android APK build mode
        required: false
        default: release
        type: choice
        options:
          - release
          - debug

concurrency:
  group: \${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  build_apk:
    name: Assemble Android APK
    runs-on: ubuntu-latest
    timeout-minutes: 20

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 1

      - name: Set up JDK 17 with Gradle cache
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
          cache: gradle

      - name: Build Android Gradle APK
        run: |
          if [ -f "./gradlew" ]; then
            chmod +x ./gradlew
            GRADLE_CMD="./gradlew"
          else
            GRADLE_CMD="gradle"
          fi
          if [ "\${{ inputs.build_mode }}" = "debug" ]; then
            \$GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
          else
            \$GRADLE_CMD assembleRelease --no-daemon --parallel --build-cache || \$GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
          fi

      - name: Collect APK artifact
        shell: bash
        run: |
          mkdir -p apk-output
          find . -path "./apk-output" -prune -o -type f -name "*.apk" -exec cp {} apk-output/ \\;
          ls -lh apk-output

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: forge-command-apk
          path: apk-output/*.apk
          if-no-files-found: error
          retention-days: 14
`;
}

function encodeUtf8Base64(text: string): string {
  const bytes = new TextEncoder().encode(text);
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

function hasMissingWorkflowScope(headers: Headers): boolean {
  const rawScopes = headers.get('x-oauth-scopes');
  if (!rawScopes || !rawScopes.trim()) return false;
  const scopes = rawScopes
    .split(',')
    .map((scope) => scope.trim().toLowerCase())
    .filter(Boolean);
  return scopes.length > 0 && !scopes.includes('workflow');
}

async function readGitHubErrorMessage(response: Response): Promise<string> {
  try {
    const json = (await response.json()) as { message?: unknown };
    return typeof json.message === 'string' ? json.message : '';
  } catch {
    return '';
  }
}

async function commitForgeApkWorkflow(
  owner: string,
  repo: string,
  branch: string,
  stack: TechStack,
  accessToken: string,
  omitBranchOnEmptyRepo = false
): Promise<void> {
  const contentUrl = `${GITHUB_API_BASE}/repos/${owner}/${repo}/contents/${FORGE_WORKFLOW_PATH}`;
  const yaml = buildOptimizedApkWorkflowYaml(stack);
  const encodedContent = encodeUtf8Base64(yaml);

  const fetchExistingSha = async (): Promise<string | undefined> => {
    const refQuery = omitBranchOnEmptyRepo
      ? ''
      : `?ref=${encodeURIComponent(branch)}`;
    const existingRes = await fetch(`${contentUrl}${refQuery}`, {
      headers: buildHeaders(accessToken),
    });
    if (existingRes.status === 401) {
      throw new Error('GITHUB_TOKEN_EXPIRED');
    }
    if (existingRes.ok) {
      const existingJson = (await existingRes.json()) as { sha?: string };
      return existingJson.sha;
    }
    return undefined;
  };

  let existingSha = await fetchExistingSha();

  for (let attempt = 0; attempt < 2; attempt++) {
    const putBody: Record<string, string> = {
      message: 'chore(ci): configure optimized GitHub Actions APK build workflow',
      content: encodedContent,
    };
    if (!omitBranchOnEmptyRepo) {
      putBody.branch = branch;
    }
    if (existingSha) {
      putBody.sha = existingSha;
    }

    const putRes = await fetch(contentUrl, {
      method: 'PUT',
      headers: {
        ...buildHeaders(accessToken),
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(putBody),
    });

    if (putRes.ok) {
      return;
    }

    if (putRes.status === 401) {
      throw new Error('GITHUB_TOKEN_EXPIRED');
    }

    const missingScope = hasMissingWorkflowScope(putRes.headers);
    const errMsg = await readGitHubErrorMessage(putRes);

    if ((putRes.status === 409 || putRes.status === 422) && attempt === 0) {
      const refreshedSha = await fetchExistingSha();
      if (refreshedSha && refreshedSha !== existingSha) {
        existingSha = refreshedSha;
        continue;
      }
    }

    if (
      missingScope ||
      /without\s+`?workflow`?\s+scope|workflow scope/i.test(errMsg)
    ) {
      throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
    }

    if (/actions.*disabled|workflow.*disabled/i.test(errMsg)) {
      throw new Error('GITHUB_ACTIONS_DISABLED');
    }

    if (putRes.status === 403 || putRes.status === 404) {
      throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }

    throw new Error(`GITHUB_WORKFLOW_SETUP_${putRes.status}`);
  }
}

async function postWorkflowDispatch(
  owner: string,
  repo: string,
  workflowIdOrFile: number | string,
  branch: string,
  accessToken: string,
  inputs?: Record<string, string>
): Promise<{
  ok: boolean;
  status: number;
  missingWorkflowScope: boolean;
  errorMessage: string;
}> {
  const res = await fetch(
    `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/workflows/${workflowIdOrFile}/dispatches`,
    {
      method: 'POST',
      headers: {
        ...buildHeaders(accessToken),
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        ref: branch,
        ...(inputs ? { inputs } : {}),
      }),
    }
  );
  const errorMessage = res.ok ? '' : await readGitHubErrorMessage(res);
  return {
    ok: res.ok,
    status: res.status,
    missingWorkflowScope: hasMissingWorkflowScope(res.headers),
    errorMessage,
  };
}

function scoreWorkflowForApk(w: RawGitHubWorkflow): number {
  const path = (w.path ?? '').toLowerCase();
  const name = (w.name ?? '').toLowerCase();
  if (path.endsWith('/forge-apk-build.yml')) return 100;
  let score = 0;
  if (path.includes('apk') || name.includes('apk')) score += 40;
  if (path.includes('android') || name.includes('android')) score += 25;
  if (path.includes('release') || name.includes('release')) score += 15;
  if (path.includes('build') || name.includes('build')) score += 10;
  return score;
}

export async function dispatchApkBuildWorkflow(params: {
  repoUrl: string;
  branch: string;
  stack: TechStack;
  accessToken: string | null;
}): Promise<DispatchedApkBuildInfo> {
  const { repoUrl, branch, stack, accessToken } = params;
  if (!accessToken) {
    throw new Error('GITHUB_TOKEN_REQUIRED');
  }

  const parsed = parseGitHubOwnerRepo(repoUrl);
  if (!parsed) {
    throw new Error('INVALID_GITHUB_URL');
  }
  const { owner, repo } = parsed;
  const dispatchedAtMs = Date.now();

  const workflowsRes = await fetch(
    `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/workflows`,
    { headers: buildHeaders(accessToken) }
  );
  if (workflowsRes.status === 401) {
    throw new Error('GITHUB_TOKEN_EXPIRED');
  }

  const missingWorkflowScopeFromList = hasMissingWorkflowScope(
    workflowsRes.headers
  );

  if (workflowsRes.status === 403) {
    const errMsg = await readGitHubErrorMessage(workflowsRes);
    if (missingWorkflowScopeFromList) {
      throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
    }
    if (/actions.*disabled/i.test(errMsg)) {
      throw new Error('GITHUB_ACTIONS_DISABLED');
    }
    throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
  }

  let workflows: RawGitHubWorkflow[] = [];
  if (workflowsRes.ok) {
    const body = (await workflowsRes.json()) as {
      workflows?: RawGitHubWorkflow[];
    };
    workflows = (body.workflows ?? []).filter((w) => w.state === 'active');
  }

  workflows.sort((a, b) => scoreWorkflowForApk(b) - scoreWorkflowForApk(a));

  for (const wf of workflows) {
    const isForge = (wf.path ?? '').endsWith('/forge-apk-build.yml');
    const attempt = await postWorkflowDispatch(
      owner,
      repo,
      wf.id,
      branch,
      accessToken,
      isForge ? { build_mode: 'release' } : undefined
    );
    if (attempt.ok) {
      return {
        owner,
        repo,
        branch,
        workflowName: (wf.name?.trim() || 'Build Android APK').slice(0, 120),
        workflowAutoInstalled: false,
        dispatchedAtMs,
      };
    }
    if (attempt.status === 401) {
      throw new Error('GITHUB_TOKEN_EXPIRED');
    }
    if (attempt.status === 403) {
      if (
        attempt.missingWorkflowScope ||
        missingWorkflowScopeFromList ||
        /workflow/i.test(attempt.errorMessage)
      ) {
        throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
      }
      if (/actions.*disabled/i.test(attempt.errorMessage)) {
        throw new Error('GITHUB_ACTIONS_DISABLED');
      }
      throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }
  }

  // Before committing .github/workflows/forge-apk-build.yml, verify token scope and repository write permission.
  if (missingWorkflowScopeFromList) {
    throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
  }

  let resolvedBranch = branch;
  let isEmptyRepo = false;

  const repoMetaRes = await fetch(`${GITHUB_API_BASE}/repos/${owner}/${repo}`, {
    headers: buildHeaders(accessToken),
  });
  if (repoMetaRes.status === 401) {
    throw new Error('GITHUB_TOKEN_EXPIRED');
  }
  if (hasMissingWorkflowScope(repoMetaRes.headers)) {
    throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
  }
  if (repoMetaRes.ok) {
    const repoMeta = (await repoMetaRes.json()) as {
      default_branch?: string;
      archived?: boolean;
      size?: number;
      permissions?: {
        push?: boolean;
        maintain?: boolean;
        admin?: boolean;
      };
    };
    if (
      repoMeta.archived ||
      (repoMeta.permissions &&
        repoMeta.permissions.push === false &&
        repoMeta.permissions.maintain !== true &&
        repoMeta.permissions.admin !== true)
    ) {
      throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }

    const branchCheckRes = await fetch(
      `${GITHUB_API_BASE}/repos/${owner}/${repo}/branches/${encodeURIComponent(
        resolvedBranch
      )}`,
      { headers: buildHeaders(accessToken) }
    );
    if (branchCheckRes.status === 404) {
      const branchesListRes = await fetch(
        `${GITHUB_API_BASE}/repos/${owner}/${repo}/branches?per_page=1`,
        { headers: buildHeaders(accessToken) }
      );
      if (branchesListRes.ok) {
        const branches = (await branchesListRes.json()) as Array<{
          name?: string;
        }>;
        if (branches.length === 0) {
          isEmptyRepo = true;
        } else if (repoMeta.default_branch?.trim()) {
          resolvedBranch = repoMeta.default_branch.trim();
        } else if (branches[0]?.name?.trim()) {
          resolvedBranch = branches[0].name.trim();
        }
      } else if (repoMeta.default_branch?.trim()) {
        resolvedBranch = repoMeta.default_branch.trim();
      }
    }
  }

  // Auto-install optimized cached APK workflow and dispatch it.
  await commitForgeApkWorkflow(
    owner,
    repo,
    resolvedBranch,
    stack,
    accessToken,
    isEmptyRepo
  );

  for (let attemptIdx = 0; attemptIdx < 6; attemptIdx++) {
    await new Promise((resolve) => setTimeout(resolve, 1500));
    const dispatchRes = await postWorkflowDispatch(
      owner,
      repo,
      'forge-apk-build.yml',
      resolvedBranch,
      accessToken,
      { build_mode: 'release' }
    );
    if (dispatchRes.ok) {
      return {
        owner,
        repo,
        branch: resolvedBranch,
        workflowName: 'Build Android APK',
        workflowAutoInstalled: true,
        dispatchedAtMs,
      };
    }
    if (dispatchRes.status === 401) {
      throw new Error('GITHUB_TOKEN_EXPIRED');
    }
    if (dispatchRes.status === 403) {
      if (
        dispatchRes.missingWorkflowScope ||
        /workflow/i.test(dispatchRes.errorMessage)
      ) {
        throw new Error('GITHUB_WORKFLOW_SCOPE_REQUIRED');
      }
      if (/actions.*disabled/i.test(dispatchRes.errorMessage)) {
        throw new Error('GITHUB_ACTIONS_DISABLED');
      }
      throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }
  }

  throw new Error('GITHUB_DISPATCH_FAILED');
}

export async function pollGitHubWorkflowRun(params: {
  owner: string;
  repo: string;
  branch: string;
  workflowName: string;
  dispatchedAtMs: number;
  knownRunId?: number;
  accessToken: string;
}): Promise<PolledRunSnapshot> {
  const {
    owner,
    repo,
    branch,
    workflowName,
    dispatchedAtMs,
    knownRunId,
    accessToken,
  } = params;

  let run: RawGitHubWorkflowRun | null = null;
  if (knownRunId) {
    run = await fetchJson<RawGitHubWorkflowRun>(
      `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/runs/${knownRunId}`,
      accessToken
    );
  } else {
    const runsRes = await fetchJson<{ workflow_runs?: RawGitHubWorkflowRun[] }>(
      `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/runs?branch=${encodeURIComponent(
        branch
      )}&event=workflow_dispatch&per_page=6`,
      accessToken
    );
    const candidates = runsRes?.workflow_runs ?? [];
    run =
      candidates.find((r) => {
        const createdMs = r.created_at ? Date.parse(r.created_at) : 0;
        return createdMs >= dispatchedAtMs - 20_000;
      }) ??
      candidates[0] ??
      null;
  }

  if (!run) {
    return {
      found: false,
      done: false,
      status: 'running',
      duration: formatElapsedMs(Date.now() - dispatchedAtMs),
      steps: [
        `Workflow: ${workflowName}`,
        `Branch: ${branch}`,
        'Waiting for GitHub Actions runner queue…',
      ].map((s) => s.slice(0, 200)),
    };
  }

  const jobsRes = await fetchJson<{ jobs?: RawGitHubJob[] }>(
    `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/runs/${run.id}/jobs?per_page=10`,
    accessToken
  );

  const steps: string[] = [
    `Workflow: ${run.name?.trim() || workflowName} (#${run.run_number ?? 1})`,
  ];

  const primaryJob = jobsRes?.jobs?.[0];
  if (primaryJob?.steps && primaryJob.steps.length > 0) {
    for (const s of primaryJob.steps.slice(0, 15)) {
      const symbol =
        s.conclusion === 'success'
          ? '✓'
          : s.conclusion === 'failure'
            ? '✕'
            : s.status === 'in_progress'
              ? '⟳'
              : '○';
      if (s.name?.trim()) {
        steps.push(`${symbol} ${s.name.trim()}`);
      }
    }
  } else {
    steps.push(`Status: ${run.status ?? 'queued'}`);
  }

  const status = mapRunStatus(run.status, run.conclusion);
  const done = run.status === 'completed';
  const duration = done
    ? formatRunDuration(run.run_started_at ?? run.created_at, run.updated_at)
    : formatElapsedMs(
        Date.now() -
          (run.run_started_at ? Date.parse(run.run_started_at) : dispatchedAtMs)
      );

  let artifact: GitHubArtifactInfo | undefined;
  if (done && status === 'succeeded') {
    const artifactsRes = await fetchJson<{ artifacts?: RawGitHubArtifact[] }>(
      `${GITHUB_API_BASE}/repos/${owner}/${repo}/actions/runs/${run.id}/artifacts?per_page=10`,
      accessToken
    );
    artifact = pickApkArtifact(artifactsRes?.artifacts);
    if (artifact) {
      steps.push(`APK Ready: ${artifact.name}`);
    }
  }

  return {
    found: true,
    done,
    status,
    duration,
    steps: steps.slice(0, 20).map((s) => s.slice(0, 200)),
    githubRunId: run.id,
    runUrl: isValidGitHubRunUrl(run.html_url) ? run.html_url : undefined,
    artifact,
  };
}

async function extractApkFromZipArchive(
  buffer: ArrayBuffer
): Promise<{ blob: Blob; filename: string } | null> {
  if (buffer.byteLength < 22) return null;
  const bytes = new Uint8Array(buffer);
  const view = new DataView(buffer);

  // Locate End of Central Directory (0x06054b50) scanning backwards
  let eocdOffset = -1;
  const minOffset = Math.max(0, bytes.length - 65557);
  for (let i = bytes.length - 22; i >= minOffset; i--) {
    if (view.getUint32(i, true) === 0x06054b50) {
      eocdOffset = i;
      break;
    }
  }
  if (eocdOffset < 0) return null;

  const totalEntries = view.getUint16(eocdOffset + 10, true);
  let cdOffset = view.getUint32(eocdOffset + 16, true);

  for (let entryIdx = 0; entryIdx < totalEntries; entryIdx++) {
    if (cdOffset + 46 > bytes.length) break;
    if (view.getUint32(cdOffset, true) !== 0x02014b50) break;

    const method = view.getUint16(cdOffset + 10, true);
    const compressedSize = view.getUint32(cdOffset + 20, true);
    const fileNameLen = view.getUint16(cdOffset + 28, true);
    const extraLen = view.getUint16(cdOffset + 30, true);
    const commentLen = view.getUint16(cdOffset + 32, true);
    const localHeaderOffset = view.getUint32(cdOffset + 42, true);

    const fileName = new TextDecoder().decode(
      bytes.subarray(cdOffset + 46, cdOffset + 46 + fileNameLen)
    );
    cdOffset += 46 + fileNameLen + extraLen + commentLen;

    if (!fileName.toLowerCase().endsWith('.apk')) continue;
    if (localHeaderOffset + 30 > bytes.length) continue;
    if (view.getUint32(localHeaderOffset, true) !== 0x04034b50) continue;

    const localNameLen = view.getUint16(localHeaderOffset + 26, true);
    const localExtraLen = view.getUint16(localHeaderOffset + 28, true);
    const dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen;
    const dataEnd = dataStart + compressedSize;
    if (dataEnd > bytes.length) continue;

    const payload = bytes.subarray(dataStart, dataEnd);
    const baseName = fileName.split('/').pop() || 'app-release.apk';

    if (method === 0) {
      return {
        blob: new Blob([payload], {
          type: 'application/vnd.android.package-archive',
        }),
        filename: baseName,
      };
    }

    if (method === 8 && typeof DecompressionStream !== 'undefined') {
      const stream = new Blob([payload])
        .stream()
        .pipeThrough(new DecompressionStream('deflate-raw'));
      const decompressed = await new Response(stream).arrayBuffer();
      return {
        blob: new Blob([decompressed], {
          type: 'application/vnd.android.package-archive',
        }),
        filename: baseName,
      };
    }
  }

  return null;
}

function triggerBrowserDownload(blob: Blob, filename: string): void {
  const objectUrl = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = objectUrl;
  anchor.download = filename;
  anchor.rel = 'noopener noreferrer';
  document.body.appendChild(anchor);
  anchor.click();
  document.body.removeChild(anchor);
  window.setTimeout(() => URL.revokeObjectURL(objectUrl), 10_000);
}

export async function downloadGitHubApkArtifact(params: {
  repoUrl: string;
  artifactId: number;
  artifactName?: string;
  accessToken: string | null;
}): Promise<string> {
  const { repoUrl, artifactId, artifactName, accessToken } = params;
  if (!accessToken) {
    throw new Error('GITHUB_TOKEN_REQUIRED');
  }
  const parsed = parseGitHubOwnerRepo(repoUrl);
  if (!parsed) {
    throw new Error('INVALID_GITHUB_URL');
  }

  const res = await fetch(
    `${GITHUB_API_BASE}/repos/${parsed.owner}/${parsed.repo}/actions/artifacts/${artifactId}/zip`,
    { headers: buildHeaders(accessToken) }
  );
  if (!res.ok) {
    if (res.status === 401 || res.status === 403) {
      throw new Error('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }
    throw new Error(`GITHUB_ARTIFACT_${res.status}`);
  }

  const archiveBuffer = await res.arrayBuffer();
  try {
    const extracted = await extractApkFromZipArchive(archiveBuffer);
    if (extracted) {
      triggerBrowserDownload(extracted.blob, extracted.filename);
      return extracted.filename;
    }
  } catch {
    // Fall back to downloading the raw zip archive cleanly.
  }

  const zipName = `${artifactName || 'forge-command-apk'}.zip`;
  triggerBrowserDownload(
    new Blob([archiveBuffer], { type: 'application/zip' }),
    zipName
  );
  return zipName;
}
