import 'dart:async';

import 'package:flutter/material.dart';

import '../brand.dart';
import '../i18n.dart';

/// Spacing, radii and surfaces shared by every screen, so cards, sections and
/// lists line up the same way everywhere.
abstract final class Ui {
  /// Horizontal page margin.
  static const double page = 16;

  /// Gap between two sections of a page.
  static const double section = 24;

  /// Gap between a section heading and its content.
  static const double headingGap = 12;

  /// Padding inside a card.
  static const double card = 16;

  /// Corner radius of cards.
  static const BorderRadius radius = BorderRadius.all(Radius.circular(20));

  /// Corner radius of images and chips inside a card.
  static const BorderRadius radiusSmall = BorderRadius.all(Radius.circular(14));

  /// Hairline around cards.
  static Color get hairline => Brand.hairline;

  /// Tinted fill for placeholders and icon chips.
  static Color get tint => Brand.tint;

  /// Soft two-layer shadow under cards.
  static final List<BoxShadow> shadow = <BoxShadow>[
    BoxShadow(
      color: Brand.primary.withValues(alpha: 0.08),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
    BoxShadow(color: Color(0x0A000000), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// White card surface.
  static final BoxDecoration cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: radius,
    border: Border.fromBorderSide(BorderSide(color: hairline)),
    boxShadow: shadow,
  );

  /// Display heading (section titles).
  static TextStyle get heading => TextStyle(
    fontFamilyFallback: Brand.serifFallback,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    color: Brand.primary,
    height: 1.2,
    letterSpacing: -0.1,
  );

  /// Card title.
  static TextStyle get title => TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: Brand.ink,
    height: 1.25,
  );

  /// Body text.
  static TextStyle get body =>
      TextStyle(fontSize: 14.5, height: 1.55, color: Brand.ink);

  /// Secondary text.
  static TextStyle get caption => TextStyle(
    fontSize: 12.5,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: Brand.inkMuted,
  );
}

/// White rounded card; tappable when [onTap] is set.
class AppCard extends StatelessWidget {
  /// Creates the card.
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Ui.card),
    this.onTap,
  });

  /// Content.
  final Widget child;

  /// Padding around [child].
  final EdgeInsetsGeometry padding;

  /// Called on tap.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: Ui.cardDecoration,
      child: ClipRRect(
        borderRadius: Ui.radius,
        child: onTap == null
            ? content
            : Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap, child: content),
              ),
      ),
    );
  }
}

/// Section title with a gold accent and an optional action on the right.
class SectionHeader extends StatelessWidget {
  /// Creates the header.
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  /// Title (translated here).
  final String title;

  /// Text of the action, e.g. "View All".
  final String? actionLabel;

  /// Called when the action is tapped.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Ui.headingGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: Brand.accent,
              borderRadius: BorderRadius.all(Radius.circular(2)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(t(context, title), style: Ui.heading)),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: Brand.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(48, 40),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(t(context, actionLabel!)),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small rounded square holding an icon.
class IconChip extends StatelessWidget {
  /// Creates the chip.
  const IconChip(this.icon, {super.key, this.size = 44, this.color});

  /// Icon.
  final IconData icon;

  /// Side of the square.
  final double size;

  /// Icon colour; maroon by default.
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Ui.tint,
      borderRadius: BorderRadius.circular(size * 0.3),
      border: Border.all(color: Ui.hairline),
    ),
    child: Icon(icon, size: size * 0.52, color: color ?? Brand.primary),
  );
}

/// Fades and lifts its child in once, [delay] after it first appears.
class Reveal extends StatefulWidget {
  /// Creates the animation.
  const Reveal({super.key, required this.child, this.delay = Duration.zero});

  /// Content.
  final Widget child;

  /// Wait before starting, to stagger a list.
  final Duration delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  Timer? _start;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      // Cancelled in dispose, so a widget that leaves early leaves no timer.
      _start = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // People who turned animations off get the content at once.
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
