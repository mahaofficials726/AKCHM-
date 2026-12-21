import 'package:flutter/material.dart';

import '../brand.dart';

/// The organisation emblem inside a circle.
///
/// The whole logo is always visible: it is scaled to sit inside the circle
/// (never cropped by it), on the emblem's own maroon so the two blend. Shows
/// the admin-uploaded logo at [imageUrl] when given, else the bundled one.
class BrandLogo extends StatelessWidget {
  /// Creates the emblem. Without [size] it fills the smaller side of its box.
  const BrandLogo({super.key, this.size, this.imageUrl, this.ring = false});

  /// Diameter of the circle.
  final double? size;

  /// Admin-uploaded logo; the bundled emblem is used when null or broken.
  final String? imageUrl;

  /// Whether to draw a gold ring (off: the logo is shown as it is).
  final bool ring;

  // A w:h box whose diagonal is 94% of the diameter fits inside the circle
  // with a little air. The emblem is 4:5; any other shape is letterboxed
  // inside that box, so nothing can ever touch the edge.
  static const double _boxWidth = 0.587;
  static const double _boxHeight = 0.734;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double d = size ?? box.biggest.shortestSide;
        const Widget bundled = Image(
          image: Brand.logo,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
        return Semantics(
          image: true,
          label: 'Mahasabha emblem',
          child: Container(
            width: d,
            height: d,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Brand.logoBackground,
              border: ring
                  ? Border.all(
                      color: Brand.gold,
                      width: (d * 0.028).clamp(1.2, 3),
                    )
                  : null,
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: SizedBox(
              width: d * _boxWidth,
              height: d * _boxHeight,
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
