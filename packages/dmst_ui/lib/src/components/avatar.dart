import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Round avatar: the image when [imageUrl] loads, otherwise the initials of
/// [name] on a soft blue fill.
class DmstAvatar extends StatelessWidget {
  /// Creates an avatar.
  const DmstAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
  });

  /// Person or family name; used for the initials and the semantic label.
  final String name;

  /// Photo URL; null or empty shows the initials.
  final String? imageUrl;

  /// Diameter.
  final double size;

  /// Up to two initials of [name] ("Lakshmi Devi" gives "LD").
  static String initialsOf(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final String first = parts.first.characters.first;
    final String last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.accentSoft, shape: BoxShape.circle),
      child: Text(
        initialsOf(name),
        textScaler: TextScaler.noScaling,
        style: DmstTypography.label.copyWith(
          fontSize: size * 0.38,
          height: 1,
          color: t.isDark ? t.textPrimary : t.onSoft(t.royal),
        ),
      ),
    );
    final bool hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return Semantics(
      label: name,
      image: true,
      child: ExcludeSemantics(
        child: hasImage
            ? ClipRRect(
                borderRadius: DmstRadius.brPill,
                child: CachedNetworkImage(
                  imageUrl: imageUrl!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  fadeInDuration: DmstMotion.of(context),
                  fadeOutDuration: DmstMotion.of(context, DmstMotion.fast),
                  placeholder: (BuildContext context, String url) => initials,
                  errorWidget:
                      (BuildContext context, String url, Object error) =>
                          initials,
                ),
              )
            : initials,
      ),
    );
  }
}
