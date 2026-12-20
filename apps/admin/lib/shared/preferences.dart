import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Light/dark choice, remembered across reloads.
class ThemeModeController extends Notifier<ThemeMode> {
  static const String _key = 'dmst.admin.themeMode';

  @override
  ThemeMode build() =>
      ref.watch(sharedPreferencesProvider).getString(_key) == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;

  /// Switches between light and dark.
  void toggle() =>
      set(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);

  /// Sets and stores the mode.
  void set(ThemeMode mode) {
    state = mode;
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, mode == ThemeMode.dark ? 'dark' : 'light');
  }
}

/// Current theme mode.
final NotifierProvider<ThemeModeController, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Whether the desktop sidebar is collapsed to the icon rail (remembered).
class SidebarCollapsedController extends Notifier<bool> {
  static const String _key = 'dmst.admin.sidebarCollapsed';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  /// Expands or collapses the sidebar.
  void toggle() {
    state = !state;
    ref.read(sharedPreferencesProvider).setBool(_key, state);
  }
}

/// Sidebar collapsed state.
final NotifierProvider<SidebarCollapsedController, bool>
sidebarCollapsedProvider = NotifierProvider<SidebarCollapsedController, bool>(
  SidebarCollapsedController.new,
);
