import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';

/// Page frame of the account screens: short banner header, a centred title,
/// the form, and the Vidhana Soudha footer pinned to the bottom.
class AuthScaffold extends StatelessWidget {
  /// Creates the frame.
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  /// Page heading.
  final String title;

  /// One or two lines under the heading.
  final String subtitle;

  /// The form, laid out top to bottom at full width.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Brand.maroonDeep,
      ),
      child: Scaffold(
        backgroundColor: Brand.cream,
        body: CustomScrollView(
          slivers: <Widget>[
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: <Widget>[
                  Container(height: inset.top, color: Brand.bannerTop),
                  const _LoginHeader(),
                  const SizedBox(
                    height: 22,
                    width: double.infinity,
                    child: CustomPaint(painter: _WavePainter()),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamilyFallback: Brand.serifFallback,
                              fontSize: 30,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: Brand.maroon,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: Brand.ink,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  const AspectRatio(
                    aspectRatio: Brand.footerAspectRatio,
                    child: ExcludeSemantics(
                      child: Image(image: Brand.footer, fit: BoxFit.cover),
                    ),
                  ),
                  Container(height: inset.bottom, color: Brand.maroonDeep),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Responsive login header. The original logo is placed in its own opaque
/// column so the old artwork underneath cannot show through or clip it.
class _LoginHeader extends StatelessWidget {
  const _LoginHeader();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: Brand.bannerAspectRatio,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double logoWidth =
              (constraints.maxWidth * 0.235).clamp(78.0, 112.0);
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const Image(
                image: Brand.banner,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                semanticLabel:
                    'Akhila Karnataka Chennadasara Mahasabha, Bengaluru',
              ),
              Positioned(
                left: 6,
                top: 6,
                bottom: 6,
                width: logoWidth,
                child: ColoredBox(
                  color: Brand.bannerTop,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: Brand.logoAspectRatio,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Brand.gold, width: 1.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: const Image(
                            image: Brand.logo,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                            semanticLabel: 'Mahasabha emblem',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Lower edge of the banner: maroon ending in a gold-rimmed wave.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path edge = Path()
      ..moveTo(0, h * 0.85)
      ..cubicTo(w * 0.30, h * 1.05, w * 0.62, h * 0.05, w, h * 0.45);
    final Path fill = Path.from(edge)
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(fill, Paint()..color = Brand.bannerBottom);
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = const LinearGradient(
          colors: <Color>[
            Color(0xFFD9870A),
            Color(0xFFFFE08A),
            Brand.gold,
            Color(0xFFD9870A),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => false;
}
