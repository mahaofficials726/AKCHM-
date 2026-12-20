import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Optional runtime brand overrides published from the CMS.
///
/// [primary] replaces Midnight Navy, [secondary] replaces Royal Blue and
/// [accent] replaces Premium Violet. Any field left null keeps the default.
@immutable
class DmstBrand {
  /// Creates a brand override set.
  const DmstBrand({this.primary, this.secondary, this.accent});

  /// Parses `#RRGGBB` / `#AARRGGBB` strings (as delivered by the CMS).
  /// Unparseable or null values are ignored.
  factory DmstBrand.fromHex({
    String? primary,
    String? secondary,
    String? accent,
  }) =>
      DmstBrand(
        primary: parseHex(primary),
        secondary: parseHex(secondary),
        accent: parseHex(accent),
      );

  /// Replaces Midnight Navy (navigation, primary buttons).
  final Color? primary;

  /// Replaces Royal Blue (interactive accent).
  final Color? secondary;

  /// Replaces Premium Violet (secondary accent).
  final Color? accent;

  /// Parses a hex colour string; returns null when it is not valid.
  static Color? parseHex(String? hex) {
    if (hex == null) return null;
    var h = hex.trim().replaceFirst('#', '');
    if (h.length == 3) {
      h = h.split('').map((String c) => '$c$c').join();
    }
    if (h.length == 6) h = 'FF$h';
    if (h.length != 8) return null;
    final int? v = int.tryParse(h, radix: 16);
    return v == null ? null : Color(v);
  }

  @override
  bool operator ==(Object other) =>
      other is DmstBrand &&
      other.primary == primary &&
      other.secondary == secondary &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(primary, secondary, accent);
}
