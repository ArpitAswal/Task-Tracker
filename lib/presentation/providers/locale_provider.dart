import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';

class LocaleProvider with ChangeNotifier {
  Locale _locale = const Locale('en');
  SharedPreferences? _prefs;
  bool _isInitialized = false;
  bool _disposed = false;
  String? _errorMessage;

  Locale get locale => _locale;
  bool get isEnglish => _locale.languageCode == 'en';
  bool get isHindi => _locale.languageCode == 'hi';
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // Supported locales
  static const List<Locale> supportedLocales = [
    Locale('en', ''), // English
    Locale('hi', ''), // Hindi
  ];

  // Initialize locale from storage
  Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final savedLocale = _prefs?.getString(StorageKeys.locale);

      if (savedLocale != null) {
        _locale = Locale(savedLocale);
      }
      _isInitialized = true;
    } catch (e) {
      // Fall back to default locale on storage error
      _errorMessage = e.toString();
      _isInitialized = true;
      debugPrint('LocaleProvider init failed: $e');
    } finally {
      notifyListeners();
    }
  }

  // Set locale
  Future<void> setLocale(Locale locale) async {
    if (!supportedLocales.contains(locale)) return;
    if (_locale == locale) return;

    _locale = locale;
    notifyListeners();

    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setString(StorageKeys.locale, locale.languageCode);
    } catch (e) {
      debugPrint('Failed to persist locale: $e');
    }
  }

  // Set English
  Future<void> setEnglish() async {
    await setLocale(const Locale('en'));
  }

  // Set Hindi
  Future<void> setHindi() async {
    await setLocale(const Locale('hi'));
  }

  // Toggle between English and Hindi
  Future<void> toggleLocale() async {
    if (_locale.languageCode == 'en') {
      await setHindi();
    } else {
      await setEnglish();
    }
  }

  // Get locale name for display
  String getLocaleName(String languageCode) {
    switch (languageCode) {
      case 'en':
        return 'English';
      case 'hi':
        return 'हिन्दी';
      default:
        return languageCode;
    }
  }

  String get currentLocaleName => getLocaleName(_locale.languageCode);
}
