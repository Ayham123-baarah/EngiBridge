import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _languageKey = 'engibridge.ui.language';
  static const _themeKey = 'engibridge.ui.theme';
  Locale _locale = const Locale('en');
  ThemeMode _themeMode = ThemeMode.light;
  int _languageRevision = 0, _themeRevision = 0;
  Future<void> _writes = Future.value();

  Locale get locale => _locale;
  ThemeMode get themeMode => _themeMode;

  Future<void> restore() async {
    final languageRevision = _languageRevision;
    final themeRevision = _themeRevision;
    try {
      final values = await Future.wait([
        _storage.read(key: _languageKey),
        _storage.read(key: _themeKey),
      ]);
      if (languageRevision == _languageRevision) {
        _locale = Locale(values[0] == 'ar' ? 'ar' : 'en');
      }
      if (themeRevision == _themeRevision) {
        _themeMode = ThemeMode.values.firstWhere(
          (mode) => mode.name == values[1], orElse: () => ThemeMode.light);
      }
      notifyListeners();
    } catch (_) {
      // Preferences remain usable in memory when platform storage is unavailable.
    }
  }

  void setLanguage(String language) {
    if (!const ['en', 'ar'].contains(language) || _locale.languageCode == language) return;
    _languageRevision++;
    _locale = Locale(language);
    notifyListeners();
    _persist(_languageKey, language);
  }

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeRevision++;
    _themeMode = mode;
    notifyListeners();
    _persist(_themeKey, mode.name);
  }

  void _persist(String key, String value) {
    _writes = _writes.then((_) async {
      try {
        await _storage.write(key: key, value: value);
      } catch (_) {
        // A storage error must not prevent using the selected appearance.
      }
    });
    unawaited(_writes);
  }
}

final appPreferences = AppPreferences();
