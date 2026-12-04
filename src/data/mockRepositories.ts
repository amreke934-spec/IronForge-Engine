import type { RelativeTimeToken } from '../i18n/translations';

export type TechStack = 'flutter' | 'kotlin';

export type BuildStatus = 'succeeded' | 'running' | 'failed';

export type SubscriptionTier = 'free' | 'vip';

export interface UserProfile {
  id: string;
  githubUsername: string;
  avatarUrl?: string;
  subscriptionTier: SubscriptionTier;
  preferredLocale: 'en' | 'ar';
}

export const PREVIEW_DEFAULT_PROFILE: UserProfile = {
  id: 'preview-user',
  githubUsername: 'alex-chen',
  subscriptionTier: 'free',
  preferredLocale: 'en',
};

export interface RepositoryItem {
  id: string;
  name: string;
  repoUrl: string;
  branch: string;
  stack: TechStack;
  status: BuildStatus;
  lastRunAgo: RelativeTimeToken;
  buildDuration: string;
  workflowName: string;
  appIconPath?: string;
  appIconUrl?: string;
}

const GITHUB_REPO_URL_REGEX =
  /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/?$/;

export function isValidGitHubRepoUrl(url: string): boolean {
  return GITHUB_REPO_URL_REGEX.test(url.trim());
}

export function formatRepoDisplaySlug(repoUrl: string): string {
  try {
    const parsed = new URL(repoUrl);
    const cleaned = parsed.pathname.replace(/^\/+|\/+$/g, '');
    return cleaned ? `github.com/${cleaned}` : repoUrl;
  } catch {
    return repoUrl;
  }
}

export function getHandleInitials(username: string): string {
  const cleaned = username.replace(/^@/, '').trim();
  if (!cleaned) return 'FC';
  const parts = cleaned.split(/[-_\s]+/).filter(Boolean);
  if (parts.length >= 2) {
    return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
  }
  return cleaned.slice(0, 2).toUpperCase();
}

export const INITIAL_MOCK_REPOSITORIES: RepositoryItem[] = [
  {
    id: 'fl-1',
    name: 'forge-mobile-client',
    repoUrl: 'https://github.com/alex-chen/forge-mobile-client',
    branch: 'main',
    stack: 'flutter',
    status: 'succeeded',
    lastRunAgo: { unit: 'minutes', value: 14 },
    buildDuration: '2m 18s',
    workflowName: 'Release AppBundle & IPA',
  },
  {
    id: 'fl-2',
    name: 'aurora-pay-flutter',
    repoUrl: 'https://github.com/alex-chen/aurora-pay-flutter',
    branch: 'release/v2.4',
    stack: 'flutter',
    status: 'running',
    lastRunAgo: { unit: 'justNow' },
    buildDuration: '1m 04s',
    workflowName: 'Integration Test & APK',
  },
  {
    id: 'fl-3',
    name: 'pulse-health-kit',
    repoUrl: 'https://github.com/alex-chen/pulse-health-kit',
    branch: 'develop',
    stack: 'flutter',
    status: 'failed',
    lastRunAgo: { unit: 'hours', value: 2 },
    buildDuration: '0m 49s',
    workflowName: 'Widget & Golden Tests',
  },
  {
    id: 'fl-4',
    name: 'zenith-pos-terminal',
    repoUrl: 'https://github.com/alex-chen/zenith-pos-terminal',
    branch: 'main',
    stack: 'flutter',
    status: 'succeeded',
    lastRunAgo: { unit: 'days', value: 1 },
    buildDuration: '3m 02s',
    workflowName: 'Signed Production Build',
  },
  {
    id: 'kt-1',
    name: 'sentinel-android-core',
    repoUrl: 'https://github.com/alex-chen/sentinel-android-core',
    branch: 'main',
    stack: 'kotlin',
    status: 'succeeded',
    lastRunAgo: { unit: 'minutes', value: 28 },
    buildDuration: '3m 41s',
    workflowName: 'Gradle Assemble Release',
  },
  {
    id: 'kt-2',
    name: 'vault-compose-wallet',
    repoUrl: 'https://github.com/alex-chen/vault-compose-wallet',
    branch: 'feature/biometrics',
    stack: 'kotlin',
    status: 'running',
    lastRunAgo: { unit: 'minutes', value: 1 },
    buildDuration: '1m 27s',
    workflowName: 'Compose UI Verification',
  },
  {
    id: 'kt-3',
    name: 'relay-ble-daemon',
    repoUrl: 'https://github.com/alex-chen/relay-ble-daemon',
    branch: 'main',
    stack: 'kotlin',
    status: 'succeeded',
    lastRunAgo: { unit: 'hours', value: 5 },
    buildDuration: '2m 09s',
    workflowName: 'Unit Tests & Lint Check',
  },
  {
    id: 'kt-4',
    name: 'kinetix-wear-companion',
    repoUrl: 'https://github.com/alex-chen/kinetix-wear-companion',
    branch: 'develop',
    stack: 'kotlin',
    status: 'failed',
    lastRunAgo: { unit: 'days', value: 1 },
    buildDuration: '1m 12s',
    workflowName: 'WearOS Release Pipeline',
  },
];
