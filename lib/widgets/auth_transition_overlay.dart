import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Full-screen animated confirmation splash for Login and Sign-Out transitions,
/// matching the SLPS web portal's confirmation/exit overlay.
class AuthTransitionOverlay {
  AuthTransitionOverlay._();

  /// Plays the animated confirmation overlay and dismisses it automatically.
  static Future<void> playConfirm(
    BuildContext context, {
    required String title,
    required String subtitle,
    bool isSignOut = false,
  }) async {
    if (!context.mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: title,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogCtx, _, _) => _AuthSplashDialog(
        title: title,
        subtitle: subtitle,
        isSignOut: isSignOut,
        onFinished: () {
          if (navigator.mounted && navigator.canPop()) {
            navigator.pop();
          }
        },
      ),
      transitionBuilder: (_, anim, _, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          child: child,
        );
      },
    );
  }
}

class _AuthSplashDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isSignOut;
  final VoidCallback onFinished;

  const _AuthSplashDialog({
    required this.title,
    required this.subtitle,
    required this.isSignOut,
    required this.onFinished,
  });

  @override
  State<_AuthSplashDialog> createState() => _AuthSplashDialogState();
}

class _AuthSplashDialogState extends State<_AuthSplashDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _popAnim;
  late final Animation<double> _circleAnim;
  late final Animation<double> _iconAnim;
  late final Animation<double> _textAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _popAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
    );
    _circleAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.05, 0.58, curve: Curves.easeInOutCubic),
    );
    _iconAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.45, 0.82, curve: Curves.easeOutCubic),
    );
    _textAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.30, 0.78, curve: Curves.easeOutCubic),
    );

    _ctrl.forward();
    Future.delayed(const Duration(milliseconds: 1050), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accentColor =
        widget.isSignOut ? const Color(0xFFF87171) : const Color(0xFF4ADE80);
    final bgGradient = widget.isSignOut
        ? const [Color(0xFF1E1024), Color(0xFF141B33), Color(0xFF081838)]
        : const [Color(0xFF03122E), Color(0xFF062152), Color(0xFF0B3B8C)];

    return Material(
      color: Colors.transparent,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: bgGradient.map((c) => c.withValues(alpha: 0.95)).toList(),
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.72 + (0.28 * _popAnim.value),
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: accentColor.withValues(alpha: 0.35),
                                blurRadius: 36,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: CustomPaint(
                            painter: _SplashIconPainter(
                              circleProgress: _circleAnim.value,
                              iconProgress: _iconAnim.value,
                              accentColor: accentColor,
                              isSignOut: widget.isSignOut,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Opacity(
                        opacity: _textAnim.value.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, 12 * (1 - _textAnim.value)),
                          child: Column(
                            children: [
                              Text(
                                widget.title,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.dmSans(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.subtitle,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.dmSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashIconPainter extends CustomPainter {
  final double circleProgress;
  final double iconProgress;
  final Color accentColor;
  final bool isSignOut;

  _SplashIconPainter({
    required this.circleProgress,
    required this.iconProgress,
    required this.accentColor,
    required this.isSignOut,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = accentColor.withValues(alpha: 0.14),
    );

    final ringPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * circleProgress.clamp(0.0, 1.0),
      false,
      ringPaint,
    );

    if (iconProgress <= 0) return;

    final strokePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    if (isSignOut) {
      // Draw a clean logout arrow-out symbol
      final p1 = Offset(size.width * 0.44, size.height * 0.30);
      final p2 = Offset(size.width * 0.30, size.height * 0.30);
      final p3 = Offset(size.width * 0.30, size.height * 0.70);
      final p4 = Offset(size.width * 0.44, size.height * 0.70);
      path
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..lineTo(p4.dx, p4.dy);

      final arrowY = size.height * 0.50;
      final aStart = Offset(size.width * 0.44, arrowY);
      final aEnd = Offset(size.width * 0.72, arrowY);
      path
        ..moveTo(aStart.dx, aStart.dy)
        ..lineTo(aEnd.dx, aEnd.dy)
        ..moveTo(size.width * 0.61, size.height * 0.39)
        ..lineTo(aEnd.dx, aEnd.dy)
        ..lineTo(size.width * 0.61, size.height * 0.61);
    } else {
      // Draw checkmark tick
      path
        ..moveTo(size.width * 0.30, size.height * 0.52)
        ..lineTo(size.width * 0.43, size.height * 0.65)
        ..lineTo(size.width * 0.70, size.height * 0.37);
    }

    for (final metric in path.computeMetrics()) {
      final extract = metric.extractPath(0, metric.length * iconProgress.clamp(0.0, 1.0));
      canvas.drawPath(extract, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashIconPainter oldDelegate) {
    return oldDelegate.circleProgress != circleProgress ||
        oldDelegate.iconProgress != iconProgress ||
        oldDelegate.isSignOut != isSignOut;
  }
}
