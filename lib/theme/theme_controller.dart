import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Manages and persists the active HELMIND visual theme across restarts.
class HelmindThemeController extends ChangeNotifier {
  static const String _storageKey = 'helmind_theme_mode';

  HelmindThemeMode _mode;
  bool _loaded = false;

  HelmindThemeController({
    HelmindThemeMode initialMode = HelmindThemeMode.light,
  }) : _mode = initialMode;

  HelmindThemeMode get mode => _mode;
  bool get isLoaded => _loaded;

  /// Loads the previously persisted theme from [SharedPreferences].
  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_storageKey);
      if (saved != null) {
        final HelmindThemeMode parsed = HelmindThemeModeX.fromKey(saved);
        if (parsed != _mode) {
          _mode = parsed;
          notifyListeners();
        }
      }
    } catch (_) {
      // Keep the active default theme if SharedPreferences is unavailable.
    } finally {
      _loaded = true;
    }
  }

  /// Switches the active theme immediately and persists it asynchronously.
  Future<void> setTheme(HelmindThemeMode nextMode) async {
    if (_mode == nextMode) return;
    _mode = nextMode;
    notifyListeners();

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, nextMode.storageKey);
    } catch (_) {
      // Ignore persistence errors so UI responsiveness is never blocked.
    }
  }
}
