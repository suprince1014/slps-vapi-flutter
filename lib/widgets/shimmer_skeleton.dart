import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Lightweight, dependency-free shimmer placeholder for loading states.
/// Adapts automatically to both Light Royal Blue and Dark Black themes.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 10,
    this.margin,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    final baseColor =
        isDark ? const Color(0xFF151923) : const Color(0xFFDCE7F7);
    final highlightColor =
        isDark ? const Color(0xFF232A3B) : const Color(0xFFF3F7FE);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2 - 1; // -1 to 1
        return Container(
          width: widget.width,
          height: widget.height,
          margin: widget.margin,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 1.0, -0.3),
              end: Alignment(slide + 1.0, 0.3),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton loader mimicking a list of GlassCards (notices, events, members).
class ListCardSkeletonLoader extends StatelessWidget {
  final int itemCount;
  const ListCardSkeletonLoader({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(itemCount, (index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.line),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ShimmerBox(width: 40, height: 40, borderRadius: 10),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 160, height: 14, borderRadius: 6),
                        SizedBox(height: 6),
                        ShimmerBox(width: 100, height: 11, borderRadius: 6),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              ShimmerBox(height: 12, borderRadius: 6),
              SizedBox(height: 6),
              ShimmerBox(width: 220, height: 12, borderRadius: 6),
            ],
          ),
        );
      }),
    );
  }
}
