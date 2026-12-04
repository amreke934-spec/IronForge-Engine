import 'package:flutter/widgets.dart';
import '../models/repository_item.dart';
import '../widgets/floating_bottom_nav.dart';
import 'app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}

extension BuildStatusL10n on BuildStatus {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        BuildStatus.succeeded => l10n.statusSucceeded,
        BuildStatus.running => l10n.statusRunning,
        BuildStatus.failed => l10n.statusFailed,
      };
}

extension DashboardTabL10n on DashboardTab {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        DashboardTab.home => l10n.navHome,
        DashboardTab.history => l10n.navHistory,
        DashboardTab.settings => l10n.navSettings,
      };
}

extension RelativeTimeL10n on RelativeTime {
  String localized(AppLocalizations l10n) => switch (unit) {
        RelativeTimeUnit.justNow => l10n.justNow,
        RelativeTimeUnit.minutes => l10n.minutesAgo(value),
        RelativeTimeUnit.hours => l10n.hoursAgo(value),
        RelativeTimeUnit.days => l10n.daysAgo(value),
      };
}
