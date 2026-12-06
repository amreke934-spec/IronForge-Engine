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
    this.failedStep,
    this.githubRunId,
    this.runUrl,
    this.artifact,
  });

  final bool found;
  final bool done;
  final BuildStatus status;
  final String duration;
  final List<String> steps;
  final String? failedStep;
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
  static const String _forgeWorkflowMarker = '# forge-command-workflow: v6';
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
    final isFlutter = stack == TechStack.flutter;
    final detectTargetCmd = isFlutter
        ? r'''TARGET_FILE="$(find . -maxdepth 4 -name 'pubspec.yaml' -not -path '*/.*' -not -path './node_modules/*' | awk '{print length, $0}' | sort -n | head -n 1 | cut -d' ' -f2-)"'''
        : r'''TARGET_FILE="$(find . -maxdepth 4 \( -name 'gradlew' -o -name 'build.gradle' -o -name 'build.gradle.kts' \) -not -path '*/.*' -not -path './node_modules/*' | awk '{print length, $0}' | sort -n | head -n 1 | cut -d' ' -f2-)"''';
    final nodeGuardCmd = isFlutter
        ? r'''grep -qE '"(react-native|expo|@capacitor/|cordova|@ionic/|build:android)"' "$PKG_PATH"'''
        : 'true';

    final stackBuildSection = isFlutter
        ? r'''      - name: Set up Flutter SDK (cached)
        uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Resolve Flutter packages with auto-retry & conflict solver
        shell: bash
        run: |
          set -o pipefail
          cd "$PROJECT_DIR"
          PUB_TMP="$RUNNER_TEMP/pub-get.log"
          for attempt in 1 2 3; do
            echo "flutter pub get attempt $attempt/3..." | tee -a "$BUILD_LOG"
            if flutter pub get 2>&1 | tee "$PUB_TMP" | tee -a "$BUILD_LOG"; then
              if [ -f "l10n.yaml" ]; then
                flutter gen-l10n 2>&1 | tee -a "$BUILD_LOG" || true
              fi
              exit 0
            fi
            if grep -qiE "flutter_localizations.*intl|intl.*flutter_localizations|version solving failed" "$PUB_TMP"; then
              PINNED_INTL="$(grep -oE "depends on intl [0-9]+\.[0-9]+\.[0-9]+" "$PUB_TMP" | head -n 1 | awk '{print $4}')"
              if [ -n "$PINNED_INTL" ] && [ -f "pubspec.yaml" ]; then
                echo "::warning::Detected intl/flutter_localizations conflict — updating pubspec.yaml intl -> ^${PINNED_INTL}." | tee -a "$BUILD_LOG"
                sed -i -E "s/^([[:space:]]*intl:[[:space:]]*).*/\1^${PINNED_INTL}/" pubspec.yaml || true
              elif [ -f "pubspec.yaml" ] && grep -qE "^[[:space:]]*intl:" pubspec.yaml; then
                echo "::warning::Detected intl version conflict — updating pubspec.yaml intl -> any." | tee -a "$BUILD_LOG"
                sed -i -E "s/^([[:space:]]*intl:[[:space:]]*).*/\1any/" pubspec.yaml || true
              fi
              rm -f pubspec.lock
              if [ "$attempt" -ge 2 ]; then
                flutter pub upgrade --major-versions 2>&1 | tee -a "$BUILD_LOG" || true
              else
                flutter pub upgrade 2>&1 | tee -a "$BUILD_LOG" || true
              fi
            else
              echo "::warning::flutter pub get attempt $attempt failed; cleaning workspace & repairing pub cache..." | tee -a "$BUILD_LOG"
              flutter clean 2>&1 | tee -a "$BUILD_LOG" || true
              flutter pub cache repair 2>&1 | tee -a "$BUILD_LOG" || true
            fi
            sleep $((attempt * 5))
          done
          echo "::error::Failed to resolve Flutter packages after 3 attempts." | tee -a "$BUILD_LOG"
          exit 1

      - name: Build Android APK with auto-retry & recovery
        shell: bash
        run: |
          set -o pipefail
          cd "$PROJECT_DIR"
          BUILD_FLAG="--release"
          if [ "${{ inputs.build_mode }}" = "debug" ]; then
            BUILD_FLAG="--debug"
          fi
          APK_TMP="$RUNNER_TEMP/flutter-build.log"
          for attempt in 1 2 3; do
            ACTIVE_FLAG="$BUILD_FLAG"
            if [ "$attempt" -eq 3 ] && [ "$BUILD_FLAG" = "--release" ]; then
              echo "::warning::Release build failed twice; trying --debug fallback so an installable APK is produced." | tee -a "$BUILD_LOG"
              ACTIVE_FLAG="--debug"
            fi
            echo "Flutter APK build ($ACTIVE_FLAG) attempt $attempt/3..." | tee -a "$BUILD_LOG"
            if flutter build apk $ACTIVE_FLAG 2>&1 | tee "$APK_TMP" | tee -a "$BUILD_LOG"; then
              exit 0
            fi
            if grep -qiE "lower than Flutter's minimum supported version of" "$APK_TMP"; then
              REQ_GRADLE="$(grep -oE "minimum supported version of [0-9]+\.[0-9]+(\.[0-9]+)?" "$APK_TMP" | head -n 1 | awk '{print $5}')"
              REQ_GRADLE="${REQ_GRADLE:-9.3.1}"
              WRAPPER_FILE="android/gradle/wrapper/gradle-wrapper.properties"
              if [ -f "$WRAPPER_FILE" ]; then
                echo "::warning::Auto-upgrading Gradle wrapper to ${REQ_GRADLE}..." | tee -a "$BUILD_LOG"
                sed -i -E "s#(distributionUrl=.*gradle-)[0-9]+\.[0-9]+(\.[0-9]+)?(-(all|bin)\.zip)#\1${REQ_GRADLE}\3#" "$WRAPPER_FILE" || true
              fi
            fi
            echo "::warning::Flutter build attempt $attempt failed; running flutter clean && flutter pub get before retry..." | tee -a "$BUILD_LOG"
            flutter clean 2>&1 | tee -a "$BUILD_LOG" || true
            flutter pub get 2>&1 | tee -a "$BUILD_LOG" || true
            sleep $((attempt * 5))
          done
          echo "::error::Flutter APK build failed after 3 attempts." | tee -a "$BUILD_LOG"
          exit 1'''
        : r'''      - name: Build Android Gradle APK with auto-retry & recovery
        shell: bash
        run: |
          set -o pipefail
          cd "$PROJECT_DIR"
          if [ -f "./gradlew" ]; then
            chmod +x ./gradlew
            GRADLE_CMD="./gradlew"
          else
            GRADLE_CMD="gradle"
          fi

          run_gradle_build() {
            if [ "${{ inputs.build_mode }}" = "debug" ]; then
              $GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
            else
              $GRADLE_CMD assembleRelease --no-daemon --parallel --build-cache || $GRADLE_CMD assembleDebug --no-daemon --parallel --build-cache
            fi
          }

          for attempt in 1 2 3; do
            echo "Gradle APK build attempt $attempt/3..." | tee -a "$BUILD_LOG"
            if run_gradle_build 2>&1 | tee -a "$BUILD_LOG"; then
              exit 0
            fi
            echo "::warning::Gradle build attempt $attempt failed; cleaning build & refreshing dependencies..." | tee -a "$BUILD_LOG"
            $GRADLE_CMD clean --no-daemon 2>&1 | tee -a "$BUILD_LOG" || true
            sleep $((attempt * 5))
          done
          echo "::error::Gradle APK build failed after 3 attempts." | tee -a "$BUILD_LOG"
          exit 1''';

    return '''$_forgeWorkflowMarker
name: Build Android APK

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

permissions:
  contents: write
  actions: read

concurrency:
  group: \${{ github.workflow }}-\${{ github.ref }}
  cancel-in-progress: true

jobs:
  build_apk:
    name: Assemble Android APK
    runs-on: ubuntu-latest
    timeout-minutes: 25

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 1
          token: \${{ secrets.GH_PAT || github.token }}

      - name: Pre-flight environment & secrets check
        shell: bash
        env:
          FIREBASE_API_KEY_SET: \${{ secrets.FIREBASE_API_KEY != '' || vars.FIREBASE_API_KEY != '' }}
          GH_PAT_SET: \${{ secrets.GH_PAT != '' }}
          DISABLE_HMR_VAL: \${{ vars.DISABLE_HMR }}
        run: |
          echo "=== Pre-flight Environment & Secrets Check ==="
          if [ "\$FIREBASE_API_KEY_SET" != "true" ]; then
            echo "::warning::Missing variable/secret: FIREBASE_API_KEY — falling back to bundled Firebase config if available."
          else
            echo "✓ FIREBASE_API_KEY is configured."
          fi
          if [ -z "\$DISABLE_HMR_VAL" ]; then
            echo "::warning::Missing variable: DISABLE_HMR — defaulting DISABLE_HMR=true for CI build."
            echo "DISABLE_HMR=true" >> "\$GITHUB_ENV"
          else
            echo "DISABLE_HMR=\$DISABLE_HMR_VAL" >> "\$GITHUB_ENV"
            echo "✓ DISABLE_HMR=\$DISABLE_HMR_VAL is configured."
          fi
          if [ "\$GH_PAT_SET" != "true" ]; then
            echo "::warning::Missing secret: GH_PAT — checkout used default GITHUB_TOKEN fallback."
          else
            echo "✓ GH_PAT secret is configured."
          fi

      - name: Detect dynamic project paths
        id: paths
        shell: bash
        run: |
          $detectTargetCmd
          GRADLEW_PATH="\$(find . -maxdepth 4 -name 'gradlew' -not -path '*/.*' -not -path './node_modules/*' | awk '{print length, \$0}' | sort -n | head -n 1 | cut -d' ' -f2-)"
          PKG_PATH="\$(find . -maxdepth 4 -name 'package.json' -not -path '*/.*' -not -path './node_modules/*' | awk '{print length, \$0}' | sort -n | head -n 1 | cut -d' ' -f2-)"
          if [ -n "\$TARGET_FILE" ]; then
            PROJECT_DIR="\$(cd "\$(dirname "\$TARGET_FILE")" && pwd)"
          else
            FALLBACK_TARGET="\$(find . -maxdepth 4 \\( -name 'pubspec.yaml' -o -name 'build.gradle' -o -name 'build.gradle.kts' \\) -not -path '*/.*' -not -path './node_modules/*' | awk '{print length, \$0}' | sort -n | head -n 1 | cut -d' ' -f2-)"
            if [ -z "\$FALLBACK_TARGET" ]; then
              echo "::error::No Flutter (pubspec.yaml) or Android Gradle (gradlew / build.gradle) project found in repository."
              exit 1
            fi
            PROJECT_DIR="\$(cd "\$(dirname "\$FALLBACK_TARGET")" && pwd)"
          fi
          WRAPPER_JAR_PATH="\$(find . -maxdepth 5 -name 'gradle-wrapper.jar' -not -path '*/.*' -not -path './node_modules/*' | head -n 1)"
          if [ -n "\$GRADLEW_PATH" ] && [ -n "\$WRAPPER_JAR_PATH" ]; then
            echo "has_gradlew=true" >> "\$GITHUB_OUTPUT"
          else
            echo "has_gradlew=false" >> "\$GITHUB_OUTPUT"
          fi
          HAS_MOBILE_NODE="false"
          if [ -n "\$PKG_PATH" ]; then
            if $nodeGuardCmd; then
              HAS_MOBILE_NODE="true"
              echo "NODE_DIR=\$(cd "\$(dirname "\$PKG_PATH")" && pwd)" >> "\$GITHUB_ENV"
            fi
          fi
          echo "has_node=\$HAS_MOBILE_NODE" >> "\$GITHUB_OUTPUT"
          echo "PROJECT_DIR=\$PROJECT_DIR" >> "\$GITHUB_ENV"
          echo "BUILD_LOG=\$RUNNER_TEMP/forge-build.log" >> "\$GITHUB_ENV"
          echo "Resolved PROJECT_DIR=\$PROJECT_DIR"

      - name: Set up JDK 17 with Gradle cache
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
          cache: gradle

      - name: Set up Gradle 9.3.1 (when gradlew wrapper is absent)
        if: steps.paths.outputs.has_gradlew == 'false'
        uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '9.3.1'

      - name: Ensure Gradle Wrapper & execute permissions
        shell: bash
        run: |
          if [ -d "\$PROJECT_DIR/android" ]; then
            if [ ! -f "\$PROJECT_DIR/android/gradlew" ] || [ ! -f "\$PROJECT_DIR/android/gradle/wrapper/gradle-wrapper.jar" ]; then
              echo "::notice::Bootstrapping missing Gradle Wrapper in android/..."
              (cd "\$PROJECT_DIR/android" && gradle wrapper --gradle-version 9.3.1 --distribution-type all)
            fi
            chmod +x "\$PROJECT_DIR/android/gradlew"
          elif [ -f "\$PROJECT_DIR/build.gradle" ] || [ -f "\$PROJECT_DIR/build.gradle.kts" ]; then
            if [ ! -f "\$PROJECT_DIR/gradlew" ] || [ ! -f "\$PROJECT_DIR/gradle/wrapper/gradle-wrapper.jar" ]; then
              echo "::notice::Bootstrapping missing Gradle Wrapper in project root..."
              (cd "\$PROJECT_DIR" && gradle wrapper --gradle-version 9.3.1 --distribution-type all)
            fi
            chmod +x "\$PROJECT_DIR/gradlew"
          fi

      - name: Cache Gradle & Pub dependencies
        uses: actions/cache@v4
        with:
          path: |
            ~/.gradle/caches
            ~/.gradle/wrapper
            ~/.pub-cache
          key: \${{ runner.os }}-forge-deps-\${{ hashFiles('**/pubspec.lock', '**/pubspec.yaml', '**/*.gradle*', '**/gradle-wrapper.properties') }}
          restore-keys: |
            \${{ runner.os }}-forge-deps-

      - name: Set up Node.js (if mobile package.json present)
        if: steps.paths.outputs.has_node == 'true'
        uses: actions/setup-node@v4
        with:
          node-version: '22'

      - name: Cache npm packages
        if: steps.paths.outputs.has_node == 'true'
        uses: actions/cache@v4
        with:
          path: ~/.npm
          key: \${{ runner.os }}-npm-\${{ hashFiles('**/package-lock.json', '**/package.json') }}
          restore-keys: |
            \${{ runner.os }}-npm-

      - name: Install Node dependencies with auto-retry & recovery
        if: steps.paths.outputs.has_node == 'true'
        shell: bash
        run: |
          set -o pipefail
          cd "\$NODE_DIR"
          for attempt in 1 2 3; do
            echo "npm install attempt \$attempt/3..." | tee -a "\$BUILD_LOG"
            if [ "\$attempt" -eq 1 ] && [ -f "package-lock.json" ]; then
              if npm ci --prefer-offline 2>&1 | tee -a "\$BUILD_LOG"; then
                exit 0
              fi
            elif npm install --legacy-peer-deps 2>&1 | tee -a "\$BUILD_LOG"; then
              exit 0
            fi
            echo "::warning::npm install attempt \$attempt failed; cleaning npm cache and retrying..." | tee -a "\$BUILD_LOG"
            npm cache clean --force 2>&1 | tee -a "\$BUILD_LOG" || true
            rm -rf node_modules
            sleep \$((attempt * 4))
          done
          exit 1

$stackBuildSection

      - name: Collect APK artifact dynamically
        shell: bash
        run: |
          OUTPUT_DIR="\$GITHUB_WORKSPACE/apk-output"
          mkdir -p "\$OUTPUT_DIR"
          find "\$GITHUB_WORKSPACE" -path "\$OUTPUT_DIR" -prune -o -type f -name "*.apk" -print -exec cp {} "\$OUTPUT_DIR"/ \\;
          APK_COUNT="\$(find "\$OUTPUT_DIR" -maxdepth 1 -type f -name '*.apk' | wc -l)"
          if [ "\$APK_COUNT" -eq 0 ]; then
            echo "::error::Build completed without producing any .apk file."
            exit 1
          fi
          ls -lh "\$OUTPUT_DIR"

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: forge-command-apk
          path: apk-output/*.apk
          if-no-files-found: error
          retention-days: 14

      - name: Failure diagnostics & environment summary
        if: failure()
        shell: bash
        run: |
          echo "=== Forge Command Build Failure Diagnostics ==="
          echo "Repository: \${{ github.repository }}"
          echo "Branch / Ref: \${{ github.ref_name }} (\${{ github.sha }})"
          echo "Workflow: \${{ github.workflow }} | Run #\${{ github.run_number }}"
          echo "Project Dir: \${PROJECT_DIR:-unknown}"
          java -version 2>&1 || true
          gradle -v 2>/dev/null | head -n 5 || true
          node -v 2>/dev/null || true
          flutter --version 2>/dev/null || true
          df -h "\$GITHUB_WORKSPACE" || true
          echo "--- Last 80 Lines of Build Log ---"
          if [ -n "\$BUILD_LOG" ] && [ -f "\$BUILD_LOG" ]; then
            tail -n 80 "\$BUILD_LOG"
          else
            echo "No captured build log found."
          fi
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

    final hasForgeWf = workflows.any(
      (w) => ((w['path'] as String?) ?? '').endsWith('/forge-apk-build.yml'),
    );
    if (hasForgeWf) {
      try {
        final existingRes = await githubHttpRequest(
          method: 'GET',
          uri: Uri.parse(
            '$_baseUrl/repos/$owner/$repo/contents/$_forgeWorkflowPath?ref=${Uri.encodeComponent(branch)}',
          ),
          headers: _headers(accessToken),
        );
        if (existingRes != null &&
            existingRes.statusCode >= 200 &&
            existingRes.statusCode < 300) {
          final decodedJson = jsonDecode(existingRes.body);
          if (decodedJson is Map<String, dynamic> &&
              decodedJson['content'] is String) {
            final rawBase64 = (decodedJson['content'] as String)
                .replaceAll(RegExp(r'\s+'), '');
            final decodedText = utf8.decode(base64Decode(rawBase64));
            if (!decodedText.contains(_forgeWorkflowMarker)) {
              await _commitForgeApkWorkflow(
                owner: owner,
                repo: repo,
                branch: branch,
                stack: stack,
                accessToken: accessToken,
              );
              await Future<void>.delayed(const Duration(milliseconds: 1200));
            }
          }
        }
      } catch (_) {
        // Fall back to dispatching existing workflow if upgrade cannot be written.
      }
    }

    for (final wf in workflows) {
      final wfId = wf['id'] as int;
      final path = (wf['path'] as String?) ?? '';
      final isForge = path.endsWith('/forge-apk-build.yml');
      if (!isForge && _scoreWorkflowForApk(wf) < 25) {
        continue;
      }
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

    String? failedStep;
    if (jobSteps != null && jobSteps.isNotEmpty) {
      for (final rawStep in jobSteps.take(15)) {
        if (rawStep is! Map<String, dynamic>) continue;
        final conclusion = rawStep['conclusion'] as String?;
        final stepStatus = rawStep['status'] as String?;
        final stepName = (rawStep['name'] as String?)?.trim() ?? '';
        if (stepName.isEmpty) continue;
        if (conclusion == 'failure' && failedStep == null) {
          failedStep = _clamp(stepName, 120);
        }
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
      failedStep: failedStep,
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
