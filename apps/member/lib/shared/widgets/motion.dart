import 'package:flutter/material.dart';

/// Shared motion values: short, eased, and off when the OS asks for reduced motion.
abstract final class Motion {
  /// Press feedback and small state changes.
  static const Duration fast = Duration(milliseconds: 150);

  /// Tab switches, expansions.
  static const Duration medium = Duration(milliseconds: 240);

  /// Page transitions.
  static const Duration page = Duration(milliseconds: 300);

  /// Entering curve.
  static const Curve enter = Curves.easeOutCubic;

  /// Leaving curve.
  static const Curve exit = Curves.easeInCubic;

  /// True when the user turned on "remove animations" / "reduce motion".
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Scales its child to 97 % while pressed. Purely visual: taps still go to the child.
class PressScale extends StatefulWidget {
  /// Wraps [child].
  const PressScale({super.key, required this.child, this.enabled = true});

  /// The pressable widget.
  final Widget child;

  /// Whether to react to presses.
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final bool animate = widget.enabled && !Motion.reduced(context);
    return Listener(
      onPointerDown: animate ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: animate && _down ? 0.97 : 1,
        duration: Motion.fast,
        curve: _down ? Motion.enter : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// An [IndexedStack] (every child keeps its state) whose newly shown child
/// fades in with a slight rise.
class FadeIndexedStack extends StatefulWidget {
  /// Creates the stack.
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  /// Visible child.
  final int index;

  /// All children; only [index] is visible.
  final List<Widget> children;

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: Motion.enter,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.015),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _c, curve: Motion.enter));

  @override
  void didUpdateWidget(FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      if (Motion.reduced(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: IndexedStack(index: widget.index, children: widget.children),
      ),
    );
  }
}

/// Fade with a short upward slide, for replacing whole screens.
Route<T> fadeSlideRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: Motion.page,
  reverseTransitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder:
      (BuildContext context, Animation<double> animation, _, Widget child) {
        if (Motion.reduced(context)) return child;
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: Motion.enter,
          reverseCurve: Motion.exit,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
);
