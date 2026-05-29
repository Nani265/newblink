import 'package:flutter/material.dart';

enum ScreenSize { mobile, tablet, desktop }

/// Responsive breakpoint utility.
///
/// Breakpoints:
///   mobile  : width < 600
///   tablet  : 600 ≤ width < 1100
///   desktop : width ≥ 1100
class Responsive {
  Responsive._();

  static const double mobileBreakpoint = 600.0;
  static const double tabletBreakpoint = 1100.0;

  static const double sidebarFullWidth = 240.0;
  static const double sidebarCompactWidth = 64.0;

  static ScreenSize of(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < mobileBreakpoint) return ScreenSize.mobile;
    if (width < tabletBreakpoint) return ScreenSize.tablet;
    return ScreenSize.desktop;
  }

  static bool isMobile(BuildContext context) => of(context) == ScreenSize.mobile;
  static bool isTablet(BuildContext context) => of(context) == ScreenSize.tablet;
  static bool isDesktop(BuildContext context) => of(context) == ScreenSize.desktop;

  /// True for tablet and desktop (sidebar is visible inline).
  static bool isSidebarVisible(BuildContext context) => of(context) != ScreenSize.mobile;

  /// Content padding that scales with screen size.
  static EdgeInsets contentPadding(BuildContext context) {
    switch (of(context)) {
      case ScreenSize.mobile:
        return const EdgeInsets.all(16);
      case ScreenSize.tablet:
        return const EdgeInsets.all(20);
      case ScreenSize.desktop:
        return const EdgeInsets.all(24);
    }
  }
}
