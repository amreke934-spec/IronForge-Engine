import 'app_localizations.dart';

class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([super.locale = 'en']);

  @override
  String get appTitle => 'Forge Command';

  @override
  String get loginTagline =>
      'Your engineering workspace, ready wherever you deploy.';

  @override
  String get continueWithGithub => 'Continue with GitHub';

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get termsSummary =>
      'Forge Command provides a mobile engineering interface for monitoring repositories and release pipelines. By signing in with GitHub, you agree to use the workspace solely for authorized repositories and in accordance with applicable platform policies.';

  @override
  String get privacySummary =>
      'Forge Command respects your developer privacy. When connected, only your public profile identifier and authorized repository metadata are displayed locally on your device. No credentials or source code are stored by this preview interface.';

  @override
  String get close => 'Close';

  @override
  String get authorizeTitle => 'Authorize Forge Command';

  @override
  String get githubAccountPreview => 'GitHub account preview';

  @override
  String get requestedPermissions => 'Requested permissions';

  @override
  String get permissionProfile => 'Read profile identity and email address';

  @override
  String get permissionRepos => 'View repository and workflow status';

  @override
  String get authorizeAndContinue => 'Authorize & Continue';

  @override
  String get cancel => 'Cancel';

  @override
  String get githubLabel => 'GitHub';

  @override
  String get accountAndSignOutTooltip => 'Account & Sign Out';

  @override
  String get flutterStack => 'Flutter';

  @override
  String get kotlinStack => 'Kotlin';

  @override
  String get flutterRepositories => 'Flutter Repositories';

  @override
  String get kotlinRepositories => 'Kotlin Repositories';

  @override
  String repositoriesCount(int count) => '$count repositories';

  @override
  String get statusSucceeded => 'Succeeded';

  @override
  String get statusRunning => 'Running';

  @override
  String get statusFailed => 'Failed';

  @override
  String get buildAction => 'Build';

  @override
  String get buildingAction => 'Building…';

  @override
  String get triggerWorkflow => 'Trigger Workflow';

  @override
  String triggerWorkflowSubtitle(String stack) =>
      'Trigger the $stack build pipeline for this repository.';

  @override
  String get repositoryLabel => 'Repository';

  @override
  String get branchLabel => 'Branch';

  @override
  String get pipelineLabel => 'Pipeline';

  @override
  String get startBuild => 'Start Build';

  @override
  String get githubSessionConnected => 'GitHub Session Connected';

  @override
  String get githubAccountConnected => 'GitHub Account Connected';

  @override
  String get switchGithubAccount => 'Switch GitHub Account';

  @override
  String get signOut => 'Sign Out';

  @override
  String get navHome => 'Home';

  @override
  String get navHistory => 'History';

  @override
  String get navSettings => 'Settings';

  @override
  String get buildHistory => 'Build History';

  @override
  String runsCount(int count) => '$count runs';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get manageAccount => 'Manage';

  @override
  String get languageSection => 'Language';

  @override
  String get appLanguageTitle => 'App Language';

  @override
  String get appLanguageSubtitle => 'Choose your preferred display language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get workflowPreferences => 'Workflow Preferences';

  @override
  String get buildNotificationsTitle => 'Build Notifications';

  @override
  String get buildNotificationsSubtitle => 'Alert when runs succeed or fail';

  @override
  String get autoRefreshTitle => 'Auto-Refresh Status';

  @override
  String get autoRefreshSubtitle => 'Keep pipeline states updated';

  @override
  String get compactLogsTitle => 'Compact Console Output';

  @override
  String get compactLogsSubtitle => 'Hide verbose package resolution lines';

  @override
  String get accountAndDataSection => 'Account & Data';

  @override
  String get deleteAccountTitle => 'Delete Account & Data';

  @override
  String get deleteAccountSubtitle =>
      'Permanently delete your account, repositories, and data';

  @override
  String get deleteAccountConfirmTitle => 'Delete Account & Data';

  @override
  String get deleteAccountConfirmBody =>
      'This permanently deletes your Firebase Auth account and erases your profile, linked repositories, build history, uploaded icons, and local preferences.';

  @override
  String get deleteBulletSession =>
      'Permanently delete your GitHub & Firebase Auth session';

  @override
  String get deleteBulletPrefs =>
      'Erase your profile and linked repositories from Firestore';

  @override
  String get deleteBulletHistory =>
      'Remove build logs, app icons, and local preferences';

  @override
  String get confirmDeleteAccount => 'Permanently Delete';

  @override
  String get accountDeletedMessage =>
      'Your account and all associated data have been deleted.';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) => '${count}m ago';

  @override
  String hoursAgo(int count) => '${count}h ago';

  @override
  String daysAgo(int count) => '${count}d ago';

  @override
  String get subscriptionSection => 'Subscription';

  @override
  String get subscriptionTierLabel => 'Current Plan';

  @override
  String get tierFree => 'Free';

  @override
  String get tierVip => 'VIP';

  @override
  String get tierFreeDescription =>
      'Standard build queue and repository linking';

  @override
  String get tierVipDescription =>
      'Priority build runners and unlimited workspaces';

  @override
  String get linkRepositoryAction => 'Link Repo';

  @override
  String get linkRepositoryTitle => 'Link GitHub Repository';

  @override
  String get repositoryNameLabel => 'Repository Name';

  @override
  String get repositoryNameHint => 'my-mobile-app';

  @override
  String get repositoryUrlLabel => 'GitHub Repository URL';

  @override
  String get repositoryUrlHint => 'https://github.com/owner/repository';

  @override
  String get defaultBranchLabel => 'Default Branch';

  @override
  String get techStackLabel => 'Technology';

  @override
  String get appIconLabel => 'App Icon (Optional)';

  @override
  String get uploadIconAction => 'Upload Icon';

  @override
  String get changeIconAction => 'Change Icon';

  @override
  String get saveRepositoryAction => 'Link Repository';

  @override
  String get invalidGithubUrlError =>
      'Enter a valid https://github.com/owner/repo URL';

  @override
  String get invalidRepoNameError => 'Enter a repository name';

  @override
  String get iconUploadedMessage => 'App icon saved to Storage';

  @override
  String get repoLinkedMessage => 'Repository linked to your workspace';

  @override
  String get deletingAccountAction => 'Deleting Account…';

  @override
  String get githubProviderDisabledError =>
      'Enable GitHub Sign-In in Firebase Console (Authentication → Sign-in method).';

  @override
  String get reauthCancelledError =>
      'Please re-authenticate with GitHub to confirm account deletion.';

  @override
  String get popupBlockedError =>
      'Please allow popups in your browser and try again.';

  @override
  String get firebaseAccountConnected => 'Firebase Session Connected';

  @override
  String get firebaseSyncError =>
      'Unable to sync with Firebase. Please try again.';

  @override
  String get syncGithubAction => 'Sync GitHub';

  @override
  String get syncingGithubAction => 'Syncing…';

  @override
  String githubSyncedMessage(int count) => count > 0
      ? 'Synced $count repositories from GitHub'
      : 'GitHub account synced';

  @override
  String emptyReposTitle(String stack) => 'No $stack repositories yet';

  @override
  String get emptyReposSubtitle =>
      'Sync from your GitHub account or link a repository URL directly.';

  @override
  String get emptyHistoryTitle => 'No build runs yet';

  @override
  String get emptyHistorySubtitle =>
      'GitHub Actions runs and triggered builds will appear here.';

  @override
  String get workflowDispatchedMessage =>
      'Workflow dispatched on GitHub Actions';

  @override
  String get refreshPrivateReposAction => 'Include private repos';

  @override
  String get buildApkAction => 'Build APK';

  @override
  String get startApkBuild => 'Start APK Build';

  @override
  String get workflowAutoConfiguredMessage =>
      'APK workflow configured & started on GitHub Actions';

  @override
  String apkReadyToast(String artifactName) => 'APK ready: $artifactName';

  @override
  String get viewOnGithubAction => 'Copy Run URL';

  @override
  String get runUrlCopiedMessage => 'GitHub Actions run link copied';

  @override
  String get githubTokenRequiredError =>
      'Authorize GitHub access to trigger builds and download APKs.';

  @override
  String get githubWorkflowPermissionError =>
      'Missing GitHub write permission to configure workflow in this repository.';

  @override
  String get githubWorkflowScopeError =>
      'Grant GitHub workflow permission when prompted (or sign out and sign in again) to set up APK builds.';

  @override
  String get githubActionsDisabledError =>
      'GitHub Actions is disabled for this repository. Enable it in repository Settings → Actions.';

  @override
  String buildFailedMessage(String repoName) =>
      'APK build failed for $repoName';
}
