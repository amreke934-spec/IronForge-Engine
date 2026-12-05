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
