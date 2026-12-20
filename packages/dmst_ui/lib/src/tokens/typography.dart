import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Type scale. Manrope for display/headings, Inter for everything else.
/// Styles carry no colour; the theme (or the widget) supplies it.
abstract final class DmstTypography {
  static const String _pkg = 'dmst_ui';

  /// Resolved family name of the bundled Manrope font.
  static const String displayFamily = 'packages/dmst_ui/Manrope';

  /// Resolved family name of the bundled Inter font.
  static const String bodyFamily = 'packages/dmst_ui/Inter';

  static const List<FontFeature> _tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Manrope 32/40 ExtraBold: splash, hero numbers.
  static const TextStyle display = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );

  /// Manrope 26/34 ExtraBold: screen titles.
  static const TextStyle headline = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 26,
    height: 34 / 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
  );

  /// Manrope 20/28 Bold: section titles, admin page titles.
  static const TextStyle title1 = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// Manrope 17/24 Bold: card titles.
  static const TextStyle title2 = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w700,
  );

  /// Inter 15/22 SemiBold: list item titles.
  static const TextStyle title3 = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w600,
  );

  /// Inter 15/22 Regular: body copy on mobile.
  static const TextStyle bodyMobile = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w400,
  );

  /// Inter 14/21 Regular: body copy on web.
  static const TextStyle bodyWeb = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 14,
    height: 21 / 14,
    fontWeight: FontWeight.w400,
  );

  /// Body copy for the current platform (14/21 on web, 15/22 elsewhere).
  static TextStyle get body => kIsWeb ? bodyWeb : bodyMobile;

  /// [body] in SemiBold, for emphasis.
  static TextStyle get bodyStrong =>
      body.copyWith(fontWeight: FontWeight.w600);

  /// Inter 13/18 SemiBold: field labels, small buttons.
  static const TextStyle label = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
  );

  /// Inter 12/16 Medium: meta and helper text.
  static const TextStyle caption = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
  );

  /// Inter 11/14 Bold, +0.8 tracking: eyebrows and table headers.
  /// Callers upper-case the text.
  static const TextStyle overline = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
  );

  /// Inter SemiBold with tabular figures: KPI and table numbers.
  static const TextStyle monoNum = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 14,
    height: 21 / 14,
    fontWeight: FontWeight.w600,
    fontFeatures: _tabular,
  );

  /// Member ID / Family ID: tabular figures with 0.3 tracking.
  static const TextStyle id = TextStyle(
    fontFamily: 'Inter',
    package: _pkg,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    fontFeatures: _tabular,
  );

  /// Manrope 16 Bold: large button labels.
  static const TextStyle button = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w700,
  );

  /// Manrope 14 Bold: medium button labels.
  static const TextStyle buttonMedium = TextStyle(
    fontFamily: 'Manrope',
    package: _pkg,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w700,
  );

  /// Builds the Material [TextTheme] for the given text colours.
  ///
  /// [webBody] selects the 14/21 body size (defaults to `kIsWeb`).
  static TextTheme textTheme({
    required Color primary,
    required Color secondary,
    bool? webBody,
  }) {
    final TextStyle b = (webBody ?? kIsWeb) ? bodyWeb : bodyMobile;
    TextStyle p(TextStyle s) => s.copyWith(color: primary);
    TextStyle s2(TextStyle s) => s.copyWith(color: secondary);
    return TextTheme(
      displayLarge: p(display),
      displayMedium: p(display),
      displaySmall: p(headline),
      headlineLarge: p(headline),
      headlineMedium: p(headline),
      headlineSmall: p(title1),
      titleLarge: p(title1),
      titleMedium: p(title2),
      titleSmall: p(title3),
      bodyLarge: p(b),
      bodyMedium: p(b),
      bodySmall: s2(caption),
      labelLarge: p(label),
      labelMedium: s2(caption),
      labelSmall: s2(overline),
    );
  }
}
