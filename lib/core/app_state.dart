import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// =======================
/// THEME STATE
/// =======================
final themeProvider =
    StateNotifierProvider<ThemeNotifier, ThemeMode>(
  (ref) => ThemeNotifier(),
);

class ThemeNotifier extends StateNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.dark) {
    _loadTheme();
  }

  static const _key = "theme_mode";

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(_key) ?? true;
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggle() async {
    final prefs = await SharedPreferences.getInstance();

    if (state == ThemeMode.dark) {
      state = ThemeMode.light;
      await prefs.setBool(_key, false);
    } else {
      state = ThemeMode.dark;
      await prefs.setBool(_key, true);
    }
  }
}

/// =======================
/// CURRENT DEVICE (ACTIVE SENSOR LOCATION)
/// =======================
final currentDeviceProvider = StateProvider<String>((ref) {
  return "Main Entrance";
});