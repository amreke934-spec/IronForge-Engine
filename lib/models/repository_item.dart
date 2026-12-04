import 'dart:typed_data';

enum TechStack {
  flutter('Flutter', 'flutter'),
  kotlin('Kotlin', 'kotlin');

  const TechStack(this.label, this.dbValue);

  final String label;
  final String dbValue;

  static TechStack fromDb(String? raw) {
    return raw == 'kotlin' ? TechStack.kotlin : TechStack.flutter;
  }
}

enum BuildStatus {
  succeeded('succeeded'),
  running('running'),
  failed('failed');

  const BuildStatus(this.dbValue);

  final String dbValue;

  static BuildStatus fromDb(String? raw) {
    return switch (raw) {
      'running' => BuildStatus.running,
      'failed' => BuildStatus.failed,
      _ => BuildStatus.succeeded,
    };
  }
}

enum RelativeTimeUnit {
  justNow,
  minutes,
  hours,
  days,
}

class RelativeTime {
  const RelativeTime._(this.unit, this.value);

  const RelativeTime.justNow() : this._(RelativeTimeUnit.justNow, 0);
  const RelativeTime.minutes(int minutes)
      : this._(RelativeTimeUnit.minutes, minutes);
  const RelativeTime.hours(int hours) : this._(RelativeTimeUnit.hours, hours);
  const RelativeTime.days(int days) : this._(RelativeTimeUnit.days, days);

  final RelativeTimeUnit unit;
  final int value;

  static RelativeTime fromDateTime(DateTime? timestamp) {
    if (timestamp == null) return const RelativeTime.justNow();
    final diff = DateTime.now().toUtc().difference(timestamp.toUtc());
    if (diff.inMinutes < 1) return const RelativeTime.justNow();
    if (diff.inMinutes < 60) return RelativeTime.minutes(diff.inMinutes);
    if (diff.inHours < 24) return RelativeTime.hours(diff.inHours);
    return RelativeTime.days(diff.inDays);
  }
}

class RepositoryItem {
  const RepositoryItem({
    required this.id,
    required this.name,
    required this.repoUrl,
    required this.branch,
    required this.stack,
    required this.status,
    required this.lastRunAgo,
    required this.buildDuration,
    required this.workflowName,
    this.appIconPath,
    this.appIconUrl,
    this.localIconBytes,
  });

  final String id;
  final String name;
  final String repoUrl;
  final String branch;
  final TechStack stack;
  final BuildStatus status;
  final RelativeTime lastRunAgo;
  final String buildDuration;
  final String workflowName;
  final String? appIconPath;
  final String? appIconUrl;
  final Uint8List? localIconBytes;

  static final RegExp _githubRepoUrlPattern = RegExp(
    r'^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/?$',
  );

  static bool isValidGitHubRepoUrl(String url) {
    return _githubRepoUrlPattern.hasMatch(url.trim());
  }

  String get displaySlug {
    final uri = Uri.tryParse(repoUrl);
    if (uri == null) return repoUrl;
    final path = uri.path.replaceAll(RegExp(r'^/+|/+$'), '');
    return path.isEmpty ? repoUrl : 'github.com/$path';
  }

  RepositoryItem copyWith({
    String? name,
    String? repoUrl,
    String? branch,
    TechStack? stack,
    BuildStatus? status,
    RelativeTime? lastRunAgo,
    String? buildDuration,
    String? workflowName,
    String? appIconPath,
    String? appIconUrl,
    Uint8List? localIconBytes,
  }) {
    return RepositoryItem(
      id: id,
      name: name ?? this.name,
      repoUrl: repoUrl ?? this.repoUrl,
      branch: branch ?? this.branch,
      stack: stack ?? this.stack,
      status: status ?? this.status,
      lastRunAgo: lastRunAgo ?? this.lastRunAgo,
      buildDuration: buildDuration ?? this.buildDuration,
      workflowName: workflowName ?? this.workflowName,
      appIconPath: appIconPath ?? this.appIconPath,
      appIconUrl: appIconUrl ?? this.appIconUrl,
      localIconBytes: localIconBytes ?? this.localIconBytes,
    );
  }

  factory RepositoryItem.fromFirestoreMap(
    Map<String, dynamic> data, {
    required String docId,
    DateTime? updatedAt,
  }) {
    return RepositoryItem(
      id: (data['id'] as String?) ?? docId,
      name: (data['name'] as String?) ?? 'unnamed-repo',
      repoUrl:
          (data['repoUrl'] as String?) ?? 'https://github.com/owner/repository',
      branch: (data['branch'] as String?) ?? 'main',
      stack: TechStack.fromDb(data['stack'] as String?),
      status: BuildStatus.fromDb(data['status'] as String?),
      lastRunAgo: RelativeTime.fromDateTime(updatedAt),
      buildDuration: (data['buildDuration'] as String?) ?? '1m 42s',
      workflowName: (data['workflowName'] as String?) ?? 'Release Build',
      appIconUrl: data['appIconUrl'] as String?,
    );
  }
}

const List<RepositoryItem> initialMockRepositories = [
  RepositoryItem(
    id: 'fl-1',
    name: 'forge-mobile-client',
    repoUrl: 'https://github.com/alex-chen/forge-mobile-client',
    branch: 'main',
    stack: TechStack.flutter,
    status: BuildStatus.succeeded,
    lastRunAgo: RelativeTime.minutes(14),
    buildDuration: '2m 18s',
    workflowName: 'Release AppBundle & IPA',
  ),
  RepositoryItem(
    id: 'fl-2',
    name: 'aurora-pay-flutter',
    repoUrl: 'https://github.com/alex-chen/aurora-pay-flutter',
    branch: 'release/v2.4',
    stack: TechStack.flutter,
    status: BuildStatus.running,
    lastRunAgo: RelativeTime.justNow(),
    buildDuration: '1m 04s',
    workflowName: 'Integration Test & APK',
  ),
  RepositoryItem(
    id: 'fl-3',
    name: 'pulse-health-kit',
    repoUrl: 'https://github.com/alex-chen/pulse-health-kit',
    branch: 'develop',
    stack: TechStack.flutter,
    status: BuildStatus.failed,
    lastRunAgo: RelativeTime.hours(2),
    buildDuration: '0m 49s',
    workflowName: 'Widget & Golden Tests',
  ),
  RepositoryItem(
    id: 'fl-4',
    name: 'zenith-pos-terminal',
    repoUrl: 'https://github.com/alex-chen/zenith-pos-terminal',
    branch: 'main',
    stack: TechStack.flutter,
    status: BuildStatus.succeeded,
    lastRunAgo: RelativeTime.days(1),
    buildDuration: '3m 02s',
    workflowName: 'Signed Production Build',
  ),
  RepositoryItem(
    id: 'kt-1',
    name: 'sentinel-android-core',
    repoUrl: 'https://github.com/alex-chen/sentinel-android-core',
    branch: 'main',
    stack: TechStack.kotlin,
    status: BuildStatus.succeeded,
    lastRunAgo: RelativeTime.minutes(28),
    buildDuration: '3m 41s',
    workflowName: 'Gradle Assemble Release',
  ),
  RepositoryItem(
    id: 'kt-2',
    name: 'vault-compose-wallet',
    repoUrl: 'https://github.com/alex-chen/vault-compose-wallet',
    branch: 'feature/biometrics',
    stack: TechStack.kotlin,
    status: BuildStatus.running,
    lastRunAgo: RelativeTime.minutes(1),
    buildDuration: '1m 27s',
    workflowName: 'Compose UI Verification',
  ),
  RepositoryItem(
    id: 'kt-3',
    name: 'relay-ble-daemon',
    repoUrl: 'https://github.com/alex-chen/relay-ble-daemon',
    branch: 'main',
    stack: TechStack.kotlin,
    status: BuildStatus.succeeded,
    lastRunAgo: RelativeTime.hours(5),
    buildDuration: '2m 09s',
    workflowName: 'Unit Tests & Lint Check',
  ),
  RepositoryItem(
    id: 'kt-4',
    name: 'kinetix-wear-companion',
    repoUrl: 'https://github.com/alex-chen/kinetix-wear-companion',
    branch: 'develop',
    stack: TechStack.kotlin,
    status: BuildStatus.failed,
    lastRunAgo: RelativeTime.days(1),
    buildDuration: '1m 12s',
    workflowName: 'WearOS Release Pipeline',
  ),
];
