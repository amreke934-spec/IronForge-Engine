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
}

export const INITIAL_BUILD_HISTORY: BuildLogEntry[] = [
  {
    id: 'log-148',
    buildNumber: 148,
    repositoryName: 'aurora-pay-flutter',
    branch: 'release/v2.4',
    stack: 'flutter',
    status: 'running',
    timestamp: { unit: 'justNow' },
    duration: '1m 04s',
    steps: [
      'Checked out release/v2.4',
      'Resolved 42 Dart packages via pub get',
      'Running integration_test suite on Android emulator…',
    ],
  },
  {
    id: 'log-147',
    buildNumber: 147,
    repositoryName: 'forge-mobile-client',
    branch: 'main',
    stack: 'flutter',
    status: 'succeeded',
    timestamp: { unit: 'minutes', value: 14 },
    duration: '2m 18s',
    steps: [
      'Checked out main',
      'Analyzed Dart sources (0 issues)',
      'Built signed release AppBundle & IPA',
      'Archived build artifacts',
    ],
  },
  {
    id: 'log-146',
    buildNumber: 146,
    repositoryName: 'sentinel-android-core',
    branch: 'main',
    stack: 'kotlin',
    status: 'succeeded',
    timestamp: { unit: 'minutes', value: 28 },
    duration: '3m 41s',
    steps: [
      'Checked out main',
      'Executed ./gradlew ktlintCheck testReleaseUnitTest',
      'Assembled release AAB',
    ],
  },
  {
    id: 'log-145',
    buildNumber: 145,
    repositoryName: 'pulse-health-kit',
    branch: 'develop',
    stack: 'flutter',
    status: 'failed',
    timestamp: { unit: 'hours', value: 2 },
    duration: '0m 49s',
    steps: [
      'Checked out develop',
      'Resolved dependencies via pub get',
      'Golden test mismatch in HeartRateCard (2px delta)',
    ],
  },
  {
    id: 'log-144',
    buildNumber: 144,
    repositoryName: 'kinetix-wear-companion',
    branch: 'develop',
    stack: 'kotlin',
    status: 'failed',
    timestamp: { unit: 'days', value: 1 },
    duration: '1m 12s',
    steps: [
      'Checked out develop',
      'Compiled Compose WearOS module',
      'Signing keystore alias missing in workflow environment',
    ],
  },
];
