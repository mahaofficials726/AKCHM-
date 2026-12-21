import 'package:flutter/material.dart';

import '../brand.dart';

/// The organisation logo, shown whole as a plain rectangle.
///
/// No circle, ring or backing colour: the picture is scaled to fit its box
/// (never cropped) and keeps its own proportions. Shows the admin-uploaded logo
/// at [imageUrl] when given, else the bundled one.
class BrandLogo extends StatelessWidget {
  /// Creates the logo. Without [size] it fills the largest 4:5 box that fits.
  const BrandLogo({super.key, this.size, this.imageUrl});

  /// Height of the logo box (its width is 4/5 of this).
  final double? size;

  /// Admin-uploaded logo; the bundled logo is used when null or broken.
  final String? imageUrl;

  /// Width / height of the logo box (the bundled logo is 1024 x 1280).
  static const double aspectRatio = Brand.logoAspectRatio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double h =
            size ??
            (box.maxHeight.isFinite
                ? (box.maxWidth.isFinite
                      ? (box.maxWidth / aspectRatio)
                            .clamp(0, box.maxHeight)
                            .toDouble()
                      : box.maxHeight)
                : box.maxWidth / aspectRatio);
        const Widget bundled = Image(
          image: Brand.logo,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
        return Semantics(
          image: true,
          label: 'Organisation logo',
          child: SizedBox(
            width: h * aspectRatio,
            height: h,
            child: ClipRRect(
              // Just softens the corners; the picture stays rectangular.
              borderRadius: BorderRadius.circular(h * 0.03),
              child: imageUrl == null
                  ? bundled
                  : Image.network(
                      imageUrl!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => bundled,
                    ),
            ),
          ),
        );
      },
    );
  }
}
