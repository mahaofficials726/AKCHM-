import 'package:flutter/painting.dart';

/// Raw colour tokens of the Midnight Sapphire design system.
///
/// Widgets should normally read colours through `context.dmst`
/// (see `DmstTokens`) so they follow the active theme and CMS brand
/// overrides. These constants are the fixed source values.
abstract final class DmstColors {
  // Brand palette.
  /// Midnight Navy: navigation surfaces, primary buttons, logo tile, sidebar.
  static const Color navy = Color(0xFF101B3A);

  /// Royal Blue: interactive accent (focus, selection, progress, toggles).
  static const Color royal = Color(0xFF2864F0);

  /// Electric Blue: hover/pressed blue; primary button fill in dark mode.
  static const Color electric = Color(0xFF397BFF);

  /// Premium Violet: secondary accent only.
  static const Color violet = Color(0xFF7558D8);

  /// Soft Cyan: selective highlight only.
  static const Color cyan = Color(0xFF43C6D9);

  /// Pure white.
  static const Color white = Color(0xFFFFFFFF);

  // Light theme.
  /// App/page background (light).
  static const Color background = Color(0xFFF5F7FC);

  /// Cards, inputs, sheets, tables (light).
  static const Color surface = Color(0xFFFFFFFF);

  /// Headings and body text (light).
  static const Color textPrimary = Color(0xFF17233C);

  /// Supporting text, placeholders, captions (light).
  static const Color textSecondary = Color(0xFF68748A);

  /// Hairlines, input and card borders (light).
  static const Color border = Color(0xFFE4EAF3);

  // Semantic (light).
  /// Approved, verified, completed.
  static const Color success = Color(0xFF16865A);

  /// Pending, correction requested.
  static const Color warning = Color(0xFFB7791F);

  /// Rejected, errors, destructive actions.
  static const Color danger = Color(0xFFD23F3F);

  /// Submitted, informational.
  static const Color info = Color(0xFF2864F0);

  /// Draft, not started.
  static const Color neutral = Color(0xFF68748A);

  // Dark theme.
  /// App/page background (dark).
  static const Color darkBackground = Color(0xFF0B1226);

  /// Cards, inputs, sheets, tables (dark).
  static const Color darkSurface = Color(0xFF121B33);

  /// Raised surfaces such as menus and dialogs (dark).
  static const Color darkSurfaceRaised = Color(0xFF18233F);

  /// Hairlines and borders (dark).
  static const Color darkBorder = Color(0xFF26324F);

  /// Headings and body text (dark).
  static const Color darkTextPrimary = Color(0xFFE8ECF5);

  /// Supporting text (dark).
  static const Color darkTextSecondary = Color(0xFF9AA6BF);

  /// Admin sidebar (dark).
  static const Color darkSidebar = Color(0xFF0E1630);

  // Semantic (dark).
  /// Success (dark).
  static const Color darkSuccess = Color(0xFF3CCB8C);

  /// Warning (dark).
  static const Color darkWarning = Color(0xFFF0B54A);

  /// Danger (dark).
  static const Color darkDanger = Color(0xFFF06A6A);

  /// Info (dark).
  static const Color darkInfo = Color(0xFF6E9BFF);

  /// Neutral (dark).
  static const Color darkNeutral = Color(0xFF9AA6BF);

  /// Returns [color] composited at [opacity] over [surface]; used for the
  /// `…Soft` tints of chips and banners.
  static Color soft(Color color, Color surface, [double opacity = 0.12]) =>
      Color.alphaBlend(color.withValues(alpha: opacity), surface);

  /// WCAG contrast ratio between two opaque colours (1–21).
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// Picks white or Midnight Navy, whichever reads better on [fill].
  static Color onColor(Color fill) =>
      contrast(white, fill) >= contrast(navy, fill) ? white : navy;
}
