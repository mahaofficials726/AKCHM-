import 'package:flutter/material.dart';

/// Colours and artwork of the Mahasabha identity (maroon, gold, cream).
abstract final class Brand {
  /// Deep maroon: headings, borders, filled controls.
  static const Color maroon = Color(0xFF7E030D);

  /// Lighter maroon: top of filled-control gradients.
  static const Color maroonBright = Color(0xFFA1091F);

  /// Darkest maroon: bottom of gradients, artwork's lower edge.
  static const Color maroonDeep = Color(0xFF4C0301);

  /// Colour of the full artwork's top edge.
  static const Color maroonTop = Color(0xFF80020F);

  /// Colour of the short banner's top edge.
  static const Color bannerTop = Color(0xFF8B0110);

  /// Colour of the short banner's bottom edge.
  static const Color bannerBottom = Color(0xFF760107);

  /// Gold accent.
  static const Color gold = Color(0xFFF1AF35);

  /// Page background below the header.
  static const Color cream = Color(0xFFFEF3E2);

  /// Fill of a selected option.
  static const Color creamSelected = Color(0xFFFDEBCB);

  /// Body text on cream.
  static const Color ink = Color(0xFF2B1512);

  /// Secondary text and hints on cream or white.
  static const Color inkMuted = Color(0xFF7A5F5A);

  /// Resting border of inputs.
  static const Color fieldBorder = Color(0xFFC79A93);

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

  /// Serif used for display headings.
  static const List<String> serifFallback = <String>[
    'Noto Serif',
    'Georgia',
    'serif',
  ];
}
