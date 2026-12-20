import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';

/// One skeleton placeholder block. Wrap one or more in a [DmstShimmer].
class DmstSkeleton extends StatelessWidget {
  /// Creates a rectangular placeholder.
  const DmstSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = DmstRadius.xs,
  }) : circle = false;

  /// Creates a round placeholder (avatars).
  const DmstSkeleton.circle({super.key, double size = 40})
      : width = size,
        height = size,
        radius = DmstRadius.pill,
        circle = true;

  /// Width; null fills the available width.
  final double? width;

  /// Height.
  final double height;

  /// Corner radius.
  final double radius;

  /// Whether the block is a circle.
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: context.dmst.skeleton,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              circle ? null : BorderRadius.all(Radius.circular(radius)),
        ),
      );
}

/// Sweeps a soft highlight across its [child] (skeleton blocks).
///
/// The sweep is the only looping animation in the system and stops when the
/// platform asks to reduce motion.
class DmstShimmer extends StatefulWidget {
  /// Creates a shimmer.
  const DmstShimmer({super.key, required this.child});

  /// Skeleton content.
  final Widget child;

  @override
  State<DmstShimmer> createState() => _DmstShimmerState();
}

class _DmstShimmerState extends State<DmstShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduce) return widget.child;
    final DmstTokens t = context.dmst;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (Rect bounds) => LinearGradient(
          begin: const Alignment(-1, -0.3),
          end: const Alignment(1, 0.3),
          colors: <Color>[t.skeleton, t.skeletonHighlight, t.skeleton],
          stops: const <double>[0.35, 0.5, 0.65],
          transform: _Slide(_controller.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.value);

  final double value;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (value * 2 - 1), 0, 0);
}

/// Shape of a [DmstLoading] skeleton.
enum DmstLoadingVariant {
  /// Rows of avatar plus two text lines (lists).
  list,

  /// Text lines of varying width (detail pages, paragraphs).
  lines,

  /// Bordered blocks (card grids, KPI rows).
  cards,
}

/// Skeleton shimmer shown while a list or page loads.
class DmstLoading extends StatelessWidget {
  /// Creates a loading skeleton.
  const DmstLoading({
    super.key,
    this.variant = DmstLoadingVariant.list,
    this.rows = 4,
    this.semanticLabel = 'Loading',
    this.padding = EdgeInsets.zero,
  });

  /// Skeleton shape.
  final DmstLoadingVariant variant;

  /// Number of rows, lines or cards.
  final int rows;

  /// Announced to screen readers.
  final String semanticLabel;

  /// Outer padding.
  final EdgeInsetsGeometry padding;

  static const List<double> _widths = <double>[1, 0.82, 0.94, 0.6, 0.88];

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    Widget row(int i) => switch (variant) {
          DmstLoadingVariant.list => Padding(
              padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xs),
              child: Row(
                children: <Widget>[
                  const DmstSkeleton.circle(),
                  const SizedBox(width: DmstSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        FractionallySizedBox(
                          widthFactor: _widths[(i + 1) % _widths.length] * 0.7,
                          child: const DmstSkeleton(),
                        ),
                        const SizedBox(height: DmstSpacing.xs),
                        FractionallySizedBox(
                          widthFactor: _widths[(i + 3) % _widths.length] * 0.5,
                          child: const DmstSkeleton(height: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          DmstLoadingVariant.lines => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: _widths[i % _widths.length],
                child: const DmstSkeleton(),
              ),
            ),
          DmstLoadingVariant.cards => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Container(
                padding: const EdgeInsets.all(DmstSpacing.md),
                decoration: BoxDecoration(
                  borderRadius: DmstRadius.brLg,
                  border: Border.all(color: t.border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DmstSkeleton(width: 120, height: 12),
                    SizedBox(height: DmstSpacing.sm),
                    DmstSkeleton(width: 80, height: 24),
                  ],
                ),
              ),
            ),
        };
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: padding,
          child: DmstShimmer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[for (int i = 0; i < rows; i++) row(i)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small centred progress spinner for inline waits (buttons use their own).
class DmstSpinner extends StatelessWidget {
  /// Creates a spinner.
  const DmstSpinner({super.key, this.size = 24, this.semanticLabel = 'Loading'});

  /// Diameter.
  final double size;

  /// Announced to screen readers.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox.square(
          dimension: size,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            semanticsLabel: semanticLabel,
          ),
        ),
      );
}
