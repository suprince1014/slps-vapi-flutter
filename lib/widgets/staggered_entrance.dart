import 'package:flutter/material.dart';

/// Direct wrapper for cards and sections (entrance slide disabled to prevent
/// top-to-bottom card drop glitches on tab/page navigation).
class StaggeredEntrance extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offsetY;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 340),
    this.offsetY = 14,
  });

  @override
  Widget build(BuildContext context) => child;
}
