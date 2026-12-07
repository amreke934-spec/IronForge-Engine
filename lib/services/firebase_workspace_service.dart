import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../config/firebase_options.dart';
import '../models/build_log_entry.dart';
import '../models/repository_item.dart';
import '../models/user_profile.dart';
import 'github_api_service.dart';

/// Exclusive Firebase backend integration for Forge Command:
/// Firebase Auth (GitHub Sign-In), Cloud Firestore, and Firebase Storage.
class FirebaseWorkspaceService {
  const FirebaseWorkspaceService._();

  static const int _maxHandleLen = 60;
  static const int _maxNameLen = 120;
  static const int _maxUrlLen = 256;
  static const int _maxBranchLen = 100;
  static const int _maxWorkflowLen = 120;
  static const int _maxDurationLen = 32;
  static const int _maxIconUrlLen = 1024;
  static const int _maxSteps = 20;
  static const int _maxStepLen = 200;
  static const int _maxIconBytes = 2 * 1024 * 1024;
  static const int _firestoreBatchLimit = 400;

  static const Set<String> _legacyMockRepoIds = <String>{
    'fl-1',
    'fl-2',
    'fl-3',
    'fl-4',
    'kt-1',
    'kt-2',
    'kt-3',
    'kt-4',
  };

  static const Set<String> _legacyMockLogIds = <String>{
    'log-144',
    'log-145',
    'log-146',
    'log-147',
    'log-148',
  };

  static final RegExp _httpsUrlPattern = RegExp(r'^https://[^\s]+$');

  // Strictly held in runtime memory only — never persisted to local storage or Firestore.
  static String? _inMemoryGithubAccessToken;
  static Object? _initializationError;

  static String? get githubAccessToken => _inMemoryGithubAccessToken;

  static bool get hasGithubAccessToken =>
      _inMemoryGithubAccessToken != null &&
      _inMemoryGithubAccessToken!.isNotEmpty;

  static bool get isReady => Firebase.apps.isNotEmpty;

  static Object? get initializationError => _initializationError;

  static void recordInitializationError(Object error) {
    _initializationError = error;
  }

  static void clearInitializationError() {
    _initializationError = null;
  }

  static String formatFirebaseError(Object error) {
    if (error is FirebaseAuthException) {
      final msg = error.message?.trim() ?? '';
      return msg.isNotEmpty
          ? 'FirebaseAuthException(${error.code}): $msg'
          : 'FirebaseAuthException(${error.code})';
    }
    if (error is FirebaseException) {
      final msg = error.message?.trim() ?? '';
      final prefix = 'FirebaseException[${error.plugin}/${error.code}]';
      return msg.isNotEmpty ? '$prefix: $msg' : prefix;
    }
    if (error is PlatformException) {
      final msg = error.message?.trim() ?? '';
      return msg.isNotEmpty
          ? 'PlatformException(${error.code}): $msg'
          : 'PlatformException(${error.code})';
    }
    final raw = error.toString().trim();
    if (raw.isEmpty) return '';
    return raw.length > 220 ? '${raw.substring(0, 220)}…' : raw;
  }

  static String formatSyncErrorMessage(String baseMessage, Object error) {
    final details = formatFirebaseError(error);
    if (details.isEmpty) return baseMessage;
    return '$baseMessage\n$details';
  }

  static FirebaseAuth get _auth => FirebaseAuth.instance;

  static FirebaseFirestore get _firestore => FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: ForgeFirebaseOptions.firestoreDatabaseId,
      );

  static FirebaseStorage get _storage => FirebaseStorage.instance;

  static User? get currentUser {
    if (!isReady) return null;
    return _auth.currentUser;
  }

  static Stream<User?> authStateChanges() {
    if (!isReady) return const Stream<User?>.empty();
    return _auth.authStateChanges();
  }

  static GithubAuthProvider _createGitHubProvider() {
    return GithubAuthProvider()
      ..addScope('read:user')
      ..addScope('user:email')
      ..addScope('repo')
      ..addScope('workflow');
  }

  static void _captureAccessToken(UserCredential userCredential) {
    final cred = userCredential.credential;
    if (cred is OAuthCredential &&
        cred.accessToken != null &&
        cred.accessToken!.isNotEmpty) {
      _inMemoryGithubAccessToken = cred.accessToken;
    }
  }

  static Future<UserCredential> signInWithGitHub() async {
    final provider = _createGitHubProvider();
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    _captureAccessToken(result);
    return result;
  }

  static Future<String?> refreshGitHubAccessToken() async {
    final user = currentUser;
    if (user == null) return null;
    final provider = _createGitHubProvider();
    final result = kIsWeb
        ? await user.reauthenticateWithPopup(provider)
        : await user.reauthenticateWithProvider(provider);
    _captureAccessToken(result);
    return _inMemoryGithubAccessToken;
  }

  static Future<void> signOut() async {
    _inMemoryGithubAccessToken = null;
    if (!isReady) return;
    await _auth.signOut();
  }

  static String _clampString(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  static String _sanitizeHandle(User user, {String? loginOverride}) {
    final override = loginOverride?.trim() ?? '';
    final display = user.displayName?.trim() ?? '';
    final emailPrefix = user.email?.split('@').first.trim() ?? '';
    final base = override.isNotEmpty
        ? override
        : (display.isNotEmpty
            ? display
            : (emailPrefix.isNotEmpty ? emailPrefix : 'github-user'));
    final normalized = base.startsWith('@') ? base : '@$base';
    final clamped = _clampString(normalized, _maxHandleLen);
    return clamped.isEmpty ? '@github-user' : clamped;
  }

  static String _normalizeExt(String rawExt) {
    final cleaned = rawExt.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return switch (cleaned) {
      'jpg' || 'jpeg' => 'jpg',
      'webp' => 'webp',
      _ => 'png',
    };
  }

  static String _contentTypeForExt(String ext) {
    return switch (ext) {
      'jpg' => 'image/jpeg',
      'webp' => 'image/webp',
      _ => 'image/png',
    };
  }

  static Future<void> ensureUserWorkspace(
    User user, {
    String preferredLocale = 'en',
  }) async {
    if (!isReady) return;
    final userRef = _firestore.collection('users').doc(user.uid);
    final existing = await userRef.get();
    if (existing.exists) return;

    final normalizedLocale = preferredLocale == 'ar' ? 'ar' : 'en';
    final payload = <String, dynamic>{
      'uid': user.uid,
      'displayHandle': _sanitizeHandle(user),
      'subscriptionTier': 'free',
      'preferredLocale': normalizedLocale,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final email = user.email?.trim();
    if (email != null && email.isNotEmpty && email.length <= 254) {
      payload['email'] = email;
    }

    final photoUrl = user.photoURL?.trim();
    if (photoUrl != null &&
        _httpsUrlPattern.hasMatch(photoUrl) &&
        photoUrl.length >= 10 &&
        photoUrl.length <= 512) {
      payload['avatarUrl'] = photoUrl;
    }

    await userRef.set(payload);
  }

  static Future<int> syncGitHubWorkspace(
    User user, {
    String preferredLocale = 'en',
    bool reauthenticateIfMissingToken = false,
  }) async {
    if (!isReady) return 0;
    await ensureUserWorkspace(user, preferredLocale: preferredLocale);

    var token = _inMemoryGithubAccessToken;
    if (reauthenticateIfMissingToken && (token == null || token.isEmpty)) {
      token = await refreshGitHubAccessToken();
    }

    final userRef = _firestore.collection('users').doc(user.uid);
    final results = await Future.wait([
      userRef
          .collection('repositories')
          .where('ownerId', isEqualTo: user.uid)
          .limit(100)
          .get(),
      userRef
          .collection('buildLogs')
          .where('ownerId', isEqualTo: user.uid)
          .limit(100)
          .get(),
      userRef.get(),
    ]);

    final reposSnap = results[0] as QuerySnapshot<Map<String, dynamic>>;
    final logsSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final userSnap = results[2] as DocumentSnapshot<Map<String, dynamic>>;

    final staleRefs = <DocumentReference<Map<String, dynamic>>>[];
    final existingRepoMap = <String, Map<String, dynamic>>{};

    for (final docSnap in reposSnap.docs) {
      final data = docSnap.data();
      final repoUrl = (data['repoUrl'] as String?) ?? '';
      if (_legacyMockRepoIds.contains(docSnap.id) ||
          repoUrl.startsWith('https://github.com/alex-chen/')) {
        staleRefs.add(docSnap.reference);
      } else {
        existingRepoMap[docSnap.id] = data;
      }
    }

    final existingLogIds = <String>{};
    for (final docSnap in logsSnap.docs) {
      if (_legacyMockLogIds.contains(docSnap.id)) {
        staleRefs.add(docSnap.reference);
      } else {
        existingLogIds.add(docSnap.id);
      }
    }

    if (staleRefs.isNotEmpty) {
      await _deleteRefsInChunks(staleRefs);
    }

    final bundle = await GitHubApiService.fetchSyncBundle(
      user,
      accessToken: token,
    );

    final ghProfile = bundle.profile;
    final userData = userSnap.data();
    if (ghProfile != null && userSnap.exists && userData != null) {
      final nextHandle = _sanitizeHandle(user, loginOverride: ghProfile.login);
      final rawAvatar = ghProfile.avatarUrl?.trim();
      final nextAvatar = rawAvatar != null &&
              _httpsUrlPattern.hasMatch(rawAvatar) &&
              rawAvatar.length >= 10 &&
              rawAvatar.length <= 512
          ? rawAvatar
          : null;

      final profileUpdates = <String, dynamic>{};
      if (userData['displayHandle'] != nextHandle) {
        profileUpdates['displayHandle'] = nextHandle;
      }
      if (nextAvatar != null && userData['avatarUrl'] != nextAvatar) {
        profileUpdates['avatarUrl'] = nextAvatar;
      }
      if (profileUpdates.isNotEmpty) {
        profileUpdates['updatedAt'] = FieldValue.serverTimestamp();
        await userRef.update(profileUpdates);
      }
    }

    final idPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

    for (final repo in bundle.repositories) {
      if (!idPattern.hasMatch(repo.docId) || repo.docId.length > 128) {
        continue;
      }
      final safeUrl = repo.repoUrl.trim();
      if (!RepositoryItem.isValidGitHubRepoUrl(safeUrl) ||
          safeUrl.length < 19 ||
          safeUrl.length > _maxUrlLen) {
        continue;
      }

      final repoRef = userRef.collection('repositories').doc(repo.docId);
      final existing = existingRepoMap[repo.docId];
      final clampedName = _clampString(repo.name, _maxNameLen);
      final safeName = clampedName.isEmpty ? 'repository' : clampedName;
      final clampedBranch = _clampString(repo.branch, _maxBranchLen);
      final safeBranch = clampedBranch.isEmpty ? 'main' : clampedBranch;
      final clampedWorkflow = _clampString(repo.workflowName, _maxWorkflowLen);
      final safeWorkflow =
          clampedWorkflow.isEmpty ? 'GitHub Repository' : clampedWorkflow;
      final clampedDuration = _clampString(repo.buildDuration, _maxDurationLen);
      final safeDuration = clampedDuration.isEmpty ? '—' : clampedDuration;

      if (existing == null) {
        await repoRef.set(<String, dynamic>{
          'id': repo.docId,
          'ownerId': user.uid,
          'name': safeName,
          'repoUrl': safeUrl,
          'branch': safeBranch,
          'stack': repo.stack.dbValue,
          'workflowName': safeWorkflow,
          'status': repo.status.dbValue,
          'buildDuration': safeDuration,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        if (existing['name'] != safeName ||
            existing['repoUrl'] != safeUrl ||
            existing['branch'] != safeBranch ||
            existing['workflowName'] != safeWorkflow) {
          await repoRef.update(<String, dynamic>{
            'name': safeName,
            'repoUrl': safeUrl,
            'branch': safeBranch,
            'workflowName': safeWorkflow,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        if (existing['status'] != repo.status.dbValue ||
            existing['buildDuration'] != safeDuration) {
          await repoRef.update(<String, dynamic>{
            'status': repo.status.dbValue,
            'buildDuration': safeDuration,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    }

    for (final run in bundle.buildLogs) {
      if (existingLogIds.contains(run.docId)) continue;
      if (!idPattern.hasMatch(run.docId) ||
          run.docId.length > 128 ||
          !idPattern.hasMatch(run.repositoryId) ||
          run.repositoryId.length > 128) {
        continue;
      }

      final boundedSteps = run.steps
          .take(_maxSteps)
          .map((s) => _clampString(s, _maxStepLen))
          .where((s) => s.isNotEmpty)
          .toList(growable: false);
      if (boundedSteps.isEmpty) continue;

      final safeDuration = _clampString(run.duration, _maxDurationLen);
      final safeBranch = _clampString(run.branch, _maxBranchLen);
      final safeRepoName = _clampString(run.repositoryName, _maxNameLen);
      final safeBuildNumber = run.buildNumber >= 1 ? run.buildNumber : 1;
      final logPayload = <String, dynamic>{
        'id': run.docId,
        'ownerId': user.uid,
        'buildNumber': safeBuildNumber,
        'repositoryId': run.repositoryId,
        'repositoryName': safeRepoName.isEmpty ? 'repository' : safeRepoName,
        'branch': safeBranch.isEmpty ? 'main' : safeBranch,
        'stack': run.stack.dbValue,
        'status': run.status.dbValue,
        'duration': safeDuration.isEmpty ? '—' : safeDuration,
        'steps': boundedSteps,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      final safeRunRepoUrl = run.repoUrl?.trim();
      if (safeRunRepoUrl != null &&
          safeRunRepoUrl.length >= 19 &&
          safeRunRepoUrl.length <= _maxUrlLen &&
          RepositoryItem.isValidGitHubRepoUrl(safeRunRepoUrl)) {
        logPayload['repoUrl'] = safeRunRepoUrl;
      }
      if (run.githubRunId != null && run.githubRunId! >= 1) {
        logPayload['githubRunId'] = run.githubRunId;
      }
      if (GitHubApiService.isValidGitHubRunUrl(run.runUrl)) {
        logPayload['runUrl'] = run.runUrl;
      }
      if (run.artifactId != null && run.artifactId! >= 1) {
        logPayload['artifactId'] = run.artifactId;
      }
      if (run.artifactName != null && run.artifactName!.trim().isNotEmpty) {
        logPayload['artifactName'] = _clampString(run.artifactName!, _maxNameLen);
      }
      if (run.artifactSizeBytes != null && run.artifactSizeBytes! >= 0) {
        logPayload['artifactSizeBytes'] = run.artifactSizeBytes;
      }

      await userRef.collection('buildLogs').doc(run.docId).set(logPayload);
    }

    return bundle.repositories.length;
  }

  static Future<UserProfile> fetchCurrentProfile() async {
    final user = currentUser;
    if (user == null) return UserProfile.empty;

    final docSnap = await _firestore.collection('users').doc(user.uid).get();
    final data = docSnap.data();
    if (!docSnap.exists || data == null) {
      return UserProfile(
        id: user.uid,
        githubUsername: _sanitizeHandle(user),
        subscriptionTier: SubscriptionTier.free,
        avatarUrl: user.photoURL,
      );
    }

    return UserProfile.fromFirestore(data, user.uid);
  }

  static Future<void> updatePreferredLocale(String localeCode) async {
    final user = currentUser;
    if (user == null) return;
    final normalized = localeCode == 'ar' ? 'ar' : 'en';
    await _firestore.collection('users').doc(user.uid).update(<String, dynamic>{
      'preferredLocale': normalized,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<List<RepositoryItem>> fetchRepositories() async {
    final user = currentUser;
    if (user == null) return const <RepositoryItem>[];

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('repositories')
        .where('ownerId', isEqualTo: user.uid)
        .get();

    final itemsWithTimestamp = <({RepositoryItem item, int sortMs})>[];
    for (final docSnap in snapshot.docs) {
      final data = docSnap.data();
      final updatedAtRaw = data['updatedAt'];
      final createdAtRaw = data['createdAt'];
      final updatedAt =
          updatedAtRaw is Timestamp ? updatedAtRaw.toDate() : null;
      final sortMs = createdAtRaw is Timestamp
          ? createdAtRaw.millisecondsSinceEpoch
          : 0;
      itemsWithTimestamp.add((
        item: RepositoryItem.fromFirestoreMap(
          data,
          docId: docSnap.id,
          updatedAt: updatedAt,
        ),
        sortMs: sortMs,
      ));
    }

    itemsWithTimestamp.sort((a, b) => b.sortMs.compareTo(a.sortMs));
    return itemsWithTimestamp.map((e) => e.item).toList(growable: false);
  }

  static Future<List<BuildLogEntry>> fetchBuildLogs() async {
    final user = currentUser;
    if (user == null) return const <BuildLogEntry>[];

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('buildLogs')
        .where('ownerId', isEqualTo: user.uid)
        .get();

    final logs = <BuildLogEntry>[];
    for (final docSnap in snapshot.docs) {
      final data = docSnap.data();
      final updatedAtRaw = data['updatedAt'];
      final updatedAt =
          updatedAtRaw is Timestamp ? updatedAtRaw.toDate() : null;
      final rawSteps = data['steps'];
      final steps = rawSteps is List<dynamic>
          ? rawSteps.whereType<String>().toList(growable: false)
          : <String>['Pipeline queued'];
      final rawBuildNumber = data['buildNumber'];

      logs.add(
        BuildLogEntry(
          id: (data['id'] as String?) ?? docSnap.id,
          buildNumber: rawBuildNumber is int ? rawBuildNumber : 1,
          repositoryName: (data['repositoryName'] as String?) ?? 'repository',
          branch: (data['branch'] as String?) ?? 'main',
          stack: TechStack.fromDb(data['stack'] as String?),
          status: BuildStatus.fromDb(data['status'] as String?),
          timestamp: RelativeTime.fromDateTime(updatedAt),
          duration: (data['duration'] as String?) ?? '—',
          steps: steps.isEmpty ? <String>['Pipeline queued'] : steps,
          repoUrl: data['repoUrl'] as String?,
          githubRunId: data['githubRunId'] as int?,
          runUrl: data['runUrl'] as String?,
          artifactId: data['artifactId'] as int?,
          artifactName: data['artifactName'] as String?,
          artifactSizeBytes: data['artifactSizeBytes'] as int?,
        ),
      );
    }

    logs.sort((a, b) => b.buildNumber.compareTo(a.buildNumber));
    return logs;
  }

  static Future<String> _uploadIconBytes({
    required String userId,
    required String repoId,
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    if (bytes.length > _maxIconBytes) {
      throw ArgumentError('Icon exceeds maximum allowed size of 2 MB.');
    }

    final ext = _normalizeExt(fileExtension);
    final storageRef =
        _storage.ref().child('users/$userId/app-icons/$repoId.$ext');

    await storageRef.putData(
      bytes,
      SettableMetadata(contentType: _contentTypeForExt(ext)),
    );
    final downloadUrl = await storageRef.getDownloadURL();
    if (!_httpsUrlPattern.hasMatch(downloadUrl) ||
        downloadUrl.length > _maxIconUrlLen) {
      throw StateError('Invalid Firebase Storage download URL.');
    }
    return downloadUrl;
  }

  static Future<RepositoryItem> linkRepository({
    required String name,
    required String repoUrl,
    required String branch,
    required TechStack stack,
    Uint8List? iconBytes,
    String? iconExtension,
  }) async {
    final trimmedUrl = _clampString(repoUrl, _maxUrlLen);
    if (!RepositoryItem.isValidGitHubRepoUrl(trimmedUrl)) {
      throw ArgumentError('Invalid GitHub repository URL.');
    }

    final trimmedName = _clampString(name, _maxNameLen);
    if (trimmedName.isEmpty) {
      throw ArgumentError('Repository name cannot be empty.');
    }

    final trimmedBranch = _clampString(branch, _maxBranchLen);
    final safeBranch = trimmedBranch.isEmpty ? 'main' : trimmedBranch;
    final workflow = stack == TechStack.flutter
        ? 'Release AppBundle & IPA'
        : 'Gradle Assemble Release';
    final repoId = 'repo_${DateTime.now().millisecondsSinceEpoch}';

    final user = currentUser;
    if (user == null) {
      return RepositoryItem(
        id: repoId,
        name: trimmedName,
        repoUrl: trimmedUrl,
        branch: safeBranch,
        stack: stack,
        status: BuildStatus.succeeded,
        lastRunAgo: const RelativeTime.justNow(),
        buildDuration: '—',
        workflowName: workflow,
        localIconBytes: iconBytes,
      );
    }

    String? iconUrl;
    if (iconBytes != null && iconBytes.isNotEmpty) {
      iconUrl = await _uploadIconBytes(
        userId: user.uid,
        repoId: repoId,
        bytes: iconBytes,
        fileExtension: iconExtension ?? 'png',
      );
    }

    final payload = <String, dynamic>{
      'id': repoId,
      'ownerId': user.uid,
      'name': trimmedName,
      'repoUrl': trimmedUrl,
      'branch': safeBranch,
      'stack': stack.dbValue,
      'workflowName': workflow,
      'status': BuildStatus.succeeded.dbValue,
      'buildDuration': '—',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (iconUrl != null) {
      payload['appIconUrl'] = iconUrl;
    }

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('repositories')
        .doc(repoId)
        .set(payload);

    return RepositoryItem(
      id: repoId,
      name: trimmedName,
      repoUrl: trimmedUrl,
      branch: safeBranch,
      stack: stack,
      status: BuildStatus.succeeded,
      lastRunAgo: const RelativeTime.justNow(),
      buildDuration: '—',
      workflowName: workflow,
      appIconUrl: iconUrl,
      localIconBytes: iconBytes,
    );
  }

  static Future<RepositoryItem> uploadAppIcon({
    required RepositoryItem repository,
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final user = currentUser;
    if (user == null) {
      return repository.copyWith(localIconBytes: bytes);
    }

    final downloadUrl = await _uploadIconBytes(
      userId: user.uid,
      repoId: repository.id,
      bytes: bytes,
      fileExtension: fileExtension,
    );

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('repositories')
        .doc(repository.id)
        .update(<String, dynamic>{
      'appIconUrl': downloadUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return repository.copyWith(
      appIconUrl: downloadUrl,
      localIconBytes: bytes,
    );
  }

  static Future<DispatchedApkBuildInfo> dispatchApkBuildWorkflow(
    RepositoryItem repository, {
    String? accessTokenOverride,
  }) async {
    return GitHubApiService.dispatchApkBuildWorkflow(
      repoUrl: repository.repoUrl,
      branch: repository.branch,
      stack: repository.stack,
      accessToken: accessTokenOverride ?? _inMemoryGithubAccessToken,
    );
  }

  static Future<String?> startBuildRun({
    required RepositoryItem repository,
    required int buildNumber,
    List<String>? initialSteps,
  }) async {
    final user = currentUser;
    if (user == null) return null;

    final logId = 'log_${buildNumber}_${DateTime.now().millisecondsSinceEpoch}';
    final rawSteps = initialSteps ??
        <String>[
          'Repository: ${repository.name}',
          'Branch: ${repository.branch}',
          'Running ${repository.workflowName}…',
        ];
    final steps = rawSteps
        .take(_maxSteps)
        .map((s) => _clampString(s, _maxStepLen))
        .where((s) => s.isNotEmpty)
        .toList(growable: false);

    final userRef = _firestore.collection('users').doc(user.uid);
    await userRef
        .collection('repositories')
        .doc(repository.id)
        .update(<String, dynamic>{
      'status': BuildStatus.running.dbValue,
      'buildDuration': 'Running…',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final payload = <String, dynamic>{
      'id': logId,
      'ownerId': user.uid,
      'buildNumber': buildNumber,
      'repositoryId': repository.id,
      'repositoryName': _clampString(repository.name, _maxNameLen),
      'branch': _clampString(repository.branch, _maxBranchLen),
      'stack': repository.stack.dbValue,
      'status': BuildStatus.running.dbValue,
      'duration': 'Running…',
      'steps': steps.isEmpty ? <String>['Pipeline queued'] : steps,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (RepositoryItem.isValidGitHubRepoUrl(repository.repoUrl)) {
      payload['repoUrl'] = repository.repoUrl.trim();
    }

    await userRef.collection('buildLogs').doc(logId).set(payload);

    return logId;
  }

  static Future<void> completeBuildRun({
    required RepositoryItem repository,
    required String? logId,
    required BuildStatus finalStatus,
    required String duration,
    required List<String> steps,
    int? githubRunId,
    String? runUrl,
    int? artifactId,
    String? artifactName,
    int? artifactSizeBytes,
  }) async {
    final user = currentUser;
    if (user == null) return;

    final safeDuration = _clampString(duration, _maxDurationLen);
    final effectiveDuration = safeDuration.isEmpty ? '0m 02s' : safeDuration;
    final userRef = _firestore.collection('users').doc(user.uid);

    await userRef
        .collection('repositories')
        .doc(repository.id)
        .update(<String, dynamic>{
      'status': finalStatus.dbValue,
      'buildDuration': effectiveDuration,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (logId != null && logId.isNotEmpty) {
      final boundedSteps = steps
          .take(_maxSteps)
          .map((s) => _clampString(s, _maxStepLen))
          .where((s) => s.isNotEmpty)
          .toList(growable: false);

      final updates = <String, dynamic>{
        'status': finalStatus.dbValue,
        'duration': effectiveDuration,
        'steps':
            boundedSteps.isEmpty ? <String>['Completed cleanly'] : boundedSteps,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (githubRunId != null && githubRunId >= 1) {
        updates['githubRunId'] = githubRunId;
      }
      if (GitHubApiService.isValidGitHubRunUrl(runUrl)) {
        updates['runUrl'] = runUrl;
      }
      if (artifactId != null && artifactId >= 1) {
        updates['artifactId'] = artifactId;
      }
      if (artifactName != null && artifactName.trim().isNotEmpty) {
        updates['artifactName'] = _clampString(artifactName, _maxNameLen);
      }
      if (artifactSizeBytes != null && artifactSizeBytes >= 0) {
        updates['artifactSizeBytes'] = artifactSizeBytes;
      }

      await userRef.collection('buildLogs').doc(logId).update(updates);
    }
  }

  static Future<void> _deleteStorageIconsBestEffort(String userId) async {
    try {
      final listResult =
          await _storage.ref().child('users/$userId/app-icons').listAll();
      if (listResult.items.isEmpty) return;
      await Future.wait(
        listResult.items.map(
          (item) => item.delete().catchError((Object _) {}),
        ),
      );
    } catch (_) {
      // Storage cleanup is best-effort so missing bucket/objects never block deletion.
    }
  }

  static Future<void> _deleteRefsInChunks(
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    for (var i = 0; i < refs.length; i += _firestoreBatchLimit) {
      final end = (i + _firestoreBatchLimit).clamp(0, refs.length);
      final batch = _firestore.batch();
      for (var j = i; j < end; j++) {
        batch.delete(refs[j]);
      }
      await batch.commit();
    }
  }

  static AuthProvider _reauthProviderForUser(User user) {
    final providerIds = user.providerData.map((p) => p.providerId);
    if (providerIds.contains('github.com')) {
      return _createGitHubProvider();
    }
    if (providerIds.contains('google.com')) {
      return GoogleAuthProvider();
    }
    return _createGitHubProvider();
  }

  static Future<void> _reauthenticate(User user) async {
    final provider = _reauthProviderForUser(user);
    if (kIsWeb) {
      await user.reauthenticateWithPopup(provider);
    } else {
      await user.reauthenticateWithProvider(provider);
    }
  }

  static Future<void> deleteAccountAndData() async {
    if (!isReady) return;
    final user = currentUser;
    if (user == null) return;

    final lastSignIn = user.metadata.lastSignInTime;
    if (lastSignIn != null &&
        DateTime.now().difference(lastSignIn) > const Duration(minutes: 4)) {
      await _reauthenticate(user);
    }

    await _deleteStorageIconsBestEffort(user.uid);

    final userRef = _firestore.collection('users').doc(user.uid);
    final snapshots = await Future.wait([
      userRef
          .collection('repositories')
          .where('ownerId', isEqualTo: user.uid)
          .get(),
      userRef
          .collection('buildLogs')
          .where('ownerId', isEqualTo: user.uid)
          .get(),
    ]);

    final refsToDelete = <DocumentReference<Map<String, dynamic>>>[
      for (final docSnap in snapshots[0].docs) docSnap.reference,
      for (final docSnap in snapshots[1].docs) docSnap.reference,
    ];
    await _deleteRefsInChunks(refsToDelete);

    await userRef.delete();

    try {
      await user.delete();
      _inMemoryGithubAccessToken = null;
    } on FirebaseAuthException catch (error) {
      if (error.code != 'requires-recent-login') {
        rethrow;
      }
      await _reauthenticate(user);
      await user.delete();
      _inMemoryGithubAccessToken = null;
    }
  }
}
