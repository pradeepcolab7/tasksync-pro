import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../theme/app_theme.dart';

/// Persists user UI preferences across sessions on Web and mobile.
class SettingsPersistence {
  SettingsPersistence._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _themeKey = 'tasksync_pref_theme';
  static const _accentKey = 'tasksync_pref_accent';
  static const _fontScaleKey = 'tasksync_pref_font_scale';
  static const _localeKey = 'tasksync_pref_locale';

  static Future<AppThemeChoice?> loadThemeChoice() async {
    try {
      final raw = await _storage.read(key: _themeKey);
      if (raw == null) return null;
      return AppThemeChoice.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => AppThemeChoice.system,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveThemeChoice(AppThemeChoice choice) async {
    try {
      await _storage.write(key: _themeKey, value: choice.name);
    } catch (_) {}
  }

  static Future<Color?> loadAccentColor() async {
    try {
      final raw = await _storage.read(key: _accentKey);
      if (raw == null) return null;
      final val = int.tryParse(raw);
      return val != null ? Color(val) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveAccentColor(Color color) async {
    try {
      await _storage.write(key: _accentKey, value: color.toARGB32().toString());
    } catch (_) {}
  }

  static Future<double?> loadFontScale() async {
    try {
      final raw = await _storage.read(key: _fontScaleKey);
      if (raw == null) return null;
      return double.tryParse(raw)?.clamp(0.85, 1.35);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveFontScale(double scale) async {
    try {
      await _storage.write(key: _fontScaleKey, value: scale.toStringAsFixed(2));
    } catch (_) {}
  }

  static Future<Locale?> loadLocale() async {
    try {
      final raw = await _storage.read(key: _localeKey);
      if (raw == null || raw.isEmpty) return null;
      return Locale(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLocale(Locale locale) async {
    try {
      await _storage.write(key: _localeKey, value: locale.languageCode);
    } catch (_) {}
  }
}
