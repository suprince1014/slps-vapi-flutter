import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../screens/dashboard/dashboard_screen.dart' show MemberRoleStyle;
import 'profile_photo_picker_dialog.dart';

/// Main member / role hero card modeled after the Royal Blue ID card design,
/// adapting its gradient and badge accent color to the member's role:
/// - Member: Royal Blue
/// - Admin: Red
/// - Chief Admin: Orange
/// - Committee Member: Green
/// - Trustee: Red
class MemberHeroCard extends StatelessWidget {
  final String name;
  final String memberId;
  final String subtitle;
  final String badgeText;
  final String photo;
  final MemberRoleStyle roleStyle;
  final VoidCallback? onTap;
  final String? avatarLabel;

  const MemberHeroCard({
    super.key,
    required this.name,
    required this.memberId,
    required this.subtitle,
    required this.badgeText,
    required this.photo,
    required this.roleStyle,
    this.onTap,
    this.avatarLabel,
  });

  @override
  Widget build(BuildContext context) {
    final gradientColors = roleStyle.gradientColors;
    final shadowColor = gradientColors.first;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            // Base rich role gradient
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: gradientColors,
                  ),
                ),
              ),
            ),
            // Subtle curved diagonal geometric overlays on the right
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _HeroCardWavePainter(),
                ),
              ),
            ),
            // Subtle 1px inner top glass highlight
            Positioned(
              top: 0,
              left: 18,
              right: 18,
              child: IgnorePointer(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: 0.45),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Interactive content layer
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onTap!();
                      },
                borderRadius: BorderRadius.circular(18),
                splashColor: Colors.white.withValues(alpha: 0.12),
                highlightColor: Colors.white.withValues(alpha: 0.06),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Transparent role label at top-left of the card
                      Text(
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: 0.92),
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Circular avatar with subtle translucent ring
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                                width: 1.5,
                              ),
                            ),
                            child: avatarLabel != null && photo.trim().isEmpty
                                ? CircleAvatar(
                                    radius: 33,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.18),
                                    child: Text(
                                      avatarLabel!,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  )
                                : ProfileAvatar(
                                    photo: photo,
                                    name: name,
                                    radius: 33,
                                    fallbackBgColor:
                                        Colors.white.withValues(alpha: 0.18),
                                    fallbackTextColor: Colors.white,
                                  ),
                          ),
                          // Subtle vertical divider
                          Container(
                            width: 1,
                            height: 54,
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            color: Colors.white.withValues(alpha: 0.24),
                          ),
                          // Name, ID, Subtitle
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    height: 1.22,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  memberId,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.90),
                                    letterSpacing: 0.3,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (onTap != null) ...[
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 22,
                              color: Colors.white,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCardWavePainter extends CustomPainter {
  const _HeroCardWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    final path1 = Path()
      ..moveTo(size.width * 0.36, size.height)
      ..cubicTo(
        size.width * 0.54,
        size.height * 0.62,
        size.width * 0.74,
        size.height * 0.34,
        size.width,
        size.height * 0.14,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path1, paint1);

    final paint2 = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;

    final path2 = Path()
      ..moveTo(size.width * 0.58, size.height)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.68,
        size.width * 0.86,
        size.height * 0.48,
        size.width,
        size.height * 0.38,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
