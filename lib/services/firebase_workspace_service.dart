import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_options.dart';
import '../models/build_log_entry.dart';
import '../models/repository_item.dart';
import '../models/user_profile.dart';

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

  static final RegExp _httpsUrlPattern = RegExp(r'^https://[^\s]+$');

  static bool get isReady => Firebase.apps.isNotEmpty;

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
      ..addScope('user:email');
  }

  static Future<UserCredential> signInWithGitHub() async {
    final provider = _createGitHubProvider();
    if (kIsWeb) {
      return _auth.signInWithPopup(provider);
    }
    return _auth.signInWithProvider(provider);
  }

  static Future<void> signOut() async {
    if (!isReady) return;
    await _auth.signOut();
  }

  static String _clampString(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  static String _sanitizeHandle(User user) {
    final display = user.displayName?.trim() ?? '';
    final emailPrefix = user.email?.split('@').first.trim() ?? '';
    final base = display.isNotEmpty
        ? display
        : (emailPrefix.isNotEmpty ? emailPrefix : 'developer');
    final normalized = base.startsWith('@') ? base : '@$base';
    final clamped = _clampString(normalized, _maxHandleLen);
    return clamped.isEmpty ? '@developer' : clamped;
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

    final email = user.email;
    if (email != null && email.isNotEmpty && email.length <= 254) {
      payload['email'] = email;
    }

    final photoUrl = user.photoURL;
    if (photoUrl != null &&
        _httpsUrlPattern.hasMatch(photoUrl) &&
        photoUrl.length <= 512) {
      payload['avatarUrl'] = photoUrl;
    }

    await userRef.set(payload);

    final batch = _firestore.batch();
    for (final repo in initialMockRepositories.take(4)) {
      final repoDocId = repo.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final repoRef = userRef.collection('repositories').doc(repoDocId);
      batch.set(repoRef, <String, dynamic>{
        'id': repoDocId,
        'ownerId': user.uid,
        'name': _clampString(repo.name, _maxNameLen),
        'repoUrl': _clampString(repo.repoUrl, _maxUrlLen),
        'branch': _clampString(repo.branch, _maxBranchLen),
        'stack': repo.stack.dbValue,
        'workflowName': _clampString(repo.workflowName, _maxWorkflowLen),
        'status': repo.status.dbValue,
        'buildDuration': _clampString(repo.buildDuration, _maxDurationLen),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  static Future<UserProfile> fetchCurrentProfile() async {
    final user = currentUser;
    if (user == null) return UserProfile.previewDefault;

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
    if (user == null) return List<RepositoryItem>.of(initialMockRepositories);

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
    if (user == null) return List<BuildLogEntry>.of(initialBuildHistory);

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
          duration: (data['duration'] as String?) ?? '0m 01s',
          steps: steps.isEmpty ? <String>['Pipeline queued'] : steps,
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
        buildDuration: '0m 45s',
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
      'buildDuration': '0m 45s',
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
      buildDuration: '0m 45s',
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

  static Future<String?> startBuildRun({
    required RepositoryItem repository,
    required int buildNumber,
  }) async {
    final user = currentUser;
    if (user == null) return null;

    final logId = 'log_${buildNumber}_${DateTime.now().millisecondsSinceEpoch}';
    final steps = <String>[
      _clampString('Checked out ${repository.branch}', _maxStepLen),
      _clampString(
        'Initialized ${repository.stack.label} toolchain',
        _maxStepLen,
      ),
      _clampString('Running ${repository.workflowName}…', _maxStepLen),
    ];

    final userRef = _firestore.collection('users').doc(user.uid);
    await userRef
        .collection('repositories')
        .doc(repository.id)
        .update(<String, dynamic>{
      'status': BuildStatus.running.dbValue,
      'buildDuration': '0m 01s',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await userRef.collection('buildLogs').doc(logId).set(<String, dynamic>{
      'id': logId,
      'ownerId': user.uid,
      'buildNumber': buildNumber,
      'repositoryId': repository.id,
      'repositoryName': _clampString(repository.name, _maxNameLen),
      'branch': _clampString(repository.branch, _maxBranchLen),
      'stack': repository.stack.dbValue,
      'status': BuildStatus.running.dbValue,
      'duration': '0m 01s',
      'steps': steps,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return logId;
  }

  static Future<void> completeBuildRun({
    required RepositoryItem repository,
    required String? logId,
    required BuildStatus finalStatus,
    required String duration,
    required List<String> steps,
  }) async {
    final user = currentUser;
    if (user == null) return;

    final safeDuration = _clampString(duration, _maxDurationLen);
    final userRef = _firestore.collection('users').doc(user.uid);

    await userRef
        .collection('repositories')
        .doc(repository.id)
        .update(<String, dynamic>{
      'status': finalStatus.dbValue,
      'buildDuration': safeDuration.isEmpty ? '1m 42s' : safeDuration,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (logId != null && logId.isNotEmpty) {
      final boundedSteps = steps
          .take(_maxSteps)
          .map((s) => _clampString(s, _maxStepLen))
          .where((s) => s.isNotEmpty)
          .toList(growable: false);

      await userRef.collection('buildLogs').doc(logId).update(<String, dynamic>{
        'status': finalStatus.dbValue,
        'duration': safeDuration.isEmpty ? '1m 42s' : safeDuration,
        'steps':
            boundedSteps.isEmpty ? <String>['Completed cleanly'] : boundedSteps,
        'updatedAt': FieldValue.serverTimestamp(),
      });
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
    } on FirebaseAuthException catch (error) {
      if (error.code != 'requires-recent-login') {
        rethrow;
      }
      await _reauthenticate(user);
      await user.delete();
    }
  }
}
