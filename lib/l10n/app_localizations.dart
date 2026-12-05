import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = locale;

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];

  String get appTitle;
  String get loginTagline;
  String get continueWithGithub;
  String get termsOfService;
  String get privacyPolicy;
  String get termsSummary;
  String get privacySummary;
  String get close;
  String get authorizeTitle;
  String get githubAccountPreview;
  String get requestedPermissions;
  String get permissionProfile;
  String get permissionRepos;
  String get authorizeAndContinue;
  String get cancel;
  String get githubLabel;
  String get accountAndSignOutTooltip;
  String get flutterStack;
  String get kotlinStack;
  String get flutterRepositories;
  String get kotlinRepositories;
  String repositoriesCount(int count);
  String get statusSucceeded;
  String get statusRunning;
  String get statusFailed;
  String get buildAction;
  String get buildingAction;
  String get triggerWorkflow;
  String triggerWorkflowSubtitle(String stack);
  String get repositoryLabel;
  String get branchLabel;
  String get pipelineLabel;
  String get startBuild;
  String get githubSessionConnected;
  String get githubAccountConnected;
  String get switchGithubAccount;
  String get signOut;
  String get navHome;
  String get navHistory;
  String get navSettings;
  String get buildHistory;
  String runsCount(int count);
  String get settingsTitle;
  String get manageAccount;
  String get languageSection;
  String get appLanguageTitle;
  String get appLanguageSubtitle;
  String get languageEnglish;
  String get languageArabic;
  String get workflowPreferences;
  String get buildNotificationsTitle;
  String get buildNotificationsSubtitle;
  String get autoRefreshTitle;
  String get autoRefreshSubtitle;
  String get compactLogsTitle;
  String get compactLogsSubtitle;
  String get accountAndDataSection;
  String get deleteAccountTitle;
  String get deleteAccountSubtitle;
  String get deleteAccountConfirmTitle;
  String get deleteAccountConfirmBody;
  String get deleteBulletSession;
  String get deleteBulletPrefs;
  String get deleteBulletHistory;
  String get confirmDeleteAccount;
  String get accountDeletedMessage;
  String get justNow;
  String minutesAgo(int count);
  String hoursAgo(int count);
  String daysAgo(int count);
  String get subscriptionSection;
  String get subscriptionTierLabel;
  String get tierFree;
  String get tierVip;
  String get tierFreeDescription;
  String get tierVipDescription;
  String get linkRepositoryAction;
  String get linkRepositoryTitle;
  String get repositoryNameLabel;
  String get repositoryNameHint;
  String get repositoryUrlLabel;
  String get repositoryUrlHint;
  String get defaultBranchLabel;
  String get techStackLabel;
  String get appIconLabel;
  String get uploadIconAction;
  String get changeIconAction;
  String get saveRepositoryAction;
  String get invalidGithubUrlError;
  String get invalidRepoNameError;
  String get iconUploadedMessage;
  String get repoLinkedMessage;
  String get deletingAccountAction;
  String get githubProviderDisabledError;
  String get reauthCancelledError;
  String get popupBlockedError;
  String get firebaseAccountConnected;
  String get firebaseSyncError;
  String get syncGithubAction;
  String get syncingGithubAction;
  String githubSyncedMessage(int count);
  String emptyReposTitle(String stack);
  String get emptyReposSubtitle;
  String get emptyHistoryTitle;
  String get emptyHistorySubtitle;
  String get workflowDispatchedMessage;
  String get refreshPrivateReposAction;
  String get buildApkAction;
  String get startApkBuild;
  String get workflowAutoConfiguredMessage;
  String apkReadyToast(String artifactName);
  String get viewOnGithubAction;
  String get runUrlCopiedMessage;
  String get githubTokenRequiredError;
  String get githubWorkflowPermissionError;
  String get githubWorkflowScopeError;
  String get githubActionsDisabledError;
  String buildFailedMessage(String repoName);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }
  return AppLocalizationsEn();
}
