import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import 'loading.dart';

/// Cached network image with a skeleton placeholder and an icon fallback
/// when the URL is missing or fails to load.
class DmstNetworkImage extends StatelessWidget {
  /// Creates a network image.
  const DmstNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = DmstRadius.brMd,
    this.semanticLabel,
    this.fallbackIcon = LucideIcons.imageOff,
    this.httpHeaders,
  });

  /// Image URL; null or empty shows the fallback.
  final String? url;

  /// Width.
  final double? width;

  /// Height.
  final double? height;

  /// How the image fills its box.
  final BoxFit fit;

  /// Corner radius.
  final BorderRadius borderRadius;

  /// Description for screen readers; null marks the image decorative.
  final String? semanticLabel;

  /// Icon shown when there is no image.
  final IconData fallbackIcon;

  /// Extra request headers (e.g. authorisation for private files).
  final Map<String, String>? httpHeaders;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget fallback = Container(
      width: width,
      height: height,
      color: t.disabledFill,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, size: 24, color: t.textSecondary),
    );
    final bool hasUrl = url != null && url!.trim().isNotEmpty;
    final Widget image = hasUrl
        ? CachedNetworkImage(
            imageUrl: url!,
            httpHeaders: httpHeaders,
            width: width,
            height: height,
            fit: fit,
            fadeInDuration: DmstMotion.of(context),
            fadeOutDuration: DmstMotion.of(context, DmstMotion.fast),
            placeholder: (BuildContext context, String url) => DmstShimmer(
              child: DmstSkeleton(
                width: width,
                height: height ?? 120,
                radius: 0,
              ),
            ),
            errorWidget: (BuildContext context, String url, Object error) =>
                fallback,
          )
        : fallback;
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      child: ExcludeSemantics(
        child: ClipRRect(borderRadius: borderRadius, child: image),
      ),
    );
  }
}
