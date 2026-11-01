import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the light/dark preference and remembers it between launches.
class ThemeController extends ChangeNotifier {
  bool _isDark = false;
  bool get isDark => _isDark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('app_theme') == 'dark') {
        _isDark = true;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed to load theme preference: $e');
    }
  }

  Future<void> toggle() async {
    _isDark = !_isDark;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_theme', _isDark ? 'dark' : 'light');
    } catch (e) {
      debugPrint('Failed to save theme preference: $e');
    }
  }
}

final ThemeController themeController = ThemeController();
