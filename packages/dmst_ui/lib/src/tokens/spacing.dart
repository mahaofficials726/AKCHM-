import 'package:flutter/widgets.dart';

/// 4-pt spacing scale.
abstract final class DmstSpacing {
  /// 4
  static const double xxs = 4;

  /// 8
  static const double xs = 8;

  /// 12
  static const double sm = 12;

  /// 16
  static const double md = 16;

  /// 20
  static const double lg = 20;

  /// 24
  static const double xl = 24;

  /// 32
  static const double xxl = 32;

  /// 40
  static const double xxxl = 40;

  /// 48
  static const double huge = 48;

  /// 64
  static const double giant = 64;

  /// Screen side padding on mobile (reference screen uses 24).
  static const double screen = 24;

  /// Admin content padding on desktop.
  static const double adminContent = 28;

  /// Admin content padding on narrow widths.
  static const double adminContentNarrow = 16;

  /// Vertical gap of [size].
  static SizedBox v(double size) => SizedBox(height: size);

  /// Horizontal gap of [size].
  static SizedBox h(double size) => SizedBox(width: size);
}

/// Corner radius scale.
abstract final class DmstRadius {
  /// 6: chips.
  static const double xs = 6;

  /// 5: checkbox corners.
  static const double checkbox = 5;

  /// 10
  static const double sm = 10;

  /// 12: inputs and buttons.
  static const double md = 12;

  /// 16: cards.
  static const double lg = 16;

  /// 20: bottom sheets and hero cards.
  static const double xl = 20;

  /// 999: pills.
  static const double pill = 999;

  /// [BorderRadius] with all corners [xs].
  static const BorderRadius brXs = BorderRadius.all(Radius.circular(xs));

  /// [BorderRadius] with all corners [sm].
  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));

  /// [BorderRadius] with all corners [md].
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));

  /// [BorderRadius] with all corners [lg].
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));

  /// [BorderRadius] with all corners [xl].
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(xl));

  /// [BorderRadius] with all corners [pill].
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(pill));
}

/// Elevation tokens. The system is flat by default; only raised items
/// (menus, dialogs, sticky bars) use [raised].
abstract final class DmstShadows {
  /// No shadow.
  static const List<BoxShadow> none = <BoxShadow>[];

  /// `0 8 24 rgba(16,27,58,0.08)`.
  static const List<BoxShadow> raised = <BoxShadow>[
    BoxShadow(
      color: Color(0x14101B3A),
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
  ];

  /// Raised shadow tuned for dark surfaces.
  static const List<BoxShadow> raisedDark = <BoxShadow>[
    BoxShadow(
      color: Color(0x52000000),
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
  ];
}

/// Motion tokens (150–250 ms ease-out).
abstract final class DmstMotion {
  /// 150 ms.
  static const Duration fast = Duration(milliseconds: 150);

  /// 200 ms.
  static const Duration normal = Duration(milliseconds: 200);

  /// 250 ms.
  static const Duration slow = Duration(milliseconds: 250);

  /// Standard curve.
  static const Curve curve = Curves.easeOut;

  /// Returns [duration], or zero when the platform asks to reduce motion.
  static Duration of(BuildContext context, [Duration duration = normal]) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
          ? Duration.zero
          : duration;
}
