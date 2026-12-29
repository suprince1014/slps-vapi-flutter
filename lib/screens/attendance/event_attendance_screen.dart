import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_toast.dart';
import '../../services/repository.dart';
import '../../models/dashboard_models.dart';
import '../../widgets/live_qr_camera_box.dart';

class EventAttendanceScreen extends StatefulWidget {
  final String eventId;
  const EventAttendanceScreen({super.key, required this.eventId});

  @override
  State<EventAttendanceScreen> createState() => _EventAttendanceScreenState();
}

class _EventAttendanceScreenState extends State<EventAttendanceScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _scannerAnimCtrl;
  final TextEditingController _manualIdCtrl = TextEditingController();
  String _attendeeSearch = '';
  Timer? _liveSyncTimer;

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
    _scannerAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    Repository.instance.syncSingleEventAttendance(widget.eventId);
    _liveSyncTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => Repository.instance.syncSingleEventAttendance(widget.eventId),
    );
  }

  void _onRepoChanged() {
    if (!mounted) return;
    if (Repository.instance.currentUser != null &&
        !Repository.instance.isUserCommitteeOrAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showGlassAlert(
            context,
            'Your Event Scanner access was updated.',
            isError: true,
          );
          Navigator.of(context).pop();
        }
      });
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _liveSyncTimer?.cancel();
    Repository.instance.removeListener(_onRepoChanged);
    _scannerAnimCtrl.dispose();
    _manualIdCtrl.dispose();
    super.dispose();
  }

  EventItem? _getEvent() {
    try {
      return Repository.instance.events.firstWhere(
        (e) => e.id == widget.eventId,
      );
    } catch (_) {
      return null;
    }
  }

  void _openQrScannerModal(EventItem event) {
    final st = event.status.trim().toLowerCase();
    if (st == 'upcoming' || st == 'completed') {
      showGlassAlert(
        context,
        'Scanner is locked because this event is ${event.status}.',
        isError: true,
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final allMembers = Repository.instance.allMembers;
            final currentUser =
                Repository.instance.currentUser ?? Repository.demoMember;
            final familyList = Repository.instance.familyMembersForHead(
              currentUser.id,
            );
            final totalQuickEntries = familyList.length + allMembers.length;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.88,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  padding: EdgeInsets.only(
                    top: 14,
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                  ),
                  child: Column(
                    children: [
                      // Handle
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
                      const SizedBox(height: 12),

                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.greenLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'COMMITTEE ATTENDANCE SCANNER',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: AppTheme.greenDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Scan Member Digital ID',
                                style: GoogleFonts.dmSans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: AppTheme.muted,
                              size: 20,
                            ),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Live Camera QR Scanner
                      LiveQrCameraBox(
                        activePillText:
                            'Camera Active • Align Member or Family QR',
                        onQrDetected: (scannedData) async {
                          Navigator.of(ctx).pop();
                          await _processAttendance(
                            eventId: event.id,
                            qrData: scannedData,
                            officerName: currentUser.fullName,
                            officerRole: currentUser.role,
                          );
                        },
                      ),
                      const SizedBox(height: 12),

                      // Manual Member / Family ID Quick Search / Input
                      Builder(
                        builder: (_) {
                          Future<void> submitManualQuery(String raw) async {
                            final query = raw.trim();
                            if (query.isEmpty) return;
                            _manualIdCtrl.clear();
                            Navigator.of(ctx).pop();
                            await _processAttendance(
                              eventId: event.id,
                              qrData: query,
                              officerName: currentUser.fullName,
                              officerRole: currentUser.role,
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _manualIdCtrl,
                                  textInputAction: TextInputAction.done,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    color: AppTheme.ink,
                                  ),
                                  onSubmitted: submitManualQuery,
                                  decoration: InputDecoration(
                                    hintText: 'Enter last 4 digits (e.g. 1001) or full ID',
                                    hintStyle: GoogleFonts.dmSans(
                                      fontSize: 11.5,
                                      color: AppTheme.muted,
                                    ),
                                    prefixIcon: Icon(
                                      Icons.badge_outlined,
                                      size: 18,
                                      color: AppTheme.muted,
                                    ),
                                    filled: true,
                                    fillColor: AppTheme.paper,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: AppTheme.line,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: AppTheme.line,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: AppTheme.greenDark,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.greenDark,
                                  foregroundColor: AppTheme.onPrimary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () =>
                                    submitManualQuery(_manualIdCtrl.text),
                                child: Text(
                                  'Check In',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),

                      // Fast Directory Tap Selector (Instant Scan Simulation for all devices)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'QUICK TAP TO SCAN PROFILES',
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.muted,
                            ),
                          ),
                          Text(
                            '${familyList.length} Family • ${allMembers.length} Members',
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: 12),
                          itemCount: totalQuickEntries,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: AppTheme.line),
                          itemBuilder: (context, index) {
                            if (index < familyList.length) {
                              final f = familyList[index];
                              final isAlreadyAttended = event.attendees.any(
                                (a) => a.memberId == f.id,
                              );
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: isAlreadyAttended
                                      ? AppTheme.greenLight
                                      : AppTheme.terracottaLight,
                                  child: Text(
                                    f.name.isNotEmpty
                                        ? f.name[0].toUpperCase()
                                        : 'F',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isAlreadyAttended
                                          ? AppTheme.greenDark
                                          : AppTheme.terracotta,
                                    ),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        f.name,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.terracottaLight,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'FAMILY',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.terracotta,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  '${f.relation} • ${f.id} • Blood: ${f.bloodGroup}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                                trailing: isAlreadyAttended
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF2E7D32),
                                        size: 18,
                                      )
                                    : ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.greenLight,
                                          foregroundColor: AppTheme.greenDark,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                        ),
                                        onPressed: () async {
                                          Navigator.of(ctx).pop();
                                          final qrPayload = f.buildQrPayload(
                                            headId: currentUser.id,
                                            headName: currentUser.fullName,
                                            headNativePlace:
                                                currentUser.nativePlace,
                                          );
                                          await _processAttendance(
                                            eventId: event.id,
                                            qrData: qrPayload,
                                            officerName: currentUser.fullName,
                                            officerRole: currentUser.role,
                                          );
                                        },
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.qr_code_scanner,
                                              size: 12,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Scan QR',
                                              style: GoogleFonts.dmSans(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                              );
                            }
                            final m = allMembers[index - familyList.length];
                            final isAlreadyAttended = event.attendees.any(
                              (a) => a.memberId == m.id,
                            );

                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: isAlreadyAttended
                                    ? AppTheme.greenLight
                                    : AppTheme.surfaceAlt,
                                child: Text(
                                  m.firstName.isNotEmpty
                                      ? m.firstName[0].toUpperCase()
                                      : 'M',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isAlreadyAttended
                                        ? AppTheme.greenDark
                                        : AppTheme.ink,
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      m.fullName,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ),
                                  if (isAlreadyAttended)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F5E9),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.check,
                                            size: 11,
                                            color: Color(0xFF2E7D32),
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'Attended',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: const Color(0xFF2E7D32),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              subtitle: Text(
                                '${m.id} • ${m.nativePlace} • Blood: ${m.bloodGroup}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                              trailing: isAlreadyAttended
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: Color(0xFF2E7D32),
                                      size: 18,
                                    )
                                  : ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.greenLight,
                                        foregroundColor: AppTheme.greenDark,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                      ),
                                      onPressed: () async {
                                        Navigator.of(ctx).pop();
                                        // Simulate scanning this member's QR card
                                        final qrPayload =
                                            'SLPS-MEMBER:${m.id}:${m.fullName}:${m.bloodGroup}';
                                        await _processAttendance(
                                          eventId: event.id,
                                          qrData: qrPayload,
                                          officerName: currentUser.fullName,
                                          officerRole: currentUser.role,
                                        );
                                      },
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.qr_code_scanner,
                                            size: 12,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Scan QR',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            );
                          },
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

  Future<void> _processAttendance({
    required String eventId,
    required String qrData,
    required String officerName,
    required String officerRole,
  }) async {
    final result = await Repository.instance.markEventAttendance(
      eventId: eventId,
      qrData: qrData,
      markedByName: officerName,
      markedByRole: officerRole,
    );

    if (!mounted) return;

    if (result['success'] == true) {
      final identity = result['identity'] as DecodedQrIdentity;
      final record = result['record'] as AttendanceRecord;
      setState(() {});

      // SHOW 2-SECOND ENTRY CONFIRMED ANIMATION
      await _showEntryConfirmedDialog(identity, record);
    } else {
      final isAlready = result['alreadyMarked'] == true;
      final identity = result['identity'] as DecodedQrIdentity?;
      final errorMsg =
          result['error']?.toString() ?? 'Failed to record attendance.';

      showGlassAlert(
        context,
        isAlready
            ? '${identity?.fullName ?? "Profile"} has already marked attendance!'
            : errorMsg,
        isError: true,
      );
    }
  }

  // ==========================================
  // 2-SECOND ENTRY CONFIRMED ANIMATION OVERLAY
  // ==========================================
  Future<void> _showEntryConfirmedDialog(
    DecodedQrIdentity identity,
    AttendanceRecord record,
  ) async {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Entry Confirmed',
      barrierColor: Colors.black.withOpacity(0.65),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (ctx, anim1, anim2) {
        // Auto-dismiss after exactly 2 seconds
        Timer(const Duration(seconds: 2), () {
          if (ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        });

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF22C55E),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF22C55E).withOpacity(0.25),
                      blurRadius: 30,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated Ring & Check Circle
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF22C55E).withOpacity(0.12),
                          ),
                        ),
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF22C55E),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF22C55E).withOpacity(0.4),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 40,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Eyebrow badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'OFFICIAL ENTRY PASS',
                        style: GoogleFonts.dmSans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Title
                    Text(
                      'Entry Confirmed!',
                      style: GoogleFonts.dmSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Member Name
                    Text(
                      identity.fullName,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.greenDark,
                      ),
                    ),
                    const SizedBox(height: 2),

                    // Member ID & Village / Family Info
                    Text(
                      identity.isFamilyMember
                          ? '${identity.familyMember!.relation} • ${identity.id}${identity.nativePlace.isNotEmpty ? " • ${identity.nativePlace}" : ""}'
                          : '${identity.id} • ${identity.nativePlace}',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Divider(color: AppTheme.line, height: 16),

                    // Timestamp
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: AppTheme.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Checked in at ${record.checkInTime}',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
          child: FadeTransition(opacity: anim1, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = _getEvent();

    if (event == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: AppBar(
          backgroundColor: AppTheme.paper,
          title: Text(
            'Event Details',
            style: GoogleFonts.dmSans(
              color: AppTheme.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: Center(
          child: Text(
            'Event not found or has concluded.',
            style: GoogleFonts.dmSans(color: AppTheme.muted),
          ),
        ),
      );
    }

    // Attendees in ascending (chronological) order
    final attendees = event.attendees.where((a) {
      if (_attendeeSearch.isEmpty) return true;
      final q = _attendeeSearch.toLowerCase();
      return a.memberName.toLowerCase().contains(q) ||
          a.memberId.toLowerCase().contains(q) ||
          a.memberVillage.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.paper,
            border: Border(bottom: BorderSide(color: AppTheme.line, width: 1)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: AppTheme.ink,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Image.asset(
                    'assets/images/logo.webp',
                    height: 32,
                    width: 32,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppTheme.greenDark,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'SLPS',
                        style: TextStyle(color: Colors.white, fontSize: 8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EVENT ATTENDANCE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.greenLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.people_alt,
                          size: 14,
                          color: AppTheme.greenDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${event.attendeeCount}',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.greenDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ReflectiveBlueBackdrop(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                children: [
                  // Event Hero Details Card
                  GlassCard(
                    margin: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    padding: const EdgeInsets.all(16),
                    borderRadius: 12,
                    colorSpec: AppTheme.cardSpecAt(0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      event.status.toLowerCase().contains(
                                        'active',
                                      )
                                      ? const Color(0xFFE8F5E9)
                                      : AppTheme.goldLight,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  event.status.toUpperCase(),
                                  style: GoogleFonts.dmSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        event.status.toLowerCase().contains(
                                          'active',
                                        )
                                        ? const Color(0xFF2E7D32)
                                        : AppTheme.gold,
                                  ),
                                ),
                              ),
                              Text(
                                '${event.attendeeCount} Members Checked In',
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          event.title,
                          style: GoogleFonts.dmSans(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          event.description,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            height: 1.4,
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _buildDetailChip(
                              Icons.calendar_today_outlined,
                              _formatEventDate(event.date),
                            ),
                            _buildDetailChip(
                              Icons.access_time_rounded,
                              'Started at ${_formatEventTime(event.startTime)}',
                            ),
                            _buildDetailChip(
                              Icons.location_on_outlined,
                              event.venue,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Search & Filter within Checked In Members
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (val) =>
                                setState(() => _attendeeSearch = val),
                            style: GoogleFonts.dmSans(
                              fontSize: 12.5,
                              color: AppTheme.ink,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Search checked-in members…',
                              hintStyle: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                color: AppTheme.muted,
                              ),
                              prefixIcon: Icon(
                                Icons.search,
                                size: 17,
                                color: AppTheme.muted,
                              ),
                              filled: true,
                              fillColor: AppTheme.surfaceWhite,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: AppTheme.line,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: AppTheme.line,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Header for Attended Members list (Ascending / Chronological order)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'LATEST ATTENDANCE LOG (CHRONOLOGICAL)',
                            style: GoogleFonts.dmSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            'Showing ${attendees.length}',
                            style: GoogleFonts.dmSans(
                              fontSize: 10.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Ascending Attendance List
                  Expanded(
                    child: attendees.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.qr_code_scanner_outlined,
                                    size: 44,
                                    color: AppTheme.muted,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No attendance recorded yet.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tap the "Scan QR" button to record attendee check-ins.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.only(
                              left: 14,
                              right: 14,
                              top: 4,
                              bottom: AppResponsive.scrollBottomPadding(
                                context,
                                extra: 84,
                              ),
                            ),
                            itemCount: attendees.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              // In ascending / chronological order
                              final a = attendees[index];
                              final metaParts = <String>[
                                if (a.memberId.trim().isNotEmpty)
                                  a.memberId.trim(),
                                if (a.memberVillage.trim().isNotEmpty)
                                  a.memberVillage.trim(),
                                if (a.memberPhone.trim().isNotEmpty)
                                  'Ph: ${a.memberPhone.trim()}',
                              ];
                              final formattedTime = _formatCheckInTime(
                                a.checkInTime,
                              );
                              return GlassCard(
                                padding: const EdgeInsets.all(12),
                                borderRadius: 12,
                                colorSpec: AppTheme.cardSpecAt(index),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Sequence Number
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: AppTheme.paper.withValues(
                                          alpha: 0.85,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: AppTheme.line,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '${index + 1}',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),

                                    // Member Details
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(
                                            width: double.infinity,
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              alignment:
                                                  WrapAlignment.spaceBetween,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  a.memberName,
                                                  style: GoogleFonts.dmSans(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.ink,
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFE8F5E9,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        Icons.check,
                                                        size: 10,
                                                        color: Color(
                                                          0xFF2E7D32,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        formattedTime,
                                                        style:
                                                            GoogleFonts.dmSans(
                                                              fontSize: 9.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color:
                                                                  const Color(
                                                                    0xFF2E7D32,
                                                                  ),
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (metaParts.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              metaParts.join(' • '),
                                              style: GoogleFonts.dmSans(
                                                fontSize: 11,
                                                color: AppTheme.muted,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 2),
                                          Text(
                                            'Marked by: ${a.markedByName} (${a.markedByRole})',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 10,
                                              color: AppTheme.green,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      // Scan QR Button on the right corner of the mobile screen
      floatingActionButton: Builder(
        builder: (context) {
          final st = event.status.trim().toLowerCase();
          final isScanLocked = st == 'upcoming' || st == 'completed';
          return FloatingActionButton.extended(
            backgroundColor: isScanLocked ? AppTheme.muted : AppTheme.greenDark,
            foregroundColor: AppTheme.onPrimary,
            elevation: 3,
            icon: Icon(
              isScanLocked
                  ? Icons.lock_outline_rounded
                  : Icons.qr_code_scanner_rounded,
              size: 20,
            ),
            label: Text(
              isScanLocked
                  ? 'Locked (${event.status})'
                  : 'Scan Member QR',
              style:
                  GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            onPressed: () => _openQrScannerModal(event),
          );
        },
      ),
    );
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatTime12h(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  String _formatEventDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return s;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) {
      final local = parsed.toLocal();
      return '${local.day.toString().padLeft(2, '0')} ${_months[local.month - 1]} ${local.year}';
    }
    return s;
  }

  String _formatEventTime(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return s;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) {
      return _formatTime12h(parsed.toLocal());
    }
    return s;
  }

  String _formatCheckInTime(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return s;
    final isoParsed = DateTime.tryParse(s);
    if (isoParsed != null) {
      final local = isoParsed.toLocal();
      return '${local.day.toString().padLeft(2, '0')} ${_months[local.month - 1]}, ${_formatTime12h(local)}';
    }
    // Handle JS Date.toString() e.g. "Sat Nov 28 2026 10:15:30 GMT+0530 (India Standard Time)"
    final jsMatch = RegExp(
      r'^[A-Za-z]{3}\s+([A-Za-z]{3})\s+(\d{1,2})\s+\d{4}\s+(\d{1,2}):(\d{2})',
    ).firstMatch(s);
    if (jsMatch != null) {
      final mon = jsMatch.group(1)!;
      final day = jsMatch.group(2)!.padLeft(2, '0');
      final hour = int.tryParse(jsMatch.group(3)!) ?? 0;
      final min = jsMatch.group(4)!;
      final hour12 = hour % 12 == 0 ? 12 : hour % 12;
      final period = hour >= 12 ? 'PM' : 'AM';
      return '$day $mon, $hour12:$min $period';
    }
    return s;
  }

  Widget _buildDetailChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 13, color: AppTheme.muted),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: GoogleFonts.dmSans(
              fontSize: 11,
              color: AppTheme.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
