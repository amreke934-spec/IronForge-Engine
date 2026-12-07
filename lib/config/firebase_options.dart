import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Provisioned Firebase options synchronized with `firebase-applet-config.json`
/// and `android/app/google-services.json`.
class ForgeFirebaseOptions {
  const ForgeFirebaseOptions._();

  static const String projectId = 'eighth-research-q6shk';
  static const String firestoreDatabaseId =
      'ai-studio-forgecommand-3593bddf-63c2-45e9-8e27-85f2154e7dec';
  static const String androidPackageName = 'com.amreke934spec.ironforgeengine';

  static const String _webApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyDP0h1s3DSkSwl4fxhYZCZI-lzIara9Xgw',
  );

  static const String _androidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
    defaultValue: 'AIzaSyC5oe5ZliYCh5jwRzHLdYjPF5wUUoYlK_M',
  );

  static const String _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
    defaultValue: '1:412828078058:android:5772b9d7ac048f11542c93',
  );

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    return web;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: _webApiKey,
    appId: '1:412828078058:web:648466eb25f80d5b542c93',
    messagingSenderId: '412828078058',
    projectId: projectId,
    authDomain: 'eighth-research-q6shk.firebaseapp.com',
    storageBucket: 'eighth-research-q6shk.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _androidApiKey,
    appId: _androidAppId,
    messagingSenderId: '412828078058',
    projectId: projectId,
    storageBucket: 'eighth-research-q6shk.firebasestorage.app',
    androidClientId:
        '412828078058-a8av83u94juraku3q13iabo51jdktpsl.apps.googleusercontent.com',
  );
}
