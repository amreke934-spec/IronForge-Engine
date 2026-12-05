import type { RelativeTimeToken } from '../i18n/translations';
import type { BuildStatus, TechStack } from './mockRepositories';

export interface BuildLogEntry {
  id: string;
  buildNumber: number;
  repositoryName: string;
  branch: string;
  stack: TechStack;
  status: BuildStatus;
  timestamp: RelativeTimeToken;
  duration: string;
  steps: string[];
  repoUrl?: string;
  githubRunId?: number;
  runUrl?: string;
  artifactId?: number;
  artifactName?: string;
  artifactSizeBytes?: number;
}
