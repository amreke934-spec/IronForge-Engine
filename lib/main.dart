import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'config/firebase_options.dart';
import 'controllers/locale_controller.dart';
import 'l10n/app_localizations.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'services/firebase_workspace_service.dart';
import 'theme/forge_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global crash-resilience guards for framework and platform dispatcher errors.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    return const ColoredBox(
      color: ForgeColors.canvas,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to render this view cleanly.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ForgeColors.textSecondary, fontSize: 14),
          ),
        ),
      ),
    );
  };

  try {
    if (kIsWeb) {
      await Firebase.initializeApp(options: ForgeFirebaseOptions.web);
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      // Rely exclusively on android/app/google-services.json on Android.
      await Firebase.initializeApp();
    } else {
      await Firebase.initializeApp(
        options: ForgeFirebaseOptions.currentPlatform,
      );
    }
    FirebaseWorkspaceService.clearInitializationError();
  } catch (error) {
    FirebaseWorkspaceService.recordInitializationError(error);
  }

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final localeController = await LocaleController.load();
  runApp(ForgeCommandApp(localeController: localeController));
}

class ForgeCommandApp extends StatelessWidget {
  ForgeCommandApp({
    super.key,
    LocaleController? localeController,
  }) : localeController = localeController ?? LocaleController.initial();

  final LocaleController localeController;

  @override
  Widget build(BuildContext context) {
    final hasActiveSession = FirebaseWorkspaceService.currentUser != null;

    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        return MaterialApp(
          onGenerateTitle: (context) =>
              AppLocalizations.of(context)?.appTitle ?? 'Forge Command',
          debugShowCheckedModeBanner: false,
          theme: ForgeTheme.dark,
          locale: localeController.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: hasActiveSession
              ? DashboardScreen(localeController: localeController)
              : LoginScreen(localeController: localeController),
        );
      },
    );
  }
}
