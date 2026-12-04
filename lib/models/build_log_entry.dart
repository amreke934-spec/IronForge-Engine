import 'repository_item.dart';

class BuildLogEntry {
  const BuildLogEntry({
    required this.id,
    required this.buildNumber,
    required this.repositoryName,
    required this.branch,
    required this.stack,
    required this.status,
    required this.timestamp,
    required this.duration,
    required this.steps,
  });

  final String id;
  final int buildNumber;
  final String repositoryName;
  final String branch;
  final TechStack stack;
  final BuildStatus status;
  final RelativeTime timestamp;
  final String duration;
  final List<String> steps;

  BuildLogEntry copyWith({
    BuildStatus? status,
    String? duration,
    List<String>? steps,
  }) {
    return BuildLogEntry(
      id: id,
      buildNumber: buildNumber,
      repositoryName: repositoryName,
      branch: branch,
      stack: stack,
      status: status ?? this.status,
      timestamp: timestamp,
      duration: duration ?? this.duration,
      steps: steps ?? this.steps,
    );
  }
}

const List<BuildLogEntry> initialBuildHistory = [
  BuildLogEntry(
    id: 'log-148',
    buildNumber: 148,
    repositoryName: 'aurora-pay-flutter',
    branch: 'release/v2.4',
    stack: TechStack.flutter,
    status: BuildStatus.running,
    timestamp: RelativeTime.justNow(),
    duration: '1m 04s',
    steps: [
      'Checked out release/v2.4',
      'Resolved 42 Dart packages via pub get',
      'Running integration_test suite on Android emulator…',
    ],
  ),
  BuildLogEntry(
    id: 'log-147',
    buildNumber: 147,
    repositoryName: 'forge-mobile-client',
    branch: 'main',
    stack: TechStack.flutter,
    status: BuildStatus.succeeded,
    timestamp: RelativeTime.minutes(14),
    duration: '2m 18s',
    steps: [
      'Checked out main',
      'Analyzed Dart sources (0 issues)',
      'Built signed release AppBundle & IPA',
      'Archived build artifacts',
    ],
  ),
  BuildLogEntry(
    id: 'log-146',
    buildNumber: 146,
    repositoryName: 'sentinel-android-core',
    branch: 'main',
    stack: TechStack.kotlin,
    status: BuildStatus.succeeded,
    timestamp: RelativeTime.minutes(28),
    duration: '3m 41s',
    steps: [
      'Checked out main',
      'Executed ./gradlew ktlintCheck testReleaseUnitTest',
      'Assembled release AAB',
    ],
  ),
  BuildLogEntry(
    id: 'log-145',
    buildNumber: 145,
    repositoryName: 'pulse-health-kit',
    branch: 'develop',
    stack: TechStack.flutter,
    status: BuildStatus.failed,
    timestamp: RelativeTime.hours(2),
    duration: '0m 49s',
    steps: [
      'Checked out develop',
      'Resolved dependencies via pub get',
      'Golden test mismatch in HeartRateCard (2px delta)',
    ],
  ),
  BuildLogEntry(
    id: 'log-144',
    buildNumber: 144,
    repositoryName: 'kinetix-wear-companion',
    branch: 'develop',
    stack: TechStack.kotlin,
    status: BuildStatus.failed,
    timestamp: RelativeTime.days(1),
    duration: '1m 12s',
    steps: [
      'Checked out develop',
      'Compiled Compose WearOS module',
      'Signing keystore alias missing in workflow environment',
    ],
  ),
];
