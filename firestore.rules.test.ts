/**
 * Dirty Dozen Security Specification Matrix for Forge Command Firestore Rules.
 * Verifies alignment between `firebase-blueprint.json` constraints and `firestore.rules`.
 */

export interface DirtyDozenCase {
  id: string;
  targetPath: string;
  operation: 'get' | 'list' | 'create' | 'update' | 'delete';
  payload: Record<string, unknown>;
  expectedResult: 'PERMISSION_DENIED';
  enforcedBy: string;
}

export const DIRTY_DOZEN_SECURITY_CASES: DirtyDozenCase[] = [
  {
    id: 'DD-01-vip-self-escalation-create',
    targetPath: '/users/user_a',
    operation: 'create',
    payload: {
      uid: 'user_a',
      displayHandle: '@attacker',
      subscriptionTier: 'vip',
      preferredLocale: 'en',
    },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: "isValidUserProfileCreate: data.subscriptionTier == 'free'",
  },
  {
    id: 'DD-02-vip-self-escalation-update',
    targetPath: '/users/user_a',
    operation: 'update',
    payload: { subscriptionTier: 'vip' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy:
      "affectedKeys().hasOnly(['displayHandle', 'avatarUrl', 'preferredLocale', 'updatedAt']) && incoming().subscriptionTier == existing().subscriptionTier",
  },
  {
    id: 'DD-03-cross-user-pii-read',
    targetPath: '/users/user_b',
    operation: 'get',
    payload: {},
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'isOwner(userId)',
  },
  {
    id: 'DD-04-ghost-field-injection',
    targetPath: '/users/user_a',
    operation: 'create',
    payload: {
      uid: 'user_a',
      displayHandle: '@dev',
      subscriptionTier: 'free',
      preferredLocale: 'en',
      isAdmin: true,
    },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy:
      "data.keys().hasOnly(['uid', 'displayHandle', 'email', 'avatarUrl', 'subscriptionTier', 'preferredLocale', 'createdAt', 'updatedAt'])",
  },
  {
    id: 'DD-05-unverified-email-write',
    targetPath: '/users/user_a/repositories/repo_1',
    operation: 'create',
    payload: { id: 'repo_1', ownerId: 'user_a' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'isVerifiedUser(): request.auth.token.email_verified == true',
  },
  {
    id: 'DD-06-spoofed-owner-id',
    targetPath: '/users/user_a/repositories/repo_1',
    operation: 'create',
    payload: { id: 'repo_1', ownerId: 'victim_uid' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'data.ownerId == request.auth.uid',
  },
  {
    id: 'DD-07-xss-repo-url',
    targetPath: '/users/user_a/repositories/repo_1',
    operation: 'create',
    payload: {
      id: 'repo_1',
      ownerId: 'user_a',
      repoUrl: 'javascript:alert(1)',
    },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy:
      "data.repoUrl.matches('^https://github\\\\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/?$')",
  },
  {
    id: 'DD-08-id-poisoning',
    targetPath: '/users/user_a/repositories/invalid$id!with*bad/chars',
    operation: 'create',
    payload: { id: 'bad' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: "isValidId(repoId): id.size() <= 128 && id.matches('^[a-zA-Z0-9_\\\\-]+$')",
  },
  {
    id: 'DD-09-client-timestamp-forgery',
    targetPath: '/users/user_a/repositories/repo_1',
    operation: 'create',
    payload: { createdAt: '1999-01-01T00:00:00Z' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'data.createdAt == request.time && data.updatedAt == request.time',
  },
  {
    id: 'DD-10-terminal-build-log-tampering',
    targetPath: '/users/user_a/buildLogs/log_148',
    operation: 'update',
    payload: { status: 'failed' },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: "existing().status == 'running'",
  },
  {
    id: 'DD-11-unbounded-steps-array',
    targetPath: '/users/user_a/buildLogs/log_149',
    operation: 'create',
    payload: { steps: new Array(25).fill('step') },
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'data.steps is list && data.steps.size() >= 1 && data.steps.size() <= 20',
  },
  {
    id: 'DD-12-user-collection-enumeration',
    targetPath: '/users',
    operation: 'list',
    payload: {},
    expectedResult: 'PERMISSION_DENIED',
    enforcedBy: 'allow list: if false;',
  },
];
