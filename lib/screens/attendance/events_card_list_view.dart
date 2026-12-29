import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/branded_share_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_toast.dart';
import '../../widgets/staggered_entrance.dart';
import '../../services/repository.dart';
import '../../models/dashboard_models.dart';
import 'event_attendance_screen.dart';

class EventsCardListView extends StatefulWidget {
  final bool isAdminMode;
  const EventsCardListView({super.key, this.isAdminMode = false});

  @override
  State<EventsCardListView> createState() => _EventsCardListViewState();
}

class _EventsCardListViewState extends State<EventsCardListView> {
  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  void _showCreateEventModal({EventItem? editingEvent}) {
    final isEditing = editingEvent != null;
    final titleCtrl = TextEditingController(text: editingEvent?.title ?? '');
    final descCtrl = TextEditingController(text: editingEvent?.description ?? '');
    final dateCtrl = TextEditingController(text: editingEvent?.date ?? 'Today, 27 Nov 2026');
    final timeCtrl = TextEditingController(text: editingEvent?.startTime ?? '06:00 PM');
    final venueCtrl = TextEditingController(text: editingEvent?.venue ?? 'Samaj Bhavan, Station Road, Vapi');
    String statusVal = ['Active Check-In', 'Upcoming', 'Completed'].contains(editingEvent?.status)
        ? editingEvent!.status
        : 'Active Check-In';

    bool isCreating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            return SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Container(
                    height: AppResponsive.bottomSheetHeight(
                      sheetCtx,
                      fraction: 0.88,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    padding: EdgeInsets.only(
                      top: 16,
                      left: AppResponsive.isCompactPhone(sheetCtx) ? 14 : 20,
                      right: AppResponsive.isCompactPhone(sheetCtx) ? 14 : 20,
                      bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 16,
                    ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.line,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.greenLight,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'ADMIN AUTHORITY ONLY',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: AppTheme.greenDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isEditing ? 'Edit Community Event' : 'Create New Community Event',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, color: AppTheme.muted, size: 20),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      Divider(color: AppTheme.line, height: 20),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildField('Event Title / Name *', titleCtrl, hint: 'e.g. Annual Sneha Milan 2026'),
                              const SizedBox(height: 12),
                              _buildField('Event Description *', descCtrl, hint: 'Agenda, programs, or schedule overview', maxLines: 3),
                              const SizedBox(height: 12),
                              ResponsiveFormPair(
                                first: _buildField('Event Date *', dateCtrl, hint: 'e.g. 28 Nov 2026'),
                                second: _buildField('Start Time *', timeCtrl, hint: 'e.g. 06:30 PM'),
                              ),
                              const SizedBox(height: 12),
                              _buildField('Venue / Location *', venueCtrl, hint: 'e.g. Main Auditorium, Samaj Bhavan'),
                              const SizedBox(height: 12),
                              Text(
                                'EVENT STATUS',
                                style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppTheme.ink),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceAlt,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: statusVal,
                                    isExpanded: true,
                                    items: const ['Active Check-In', 'Upcoming', 'Completed']
                                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) setModalState(() => statusVal = val);
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.paper,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 16, color: AppTheme.greenDark),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Once published, this event card will immediately be available for Committee Members to scan attendee QR codes.',
                                        style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.ink),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: isCreating
                            ? null
                            : () async {
                                if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) {
                                  showGlassAlert(
                                    context,
                                    'Please enter Event Title and Description.',
                                    isError: true,
                                  );
                                  return;
                                }
                                setModalState(() => isCreating = true);
                                try {
                                  if (isEditing) {
                                    final updatedEvt = editingEvent.copyWith(
                                      title: titleCtrl.text.trim(),
                                      description: descCtrl.text.trim(),
                                      date: dateCtrl.text.trim(),
                                      startTime: timeCtrl.text.trim(),
                                      venue: venueCtrl.text.trim(),
                                      status: statusVal,
                                    );
                                    await Repository.instance.adminUpdateEvent(updatedEvt);
                                  } else {
                                    final newEvt = EventItem(
                                      id: 'EVT-${DateTime.now().millisecondsSinceEpoch}',
                                      title: titleCtrl.text.trim(),
                                      description: descCtrl.text.trim(),
                                      date: dateCtrl.text.trim(),
                                      startTime: timeCtrl.text.trim(),
                                      venue: venueCtrl.text.trim(),
                                      status: statusVal,
                                      attendees: [],
                                    );
                                    await Repository.instance.adminCreateEvent(newEvt);
                                  }
                                  if (ctx.mounted) {
                                    Navigator.of(ctx).pop();
                                  }
                                  if (mounted) {
                                    setState(() {});
                                    showGlassAlert(
                                      context,
                                      isEditing
                                          ? 'Event updated successfully!'
                                          : 'New event created and broadcasted to Committee scanners!',
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted && isCreating) {
                                    setModalState(() => isCreating = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.greenDark,
                          foregroundColor: AppTheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: isCreating
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text(
                                isEditing ? 'Save Event Changes' : 'Publish Event',
                                style: GoogleFonts.dmSans(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildField(String label, TextEditingController ctrl, {String hint = '', int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppTheme.ink),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
            filled: true,
            fillColor: AppTheme.surfaceAlt,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.greenDark, width: 1.5)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final events = Repository.instance.events;
    final canCreate = Repository.instance.currentUser != null
        ? Repository.instance.isUserAdmin
        : widget.isAdminMode;

    return Column(
      children: [
        // Section Header Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            border: Border(bottom: BorderSide(color: AppTheme.line)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ATTENDANCE SCANNER EVENTS (${events.length})',
                      style: GoogleFonts.dmSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Select an active event to scan member QR cards and record check-ins',
                      style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (canCreate)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.greenDark,
                    foregroundColor: AppTheme.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text('Create Event', style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700)),
                  onPressed: _showCreateEventModal,
                ),
            ],
          ),
        ),

        // Event Cards List
        Expanded(
          child: events.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(AppResponsive.pagePadding(context)),
                    child: EmptyStateView(
                      icon: Icons.event_busy_outlined,
                      title: 'No Community Events Scheduled',
                      message: canCreate
                          ? 'Tap "Create Event" above to schedule a new community event.'
                          : 'Events will appear here once created by an Administrator.',
                    ),
                  ),
                )
              : ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    14,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 20),
                  ),
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final event = events[index];
                    return StaggeredEntrance(
                      index: index,
                      child: _buildEventCard(event),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openEventAttendance(EventItem event) async {
    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventAttendanceScreen(eventId: event.id),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildEventCard(EventItem event) {
    final isActive = event.status.toLowerCase().contains('active');
    final isDark = AppTheme.isDark;
    final activeBg = isDark ? const Color(0xFF102A18) : const Color(0xFFE8F5E9);
    final activeFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF2E7D32);

    return GlassCard(
      onTap: () => _openEventAttendance(event),
      borderRadius: 12,
      enableBlur: false,
      colorSpec: AppTheme.cardSpecAt(event.title.hashCode.abs()),
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Status badge and Member Count Pill
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isActive ? activeBg : AppTheme.goldLight,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: (isActive ? activeFg : AppTheme.gold)
                            .withValues(alpha: 0.30),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isActive)
                          _LivePulseDot(color: activeFg)
                        else
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppTheme.gold,
                              shape: BoxShape.circle,
                            ),
                          ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isActive
                                ? 'LIVE • ${event.status.toUpperCase()}'
                                : event.status.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.dmSans(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isActive ? activeFg : AppTheme.gold,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.greenLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline, size: 13, color: AppTheme.greenDark),
                        const SizedBox(width: 4),
                        Text(
                          '${event.attendeeCount} Checked In',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.greenDark,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Event Name
            Text(
              event.title,
              style: GoogleFonts.dmSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 5),

            // Event Description
            Text(
              event.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(fontSize: 12, height: 1.4, color: AppTheme.muted),
            ),
            const SizedBox(height: 10),

            // Meta Details
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.paper,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _buildMeta(Icons.calendar_today_outlined, event.date),
                  _buildMeta(Icons.access_time_rounded, 'Starts ${event.startTime}'),
                  _buildMeta(Icons.location_on_outlined, event.venue),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Action row
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${event.attendeeCount} Members recorded',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.share_rounded,
                    size: 18,
                    color: AppTheme.primaryBlue,
                  ),
                  tooltip: 'Share Event Card',
                  constraints: AppResponsive.accessibleIconConstraints,
                  padding: const EdgeInsets.all(6),
                  onPressed: () {
                    final st = event.status.trim().toLowerCase();
                    final isLive = st.contains('active') || st.contains('live');
                    final details = [
                      if (event.date.isNotEmpty) event.date,
                      if (event.startTime.isNotEmpty) event.startTime,
                      if (event.venue.isNotEmpty) event.venue,
                    ].join(' • ');
                    showBrandedShareCardDialog(
                      context,
                      type: isLive
                          ? BrandedCardType.eventCheckIn
                          : BrandedCardType.eventInvite,
                      title: isLive ? "I'm at ${event.title}!" : event.title,
                      subtitle: event.description.isNotEmpty
                          ? event.description
                          : details,
                      badge: isLive ? "I'M ATTENDING" : 'SAMAJ EVENT',
                      footerNote: details.isNotEmpty
                          ? details
                          : 'SLPS Vapi Event',
                      deepLinkUrl: buildSlpsDeepLink(
                        type: 'event',
                        id: event.id,
                      ),
                    );
                  },
                ),
                if (Repository.instance.currentUser != null
                    ? Repository.instance.isUserAdmin
                    : widget.isAdminMode) ...[
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 18, color: AppTheme.blue),
                    tooltip: 'Edit Event',
                    constraints: AppResponsive.accessibleIconConstraints,
                    padding: const EdgeInsets.all(6),
                    onPressed: () => _showCreateEventModal(editingEvent: event),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 18, color: AppTheme.danger),
                    tooltip: 'Delete Event',
                    constraints: AppResponsive.accessibleIconConstraints,
                    padding: const EdgeInsets.all(6),
                    onPressed: () => _confirmDeleteEvent(event),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final st = event.status.trim().toLowerCase();
                final isScanLocked = st == 'upcoming' || st == 'completed';
                return SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isScanLocked ? AppTheme.muted : AppTheme.greenDark,
                      disabledBackgroundColor:
                          AppTheme.muted.withValues(alpha: 0.22),
                      disabledForegroundColor: AppTheme.muted,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed:
                        isScanLocked ? null : () => _openEventAttendance(event),
                    icon: Icon(
                      isScanLocked
                          ? Icons.lock_outline_rounded
                          : Icons.qr_code_scanner_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isScanLocked
                          ? 'Scanner Locked (${event.status})'
                          : 'Open Scanner',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
    );
  }

  void _confirmDeleteEvent(EventItem event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        title: Text('Delete Event?', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16)),
        content: Text(
          'Are you sure you want to remove "${event.title}"? This will delete the event from the scanner list.',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.muted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await Repository.instance.adminDeleteEvent(event.id);
              if (mounted) showGlassAlert(context, 'Deleted event "${event.title}".');
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildMeta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 12, color: AppTheme.muted),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.ink, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _LivePulseDot extends StatefulWidget {
  final Color color;
  const _LivePulseDot({required this.color});

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final scale = 0.85 + (_controller.value * 0.45);
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.45 * _controller.value),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}