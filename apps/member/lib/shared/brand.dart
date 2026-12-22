import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Semantic colours and the Mahasabha artwork.
///
/// Themed colours are getters over [AppPalette.active], the preset an
/// administrator publishes (Classic Maroon by default), so they cannot be used in
/// `const` expressions. Colours named after the artwork stay fixed because
/// they must match the bitmaps.
abstract final class Brand {
  static AppPalette get _p => AppPalette.active;

  /// A wash of the highlight colour (or, without one, the primary) over the
  /// surface; highlights are pale, so they take a stronger alpha.
  static Color _wash(double withAccent, double withPrimary) => Color.alphaBlend(
    (_p.accent ?? _p.primary).withValues(
      alpha: _p.accent != null ? withAccent : withPrimary,
    ),
    _p.surface,
  );

  /// Buttons, links, selected controls and accents on light surfaces.
  static Color get primary => _p.primary;

  /// Lighter [primary]: top of filled-control gradients.
  static Color get primaryBright =>
      Color.lerp(_p.primary, const Color(0xFFFFFFFF), 0.16)!;

  /// Headers, navigation bars, the bottom of gradients.
  static Color get deep => _p.deep;

  /// Highlight on [deep] surfaces: nav indicator, header rules, icon tints.
  static Color get accent =>
      _p.accent ?? Color.lerp(_p.primary, const Color(0xFFFFFFFF), 0.55)!;

  /// Page background below the header.
  static Color get background => _p.background;

  /// Cards, sheets and inputs.
  static Color get surface => _p.surface;

  /// Fill of a selected option.
  static Color get selected => _wash(0.22, 0.11);

  /// Body text.
  static Color get ink => Color.lerp(_p.deep, const Color(0xFF000000), 0.2)!;

  /// Secondary text and hints.
  static Color get inkMuted =>
      Color.lerp(_p.deep, const Color(0xFF8C95A6), 0.62)!;

  /// Resting border of inputs.
  static Color get fieldBorder =>
      Color.lerp(_p.deep, const Color(0xFFFFFFFF), 0.72)!;

  /// Card and divider borders.
  static Color get hairline =>
      Color.lerp(_p.deep, const Color(0xFFFFFFFF), 0.87)!;

  /// Light wash for highlighted panels and placeholders.
  static Color get tint => _wash(0.12, 0.06);

  /// Stronger wash, e.g. the far end of a panel gradient.
  static Color get tintStrong => _wash(0.26, 0.14);

  /// Decorative rules and ornaments on light surfaces.
  static Color get ornament => _p.accent != null
      ? Color.lerp(_p.accent, _p.deep, 0.18)!
      : Color.lerp(_p.primary, const Color(0xFFFFFFFF), 0.3)!;

  /// Highlighted text and icons on [deep] headers.
  static Color get onDeepHighlight => Color.lerp(
    _p.accent ?? _p.primary,
    const Color(0xFFFFFFFF),
    _p.accent != null ? 0.5 : 0.72,
  )!;

  /// Artwork gold (emblem ring, banner lettering). Not themed.
  static const Color gold = Color(0xFFF1AF35);

  /// Colour of the full artwork's top edge. Not themed.
  static const Color artworkTop = Color(0xFF80020F);

  /// Colour of the short banner's top edge. Not themed.
  static const Color bannerTop = Color(0xFF8B0110);

  /// Colour of the short banner's bottom edge. Not themed.
  static const Color bannerBottom = Color(0xFF760107);

  /// Validation errors.
  static const Color error = Color(0xFFB3261E);

  /// A satisfied rule.
  static const Color success = Color(0xFF2E7D32);

  /// Background of the password-rules box.
  static const Color successSurface = Color(0xFFEAF4DA);

  /// Emblem, organisation name and gold wave; 941 x 852.
  static const AssetImage header = AssetImage('assets/images/brand_header.png');

  /// The organisation emblem shown in the top corner; 1024 x 1280.
  static const AssetImage logo = AssetImage('assets/images/org_logo.jpg');

  /// The emblem's own background maroon; fills the circle around [logo].
  static const Color logoBackground = Color(0xFF8E0D12);

  /// Width / height of [logo].
  static const double logoAspectRatio = 1024 / 1280;

  /// Width / height of [header].
  static const double headerAspectRatio = 941 / 852;

  /// Short header: emblem, organisation name and portrait; 460 x 132.
  static const AssetImage banner = AssetImage('assets/images/brand_banner.png');

  /// Width / height of [banner].
  static const double bannerAspectRatio = 460 / 132;

  /// Vidhana Soudha and gold wave; 941 x 214.
  static const AssetImage footer = AssetImage('assets/images/brand_footer.png');

  /// Width / height of [footer].
  static const double footerAspectRatio = 941 / 214;

  /// Fallback for letters the app font (Inter) lacks, such as Kannada.
  ///
  /// The same sans-serif everywhere, so headings, cards and body text on
  /// every page look like one font.
  static const List<String> fontFallback = <String>['sans-serif'];
}
