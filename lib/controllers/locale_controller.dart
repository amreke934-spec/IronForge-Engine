import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and broadcasts the active display locale across the application.
class LocaleController extends ChangeNotifier {
  LocaleController._(this._locale);

  static const String _storageKey = 'forge_command_locale';

  Locale _locale;
  Locale get locale => _locale;

  bool get isArabic => _locale.languageCode == 'ar';

  static Future<LocaleController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCode = prefs.getString(_storageKey);
    final initialLocale =
        savedCode == 'ar' ? const Locale('ar') : const Locale('en');
    return LocaleController._(initialLocale);
  }

  /// Creates an in-memory controller useful for widget tests.
  factory LocaleController.initial([Locale locale = const Locale('en')]) {
    return LocaleController._(locale);
  }

  Future<void> setLocale(Locale newLocale) async {
    if (_locale.languageCode == newLocale.languageCode) return;
    _locale = newLocale;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, newLocale.languageCode);
  }

  /// Clears all locally persisted preferences during account & data deletion.
  Future<void> clearAllUserData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
