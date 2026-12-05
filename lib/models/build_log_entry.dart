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
    this.repoUrl,
    this.githubRunId,
    this.runUrl,
    this.artifactId,
    this.artifactName,
    this.artifactSizeBytes,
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
  final String? repoUrl;
  final int? githubRunId;
  final String? runUrl;
  final int? artifactId;
  final String? artifactName;
  final int? artifactSizeBytes;

  BuildLogEntry copyWith({
    BuildStatus? status,
    String? duration,
    List<String>? steps,
    String? repoUrl,
    int? githubRunId,
    String? runUrl,
    int? artifactId,
    String? artifactName,
    int? artifactSizeBytes,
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
      repoUrl: repoUrl ?? this.repoUrl,
      githubRunId: githubRunId ?? this.githubRunId,
      runUrl: runUrl ?? this.runUrl,
      artifactId: artifactId ?? this.artifactId,
      artifactName: artifactName ?? this.artifactName,
      artifactSizeBytes: artifactSizeBytes ?? this.artifactSizeBytes,
    );
  }
}
