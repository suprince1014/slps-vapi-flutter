import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Minimalist frosted-glass alert pill shown at the bottom-center of a page.
class GlassToastPill extends StatelessWidget {
  final String message;
  final bool isError;

  const GlassToastPill({
    super.key,
    required this.message,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    final bgColor = isError
        ? (isDark
            ? const Color(0xFF2B1215).withValues(alpha: 0.90)
            : const Color(0xFFFFF5F5).withValues(alpha: 0.82))
        : (isDark
            ? const Color(0xFF141923).withValues(alpha: 0.90)
            : Colors.white.withValues(alpha: 0.72));
    final borderColor = isError
        ? AppTheme.danger.withValues(alpha: 0.38)
        : (isDark
            ? const Color(0xFF2D374B)
            : Colors.white.withValues(alpha: 0.90));
    final iconColor = isError ? AppTheme.danger : AppTheme.greenDark;
    final textColor = isError ? AppTheme.danger : AppTheme.ink;

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: AppTheme.ink.withValues(alpha: 0.10),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_rounded,
                size: 15,
                color: iconColor,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Displays a minimalist glassmorphism alert pill centered at the bottom of the screen.
void showGlassAlert(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(milliseconds: 2400),
}) {
  showGlassAlertWithMessenger(
    ScaffoldMessenger.of(context),
    message,
    isError: isError,
    duration: duration,
  );
}

/// Displays a minimalist glassmorphism alert pill using a pre-captured [ScaffoldMessengerState].
void showGlassAlertWithMessenger(
  ScaffoldMessengerState messenger,
  String message, {
  bool isError = false,
  Duration duration = const Duration(milliseconds: 2400),
}) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      duration: duration,
      content: Center(
        child: GlassToastPill(
          message: message,
          isError: isError,
        ),
      ),
    ),
  );
}
