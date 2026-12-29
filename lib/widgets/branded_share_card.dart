import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'blurred_dialog.dart';
import 'glass_toast.dart';

enum BrandedCardType { eventCheckIn, eventInvite, noticePoster, memberBadge }

/// 10 curated multi-stop gradient themes for branded 9:16 share cards.
const List<List<Color>> kShareCardGradients = [
  // 1. Royal Sapphire
  [Color(0xFF0B2A6B), Color(0xFF1D4ED8), Color(0xFF38BDF8)],
  // 2. Emerald Heritage
  [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF10B981)],
  // 3. Crimson Sunset
  [Color(0xFF7F1D1D), Color(0xFFDC2626), Color(0xFFF59E0B)],
  // 4. Deep Indigo Violet
  [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF8B5CF6)],
  // 5. Midnight Ocean
  [Color(0xFF0F172A), Color(0xFF0369A1), Color(0xFF06B6D4)],
  // 6. Plum Magenta
  [Color(0xFF4A044E), Color(0xFF9D174D), Color(0xFFEC4899)],
  // 7. Forest Olive Gold
  [Color(0xFF14532D), Color(0xFF15803D), Color(0xFFCA8A04)],
  // 8. Obsidian Slate
  [Color(0xFF111827), Color(0xFF334155), Color(0xFF3B82F6)],
  // 9. Terracotta Copper
  [Color(0xFF431407), Color(0xFFC2410C), Color(0xFFFB923C)],
  // 10. Teal Aurora
  [Color(0xFF134E4A), Color(0xFF0F766E), Color(0xFF2DD4BF)],
];

int _nextGradientIndex = 0;

/// Builds a deep-link URL to `open.php` on the Hostinger backend.
String buildSlpsDeepLink({required String type, required String id}) {
  final cleanType = Uri.encodeQueryComponent(type);
  final cleanId = Uri.encodeQueryComponent(id);
  return 'https://supple-lawngreen-wombat-02.hostingersite.com/slps_api/open.php?type=$cleanType&id=$cleanId';
}

/// Opens a preview dialog with a SLPS-branded card and one-tap buttons to
/// share as a PNG image to Instagram, Facebook, WhatsApp, or any app.
Future<void> showBrandedShareCardDialog(
  BuildContext context, {
  required BrandedCardType type,
  required String title,
  String subtitle = '',
  String badge = '',
  String footerNote = '',
  String deepLinkUrl = '',
  String memberName = '',
  String memberId = '',
  String eventDate = '',
  String eventTime = '',
  String eventLocation = '',
  String checkedInAt = '',
}) {
  final cardKey = GlobalKey();
  var gradientIdx = _nextGradientIndex % kShareCardGradients.length;
  _nextGradientIndex = (_nextGradientIndex + 1) % kShareCardGradients.length;

  return showBlurredDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      var isSharing = false;
      return StatefulBuilder(
        builder: (dialogCtx, setState) {
          Future<void> shareCard({String target = 'chooser'}) async {
            if (isSharing) return;
            setState(() => isSharing = true);
            try {
              await Future.delayed(const Duration(milliseconds: 30));
              final boundary = cardKey.currentContext?.findRenderObject()
                  as RenderRepaintBoundary?;
              if (boundary == null) {
                if (dialogCtx.mounted) {
                  showGlassAlert(dialogCtx, 'Unable to prepare share card.', isError: true);
                }
                return;
              }
              final image = await boundary.toImage(pixelRatio: 3.0);
              final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
              image.dispose();
              final bytes = byteData?.buffer.asUint8List();
              if (bytes == null || bytes.isEmpty) {
                if (dialogCtx.mounted) {
                  showGlassAlert(dialogCtx, 'Could not render card image.', isError: true);
                }
                return;
              }

              final captionLines = <String>[
                title,
                if (subtitle.trim().isNotEmpty) subtitle.trim(),
                if (deepLinkUrl.trim().isNotEmpty) 'Open in SLPS Vapi App: ${deepLinkUrl.trim()}',
                '— Saurashtra Leuva Patel Samaj Vapi',
              ];
              final caption = captionLines.join('\n');

              const channel = MethodChannel('slps.vapi/media');
              var launched = false;
              try {
                final ok = await channel.invokeMethod<bool>('shareImage', {
                  'bytes': bytes,
                  'fileName': 'slps_${type.name}_${DateTime.now().millisecondsSinceEpoch}',
                  'text': caption,
                  'target': target,
                });
                launched = ok == true;
              } catch (_) {}

              if (!launched && deepLinkUrl.trim().isNotEmpty) {
                final waUri = Uri.parse(
                  'https://wa.me/?text=${Uri.encodeComponent(caption)}',
                );
                await launchUrl(waUri, mode: LaunchMode.externalApplication);
              }
            } finally {
              if (dialogCtx.mounted) setState(() => isSharing = false);
            }
          }

          return Dialog(
            backgroundColor: AppTheme.surfaceWhite,
            insetPadding: AppResponsive.dialogInsetPadding(dialogCtx),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: AppResponsive.dialogContentWidth(dialogCtx, maxWidth: 420),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Share Branded Card (9:16)',
                            style: GoogleFonts.dmSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.palette_outlined, size: 20),
                          tooltip: 'Change Gradient (${gradientIdx + 1}/10)',
                          onPressed: () {
                            setState(() {
                              gradientIdx =
                                  (gradientIdx + 1) % kShareCardGradients.length;
                            });
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: AppResponsive.bottomSheetHeight(
                            dialogCtx,
                            fraction: 0.52,
                          ),
                        ),
                        child: RepaintBoundary(
                          key: cardKey,
                          child: _BrandedShareCardVisual(
                            type: type,
                            title: title,
                            subtitle: subtitle,
                            badge: badge,
                            footerNote: footerNote,
                            gradientColors: kShareCardGradients[gradientIdx],
                            memberName: memberName,
                            memberId: memberId,
                            eventDate: eventDate,
                            eventTime: eventTime,
                            eventLocation: eventLocation,
                            checkedInAt: checkedInAt,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isSharing
                                ? null
                                : () => shareCard(target: 'instagram'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE1306C),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(Icons.camera_alt_outlined, size: 16),
                            label: const Text('Instagram'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isSharing
                                ? null
                                : () => shareCard(target: 'facebook'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1877F2),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(Icons.facebook_rounded, size: 16),
                            label: const Text('Facebook'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: isSharing ? null : () => shareCard(target: 'chooser'),
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: Text(
                        isSharing ? 'Preparing Card...' : 'Share to WhatsApp / Other Apps',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _BrandedShareCardVisual extends StatelessWidget {
  final BrandedCardType type;
  final String title;
  final String subtitle;
  final String badge;
  final String footerNote;
  final List<Color> gradientColors;
  final String memberName;
  final String memberId;
  final String eventDate;
  final String eventTime;
  final String eventLocation;
  final String checkedInAt;

  const _BrandedShareCardVisual({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.footerNote,
    required this.gradientColors,
    this.memberName = '',
    this.memberId = '',
    this.eventDate = '',
    this.eventTime = '',
    this.eventLocation = '',
    this.checkedInAt = '',
  });

  @override
  Widget build(BuildContext context) {
    final IconData emblem;
    final String defaultBadge;

    switch (type) {
      case BrandedCardType.eventCheckIn:
        emblem = Icons.verified_rounded;
        defaultBadge = "I'M ATTENDING";
        break;
      case BrandedCardType.eventInvite:
        emblem = Icons.event_available_rounded;
        defaultBadge = 'SAMAJ EVENT';
        break;
      case BrandedCardType.noticePoster:
        emblem = Icons.campaign_rounded;
        defaultBadge = 'OFFICIAL NOTICE';
        break;
      case BrandedCardType.memberBadge:
        emblem = Icons.workspace_premium_rounded;
        defaultBadge = 'PROUD MEMBER OF SLPS VAPI';
        break;
    }

    final displayBadge = badge.trim().isNotEmpty ? badge.trim() : defaultBadge;
    final hasDetailRows =
        memberName.trim().isNotEmpty ||
        eventDate.trim().isNotEmpty ||
        eventTime.trim().isNotEmpty ||
        eventLocation.trim().isNotEmpty ||
        checkedInAt.trim().isNotEmpty;

    return AspectRatio(
      aspectRatio: 9 / 16,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 360,
          height: 640,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradientColors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Top-left Samaj Logo & Identity
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/logo.webp',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            emblem,
                            size: 22,
                            color: gradientColors.first,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SAURASHTRA LEUVA PATEL SAMAJ',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Colors.white.withValues(alpha: 0.96),
                            ),
                          ),
                          Text(
                            'Vapi • Official Community',
                            style: GoogleFonts.dmSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. Compact Status / Event Pill
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.32),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(emblem, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          displayBadge,
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Main Content: Title + Full Description + Structured Details
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bodyBox) {
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: bodyBox.maxWidth,
                            minWidth: bodyBox.maxWidth,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 36,
                                height: 3.5,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.70),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                title,
                                style: GoogleFonts.dmSans(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  height: 1.22,
                                  color: Colors.white,
                                ),
                              ),
                              if (subtitle.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  subtitle.trim(),
                                  style: GoogleFonts.dmSans(
                                    fontSize: subtitle.trim().length > 220
                                        ? 12.5
                                        : 14,
                                    height: 1.42,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                              ],
                              if (hasDetailRows) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (memberName.trim().isNotEmpty)
                                        _ShareDetailLine(
                                          icon: Icons.person_outline_rounded,
                                          text: memberId.trim().isNotEmpty
                                              ? '${memberName.trim()} (${memberId.trim()})'
                                              : memberName.trim(),
                                        ),
                                      if (eventDate.trim().isNotEmpty ||
                                          eventTime.trim().isNotEmpty)
                                        _ShareDetailLine(
                                          icon: Icons.calendar_today_rounded,
                                          text: [
                                            if (eventDate.trim().isNotEmpty)
                                              eventDate.trim(),
                                            if (eventTime.trim().isNotEmpty)
                                              eventTime.trim(),
                                          ].join(' • '),
                                        ),
                                      if (eventLocation.trim().isNotEmpty)
                                        _ShareDetailLine(
                                          icon: Icons.location_on_outlined,
                                          text: eventLocation.trim(),
                                        ),
                                      if (checkedInAt.trim().isNotEmpty)
                                        _ShareDetailLine(
                                          icon:
                                              Icons.check_circle_outline_rounded,
                                          text:
                                              'Checked in: ${checkedInAt.trim()}',
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Anchored Bottom Info Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.20),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          footerNote.trim().isNotEmpty
                              ? footerNote.trim()
                              : 'SLPS Vapi • Community App',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                            color: Colors.white.withValues(alpha: 0.94),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'SLPS VAPI',
                          style: GoogleFonts.dmSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareDetailLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ShareDetailLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              size: 13.5,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              softWrap: true,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: Colors.white.withValues(alpha: 0.95),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
