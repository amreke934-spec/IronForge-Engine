import 'app_localizations.dart';

class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([super.locale = 'ar']);

  @override
  String get appTitle => 'Forge Command';

  @override
  String get loginTagline =>
      'مساحة عملك الهندسية، جاهزة أينما تنشر تطبيقاتك.';

  @override
  String get continueWithGithub => 'المتابعة عبر GitHub';

  @override
  String get termsOfService => 'شروط الاستخدام';

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get termsSummary =>
      'يوفر تطبيق Forge Command واجهة موبايل هندسية لمتابعة المستودعات ومسارات الإصدار. بتسجيل الدخول عبر GitHub، فإنك توافق على استخدام مساحة العمل للمستودعات المصرح بها فقط ووفقاً لسياسات المنصة المعتمدة.';

  @override
  String get privacySummary =>
      'يحترم Forge Command خصوصية المطورين. عند الاتصال، يتم عرض معرّف ملفك العام وبيانات المستودعات المصرح بها محلياً على جهازك فقط. لا تقوم هذه الواجهة التجريبية بتخزين أي بيانات اعتماد أو شيفرة برمجية.';

  @override
  String get close => 'إغلاق';

  @override
  String get authorizeTitle => 'تفويض Forge Command';

  @override
  String get githubAccountPreview => 'معاينة حساب GitHub';

  @override
  String get requestedPermissions => 'الصلاحيات المطلوبة';

  @override
  String get permissionProfile => 'قراءة هوية الملف الشخصي والبريد الإلكتروني';

  @override
  String get permissionRepos => 'عرض حالة المستودعات وسير العمل';

  @override
  String get authorizeAndContinue => 'تفويض ومتابعة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get githubLabel => 'GitHub';

  @override
  String get accountAndSignOutTooltip => 'الحساب وتسجيل الخروج';

  @override
  String get flutterStack => 'Flutter';

  @override
  String get kotlinStack => 'Kotlin';

  @override
  String get flutterRepositories => 'مستودعات Flutter';

  @override
  String get kotlinRepositories => 'مستودعات Kotlin';

  @override
  String repositoriesCount(int count) => '$count مستودعات';

  @override
  String get statusSucceeded => 'ناجح';

  @override
  String get statusRunning => 'قيد التشغيل';

  @override
  String get statusFailed => 'فشل';

  @override
  String get buildAction => 'بناء';

  @override
  String get buildingAction => 'جارٍ البناء…';

  @override
  String get triggerWorkflow => 'تشغيل مسار العمل';

  @override
  String triggerWorkflowSubtitle(String stack) =>
      'تشغيل مسار بناء $stack لهذا المستودع.';

  @override
  String get repositoryLabel => 'المستودع';

  @override
  String get branchLabel => 'الفرع';

  @override
  String get pipelineLabel => 'المسار';

  @override
  String get startBuild => 'بدء البناء';

  @override
  String get githubSessionConnected => 'جلسة GitHub متصلة';

  @override
  String get githubAccountConnected => 'حساب GitHub متصل';

  @override
  String get switchGithubAccount => 'تبديل حساب GitHub';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navHistory => 'السجل';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get buildHistory => 'سجل البناء';

  @override
  String runsCount(int count) => '$count عمليات';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get manageAccount => 'إدارة';

  @override
  String get languageSection => 'اللغة';

  @override
  String get appLanguageTitle => 'لغة التطبيق';

  @override
  String get appLanguageSubtitle => 'اختر لغة العرض المفضلة لديك';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get workflowPreferences => 'تفضيلات سير العمل';

  @override
  String get buildNotificationsTitle => 'إشعارات البناء';

  @override
  String get buildNotificationsSubtitle => 'تنبيه عند نجاح أو فشل العمليات';

  @override
  String get autoRefreshTitle => 'تحديث الحالة تلقائياً';

  @override
  String get autoRefreshSubtitle => 'إبقاء حالات المسارات محدثة';

  @override
  String get compactLogsTitle => 'سجل مختصر';

  @override
  String get compactLogsSubtitle => 'إخفاء أسطر تهيئة الحزم التفصيلية';

  @override
  String get accountAndDataSection => 'الحساب والبيانات';

  @override
  String get deleteAccountTitle => 'حذف الحساب والبيانات';

  @override
  String get deleteAccountSubtitle =>
      'حذف حسابك ومستودعاتك وجميع بياناتك نهائياً';

  @override
  String get deleteAccountConfirmTitle => 'حذف الحساب والبيانات';

  @override
  String get deleteAccountConfirmBody =>
      'سيؤدي هذا إلى حذف حسابك في Firebase Auth نهائياً ومسح ملفك الشخصي والمستودعات المرتبطة وسجل البناء والأيقونات المرفوعة والتفضيلات المحلية.';

  @override
  String get deleteBulletSession =>
      'حذف جلسة GitHub وحساب Firebase نهائياً';

  @override
  String get deleteBulletPrefs =>
      'مسح الملف الشخصي والمستودعات المرتبطة من Firestore';

  @override
  String get deleteBulletHistory =>
      'إزالة سجلات البناء وأيقونات التطبيقات والتفضيلات المحلية';

  @override
  String get confirmDeleteAccount => 'تأكيد الحذف النهائي';

  @override
  String get accountDeletedMessage =>
      'تم حذف حسابك وجميع بياناتك بنجاح.';

  @override
  String get justNow => 'الآن';

  @override
  String minutesAgo(int count) => 'منذ $count د';

  @override
  String hoursAgo(int count) => 'منذ $count س';

  @override
  String daysAgo(int count) => 'منذ $count ي';

  @override
  String get subscriptionSection => 'الاشتراك';

  @override
  String get subscriptionTierLabel => 'الباقة الحالية';

  @override
  String get tierFree => 'مجاني';

  @override
  String get tierVip => 'VIP';

  @override
  String get tierFreeDescription => 'طابور بناء قياسي وربط المستودعات';

  @override
  String get tierVipDescription =>
      'أولوية عالية في البناء ومساحات عمل غير محدودة';

  @override
  String get linkRepositoryAction => 'ربط مستودع';

  @override
  String get linkRepositoryTitle => 'ربط مستودع GitHub';

  @override
  String get repositoryNameLabel => 'اسم المستودع';

  @override
  String get repositoryNameHint => 'my-mobile-app';

  @override
  String get repositoryUrlLabel => 'رابط مستودع GitHub';

  @override
  String get repositoryUrlHint => 'https://github.com/owner/repository';

  @override
  String get defaultBranchLabel => 'الفرع الافتراضي';

  @override
  String get techStackLabel => 'التقنية';

  @override
  String get appIconLabel => 'أيقونة التطبيق (اختياري)';

  @override
  String get uploadIconAction => 'رفع أيقونة';

  @override
  String get changeIconAction => 'تغيير الأيقونة';

  @override
  String get saveRepositoryAction => 'حفظ وربط المستودع';

  @override
  String get invalidGithubUrlError =>
      'أدخل رابط GitHub صحيح بصيغة https://github.com/owner/repo';

  @override
  String get invalidRepoNameError => 'أدخل اسم المستودع';

  @override
  String get iconUploadedMessage => 'تم حفظ أيقونة التطبيق في Storage';

  @override
  String get repoLinkedMessage => 'تم ربط المستودع بمساحة العمل';

  @override
  String get deletingAccountAction => 'جارٍ حذف الحساب…';

  @override
  String get githubProviderDisabledError =>
      'يرجى تفعيل تسجيل الدخول عبر GitHub من لوحة تحكم Firebase (Authentication → Sign-in method).';

  @override
  String get reauthCancelledError =>
      'يرجى إعادة المصادقة عبر GitHub لتأكيد حذف الحساب.';

  @override
  String get popupBlockedError =>
      'يرجى السماح بالنوافذ المنبثقة في المتصفح والمحاولة مجدداً.';

  @override
  String get firebaseAccountConnected => 'جلسة Firebase متصلة';

  @override
  String get firebaseSyncError =>
      'تعذر المزامنة مع Firebase. يرجى المحاولة مجدداً.';

  @override
  String get syncGithubAction => 'مزامنة GitHub';

  @override
  String get syncingGithubAction => 'جارٍ المزامنة…';

  @override
  String githubSyncedMessage(int count) => count > 0
      ? 'تمت مزامنة $count مستودعات من GitHub'
      : 'تمت مزامنة حساب GitHub';

  @override
  String emptyReposTitle(String stack) => 'لا توجد مستودعات $stack بعد';

  @override
  String get emptyReposSubtitle =>
      'قم بالمزامنة مع حسابك على GitHub أو اربط رابط مستودع مباشرة.';

  @override
  String get emptyHistoryTitle => 'لا توجد عمليات بناء بعد';

  @override
  String get emptyHistorySubtitle =>
      'ستظهر هنا تشغيلات GitHub Actions وعمليات البناء الخاصة بك.';

  @override
  String get workflowDispatchedMessage =>
      'تم تشغيل مسار العمل على GitHub Actions';

  @override
  String get refreshPrivateReposAction => 'جلب المستودعات الخاصة';

  @override
  String get buildApkAction => 'بناء APK';

  @override
  String get startApkBuild => 'بدء بناء APK';

  @override
  String get workflowAutoConfiguredMessage =>
      'تم إعداد مسار بناء APK وتشغيله على GitHub Actions';

  @override
  String apkReadyToast(String artifactName) => 'ملف APK جاهز: $artifactName';

  @override
  String get viewOnGithubAction => 'نسخ رابط التشغيل';

  @override
  String get runUrlCopiedMessage => 'تم نسخ رابط تشغيل GitHub Actions';

  @override
  String get githubTokenRequiredError =>
      'يرجى تفويض صلاحيات GitHub لتشغيل البناء وتنزيل ملف APK.';

  @override
  String get githubWorkflowPermissionError =>
      'لا تتوفر صلاحية الكتابة لإعداد مسار البناء في هذا المستودع.';

  @override
  String get githubWorkflowScopeError =>
      'يرجى الموافقة على صلاحية سير العمل (workflow) في نافذة GitHub أو تسجيل الخروج وإعادة الدخول لإعداد مسار البناء.';

  @override
  String get githubActionsDisabledError =>
      'تم تعطيل GitHub Actions في هذا المستودع. يرجى تفعيله من إعدادات المستودع (Settings → Actions).';

  @override
  String buildFailedMessage(String repoName) => 'فشل بناء APK لمستودع $repoName';
}
