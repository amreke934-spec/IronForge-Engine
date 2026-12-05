export type AppLocale = 'en' | 'ar';

export type RelativeTimeToken =
  | { unit: 'justNow' }
  | { unit: 'minutes'; value: number }
  | { unit: 'hours'; value: number }
  | { unit: 'days'; value: number };

export interface AppTranslations {
  appTitle: string;
  loginTagline: string;
  continueWithGithub: string;
  termsOfService: string;
  privacyPolicy: string;
  termsSummary: string;
  privacySummary: string;
  close: string;
  authorizeTitle: string;
  githubAccountPreview: string;
  requestedPermissions: string;
  permissionProfile: string;
  permissionRepos: string;
  authorizeAndContinue: string;
  cancel: string;
  githubLabel: string;
  accountAndSignOutTooltip: string;
  flutterStack: string;
  kotlinStack: string;
  flutterRepositories: string;
  kotlinRepositories: string;
  repositoriesCount: (count: number) => string;
  statusSucceeded: string;
  statusRunning: string;
  statusFailed: string;
  buildAction: string;
  buildingAction: string;
  triggerWorkflow: string;
  triggerWorkflowSubtitle: (stack: string) => string;
  repositoryLabel: string;
  branchLabel: string;
  pipelineLabel: string;
  startBuild: string;
  githubSessionConnected: string;
  githubAccountConnected: string;
  switchGithubAccount: string;
  signOut: string;
  navHome: string;
  navHistory: string;
  navSettings: string;
  buildHistory: string;
  runsCount: (count: number) => string;
  settingsTitle: string;
  manageAccount: string;
  languageSection: string;
  appLanguageTitle: string;
  appLanguageSubtitle: string;
  languageEnglish: string;
  languageArabic: string;
  workflowPreferences: string;
  buildNotificationsTitle: string;
  buildNotificationsSubtitle: string;
  autoRefreshTitle: string;
  autoRefreshSubtitle: string;
  compactLogsTitle: string;
  compactLogsSubtitle: string;
  accountAndDataSection: string;
  deleteAccountTitle: string;
  deleteAccountSubtitle: string;
  deleteAccountConfirmTitle: string;
  deleteAccountConfirmBody: string;
  deleteBulletSession: string;
  deleteBulletPrefs: string;
  deleteBulletHistory: string;
  confirmDeleteAccount: string;
  accountDeletedMessage: string;
  subscriptionSection: string;
  subscriptionTierLabel: string;
  tierFree: string;
  tierVip: string;
  tierFreeDescription: string;
  tierVipDescription: string;
  linkRepositoryAction: string;
  linkRepositoryTitle: string;
  repositoryNameLabel: string;
  repositoryNameHint: string;
  repositoryUrlLabel: string;
  repositoryUrlHint: string;
  defaultBranchLabel: string;
  techStackLabel: string;
  appIconLabel: string;
  uploadIconAction: string;
  changeIconAction: string;
  saveRepositoryAction: string;
  invalidGithubUrlError: string;
  invalidRepoNameError: string;
  invalidIconError: string;
  iconUploadedMessage: string;
  repoLinkedMessage: string;
  deletingAccountAction: string;
  githubProviderDisabledError: string;
  reauthCancelledError: string;
  popupBlockedError: string;
  firebaseAccountConnected: string;
  firebaseSyncError: string;
  syncGithubAction: string;
  syncingGithubAction: string;
  githubSyncedMessage: (count: number) => string;
  emptyReposTitle: (stack: string) => string;
  emptyReposSubtitle: string;
  emptyHistoryTitle: string;
  emptyHistorySubtitle: string;
  workflowDispatchedMessage: string;
  refreshPrivateReposAction: string;
  buildApkAction: string;
  startApkBuild: string;
  workflowAutoConfiguredMessage: string;
  apkReadyToast: (artifactName: string) => string;
  downloadApkAction: string;
  downloadingApkAction: string;
  viewOnGithubAction: string;
  apkDownloadedMessage: (filename: string) => string;
  githubTokenRequiredError: string;
  githubWorkflowPermissionError: string;
  githubWorkflowScopeError: string;
  githubActionsDisabledError: string;
  buildFailedMessage: (repoName: string) => string;
  formatRelativeTime: (token: RelativeTimeToken) => string;
}

export const TRANSLATIONS: Record<AppLocale, AppTranslations> = {
  en: {
    appTitle: 'Forge Command',
    loginTagline: 'Your engineering workspace, ready wherever you deploy.',
    continueWithGithub: 'Continue with GitHub',
    termsOfService: 'Terms of Service',
    privacyPolicy: 'Privacy Policy',
    termsSummary:
      'Forge Command provides a mobile engineering interface for monitoring repositories and release pipelines. By signing in with GitHub, you agree to use the workspace solely for authorized repositories and in accordance with applicable platform policies.',
    privacySummary:
      'Forge Command respects your developer privacy. When connected, only your public profile identifier and authorized repository metadata are displayed locally on your device. No credentials or source code are stored by this interface.',
    close: 'Close',
    authorizeTitle: 'Authorize Forge Command',
    githubAccountPreview: 'GitHub account',
    requestedPermissions: 'Requested permissions',
    permissionProfile: 'Read profile identity and email address',
    permissionRepos: 'View repository and workflow status',
    authorizeAndContinue: 'Authorize & Continue',
    cancel: 'Cancel',
    githubLabel: 'GitHub',
    accountAndSignOutTooltip: 'Account & Sign Out',
    flutterStack: 'Flutter',
    kotlinStack: 'Kotlin',
    flutterRepositories: 'Flutter Repositories',
    kotlinRepositories: 'Kotlin Repositories',
    repositoriesCount: (count) => `${count} repositories`,
    statusSucceeded: 'Succeeded',
    statusRunning: 'Running',
    statusFailed: 'Failed',
    buildAction: 'Build',
    buildingAction: 'Building…',
    triggerWorkflow: 'Trigger Workflow',
    triggerWorkflowSubtitle: (stack) =>
      `Trigger the ${stack} build pipeline for this repository.`,
    repositoryLabel: 'Repository',
    branchLabel: 'Branch',
    pipelineLabel: 'Pipeline',
    startBuild: 'Start Build',
    githubSessionConnected: 'GitHub Session Connected',
    githubAccountConnected: 'GitHub Account Connected',
    switchGithubAccount: 'Switch GitHub Account',
    signOut: 'Sign Out',
    navHome: 'Home',
    navHistory: 'History',
    navSettings: 'Settings',
    buildHistory: 'Build History',
    runsCount: (count) => `${count} runs`,
    settingsTitle: 'Settings',
    manageAccount: 'Manage',
    languageSection: 'Language',
    appLanguageTitle: 'App Language',
    appLanguageSubtitle: 'Choose your preferred display language',
    languageEnglish: 'English',
    languageArabic: 'العربية',
    workflowPreferences: 'Workflow Preferences',
    buildNotificationsTitle: 'Build Notifications',
    buildNotificationsSubtitle: 'Alert when runs succeed or fail',
    autoRefreshTitle: 'Auto-Refresh Status',
    autoRefreshSubtitle: 'Keep pipeline states updated',
    compactLogsTitle: 'Compact Console Output',
    compactLogsSubtitle: 'Hide verbose package resolution lines',
    accountAndDataSection: 'Account & Data',
    deleteAccountTitle: 'Delete Account & Data',
    deleteAccountSubtitle: 'Permanently delete your account, repositories, and data',
    deleteAccountConfirmTitle: 'Delete Account & Data',
    deleteAccountConfirmBody:
      'This permanently deletes your Firebase Auth account and erases your profile, linked repositories, build history, uploaded icons, and local preferences.',
    deleteBulletSession: 'Permanently delete your GitHub & Firebase Auth session',
    deleteBulletPrefs: 'Erase your profile and linked repositories from Firestore',
    deleteBulletHistory: 'Remove build logs, app icons, and local preferences',
    confirmDeleteAccount: 'Permanently Delete',
    accountDeletedMessage: 'Your account and all associated data have been deleted.',
    subscriptionSection: 'Subscription',
    subscriptionTierLabel: 'Current Plan',
    tierFree: 'Free',
    tierVip: 'VIP',
    tierFreeDescription: 'Standard build queue and repository linking',
    tierVipDescription: 'Priority build runners and unlimited workspaces',
    linkRepositoryAction: 'Link Repo',
    linkRepositoryTitle: 'Link GitHub Repository',
    repositoryNameLabel: 'Repository Name',
    repositoryNameHint: 'my-mobile-app',
    repositoryUrlLabel: 'GitHub Repository URL',
    repositoryUrlHint: 'https://github.com/owner/repository',
    defaultBranchLabel: 'Default Branch',
    techStackLabel: 'Technology',
    appIconLabel: 'App Icon (Optional)',
    uploadIconAction: 'Upload Icon',
    changeIconAction: 'Change Icon',
    saveRepositoryAction: 'Link Repository',
    invalidGithubUrlError: 'Enter a valid https://github.com/owner/repo URL',
    invalidRepoNameError: 'Enter a repository name',
    invalidIconError: 'Select a PNG, JPG, or WebP image under 2 MB',
    iconUploadedMessage: 'App icon saved to Storage',
    repoLinkedMessage: 'Repository linked to your workspace',
    deletingAccountAction: 'Deleting Account…',
    githubProviderDisabledError:
      'Enable GitHub Sign-In in Firebase Console (Authentication → Sign-in method).',
    reauthCancelledError:
      'Please re-authenticate with GitHub to confirm account deletion.',
    popupBlockedError: 'Please allow popups in your browser and try again.',
    firebaseAccountConnected: 'Firebase Session Connected',
    firebaseSyncError: 'Unable to sync with Firebase. Please try again.',
    syncGithubAction: 'Sync GitHub',
    syncingGithubAction: 'Syncing…',
    githubSyncedMessage: (count) =>
      count > 0
        ? `Synced ${count} repositories from GitHub`
        : 'GitHub account synced',
    emptyReposTitle: (stack) => `No ${stack} repositories yet`,
    emptyReposSubtitle:
      'Sync from your GitHub account or link a repository URL directly.',
    emptyHistoryTitle: 'No build runs yet',
    emptyHistorySubtitle:
      'GitHub Actions runs and triggered builds will appear here.',
    workflowDispatchedMessage: 'Workflow dispatched on GitHub Actions',
    refreshPrivateReposAction: 'Include private repos',
    buildApkAction: 'Build APK',
    startApkBuild: 'Start APK Build',
    workflowAutoConfiguredMessage:
      'APK workflow configured & started on GitHub Actions',
    apkReadyToast: (artifactName) => `APK ready: ${artifactName}`,
    downloadApkAction: 'Download APK',
    downloadingApkAction: 'Downloading APK…',
    viewOnGithubAction: 'View Run',
    apkDownloadedMessage: (filename) => `Downloaded ${filename}`,
    githubTokenRequiredError:
      'Authorize GitHub access to trigger builds and download APKs.',
    githubWorkflowPermissionError:
      'Missing GitHub write permission to configure workflow in this repository.',
    githubWorkflowScopeError:
      'Grant GitHub workflow permission when prompted (or sign out and sign in again) to set up APK builds.',
    githubActionsDisabledError:
      'GitHub Actions is disabled for this repository. Enable it in repository Settings → Actions.',
    buildFailedMessage: (repoName) => `APK build failed for ${repoName}`,
    formatRelativeTime: (token) => {
      switch (token.unit) {
        case 'justNow':
          return 'Just now';
        case 'minutes':
          return `${token.value}m ago`;
        case 'hours':
          return `${token.value}h ago`;
        case 'days':
          return `${token.value}d ago`;
      }
    },
  },
  ar: {
    appTitle: 'Forge Command',
    loginTagline: 'مساحة عملك الهندسية، جاهزة أينما تنشر تطبيقاتك.',
    continueWithGithub: 'المتابعة عبر GitHub',
    termsOfService: 'شروط الاستخدام',
    privacyPolicy: 'سياسة الخصوصية',
    termsSummary:
      'يوفر تطبيق Forge Command واجهة موبايل هندسية لمتابعة المستودعات ومسارات الإصدار. بتسجيل الدخول عبر GitHub، فإنك توافق على استخدام مساحة العمل للمستودعات المصرح بها فقط ووفقاً لسياسات المنصة المعتمدة.',
    privacySummary:
      'يحترم Forge Command خصوصية المطورين. عند الاتصال، يتم عرض معرّف ملفك العام وبيانات المستودعات المصرح بها على جهازك فقط. لا تقوم هذه الواجهة بتخزين أي بيانات اعتماد أو شيفرة برمجية.',
    close: 'إغلاق',
    authorizeTitle: 'تفويض Forge Command',
    githubAccountPreview: 'حساب GitHub',
    requestedPermissions: 'الصلاحيات المطلوبة',
    permissionProfile: 'قراءة هوية الملف الشخصي والبريد الإلكتروني',
    permissionRepos: 'عرض حالة المستودعات وسير العمل',
    authorizeAndContinue: 'تفويض ومتابعة',
    cancel: 'إلغاء',
    githubLabel: 'GitHub',
    accountAndSignOutTooltip: 'الحساب وتسجيل الخروج',
    flutterStack: 'Flutter',
    kotlinStack: 'Kotlin',
    flutterRepositories: 'مستودعات Flutter',
    kotlinRepositories: 'مستودعات Kotlin',
    repositoriesCount: (count) => `${count} مستودعات`,
    statusSucceeded: 'ناجح',
    statusRunning: 'قيد التشغيل',
    statusFailed: 'فشل',
    buildAction: 'بناء',
    buildingAction: 'جارٍ البناء…',
    triggerWorkflow: 'تشغيل مسار العمل',
    triggerWorkflowSubtitle: (stack) =>
      `تشغيل مسار بناء ${stack} لهذا المستودع.`,
    repositoryLabel: 'المستودع',
    branchLabel: 'الفرع',
    pipelineLabel: 'المسار',
    startBuild: 'بدء البناء',
    githubSessionConnected: 'جلسة GitHub متصلة',
    githubAccountConnected: 'حساب GitHub متصل',
    switchGithubAccount: 'تبديل حساب GitHub',
    signOut: 'تسجيل الخروج',
    navHome: 'الرئيسية',
    navHistory: 'السجل',
    navSettings: 'الإعدادات',
    buildHistory: 'سجل البناء',
    runsCount: (count) => `${count} عمليات`,
    settingsTitle: 'الإعدادات',
    manageAccount: 'إدارة',
    languageSection: 'اللغة',
    appLanguageTitle: 'لغة التطبيق',
    appLanguageSubtitle: 'اختر لغة العرض المفضلة لديك',
    languageEnglish: 'English',
    languageArabic: 'العربية',
    workflowPreferences: 'تفضيلات سير العمل',
    buildNotificationsTitle: 'إشعارات البناء',
    buildNotificationsSubtitle: 'تنبيه عند نجاح أو فشل العمليات',
    autoRefreshTitle: 'تحديث الحالة تلقائياً',
    autoRefreshSubtitle: 'إبقاء حالات المسارات محدثة',
    compactLogsTitle: 'سجل مختصر',
    compactLogsSubtitle: 'إخفاء أسطر تهيئة الحزم التفصيلية',
    accountAndDataSection: 'الحساب والبيانات',
    deleteAccountTitle: 'حذف الحساب والبيانات',
    deleteAccountSubtitle: 'حذف حسابك ومستودعاتك وجميع بياناتك نهائياً',
    deleteAccountConfirmTitle: 'حذف الحساب والبيانات',
    deleteAccountConfirmBody:
      'سيؤدي هذا إلى حذف حسابك في Firebase Auth نهائياً ومسح ملفك الشخصي والمستودعات المرتبطة وسجل البناء والأيقونات المرفوعة والتفضيلات المحلية.',
    deleteBulletSession: 'حذف جلسة GitHub وحساب Firebase نهائياً',
    deleteBulletPrefs: 'مسح الملف الشخصي والمستودعات المرتبطة من Firestore',
    deleteBulletHistory: 'إزالة سجلات البناء وأيقونات التطبيقات والتفضيلات المحلية',
    confirmDeleteAccount: 'تأكيد الحذف النهائي',
    accountDeletedMessage: 'تم حذف حسابك وجميع بياناتك بنجاح.',
    subscriptionSection: 'الاشتراك',
    subscriptionTierLabel: 'الباقة الحالية',
    tierFree: 'مجاني',
    tierVip: 'VIP',
    tierFreeDescription: 'طابور بناء قياسي وربط المستودعات',
    tierVipDescription: 'أولوية عالية في البناء ومساحات عمل غير محدودة',
    linkRepositoryAction: 'ربط مستودع',
    linkRepositoryTitle: 'ربط مستودع GitHub',
    repositoryNameLabel: 'اسم المستودع',
    repositoryNameHint: 'my-mobile-app',
    repositoryUrlLabel: 'رابط مستودع GitHub',
    repositoryUrlHint: 'https://github.com/owner/repository',
    defaultBranchLabel: 'الفرع الافتراضي',
    techStackLabel: 'التقنية',
    appIconLabel: 'أيقونة التطبيق (اختياري)',
    uploadIconAction: 'رفع أيقونة',
    changeIconAction: 'تغيير الأيقونة',
    saveRepositoryAction: 'حفظ وربط المستودع',
    invalidGithubUrlError: 'أدخل رابط GitHub صحيح بصيغة https://github.com/owner/repo',
    invalidRepoNameError: 'أدخل اسم المستودع',
    invalidIconError: 'اختر صورة PNG أو JPG أو WebP بحجم أقل من 2 ميجابايت',
    iconUploadedMessage: 'تم حفظ أيقونة التطبيق في Storage',
    repoLinkedMessage: 'تم ربط المستودع بمساحة العمل',
    deletingAccountAction: 'جارٍ حذف الحساب…',
    githubProviderDisabledError:
      'يرجى تفعيل تسجيل الدخول عبر GitHub من لوحة تحكم Firebase (Authentication → Sign-in method).',
    reauthCancelledError:
      'يرجى إعادة المصادقة عبر GitHub لتأكيد حذف الحساب.',
    popupBlockedError: 'يرجى السماح بالنوافذ المنبثقة في المتصفح والمحاولة مجدداً.',
    firebaseAccountConnected: 'جلسة Firebase متصلة',
    firebaseSyncError: 'تعذر المزامنة مع Firebase. يرجى المحاولة مجدداً.',
    syncGithubAction: 'مزامنة GitHub',
    syncingGithubAction: 'جارٍ المزامنة…',
    githubSyncedMessage: (count) =>
      count > 0
        ? `تمت مزامنة ${count} مستودعات من GitHub`
        : 'تمت مزامنة حساب GitHub',
    emptyReposTitle: (stack) => `لا توجد مستودعات ${stack} بعد`,
    emptyReposSubtitle:
      'قم بالمزامنة مع حسابك على GitHub أو اربط رابط مستودع مباشرة.',
    emptyHistoryTitle: 'لا توجد عمليات بناء بعد',
    emptyHistorySubtitle:
      'ستظهر هنا تشغيلات GitHub Actions وعمليات البناء الخاصة بك.',
    workflowDispatchedMessage: 'تم تشغيل مسار العمل على GitHub Actions',
    refreshPrivateReposAction: 'جلب المستودعات الخاصة',
    buildApkAction: 'بناء APK',
    startApkBuild: 'بدء بناء APK',
    workflowAutoConfiguredMessage:
      'تم إعداد مسار بناء APK وتشغيله على GitHub Actions',
    apkReadyToast: (artifactName) => `ملف APK جاهز: ${artifactName}`,
    downloadApkAction: 'تحميل APK',
    downloadingApkAction: 'جارٍ تحميل APK…',
    viewOnGithubAction: 'عرض التشغيل',
    apkDownloadedMessage: (filename) => `تم تنزيل ${filename}`,
    githubTokenRequiredError:
      'يرجى تفويض صلاحيات GitHub لتشغيل البناء وتنزيل ملف APK.',
    githubWorkflowPermissionError:
      'لا تتوفر صلاحية الكتابة لإعداد مسار البناء في هذا المستودع.',
    githubWorkflowScopeError:
      'يرجى الموافقة على صلاحية سير العمل (workflow) في نافذة GitHub أو تسجيل الخروج وإعادة الدخول لإعداد مسار البناء.',
    githubActionsDisabledError:
      'تم تعطيل GitHub Actions في هذا المستودع. يرجى تفعيله من إعدادات المستودع (Settings → Actions).',
    buildFailedMessage: (repoName) => `فشل بناء APK لمستودع ${repoName}`,
    formatRelativeTime: (token) => {
      switch (token.unit) {
        case 'justNow':
          return 'الآن';
        case 'minutes':
          return `منذ ${token.value} د`;
        case 'hours':
          return `منذ ${token.value} س`;
        case 'days':
          return `منذ ${token.value} ي`;
      }
    },
  },
};
