import 'dart:async';
import 'dart:convert';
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
  int _languageRevision = 0, _themeRevision = 0, _soundRevision = 0;
  bool soundsEnabled = true;
  double soundVolume = .4;
  final soundCategories = <String,bool>{'interaction':true,'send':true,'incoming':true,'notification':true,'feedback':true};
  bool soundEnabled(String category) => soundsEnabled && (soundCategories[category] ?? false);
  void setSoundsEnabled(bool value) { soundsEnabled=value; _saveSounds(); }
  void setSoundVolume(double value) { soundVolume=value.clamp(0.0,1.0).toDouble(); _saveSounds(); }
  void setSoundCategory(String category,bool value) { if (!soundCategories.containsKey(category)) return; soundCategories[category]=value; _saveSounds(); }
  void _saveSounds() { _soundRevision++; notifyListeners(); _persist('engibridge.ui.sounds',jsonEncode({'enabled':soundsEnabled,'volume':soundVolume,'categories':soundCategories})); }
  Future<void> _writes = Future.value();

  Locale get locale => _locale;
  ThemeMode get themeMode => _themeMode;

  Future<void> restore() async {
    final languageRevision = _languageRevision;
    final themeRevision = _themeRevision;
    final soundRevision = _soundRevision;
    try {
      final values = await Future.wait([
        _storage.read(key: _languageKey),
        _storage.read(key: _themeKey),
        _storage.read(key: 'engibridge.ui.sounds'),
      ]);
      if (languageRevision == _languageRevision) {
        _locale = Locale(values[0] == 'ar' ? 'ar' : 'en');
      }
      if (themeRevision == _themeRevision) {
        _themeMode = ThemeMode.values.firstWhere(
          (mode) => mode.name == values[1], orElse: () => ThemeMode.light);
      }
      if (soundRevision == _soundRevision && values[2] != null) {
        try {
          final saved = jsonDecode(values[2]!) as Map;
          soundsEnabled = saved['enabled'] != false;
          soundVolume = ((saved['volume'] as num?) ?? .4).clamp(0.0,1.0).toDouble();
          final categories = saved['categories'];
          if (categories is Map) {
            for (final key in soundCategories.keys) { if (categories[key] is bool) { soundCategories[key] = categories[key] as bool; } }
          }
        } catch (_) { /* Keep sound defaults for malformed settings. */ }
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
