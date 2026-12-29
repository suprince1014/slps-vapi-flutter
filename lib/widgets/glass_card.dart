import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft, luminous Royal Blue & White ambient backdrop that gives cards
/// subtle depth, clean contrast, and gentle multicolour gradient warmth.
class ReflectiveBlueBackdrop extends StatelessWidget {
  final Widget child;

  const ReflectiveBlueBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? const [
                                Color(0xFF000000),
                                Color(0xFF050810),
                                Color(0xFF0A0F1A),
                              ]
                            : const [
                                Color(0xFFF0F5FE),
                                Color(0xFFE3EEFC),
                                Color(0xFFD4E4F9),
                              ],
                        stops: const [0.0, 0.50, 1.0],
                      ),
                    ),
                  ),
                ),
                // Subtle ambient royal-blue orb top-right for gentle glass reflection
                Positioned(
                  top: -90,
                  right: -70,
                  child: IgnorePointer(
                    child: Container(
                      width: 270,
                      height: 270,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF2563EB)
                                .withValues(alpha: isDark ? 0.14 : 0.16),
                            const Color(0xFF2563EB).withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Subtle ambient royal-indigo orb bottom-left
                Positioned(
                  bottom: -100,
                  left: -80,
                  child: IgnorePointer(
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF1E40AF)
                                .withValues(alpha: isDark ? 0.12 : 0.14),
                            const Color(0xFF1E40AF).withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Subtle Teal-Cyan accent orb mid-right
                Positioned(
                  top: 260,
                  right: -110,
                  child: IgnorePointer(
                    child: Container(
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppTheme.cyan
                                .withValues(alpha: isDark ? 0.10 : 0.14),
                            AppTheme.cyan.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Reusable elevated gradient/frosted card with crisp coloured borders,
/// soft professional shadows, and lightweight press feedback when tappable.
class GlassCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final CardColorSpec? colorSpec;
  final List<Color>? gradientColors;
  final VoidCallback? onTap;
  final double blurSigma;
  final double opacity;
  final bool enableBlur;
  final bool showCornerWave;
  final Color? cornerWaveColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 14,
    this.tintColor,
    this.borderColor,
    this.colorSpec,
    this.gradientColors,
    this.onTap,
    this.blurSigma = 0,
    this.opacity = 0.86,
    this.enableBlur = false,
    this.showCornerWave = true,
    this.cornerWaveColor,
  });

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    final specGradient =
        widget.gradientColors ?? widget.colorSpec?.gradientColors;
    final effectiveTint =
        widget.colorSpec?.tint ?? widget.tintColor ?? AppTheme.surfaceWhite;
    final effectiveBorder =
        widget.borderColor ??
        widget.colorSpec?.border.withValues(alpha: 0.85) ??
        AppTheme.line;
    final effectiveOpacity = widget.enableBlur
        ? widget.opacity
        : (widget.opacity + 0.16).clamp(0.0, 0.98);

    final List<Color> colors = specGradient != null && specGradient.length >= 2
        ? specGradient
              .map((c) => c.withValues(alpha: widget.enableBlur ? 0.90 : 0.98))
              .toList()
        : isDark
        ? [
            const Color(0xFF141923).withValues(
              alpha: (effectiveOpacity + 0.22).clamp(0.0, 0.96),
            ),
            effectiveTint.withValues(
              alpha: (effectiveOpacity + 0.18).clamp(0.0, 0.94),
            ),
          ]
        : [
            Colors.white.withValues(
              alpha: (effectiveOpacity + 0.16).clamp(0.0, 0.98),
            ),
            effectiveTint.withValues(alpha: effectiveOpacity),
          ];

    final waveColor = widget.cornerWaveColor ??
        widget.colorSpec?.iconColor ??
        AppTheme.royalBlue;

    Widget content = Stack(
      children: [
        if (widget.showCornerWave)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: CardCornerWavePainter(color: waveColor),
                ),
              ),
            ),
          ),
        // Subtle 1px inner top highlight for layered glass depth
        Positioned(
          top: 0,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.0),
                    Colors.white.withValues(alpha: isDark ? 0.12 : 0.70),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: widget.padding ?? EdgeInsets.zero,
          child: widget.child,
        ),
      ],
    );

    if (widget.onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (pressed) {
            if (mounted && _isPressed != pressed) {
              setState(() => _isPressed = pressed);
            }
          },
          splashColor: AppTheme.vibrantBlue.withValues(alpha: 0.10),
          highlightColor: AppTheme.iceBlue.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: content,
        ),
      );
    }

    content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: effectiveBorder, width: 1.1),
      ),
      child: content,
    );

    final cardBody = widget.enableBlur && widget.blurSigma > 0
        ? RepaintBoundary(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: widget.blurSigma,
                  sigmaY: widget.blurSigma,
                ),
                child: content,
              ),
            ),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: content,
          );

    return AnimatedScale(
      scale: _isPressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: widget.margin,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: [
            BoxShadow(
              color: AppTheme.royalNavy.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: AppTheme.vibrantBlue.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: cardBody,
      ),
    );
  }
}

/// Reusable Royal Blue gradient AppBar container for consistent premium headers.
class RoyalBlueHeaderBar extends StatelessWidget
    implements PreferredSizeWidget {
  final Widget? leading;
  final Widget title;
  final List<Widget>? actions;
  final double height;

  const RoyalBlueHeaderBar({
    super.key,
    this.leading,
    required this.title,
    this.actions,
    this.height = 64,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.royalBlueGradient,
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                ?leading,
                Expanded(child: title),
                ...?actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable Royal Blue gradient primary button wrapper.
class RoyalGradientButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const RoyalGradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.borderRadius = 10,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        gradient: enabled
            ? AppTheme.royalBlueGradient
            : LinearGradient(
                colors: [
                  AppTheme.royalBlue.withValues(alpha: 0.45),
                  AppTheme.vibrantBlue.withValues(alpha: 0.45),
                ],
              ),
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: AppTheme.royalBlue.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: AppTheme.textWhite,
          shadowColor: Colors.transparent,
          elevation: 0,
          padding: padding,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Subtle bottom-right curved wave accent matching the main Hero Card design.
class CardCornerWavePainter extends CustomPainter {
  final Color color;

  const CardCornerWavePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = color.withValues(alpha: 0.065)
      ..style = PaintingStyle.fill;

    final path1 = Path()
      ..moveTo(size.width * 0.48, size.height)
      ..cubicTo(
        size.width * 0.64,
        size.height * 0.72,
        size.width * 0.80,
        size.height * 0.50,
        size.width,
        size.height * 0.34,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path1, paint1);

    final paint2 = Paint()
      ..color = color.withValues(alpha: 0.055)
      ..style = PaintingStyle.fill;

    final path2 = Path()
      ..moveTo(size.width * 0.68, size.height)
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.80,
        size.width * 0.90,
        size.height * 0.64,
        size.width,
        size.height * 0.56,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant CardCornerWavePainter oldDelegate) =>
      oldDelegate.color != color;
}
