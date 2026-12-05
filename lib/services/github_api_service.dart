import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/repository_item.dart';
import 'github_http_stub.dart'
    if (dart.library.io) 'github_http_io.dart';

class GitHubProfileSnapshot {
  const GitHubProfileSnapshot({
    required this.login,
    this.avatarUrl,
  });

  final String login;
  final String? avatarUrl;
}

class GitHubSyncedRepo {
  const GitHubSyncedRepo({
    required this.docId,
    required this.name,
    required this.fullName,
    required this.repoUrl,
    required this.branch,
    required this.stack,
    required this.workflowName,
    required this.status,
    required this.buildDuration,
  });

  final String docId;
  final String name;
  final String fullName;
  final String repoUrl;
  final String branch;
  final TechStack stack;
  final String workflowName;
  final BuildStatus status;
  final String buildDuration;
}

class GitHubArtifactInfo {
  const GitHubArtifactInfo({
    required this.id,
    required this.name,
    required this.sizeInBytes,
  });

  final int id;
  final String name;
  final int sizeInBytes;
}

class GitHubSyncedRun {
  const GitHubSyncedRun({
    required this.docId,
    required this.buildNumber,
    required this.repositoryId,
    required this.repositoryName,
    this.repoUrl,
    required this.branch,
    required this.stack,
    required this.status,
    required this.duration,
    required this.steps,
    this.githubRunId,
    this.runUrl,
    this.artifactId,
    this.artifactName,
    this.artifactSizeBytes,
  });

  final String docId;
  final int buildNumber;
  final String repositoryId;
  final String repositoryName;
  final String? repoUrl;
  final String branch;
  final TechStack stack;
  final BuildStatus status;
  final String duration;
  final List<String> steps;
  final int? githubRunId;
  final String? runUrl;
  final int? artifactId;
  final String? artifactName;
  final int? artifactSizeBytes;
}

class GitHubSyncBundle {
  const GitHubSyncBundle({
    required this.profile,
    required this.repositories,
    required this.buildLogs,
  });

  final GitHubProfileSnapshot? profile;
  final List<GitHubSyncedRepo> repositories;
  final List<GitHubSyncedRun> buildLogs;
}

class DispatchedApkBuildInfo {
  const DispatchedApkBuildInfo({
    required this.owner,
    required this.repo,
    required this.branch,
    required this.workflowName,
    required this.workflowAutoInstalled,
    required this.dispatchedAtMs,
  });

  final String owner;
  final String repo;
  final String branch;
  final String workflowName;
  final bool workflowAutoInstalled;
  final int dispatchedAtMs;
}

class PolledRunSnapshot {
  const PolledRunSnapshot({
    required this.found,
    required this.done,
    required this.status,
    required this.duration,
    required this.steps,
    this.githubRunId,
    this.runUrl,
    this.artifact,
  });

  final bool found;
  final bool done;
  final BuildStatus status;
  final String duration;
  final List<String> steps;
  final int? githubRunId;
  final String? runUrl;
  final GitHubArtifactInfo? artifact;
}

class GitHubApiException implements Exception {
  const GitHubApiException(this.code);

  final String code;

  @override
  String toString() => code;
}

class GitHubApiService {
  const GitHubApiService._();

  static const String _baseUrl = 'https://api.github.com';
  static const String _forgeWorkflowPath =
      '.github/workflows/forge-apk-build.yml';
  static final RegExp _numericUidPattern = RegExp(r'^\d+$');
  static final RegExp _ownerRepoPattern = RegExp(
    r'^https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)/?$',
  );
  static final RegExp _githubRunUrlPattern = RegExp(
    r'^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/actions/runs/[0-9]+/?$',
  );
  static final RegExp _apkArtifactNamePattern = RegExp(
    r'(apk|forge|android|release)',
    caseSensitive: false,
  );
  static final RegExp _kotlinHintPattern = RegExp(
    r'\b(kotlin|android|compose|wearos|gradle)\b',
  );

  static ({String owner, String repo})? parseGitHubOwnerRepo(String repoUrl) {
    final match = _ownerRepoPattern.firstMatch(repoUrl.trim());
    if (match == null) return null;
    return (owner: match.group(1)!, repo: match.group(2)!);
  }

  static bool isValidGitHubRunUrl(String? url) {
    if (url == null) return false;
    return url.length >= 34 &&
        url.length <= 512 &&
        _githubRunUrlPattern.hasMatch(url);
  }

  static Map<String, String> _headers(String? accessToken) {
    final headers = <String, String>{
      'Accept': 'application/vnd.github+json',
    };
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }
    return headers;
  }

  static Future<Object?> _getJson(String url, {String? accessToken}) async {
    final result = await githubHttpRequest(
      method: 'GET',
      uri: Uri.parse(url),
      headers: _headers(accessToken),
    );
    if (result == null) return null;
    if (result.statusCode < 200 || result.statusCode >= 300) {
      return null;
    }
    return jsonDecode(result.body);
  }

  static String? extractGithubNumericUid(User user) {
    for (final provider in user.providerData) {
      if (provider.providerId == 'github.com') {
        final uid = provider.uid?.trim() ?? '';
        if (_numericUidPattern.hasMatch(uid)) {
          return uid;
        }
      }
    }
    return null;
  }

  static TechStack classifyStack({
    String? language,
    List<String> topics = const <String>[],
    String name = '',
    String description = '',
  }) {
    final lang = (language ?? '').toLowerCase();
    final lowerTopics = topics.map((t) => t.toLowerCase()).toList();
    final haystack = '$name $description'.toLowerCase();

    if (lang == 'kotlin' ||
        lang == 'java' ||
        lowerTopics.any(
          (t) =>
              t == 'kotlin' ||
              t == 'android' ||
              t == 'jetpack-compose' ||
              t == 'gradle',
        ) ||
        _kotlinHintPattern.hasMatch(haystack)) {
      return TechStack.kotlin;
    }
    return TechStack.flutter;
  }

  static BuildStatus _mapRunStatus(String? status, String? conclusion) {
    if (status == 'queued' ||
        status == 'in_progress' ||
        status == 'waiting' ||
        status == 'requested' ||
        status == 'pending') {
      return BuildStatus.running;
    }
    if (conclusion == 'failure' ||
        conclusion == 'timed_out' ||
        conclusion == 'cancelled' ||
        conclusion == 'action_required' ||
        conclusion == 'startup_failure') {
      return BuildStatus.failed;
    }
    return BuildStatus.succeeded;
  }

  static String _formatRunDuration(String? startIso, String? endIso) {
    if (startIso == null || endIso == null) return '—';
    final start = DateTime.tryParse(startIso);
    final end = DateTime.tryParse(endIso);
    if (start == null || end == null || end.isBefore(start)) return '—';
    final totalSec = end.difference(start).inSeconds.clamp(1, 86400);
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  static String _formatElapsedMs(int elapsedMs) {
    final totalSec = (elapsedMs / 1000).round().clamp(1, 86400);
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  static String _clamp(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  static GitHubArtifactInfo? _pickApkArtifact(List<dynamic>? artifacts) {
    if (artifacts == null || artifacts.isEmpty) return null;
    final active = <Map<String, dynamic>>[];
    for (final raw in artifacts) {
      if (raw is Map<String, dynamic> &&
          raw['expired'] != true &&
          raw['id'] is int) {
        active.add(raw);
      }
    }
    if (active.isEmpty) return null;

    Map<String, dynamic> preferred = active.first;
    for (final candidate in active) {
      final candidateName = (candidate['name'] as String?) ?? '';
      if (_apkArtifactNamePattern.hasMatch(candidateName)) {
        preferred = candidate;
        break;
      }
    }

    final rawName = (preferred['name'] as String?)?.trim() ?? '';
    final rawSize = preferred['size_in_bytes'];
    return GitHubArtifactInfo(
      id: preferred['id'] as int,
      name: _clamp(rawName.isEmpty ? 'app-release-apk' : rawName, 120),
      sizeInBytes: rawSize is int && rawSize >= 0 ? rawSize : 0,
    );
  }

  static Future<GitHubProfileSnapshot?> fetchProfile(
    User user, {
    String? accessToken,
  }) async {
    if (accessToken != null && accessToken.isNotEmpty) {
      final decoded = await _getJson(
        '$_baseUrl/user',
        accessToken: accessToken,
      );
      if (decoded is Map<String, dynamic>) {
        final login = (decoded['login'] as String?)?.trim() ?? '';
        if (login.isNotEmpty) {
          return GitHubProfileSnapshot(
            login: login,
            avatarUrl: decoded['avatar_url'] as String?,
          );
        }
      }
    }

    final numericUid = extractGithubNumericUid(user);
    if (numericUid != null) {
      final decoded = await _getJson(
        '$_baseUrl/user/${Uri.encodeComponent(numericUid)}',
      );
      if (decoded is Map<String, dynamic>) {
        final login = (decoded['login'] as String?)?.trim() ?? '';
        if (login.isNotEmpty) {
          return GitHubProfileSnapshot(
            login: login,
            avatarUrl: decoded['avatar_url'] as String?,
          );
        }
      }
    }

    return null;
  }

  static Future<GitHubSyncBundle> fetchSyncBundle(
    User user, {
    String? accessToken,
  }) async {
    final profile = await fetchProfile(user, accessToken: accessToken);
    Object? rawRepos;

    if (accessToken != null && accessToken.isNotEmpty) {
      rawRepos = await _getJson(
        '$_baseUrl/user/repos?per_page=100&sort=updated&affiliation=owner,collaborator,organization_member',
        accessToken: accessToken,
      );
    } else if (profile != null) {
      rawRepos = await _getJson(
        '$_baseUrl/users/${Uri.encodeComponent(profile.login)}/repos?per_page=100&sort=updated&type=owner',
      );
    }

    if (rawRepos is! List<dynamic> || rawRepos.isEmpty) {
      return GitHubSyncBundle(
        profile: profile,
        repositories: const <GitHubSyncedRepo>[],
        buildLogs: const <GitHubSyncedRun>[],
      );
    }

    final validMaps = <Map<String, dynamic>>[];
    for (final item in rawRepos) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'];
      final name = (item['name'] as String?)?.trim() ?? '';
      final url = (item['html_url'] as String?)?.trim() ?? '';
      if (id is int &&
          name.isNotEmpty &&
          RepositoryItem.isValidGitHubRepoUrl(url)) {
        validMaps.add(item);
      }
    }

    final enrichedCount = validMaps.length > 12 ? 12 : validMaps.length;
    final runsByRepoId = <int, List<Map<String, dynamic>>>{};
    final artifactByRunId = <int, GitHubArtifactInfo>{};

    await Future.wait(
      validMaps.take(enrichedCount).map((repoMap) async {
        final fullName = (repoMap['full_name'] as String?)?.trim() ?? '';
        final repoId = repoMap['id'] as int;
        if (fullName.isEmpty) return;
        try {
          final runsDecoded = await _getJson(
            '$_baseUrl/repos/$fullName/actions/runs?per_page=3',
            accessToken: accessToken,
          );
          if (runsDecoded is Map<String, dynamic>) {
            final rawList = runsDecoded['workflow_runs'];
            if (rawList is List<dynamic> && rawList.isNotEmpty) {
              final typedRuns =
                  rawList.whereType<Map<String, dynamic>>().toList();
              runsByRepoId[repoId] = typedRuns;

              Map<String, dynamic>? latestSuccess;
              for (final r in typedRuns) {
                if (r['status'] == 'completed' &&
                    r['conclusion'] == 'success' &&
                    r['id'] is int) {
                  latestSuccess = r;
                  break;
                }
              }
              if (latestSuccess != null) {
                final successId = latestSuccess['id'] as int;
                final artifactsDecoded = await _getJson(
                  '$_baseUrl/repos/$fullName/actions/runs/$successId/artifacts?per_page=5',
                  accessToken: accessToken,
                );
                if (artifactsDecoded is Map<String, dynamic>) {
                  final picked = _pickApkArtifact(
                    artifactsDecoded['artifacts'] as List<dynamic>?,
                  );
                  if (picked != null) {
                    artifactByRunId[successId] = picked;
                  }
                }
              }
            }
          }
        } catch (_) {
          // Ignore per-repo workflow fetch errors cleanly.
        }
      }),
    );

    final repos = <GitHubSyncedRepo>[];
    final logs = <GitHubSyncedRun>[];

    for (final repoMap in validMaps) {
      final repoId = repoMap['id'] as int;
      final docId = 'gh_$repoId';
      final rawName = (repoMap['name'] as String?)?.trim() ?? 'repository';
      final name = _clamp(rawName, 120);
      final fullName = (repoMap['full_name'] as String?)?.trim() ?? name;
      final repoUrl = (repoMap['html_url'] as String).trim();
      final rawBranch = (repoMap['default_branch'] as String?)?.trim() ?? 'main';
      final branch = rawBranch.isEmpty ? 'main' : _clamp(rawBranch, 100);
      final language = repoMap['language'] as String?;
      final rawTopics = repoMap['topics'];
      final topics = rawTopics is List<dynamic>
          ? rawTopics.whereType<String>().toList()
          : const <String>[];
      final description = (repoMap['description'] as String?) ?? '';
      final isPrivate = repoMap['private'] == true;
      final stack = classifyStack(
        language: language,
        topics: topics,
        name: name,
        description: description,
      );

      final runs = runsByRepoId[repoId] ?? const <Map<String, dynamic>>[];
      final latestRun = runs.isNotEmpty ? runs.first : null;
      final fallbackWorkflow = language != null && language.isNotEmpty
          ? '$language · GitHub Actions'
          : (isPrivate ? 'Private Repository' : 'GitHub Actions APK');

      final latestName = (latestRun?['name'] as String?)?.trim() ?? '';
      final workflowName = _clamp(
        latestName.isNotEmpty ? latestName : fallbackWorkflow,
        120,
      );
      final status = latestRun != null
          ? _mapRunStatus(
              latestRun['status'] as String?,
              latestRun['conclusion'] as String?,
            )
          : BuildStatus.succeeded;
      final duration = latestRun != null
          ? _formatRunDuration(
              latestRun['run_started_at'] as String?,
              latestRun['updated_at'] as String?,
            )
          : '—';

      repos.add(
        GitHubSyncedRepo(
          docId: docId,
          name: name,
          fullName: fullName,
          repoUrl: repoUrl,
          branch: branch,
          stack: stack,
          workflowName:
              workflowName.isEmpty ? 'GitHub Actions APK' : workflowName,
          status: status,
          buildDuration: duration,
        ),
      );

      for (final run in runs) {
        final runId = run['id'];
        if (runId is! int) continue;
        final rawRunNumber = run['run_number'];
        final runNumber = rawRunNumber is int && rawRunNumber >= 1
            ? rawRunNumber
            : 1;
        final runBranchRaw = (run['head_branch'] as String?)?.trim() ?? '';
        final runBranch =
            runBranchRaw.isEmpty ? branch : _clamp(runBranchRaw, 100);
        final runTitle = (run['name'] as String?)?.trim() ?? workflowName;
        final headCommit = run['head_commit'];
        final commitMessage = headCommit is Map<String, dynamic>
            ? ((headCommit['message'] as String?)?.split('\n').first.trim() ??
                '')
            : '';
        final headSha = (run['head_sha'] as String?) ?? '';
        final commitLabel = commitMessage.isNotEmpty
            ? commitMessage
            : (headSha.length >= 7 ? headSha.substring(0, 7) : 'HEAD');
        final statusLabel = (run['conclusion'] as String?) ??
            (run['status'] as String?) ??
            'completed';
        final artifact = artifactByRunId[runId];
        final rawRunUrl = run['html_url'] as String?;
        final steps = <String>[
          _clamp('Workflow: $runTitle (#$runNumber)', 200),
          _clamp('Branch: $runBranch', 200),
          _clamp('Commit: $commitLabel', 200),
          _clamp('Status: $statusLabel', 200),
        ];
        if (artifact != null) {
          steps.add(_clamp('APK Artifact: ${artifact.name}', 200));
        }

        logs.add(
          GitHubSyncedRun(
            docId: 'gh_run_$runId',
            buildNumber: runNumber,
            repositoryId: docId,
            repositoryName: name,
            repoUrl: repoUrl,
            branch: runBranch,
            stack: stack,
            status: _mapRunStatus(
              run['status'] as String?,
              run['conclusion'] as String?,
            ),
            duration: _formatRunDuration(
              run['run_started_at'] as String?,
              run['updated_at'] as String?,
            ),
            steps: steps,
            githubRunId: runId,
            runUrl: isValidGitHubRunUrl(rawRunUrl) ? rawRunUrl : null,
            artifactId: artifact?.id,
            artifactName: artifact?.name,
            artifactSizeBytes: artifact?.sizeInBytes,
          ),
        );
      }
    }

    return GitHubSyncBundle(
      profile: profile,
      repositories: repos,
      buildLogs: logs,
    );
  }

  static String _buildOptimizedApkWorkflowYaml(TechStack stack) {
    if (stack == TechStack.flutter) {
      return r'''name: Build Android APK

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
  group: ${{ github.workflow }}-${{ github.ref }}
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
          if [ "${{ inputs.build_mode }}" = "debug" ]; then
            flutter build apk --debug
          else
            flutter build apk --release
          fi

      - name: Collect APK artifact
        shell: bash
        run: |
          mkdir -p apk-output
          find build/app/outputs -type f -name "*.apk" -exec cp {} apk-output/ \;
          ls -lh apk-output

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: forge-command-apk
          path: apk-output/*.apk
          if-no-files-found: error
          retention-days: 14
''';
    }

    return r'''name: Build Android APK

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
  group: ${{ github.workflow }}-${{ github.ref }}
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
          if [ "${{ inputs.build_mode }}" = "debug" ]; then
            $GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
          else
            $GRADLE_CMD assembleRelease --no-daemon --parallel --build-cache || $GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
          fi

      - name: Collect APK artifact
        shell: bash
        run: |
          mkdir -p apk-output
          find . -path "./apk-output" -prune -o -type f -name "*.apk" -exec cp {} apk-output/ \;
          ls -lh apk-output

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: forge-command-apk
          path: apk-output/*.apk
          if-no-files-found: error
          retention-days: 14
''';
  }

  static String _readGitHubErrorMessage(String body) {
    if (body.isEmpty) return '';
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'];
        if (msg is String) return msg;
      }
    } catch (_) {
      // Ignore malformed JSON body.
    }
    return '';
  }

  static Future<void> _commitForgeApkWorkflow({
    required String owner,
    required String repo,
    required String branch,
    required TechStack stack,
    required String accessToken,
    bool omitBranchOnEmptyRepo = false,
  }) async {
    final contentUrl =
        '$_baseUrl/repos/$owner/$repo/contents/$_forgeWorkflowPath';
    final yaml = _buildOptimizedApkWorkflowYaml(stack);
    final encodedContent = base64Encode(utf8.encode(yaml));

    Future<String?> fetchExistingSha() async {
      final refQuery = omitBranchOnEmptyRepo
          ? ''
          : '?ref=${Uri.encodeComponent(branch)}';
      final existingRes = await githubHttpRequest(
        method: 'GET',
        uri: Uri.parse('$contentUrl$refQuery'),
        headers: _headers(accessToken),
      );
      if (existingRes != null && existingRes.statusCode == 401) {
        throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
      }
      if (existingRes != null &&
          existingRes.statusCode >= 200 &&
          existingRes.statusCode < 300) {
        final decoded = jsonDecode(existingRes.body);
        if (decoded is Map<String, dynamic>) {
          return decoded['sha'] as String?;
        }
      }
      return null;
    }

    var existingSha = await fetchExistingSha();

    for (var attempt = 0; attempt < 2; attempt++) {
      final payload = <String, dynamic>{
        'message':
            'chore(ci): configure optimized GitHub Actions APK build workflow',
        'content': encodedContent,
      };
      if (!omitBranchOnEmptyRepo) {
        payload['branch'] = branch;
      }
      if (existingSha != null && existingSha.isNotEmpty) {
        payload['sha'] = existingSha;
      }

      final putRes = await githubHttpRequest(
        method: 'PUT',
        uri: Uri.parse(contentUrl),
        headers: _headers(accessToken),
        jsonBody: payload,
      );

      if (putRes != null &&
          putRes.statusCode >= 200 &&
          putRes.statusCode < 300) {
        return;
      }

      final code = putRes?.statusCode ?? 0;
      if (code == 401) {
        throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
      }

      final errMsg = _readGitHubErrorMessage(putRes?.body ?? '');
      if ((code == 409 || code == 422) && attempt == 0) {
        final refreshedSha = await fetchExistingSha();
        if (refreshedSha != null && refreshedSha != existingSha) {
          existingSha = refreshedSha;
          continue;
        }
      }

      final lowerMsg = errMsg.toLowerCase();
      if (lowerMsg.contains('workflow') && lowerMsg.contains('scope')) {
        throw const GitHubApiException('GITHUB_WORKFLOW_SCOPE_REQUIRED');
      }
      if (lowerMsg.contains('disabled') &&
          (lowerMsg.contains('actions') || lowerMsg.contains('workflow'))) {
        throw const GitHubApiException('GITHUB_ACTIONS_DISABLED');
      }

      if (code == 403 || code == 404) {
        throw const GitHubApiException('GITHUB_WORKFLOW_PERMISSION_DENIED');
      }
      throw GitHubApiException('GITHUB_WORKFLOW_SETUP_$code');
    }
  }

  static Future<({bool ok, int statusCode, String errorMessage})>
      _postWorkflowDispatch({
    required String owner,
    required String repo,
    required Object workflowIdOrFile,
    required String branch,
    required String accessToken,
    Map<String, String>? inputs,
  }) async {
    final body = <String, dynamic>{'ref': branch};
    if (inputs != null) {
      body['inputs'] = inputs;
    }
    final res = await githubHttpRequest(
      method: 'POST',
      uri: Uri.parse(
        '$_baseUrl/repos/$owner/$repo/actions/workflows/$workflowIdOrFile/dispatches',
      ),
      headers: _headers(accessToken),
      jsonBody: body,
    );
    final status = res?.statusCode ?? 0;
    final ok = status >= 200 && status < 300;
    final errorMessage = ok ? '' : _readGitHubErrorMessage(res?.body ?? '');
    return (ok: ok, statusCode: status, errorMessage: errorMessage);
  }

  static int _scoreWorkflowForApk(Map<String, dynamic> wf) {
    final path = ((wf['path'] as String?) ?? '').toLowerCase();
    final name = ((wf['name'] as String?) ?? '').toLowerCase();
    if (path.endsWith('/forge-apk-build.yml')) return 100;
    var score = 0;
    if (path.contains('apk') || name.contains('apk')) score += 40;
    if (path.contains('android') || name.contains('android')) score += 25;
    if (path.contains('release') || name.contains('release')) score += 15;
    if (path.contains('build') || name.contains('build')) score += 10;
    return score;
  }

  static Future<DispatchedApkBuildInfo> dispatchApkBuildWorkflow({
    required String repoUrl,
    required String branch,
    required TechStack stack,
    required String? accessToken,
  }) async {
    if (accessToken == null || accessToken.isEmpty) {
      throw const GitHubApiException('GITHUB_TOKEN_REQUIRED');
    }

    final parsed = parseGitHubOwnerRepo(repoUrl);
    if (parsed == null) {
      throw const GitHubApiException('INVALID_GITHUB_URL');
    }

    final owner = parsed.owner;
    final repo = parsed.repo;
    final dispatchedAtMs = DateTime.now().millisecondsSinceEpoch;

    final workflowsRes = await githubHttpRequest(
      method: 'GET',
      uri: Uri.parse('$_baseUrl/repos/$owner/$repo/actions/workflows'),
      headers: _headers(accessToken),
    );
    if (workflowsRes != null && workflowsRes.statusCode == 401) {
      throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
    }
    if (workflowsRes != null && workflowsRes.statusCode == 403) {
      final errMsg = _readGitHubErrorMessage(workflowsRes.body).toLowerCase();
      if (errMsg.contains('actions') && errMsg.contains('disabled')) {
        throw const GitHubApiException('GITHUB_ACTIONS_DISABLED');
      }
      throw const GitHubApiException('GITHUB_WORKFLOW_PERMISSION_DENIED');
    }

    var workflows = <Map<String, dynamic>>[];
    if (workflowsRes != null &&
        workflowsRes.statusCode >= 200 &&
        workflowsRes.statusCode < 300) {
      final decoded = jsonDecode(workflowsRes.body);
      if (decoded is Map<String, dynamic>) {
        final rawList = decoded['workflows'];
        if (rawList is List<dynamic>) {
          workflows = rawList
              .whereType<Map<String, dynamic>>()
              .where((w) => w['state'] == 'active' && w['id'] is int)
              .toList();
        }
      }
    }

    workflows.sort(
      (a, b) => _scoreWorkflowForApk(b).compareTo(_scoreWorkflowForApk(a)),
    );

    for (final wf in workflows) {
      final wfId = wf['id'] as int;
      final path = (wf['path'] as String?) ?? '';
      final isForge = path.endsWith('/forge-apk-build.yml');
      final attempt = await _postWorkflowDispatch(
        owner: owner,
        repo: repo,
        workflowIdOrFile: wfId,
        branch: branch,
        accessToken: accessToken,
        inputs: isForge ? const <String, String>{'build_mode': 'release'} : null,
      );
      if (attempt.ok) {
        final rawName = (wf['name'] as String?)?.trim() ?? '';
        return DispatchedApkBuildInfo(
          owner: owner,
          repo: repo,
          branch: branch,
          workflowName: _clamp(
            rawName.isEmpty ? 'Build Android APK' : rawName,
            120,
          ),
          workflowAutoInstalled: false,
          dispatchedAtMs: dispatchedAtMs,
        );
      }
      if (attempt.statusCode == 401) {
        throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
      }
      if (attempt.statusCode == 403) {
        final lower = attempt.errorMessage.toLowerCase();
        if (lower.contains('workflow')) {
          throw const GitHubApiException('GITHUB_WORKFLOW_SCOPE_REQUIRED');
        }
        if (lower.contains('actions') && lower.contains('disabled')) {
          throw const GitHubApiException('GITHUB_ACTIONS_DISABLED');
        }
        throw const GitHubApiException('GITHUB_WORKFLOW_PERMISSION_DENIED');
      }
    }

    var resolvedBranch = branch;
    var isEmptyRepo = false;

    final repoMetaRes = await githubHttpRequest(
      method: 'GET',
      uri: Uri.parse('$_baseUrl/repos/$owner/$repo'),
      headers: _headers(accessToken),
    );
    if (repoMetaRes != null && repoMetaRes.statusCode == 401) {
      throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
    }
    if (repoMetaRes != null &&
        repoMetaRes.statusCode >= 200 &&
        repoMetaRes.statusCode < 300) {
      final decoded = jsonDecode(repoMetaRes.body);
      if (decoded is Map<String, dynamic>) {
        final archived = decoded['archived'] == true;
        final perms = decoded['permissions'];
        if (archived ||
            (perms is Map<String, dynamic> &&
                perms['push'] == false &&
                perms['maintain'] != true &&
                perms['admin'] != true)) {
          throw const GitHubApiException('GITHUB_WORKFLOW_PERMISSION_DENIED');
        }
        final defaultBranch = (decoded['default_branch'] as String?)?.trim();
        final branchCheckRes = await githubHttpRequest(
          method: 'GET',
          uri: Uri.parse(
            '$_baseUrl/repos/$owner/$repo/branches/${Uri.encodeComponent(resolvedBranch)}',
          ),
          headers: _headers(accessToken),
        );
        if (branchCheckRes != null && branchCheckRes.statusCode == 404) {
          final branchesListRes = await githubHttpRequest(
            method: 'GET',
            uri: Uri.parse('$_baseUrl/repos/$owner/$repo/branches?per_page=1'),
            headers: _headers(accessToken),
          );
          if (branchesListRes != null &&
              branchesListRes.statusCode >= 200 &&
              branchesListRes.statusCode < 300) {
            final branchesDecoded = jsonDecode(branchesListRes.body);
            if (branchesDecoded is List<dynamic>) {
              if (branchesDecoded.isEmpty) {
                isEmptyRepo = true;
              } else if (defaultBranch != null && defaultBranch.isNotEmpty) {
                resolvedBranch = defaultBranch;
              } else {
                final first = branchesDecoded.first;
                if (first is Map<String, dynamic> &&
                    first['name'] is String &&
                    (first['name'] as String).trim().isNotEmpty) {
                  resolvedBranch = (first['name'] as String).trim();
                }
              }
            }
          } else if (defaultBranch != null && defaultBranch.isNotEmpty) {
            resolvedBranch = defaultBranch;
          }
        }
      }
    }

    // Auto-install optimized cached APK workflow and dispatch it.
    await _commitForgeApkWorkflow(
      owner: owner,
      repo: repo,
      branch: resolvedBranch,
      stack: stack,
      accessToken: accessToken,
      omitBranchOnEmptyRepo: isEmptyRepo,
    );

    for (var attemptIdx = 0; attemptIdx < 6; attemptIdx++) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final dispatchRes = await _postWorkflowDispatch(
        owner: owner,
        repo: repo,
        workflowIdOrFile: 'forge-apk-build.yml',
        branch: resolvedBranch,
        accessToken: accessToken,
        inputs: const <String, String>{'build_mode': 'release'},
      );
      if (dispatchRes.ok) {
        return DispatchedApkBuildInfo(
          owner: owner,
          repo: repo,
          branch: resolvedBranch,
          workflowName: 'Build Android APK',
          workflowAutoInstalled: true,
          dispatchedAtMs: dispatchedAtMs,
        );
      }
      if (dispatchRes.statusCode == 401) {
        throw const GitHubApiException('GITHUB_TOKEN_EXPIRED');
      }
      if (dispatchRes.statusCode == 403) {
        final lower = dispatchRes.errorMessage.toLowerCase();
        if (lower.contains('workflow')) {
          throw const GitHubApiException('GITHUB_WORKFLOW_SCOPE_REQUIRED');
        }
        if (lower.contains('actions') && lower.contains('disabled')) {
          throw const GitHubApiException('GITHUB_ACTIONS_DISABLED');
        }
        throw const GitHubApiException('GITHUB_WORKFLOW_PERMISSION_DENIED');
      }
    }

    throw const GitHubApiException('GITHUB_DISPATCH_FAILED');
  }

  static Future<PolledRunSnapshot> pollGitHubWorkflowRun({
    required String owner,
    required String repo,
    required String branch,
    required String workflowName,
    required int dispatchedAtMs,
    int? knownRunId,
    required String accessToken,
  }) async {
    Map<String, dynamic>? run;

    if (knownRunId != null) {
      final decoded = await _getJson(
        '$_baseUrl/repos/$owner/$repo/actions/runs/$knownRunId',
        accessToken: accessToken,
      );
      if (decoded is Map<String, dynamic>) {
        run = decoded;
      }
    } else {
      final decoded = await _getJson(
        '$_baseUrl/repos/$owner/$repo/actions/runs?branch=${Uri.encodeComponent(branch)}&event=workflow_dispatch&per_page=6',
        accessToken: accessToken,
      );
      if (decoded is Map<String, dynamic>) {
        final rawList = decoded['workflow_runs'];
        if (rawList is List<dynamic> && rawList.isNotEmpty) {
          final candidates =
              rawList.whereType<Map<String, dynamic>>().toList();
          for (final candidate in candidates) {
            final createdStr = candidate['created_at'] as String?;
            final createdMs = createdStr != null
                ? (DateTime.tryParse(createdStr)?.millisecondsSinceEpoch ?? 0)
                : 0;
            if (createdMs >= dispatchedAtMs - 20000) {
              run = candidate;
              break;
            }
          }
          run ??= candidates.isNotEmpty ? candidates.first : null;
        }
      }
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (run == null || run['id'] is! int) {
      return PolledRunSnapshot(
        found: false,
        done: false,
        status: BuildStatus.running,
        duration: _formatElapsedMs(nowMs - dispatchedAtMs),
        steps: <String>[
          _clamp('Workflow: $workflowName', 200),
          _clamp('Branch: $branch', 200),
          'Waiting for GitHub Actions runner queue…',
        ],
      );
    }

    final runId = run['id'] as int;
    final runNum = run['run_number'] is int ? run['run_number'] as int : 1;
    final runTitle = (run['name'] as String?)?.trim() ?? '';

    final jobsDecoded = await _getJson(
      '$_baseUrl/repos/$owner/$repo/actions/runs/$runId/jobs?per_page=10',
      accessToken: accessToken,
    );

    final steps = <String>[
      _clamp(
        'Workflow: ${runTitle.isNotEmpty ? runTitle : workflowName} (#$runNum)',
        200,
      ),
    ];

    List<dynamic>? jobSteps;
    if (jobsDecoded is Map<String, dynamic>) {
      final rawJobs = jobsDecoded['jobs'];
      if (rawJobs is List<dynamic> && rawJobs.isNotEmpty) {
        final primaryJob = rawJobs.first;
        if (primaryJob is Map<String, dynamic>) {
          final rawSteps = primaryJob['steps'];
          if (rawSteps is List<dynamic>) {
            jobSteps = rawSteps;
          }
        }
      }
    }

    if (jobSteps != null && jobSteps.isNotEmpty) {
      for (final rawStep in jobSteps.take(15)) {
        if (rawStep is! Map<String, dynamic>) continue;
        final conclusion = rawStep['conclusion'] as String?;
        final stepStatus = rawStep['status'] as String?;
        final stepName = (rawStep['name'] as String?)?.trim() ?? '';
        if (stepName.isEmpty) continue;
        final symbol = conclusion == 'success'
            ? '✓'
            : conclusion == 'failure'
                ? '✕'
                : stepStatus == 'in_progress'
                    ? '⟳'
                    : '○';
        steps.add(_clamp('$symbol $stepName', 200));
      }
    } else {
      steps.add('Status: ${(run['status'] as String?) ?? 'queued'}');
    }

    final rawStatus = run['status'] as String?;
    final rawConclusion = run['conclusion'] as String?;
    final status = _mapRunStatus(rawStatus, rawConclusion);
    final done = rawStatus == 'completed';

    final startedIso =
        (run['run_started_at'] as String?) ?? (run['created_at'] as String?);
    final startedMs = startedIso != null
        ? (DateTime.tryParse(startedIso)?.millisecondsSinceEpoch ??
            dispatchedAtMs)
        : dispatchedAtMs;

    final duration = done
        ? _formatRunDuration(startedIso, run['updated_at'] as String?)
        : _formatElapsedMs(nowMs - startedMs);

    GitHubArtifactInfo? artifact;
    if (done && status == BuildStatus.succeeded) {
      final artifactsDecoded = await _getJson(
        '$_baseUrl/repos/$owner/$repo/actions/runs/$runId/artifacts?per_page=10',
        accessToken: accessToken,
      );
      if (artifactsDecoded is Map<String, dynamic>) {
        artifact = _pickApkArtifact(
          artifactsDecoded['artifacts'] as List<dynamic>?,
        );
        if (artifact != null) {
          steps.add(_clamp('APK Ready: ${artifact.name}', 200));
        }
      }
    }

    final rawRunUrl = run['html_url'] as String?;
    return PolledRunSnapshot(
      found: true,
      done: done,
      status: status,
      duration: duration,
      steps: steps.take(20).toList(growable: false),
      githubRunId: runId,
      runUrl: isValidGitHubRunUrl(rawRunUrl) ? rawRunUrl : null,
      artifact: artifact,
    );
  }

  static Future<bool> dispatchWorkflowIfAvailable({
    required String repoUrl,
    required String branch,
    required String? accessToken,
    TechStack stack = TechStack.flutter,
  }) async {
    try {
      await dispatchApkBuildWorkflow(
        repoUrl: repoUrl,
        branch: branch,
        stack: stack,
        accessToken: accessToken,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
