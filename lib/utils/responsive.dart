import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared responsive layout breakpoints, sizing, safe-area, and accessibility
/// helpers covering compact phones (320-360dp, Galaxy S8-S26 / iPhone SE/mini),
/// standard/Pro Max phones (375-440dp), foldables (iPhone Duo), and landscape.
class AppResponsive {
  const AppResponsive._();

  static Size screenSize(BuildContext context) => MediaQuery.sizeOf(context);

  static EdgeInsets safePadding(BuildContext context) =>
      MediaQuery.paddingOf(context);

  static double textScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);

  static bool isCompactPhone(BuildContext context) =>
      screenSize(context).width < 360;

  static bool isShortScreen(BuildContext context) =>
      screenSize(context).height < 680;

  static bool isLandscape(BuildContext context) {
    final size = screenSize(context);
    return size.width > size.height;
  }

  static bool isTabletOrFoldable(BuildContext context) =>
      screenSize(context).width >= 600;

  /// Horizontal page padding scaled to viewport width.
  static double pagePadding(BuildContext context) {
    final w = screenSize(context).width;
    if (w < 350) return 12;
    if (w < 600) return 16;
    if (w < 900) return 20;
    return 24;
  }

  /// Padding inside surface cards.
  static double cardPadding(BuildContext context) {
    final w = screenSize(context).width;
    if (w < 350) return 12;
    if (w < 600) return 16;
    return 20;
  }

  /// Bottom scroll padding that clears iOS home indicator / Android nav bar.
  static double scrollBottomPadding(BuildContext context, {double extra = 20}) {
    return MediaQuery.paddingOf(context).bottom + extra;
  }

  /// Responsive insetPadding for AlertDialog/Dialog so narrow phones (320-375dp)
  /// keep generous readable width instead of losing 80px to default 40px insets.
  static EdgeInsets dialogInsetPadding(BuildContext context) {
    final size = screenSize(context);
    final horiz = size.width < 360 ? 12.0 : (size.width < 600 ? 16.0 : 28.0);
    final vert = size.height < 520 ? 12.0 : 20.0;
    return EdgeInsets.symmetric(horizontal: horiz, vertical: vert);
  }

  /// Safe inner width for dialog content that never exceeds available viewport.
  static double dialogContentWidth(
    BuildContext context, {
    double maxWidth = 460,
  }) {
    final w = screenSize(context).width;
    final inset = dialogInsetPadding(context).horizontal;
    final safeHoriz = MediaQuery.paddingOf(context).horizontal;
    final available = w - inset - safeHoriz - 48;
    return available.clamp(200.0, maxWidth);
  }

  /// Responsive height for modal bottom sheets respecting notches, Dynamic Island,
  /// punch-holes, and landscape heights.
  static double bottomSheetHeight(
    BuildContext context, {
    double fraction = 0.88,
  }) {
    final size = screenSize(context);
    final topPad = MediaQuery.viewPaddingOf(context).top;
    final maxAllowed = math.max(240.0, size.height - topPad - 12);
    return (size.height * fraction).clamp(240.0, maxAllowed);
  }

  /// Responsive camera preview box height for QR scanners.
  static double qrCameraHeight(BuildContext context) {
    final h = screenSize(context).height;
    if (h < 500) return 138;
    if (h < 680) return 172;
    if (h < 780) return 196;
    return 220;
  }

  /// Whether two-column form pairs should stack vertically for readability.
  static bool shouldStackFormPair(
    BuildContext context, {
    double minWidth = 370,
  }) {
    return screenSize(context).width < minWidth || textScale(context) > 1.18;
  }

  /// Responsive grid column count based on available container width.
  static int gridColumns(
    double availableWidth, {
    int phone = 2,
    int tablet = 3,
    int wide = 4,
  }) {
    if (availableWidth >= 900) return wide;
    if (availableWidth >= 600) return tablet;
    return phone;
  }

  /// Minimum accessible touch target constraints (40x40 minimum visual box;
  /// MaterialTapTargetSize.padded expands hit area to 48x48 on touch screens).
  static const BoxConstraints accessibleIconConstraints = BoxConstraints(
    minWidth: 40,
    minHeight: 40,
  );
}

/// Arranges two form controls side-by-side when space allows, or stacks them
/// vertically on compact phones (320-360dp) and larger accessibility text scales.
class ResponsiveFormPair extends StatelessWidget {
  final Widget first;
  final Widget second;
  final double spacing;
  final double minWidth;

  const ResponsiveFormPair({
    super.key,
    required this.first,
    required this.second,
    this.spacing = 10,
    this.minWidth = 370,
  });

  @override
  Widget build(BuildContext context) {
    if (AppResponsive.shouldStackFormPair(context, minWidth: minWidth)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          first,
          SizedBox(height: spacing),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        SizedBox(width: spacing),
        Expanded(child: second),
      ],
    );
  }
}

/// Centers content with a clean maxWidth on wide foldables/tablets/landscape
/// while filling the screen naturally on phones.
class ResponsiveContentFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContentFrame({
    super.key,
    required this.child,
    this.maxWidth = 920,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
