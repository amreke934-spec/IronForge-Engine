import type { User } from 'firebase/auth';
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
  if (!cleaned) return 'GH';
  const parts = cleaned.split(/[-_\s]+/).filter(Boolean);
  if (parts.length >= 2) {
    return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
  }
  return cleaned.slice(0, 2).toUpperCase();
}

export function createProfileFromFirebaseUser(
  user: User | null,
  preferredLocale: 'en' | 'ar'
): UserProfile {
  const rawName =
    user?.displayName?.trim() ||
    user?.email?.split('@')[0]?.trim() ||
    'github-user';
  const handle = rawName.startsWith('@') ? rawName : `@${rawName}`;
  return {
    id: user?.uid ?? '',
    githubUsername: handle,
    avatarUrl: user?.photoURL ?? undefined,
    subscriptionTier: 'free',
    preferredLocale,
  };
}
