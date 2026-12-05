import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_command/controllers/locale_controller.dart';
import 'package:forge_command/l10n/app_localizations.dart';
import 'package:forge_command/main.dart';
import 'package:forge_command/models/repository_item.dart';
import 'package:forge_command/screens/dashboard_screen.dart';

void main() {
  testWidgets('LoginScreen renders Forge Command branding and GitHub Sign-In CTA',
      (tester) async {
    await tester.pumpWidget(ForgeCommandApp());
    await tester.pumpAndSettle();

    expect(find.text('Forge Command'), findsOneWidget);
    expect(find.text('Continue with GitHub'), findsOneWidget);
    expect(find.text('Terms of Service'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
  });

  test('GitHub repository URL validator enforces strict https://github.com format', () {
    expect(
      RepositoryItem.isValidGitHubRepoUrl(
        'https://github.com/octocat/Hello-World',
      ),
      isTrue,
    );
    expect(
      RepositoryItem.isValidGitHubRepoUrl('javascript:alert(1)'),
      isFalse,
    );
    expect(
      RepositoryItem.isValidGitHubRepoUrl('http://github.com/octocat/repo'),
      isFalse,
    );
  });

  testWidgets(
      'DashboardScreen renders clean empty state without mock data and switches stacks & locale',
      (tester) async {
    final localeController = LocaleController.initial();

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: localeController,
        builder: (context, _) => MaterialApp(
          locale: localeController.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: DashboardScreen(localeController: localeController),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Flutter repositories yet'), findsOneWidget);
    expect(find.text('0 repositories'), findsOneWidget);
    expect(find.text('Link Repo'), findsOneWidget);

    await tester.tap(find.text('Kotlin'));
    await tester.pumpAndSettle();

    expect(find.text('No Kotlin repositories yet'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Subscription'), findsOneWidget);
    expect(find.text('Delete Account & Data'), findsOneWidget);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('الإعدادات'), findsNWidgets(2));
    expect(find.text('الاشتراك'), findsOneWidget);
    expect(find.text('حذف الحساب والبيانات'), findsOneWidget);
  });
}
