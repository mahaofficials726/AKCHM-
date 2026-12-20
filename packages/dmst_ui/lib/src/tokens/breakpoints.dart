import 'package:flutter/widgets.dart';

import 'spacing.dart';

/// Layout breakpoints: mobile < 600, tablet < 1024, desktop ≥ 1024.
abstract final class DmstBreakpoints {
  /// Width below which the layout is "mobile".
  static const double mobile = 600;

  /// Width below which the layout is "tablet"; at or above is desktop.
  static const double tablet = 1024;

  /// Max content width in the member app on tablets.
  static const double memberContentMax = 560;

  /// Max content width in the admin portal.
  static const double adminContentMax = 1440;

  /// Expanded admin sidebar width.
  static const double sidebar = 264;

  /// Collapsed admin sidebar (icon rail) width.
  static const double sidebarRail = 76;

  /// True when [width] is a mobile width.
  static bool isMobile(double width) => width < mobile;

  /// True when [width] is a tablet width.
  static bool isTablet(double width) => width >= mobile && width < tablet;

  /// True when [width] is a desktop width.
  static bool isDesktop(double width) => width >= tablet;
}

/// Responsive helpers on [BuildContext].
extension DmstResponsive on BuildContext {
  /// Logical width of the current view.
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// Width < 600.
  bool get isMobile => DmstBreakpoints.isMobile(screenWidth);

  /// 600 ≤ width < 1024.
  bool get isTablet => DmstBreakpoints.isTablet(screenWidth);

  /// Width ≥ 1024.
  bool get isDesktop => DmstBreakpoints.isDesktop(screenWidth);

  /// Width ≥ 600 (tablet or desktop): room for dialogs, overlays and
  /// side-by-side layouts.
  bool get isWide => screenWidth >= DmstBreakpoints.mobile;

  /// Width < 600; alias of [isMobile].
  bool get isNarrow => !isWide;

  /// Picks a value by breakpoint; [tablet] and [desktop] fall back to the
  /// next smaller value when omitted.
  T responsive<T>({required T mobile, T? tablet, T? desktop}) {
    if (isDesktop) return desktop ?? tablet ?? mobile;
    if (isTablet) return tablet ?? mobile;
    return mobile;
  }

  /// Standard page side padding: 24 on mobile, 16 on narrow admin widths,
  /// 28 on desktop.
  double get pagePadding => responsive<double>(
        mobile: DmstSpacing.screen,
        tablet: DmstSpacing.adminContentNarrow,
        desktop: DmstSpacing.adminContent,
      );
}
