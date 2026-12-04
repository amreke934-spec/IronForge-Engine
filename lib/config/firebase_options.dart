import 'package:firebase_core/firebase_core.dart';

/// Provisioned Firebase options synchronized with `firebase-applet-config.json`.
class ForgeFirebaseOptions {
  const ForgeFirebaseOptions._();

  static const String projectId = 'eighth-research-q6shk';
  static const String firestoreDatabaseId =
      'ai-studio-forgecommand-3593bddf-63c2-45e9-8e27-85f2154e7dec';

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment(
      'FIREBASE_API_KEY',
      defaultValue: 'AIzaSyDP0h1s3DSkSwl4fxhYZCZI-lzIara9Xgw',
    ),
    appId: '1:412828078058:web:648466eb25f80d5b542c93',
    messagingSenderId: '412828078058',
    projectId: projectId,
    authDomain: 'eighth-research-q6shk.firebaseapp.com',
    storageBucket: 'eighth-research-q6shk.firebasestorage.app',
  );
}
