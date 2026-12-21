import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The colour preset an administrator publishes for the whole app
/// (`theme` in `/public/bootstrap`). Every themed colour in [Brand] is derived
/// from these four values.
@immutable
class AppPalette {
  /// Creates a palette.
  const AppPalette({
    required this.id,
    required this.primary,
    required this.deep,
    required this.background,
    required this.surface,
    this.accent,
    this.version = 'default',
  });

  /// Classic Maroon: the app's original maroon, gold and cream. The default,
  /// and the fallback for anything invalid.
  static const AppPalette classicMaroon = AppPalette(
    id: 'classic-maroon',
    primary: Color(0xFF7E030D),
    deep: Color(0xFF4C0301),
    background: Color(0xFFFEF3E2),
    surface: Color(0xFFFFFFFF),
    accent: Color(0xFFF1AF35),
  );

  static AppPalette active = classicMaroon;

  /// Preset id, e.g. `emerald-luxe`.
  final String id;

  /// Buttons, links, selected states.
  final Color primary;

  /// Headers, navigation, headings.
  final Color deep;

  /// Page background.
  final Color background;

  /// Cards, sheets, inputs.
  final Color surface;

  /// Optional highlight (e.g. Classic Maroon's gold). When null, a light
  /// shade of [primary] is used instead.
  final Color? accent;

  /// Changes whenever an administrator publishes a theme.
  final String version;

  /// Parses the server shape; null when any colour is missing or malformed,
  /// so a bad payload can never replace a good palette.
  static AppPalette? fromJson(Object? json) {
    if (json is! Map) return null;
    final String? id = json['id'] is String ? json['id'] as String : null;
    final Color? primary = _hex(json['primary']);
    final Color? deep = _hex(json['deep']);
    final Color? background = _hex(json['background']);
    final Color? surface = _hex(json['surface']);
    if (id == null ||
        id.isEmpty ||
        primary == null ||
        deep == null ||
        background == null ||
        surface == null) {
      return null;
    }
    return AppPalette(
      id: id,
      primary: primary,
      deep: deep,
      background: background,
      surface: surface,
      // A malformed highlight is ignored rather than rejecting the palette.
      accent: _hex(json['accent']),
      version: json['version'] is String
          ? json['version'] as String
          : 'default',
    );
  }

  /// The shape [fromJson] reads, for the offline cache.
  Map<String, String> toJson() => <String, String>{
    'id': id,
    'primary': _toHex(primary),
    'deep': _toHex(deep),
    'background': _toHex(background),
    'surface': _toHex(surface),
    if (accent != null) 'accent': _toHex(accent!),
    'version': version,
  };

  static Color? _hex(Object? v) {
    if (v is! String) return null;
    final RegExpMatch? m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(v.trim());
    if (m == null) return null;
    return Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }

  static String _toHex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Same colours (the version alone does not need a repaint).
  bool sameColours(AppPalette o) =>
      o.id == id &&
      o.primary == primary &&
      o.deep == deep &&
      o.background == background &&
      o.surface == surface &&
      o.accent == accent;
}

/// Holds the active [AppPalette]: restored from the cache before the first
/// frame (so launch never flashes the wrong colours), then refreshed from the
/// server.
class AppThemeController extends ChangeNotifier {
  AppThemeController._();

  /// The app-wide instance.
  static final AppThemeController instance = AppThemeController._();

  static const String _cacheKey = 'app_theme.v1';
  SharedPreferences? _prefs;

  /// The palette in use.
  AppPalette get palette => AppPalette.active;

  /// Restores the last published palette, or Classic Maroon.
  void restore(SharedPreferences prefs) {
    _prefs = prefs;
    final String? raw = prefs.getString(_cacheKey);
    if (raw == null) return;
    try {
      AppPalette.active =
          AppPalette.fromJson(jsonDecode(raw)) ?? AppPalette.classicMaroon;
    } on FormatException {
      AppPalette.active = AppPalette.classicMaroon;
    }
  }

  /// Applies a `theme` payload from the server. Invalid or missing payloads
  /// keep the current palette; a valid one is cached for the next launch.
  void applyServer(Object? json) {
    final AppPalette? next = AppPalette.fromJson(json);
    if (next == null) return;
    _prefs?.setString(_cacheKey, jsonEncode(next.toJson()));
    if (next.sameColours(AppPalette.active)) {
      AppPalette.active = next;
      return;
    }
    AppPalette.active = next;
    notifyListeners();
  }
}
