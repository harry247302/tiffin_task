import 'package:flutter/material.dart';

class Breakpoints {
  static const mobile = 720.0;
  static const desktop = 1100.0;
}

bool isMobile(BuildContext c) => MediaQuery.sizeOf(c).width < Breakpoints.mobile;
bool isDesktop(BuildContext c) => MediaQuery.sizeOf(c).width >= Breakpoints.desktop;

/// Picks a widget for the current width class.
class ResponsiveLayout extends StatelessWidget {
  final WidgetBuilder mobile;
  final WidgetBuilder? tablet;
  final WidgetBuilder desktop;
  const ResponsiveLayout({super.key, required this.mobile, this.tablet, required this.desktop});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w >= Breakpoints.desktop) return desktop(context);
    if (w >= Breakpoints.mobile) return (tablet ?? desktop)(context);
    return mobile(context);
  }
}
