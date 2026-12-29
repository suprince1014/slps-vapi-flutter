import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'blurred_dialog.dart';
import 'branded_share_card.dart';
import 'glass_card.dart';

/// Opens a detailed, scrollable modal showing full event metadata and description.
Future<void> showMemberEventDetailsDialog(
  BuildContext context, {
  required String title,
  required String statusLabel,
  required bool isCheckedIn,
  required bool isPendingOngoing,
  String date = '',
  String time = '',
  String location = '',
  String description = '',
  String scannedAt = '',
  VoidCallback? onShare,
}) {
  final isDark = AppTheme.isDark;
  final Color badgeBg;
  final Color badgeFg;
  if (isCheckedIn) {
    badgeBg = isDark ? const Color(0xFF142E1E) : const Color(0xFFDCFCE7);
    badgeFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  } else if (isPendingOngoing) {
    badgeBg = isDark ? const Color(0xFF2E1416) : const Color(0xFFFEE2E2);
    badgeFg = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  } else {
    badgeBg = AppTheme.blueTint;
    badgeFg = AppTheme.primaryBlue;
  }

  return showBlurredDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 460),
          maxHeight: MediaQuery.of(ctx).size.height * 0.80,
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isCheckedIn
                              ? Icons.verified_rounded
                              : isPendingOngoing
                              ? Icons.pending_actions_rounded
                              : Icons.event_available_rounded,
                          size: 13,
                          color: badgeFg,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusLabel,
                          style: GoogleFonts.dmSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: badgeFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: AppTheme.muted),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.dmSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (date.trim().isNotEmpty)
                        _EventInfoRow(
                          icon: Icons.calendar_today_rounded,
                          label: 'Date',
                          value: date.trim(),
                        ),
                      if (time.trim().isNotEmpty)
                        _EventInfoRow(
                          icon: Icons.access_time_rounded,
                          label: 'Time',
                          value: time.trim(),
                        ),
                      if (location.trim().isNotEmpty)
                        _EventInfoRow(
                          icon: Icons.location_on_outlined,
                          label: 'Venue',
                          value: location.trim(),
                        ),
                      if (scannedAt.trim().isNotEmpty)
                        _EventInfoRow(
                          icon: Icons.check_circle_outline_rounded,
                          label: 'Checked In',
                          value: scannedAt.trim(),
                        ),
                      const SizedBox(height: 8),
                      Divider(color: AppTheme.line, height: 18),
                      Text(
                        'Event Description',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.muted,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        description.trim().isNotEmpty
                            ? description.trim()
                            : 'No additional description provided for this event.',
                        style: GoogleFonts.dmSans(
                          fontSize: 13.5,
                          height: 1.55,
                          color: AppTheme.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onShare != null) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onShare();
                  },
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: Text(
                    isCheckedIn
                        ? 'Share Check-in (9:16)'
                        : 'Share Event Invite (9:16)',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _EventInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _EventInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppTheme.primaryBlue),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only Events view for Members and Family Members:
/// 1) Attended by Me (only events where the user's QR was scanned)
/// 2) Upcoming & Live Samaj Events (invite sharing, no scanner/admin controls)
class MemberEventsView extends StatefulWidget {
  const MemberEventsView({super.key});

  @override
  State<MemberEventsView> createState() => _MemberEventsViewState();
}

class _MemberEventsViewState extends State<MemberEventsView> {
  @override
  void initState() {
    super.initState();
    Repository.instance.syncMyAttendedEvents();
  }

  Future<void> _refresh() async {
    await Future.wait([
      Repository.instance.syncMyAttendedEvents(),
      Repository.instance.syncWithGoogleSheets(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);

    return ListenableBuilder(
      listenable: Repository.instance,
      builder: (context, _) {
        final repo = Repository.instance;
        final attended = repo.myAttendedEvents;
        final attendedIds = attended.map((a) => a.eventId.trim()).toSet();
        final activeUserName =
            repo.currentFamilyMember?.name ?? repo.currentUser?.fullName ?? '';
        final activeUserId =
            repo.currentFamilyMember?.id ?? repo.currentUser?.id ?? '';
        final isDark = AppTheme.isDark;
        final greenBg =
            isDark ? const Color(0xFF142E1E) : const Color(0xFFDCFCE7);
        final greenFg =
            isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
        final redBg =
            isDark ? const Color(0xFF2E1416) : const Color(0xFFFEE2E2);
        final redFg =
            isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
        final upcomingAndLive = repo.events.where((e) {
          final st = e.status.trim().toLowerCase();
          return st != 'completed';
        }).toList();

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              pad,
              16,
              pad,
              AppResponsive.scrollBottomPadding(context, extra: 30),
            ),
            children: [
              Text(
                'Attended by Me',
                style: GoogleFonts.dmSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (attended.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 14,
                  colorSpec: AppTheme.cardSpecAt(0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_available_outlined,
                        color: AppTheme.muted,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Events you attend will appear here once your QR pass is scanned at the venue.',
                          style: GoogleFonts.dmSans(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...List.generate(attended.length, (i) {
                  final item = attended[i];
                  final matchedEvent = repo.events
                      .where((e) => e.id.trim() == item.eventId.trim())
                      .firstOrNull;
                  final effDate = item.date.trim().isNotEmpty
                      ? item.date
                      : (matchedEvent?.date ?? '');
                  final effTime = item.time.trim().isNotEmpty
                      ? item.time
                      : (matchedEvent?.startTime ?? '');
                  final effLocation = item.location.trim().isNotEmpty
                      ? item.location
                      : (matchedEvent?.venue ?? '');
                  final effDescription = item.description.trim().isNotEmpty
                      ? item.description
                      : (matchedEvent?.description ?? '');
                  final details = [
                    if (effDate.isNotEmpty) effDate,
                    if (effTime.isNotEmpty) effTime,
                    if (effLocation.isNotEmpty) effLocation,
                  ].join(' • ');

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 14,
                      colorSpec: AppTheme.cardSpecAt((i % 4) + 1),
                      onTap: () => showMemberEventDetailsDialog(
                        context,
                        title: item.title,
                        statusLabel: 'CHECKED IN',
                        isCheckedIn: true,
                        isPendingOngoing: false,
                        date: effDate,
                        time: effTime,
                        location: effLocation,
                        description: effDescription,
                        scannedAt: item.scannedAt,
                        onShare: () => showBrandedShareCardDialog(
                          context,
                          type: BrandedCardType.eventCheckIn,
                          title: "I'm at ${item.title}!",
                          subtitle: effDescription.isNotEmpty
                              ? effDescription
                              : details,
                          badge: "I'M ATTENDING",
                          footerNote: details.isNotEmpty
                              ? details
                              : 'Checked in at SLPS Vapi',
                          deepLinkUrl: buildSlpsDeepLink(
                            type: 'event',
                            id: item.eventId,
                          ),
                          memberName: activeUserName,
                          memberId: activeUserId,
                          eventDate: effDate,
                          eventTime: effTime,
                          eventLocation: effLocation,
                          checkedInAt: item.scannedAt,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: greenBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.verified_rounded,
                                      size: 13,
                                      color: greenFg,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'CHECKED IN',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: greenFg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              if (item.scannedAt.isNotEmpty)
                                Text(
                                  item.scannedAt,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.title,
                            style: GoogleFonts.dmSans(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              details,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => showBrandedShareCardDialog(
                                context,
                                type: BrandedCardType.eventCheckIn,
                                title: "I'm at ${item.title}!",
                                subtitle: effDescription.isNotEmpty
                                    ? effDescription
                                    : details,
                                badge: "I'M ATTENDING",
                                footerNote: details.isNotEmpty
                                    ? details
                                    : 'Checked in at SLPS Vapi',
                                deepLinkUrl: buildSlpsDeepLink(
                                  type: 'event',
                                  id: item.eventId,
                                ),
                                memberName: activeUserName,
                                memberId: activeUserId,
                                eventDate: effDate,
                                eventTime: effTime,
                                eventLocation: effLocation,
                                checkedInAt: item.scannedAt,
                              ),
                              icon: const Icon(Icons.share_rounded, size: 16),
                              label: const Text('Share Check-in (9:16)'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 18),
              Text(
                'Upcoming & Live Events',
                style: GoogleFonts.dmSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (upcomingAndLive.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 14,
                  colorSpec: AppTheme.cardSpecAt(2),
                  child: Text(
                    'No upcoming events scheduled right now.',
                    style: GoogleFonts.dmSans(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                )
              else
                ...List.generate(upcomingAndLive.length, (i) {
                  final evt = upcomingAndLive[i];
                  final details = [
                    if (evt.date.isNotEmpty) evt.date,
                    if (evt.startTime.isNotEmpty) evt.startTime,
                    if (evt.venue.isNotEmpty) evt.venue,
                  ].join(' • ');
                  final isCheckedIn = attendedIds.contains(evt.id.trim());
                  final stLower = evt.status.trim().toLowerCase();
                  final isOngoing = stLower.contains('active') ||
                      stLower.contains('ongoing') ||
                      stLower.contains('live');
                  final isPendingOngoing = isOngoing && !isCheckedIn;

                  void openInvite() => showBrandedShareCardDialog(
                        context,
                        type: BrandedCardType.eventInvite,
                        title: evt.title,
                        subtitle: evt.description.isNotEmpty
                            ? evt.description
                            : details,
                        badge: 'SAMAJ EVENT',
                        footerNote:
                            details.isNotEmpty ? details : 'SLPS Vapi Event',
                        deepLinkUrl: buildSlpsDeepLink(
                          type: 'event',
                          id: evt.id,
                        ),
                        eventDate: evt.date,
                        eventTime: evt.startTime,
                        eventLocation: evt.venue,
                      );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 14,
                      colorSpec: AppTheme.cardSpecAt((i % 4) + 2),
                      onTap: () => showMemberEventDetailsDialog(
                        context,
                        title: evt.title,
                        statusLabel: isCheckedIn
                            ? 'CHECKED IN'
                            : isPendingOngoing
                            ? 'PENDING'
                            : evt.status.toUpperCase(),
                        isCheckedIn: isCheckedIn,
                        isPendingOngoing: isPendingOngoing,
                        date: evt.date,
                        time: evt.startTime,
                        location: evt.venue,
                        description: evt.description,
                        onShare: openInvite,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isCheckedIn
                                      ? greenBg
                                      : isPendingOngoing
                                      ? redBg
                                      : AppTheme.blueTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isCheckedIn
                                      ? 'CHECKED IN'
                                      : isPendingOngoing
                                      ? 'PENDING'
                                      : evt.status.toUpperCase(),
                                  style: GoogleFonts.dmSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isCheckedIn
                                        ? greenFg
                                        : isPendingOngoing
                                        ? redFg
                                        : AppTheme.primaryBlue,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: Icon(
                                  Icons.share_rounded,
                                  size: 18,
                                  color: AppTheme.primaryBlue,
                                ),
                                tooltip: 'Share Event Invite',
                                onPressed: openInvite,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            evt.title,
                            style: GoogleFonts.dmSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              details,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                          if (evt.description.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              evt.description.trim(),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                color: AppTheme.ink.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                'Tap to view full details',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 10,
                                color: AppTheme.primaryBlue,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
