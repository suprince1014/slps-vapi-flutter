import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/dashboard_models.dart';
import '../models/member.dart';
import '../services/repository.dart';
import '../services/qr_share_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../utils/text_formatters.dart';
import 'glass_toast.dart';

/// Displays a profile card with full personal information and scannable QR code
/// for either a [FamilyMember] or a primary [Member] (Family Head).
class ProfileQrPassDialog extends StatelessWidget {
  final DecodedQrIdentity identity;
  final VoidCallback? onEditFamilyMember;
  final bool isFromScanner;

  const ProfileQrPassDialog({
    super.key,
    required this.identity,
    this.onEditFamilyMember,
    this.isFromScanner = false,
  });

  static Future<void> showForFamilyMember(
    BuildContext context, {
    required FamilyMember familyMember,
    required Member familyHead,
    VoidCallback? onEdit,
  }) {
    return showDialog(
      context: context,
      builder: (_) => ProfileQrPassDialog(
        identity: DecodedQrIdentity.family(
          familyMember,
          headMember: familyHead,
        ),
        onEditFamilyMember: onEdit,
      ),
    );
  }

  static Future<void> showForMember(
    BuildContext context, {
    required Member member,
    bool isFromScanner = false,
  }) {
    return showDialog(
      context: context,
      builder: (_) => ProfileQrPassDialog(
        identity: DecodedQrIdentity.member(member),
        isFromScanner: isFromScanner,
      ),
    );
  }

  static Future<void> showForDecoded(
    BuildContext context, {
    required DecodedQrIdentity identity,
    bool isFromScanner = true,
  }) {
    return showDialog(
      context: context,
      builder: (_) => ProfileQrPassDialog(
        identity: identity,
        isFromScanner: isFromScanner,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFamily = identity.isFamilyMember;
    final fm = identity.familyMember;
    final member = identity.member;
    final head = identity.headMember;

    final qrPayload = isFamily
        ? fm!.buildQrPayload(
            headId: identity.headId,
            headName: identity.headName,
            headNativePlace: identity.nativePlace,
          )
        : 'SLPS-MEMBER:${member!.id}:${member.fullName}:${member.bloodGroup}';

    final badgeText = isFamily
        ? 'FAMILY MEMBER QR PASS'
        : 'FAMILY HEAD • SAMAJ ID';

    final rows = <Map<String, String>>[
      {'label': 'Profile ID', 'value': identity.id},
      if (isFamily) ...[
        {'label': 'Relation', 'value': fm!.relation},
        if (identity.headName.isNotEmpty)
          {
            'label': 'Family Head',
            'value': identity.headId.isNotEmpty
                ? '${identity.headName} (${identity.headId})'
                : identity.headName,
          },
        if (fm.dob.isNotEmpty)
        {'label': 'Date of Birth', 'value': formatDisplayDob(fm.dob)},
        {'label': 'Gender', 'value': fm.gender},
        if (fm.maritalStatus.isNotEmpty)
          {'label': 'Marital Status', 'value': fm.maritalStatus},
        if (fm.bloodGroup.isNotEmpty)
          {'label': 'Blood Group', 'value': fm.bloodGroup},
        if (fm.qualification.isNotEmpty)
          {'label': 'Qualification', 'value': fm.qualification},
        if (fm.occupation.isNotEmpty)
          {'label': 'Occupation', 'value': fm.occupation},
        if (identity.phone.isNotEmpty)
          {'label': 'Phone', 'value': identity.phone},
        if (fm.email.isNotEmpty) {'label': 'Email', 'value': fm.email},
        if (fm.maternalSurname.isNotEmpty)
          {'label': 'Maternal Surname', 'value': fm.maternalSurname},
        if (fm.isCommitteeRole)
          {'label': 'Role', 'value': fm.role},
        if (identity.nativePlace.isNotEmpty)
          {'label': 'Native Place', 'value': identity.nativePlace},
      ] else ...[
        {'label': 'Role', 'value': member!.role},
        if (member.dateOfBirth.isNotEmpty)
          {
            'label': 'Date of Birth',
            'value': formatDisplayDob(member.dateOfBirth),
          },
        {'label': 'Gender', 'value': member.gender},
        if (member.bloodGroup.isNotEmpty)
          {'label': 'Blood Group', 'value': member.bloodGroup},
        if (member.occupation.isNotEmpty)
          {'label': 'Occupation', 'value': member.occupation},
        if (member.qualification.isNotEmpty)
          {'label': 'Qualification', 'value': member.qualification},
        if (member.phone.isNotEmpty) {'label': 'Phone', 'value': member.phone},
        if (member.email.isNotEmpty) {'label': 'Email', 'value': member.email},
        if (member.nativePlace.isNotEmpty)
          {'label': 'Native Place', 'value': member.nativePlace},
        if (member.permanentAddress.fullAddress.isNotEmpty)
          {
            'label': 'Address',
            'value': member.permanentAddress.fullAddress,
          },
      ],
    ];

    final isCompact = AppResponsive.isCompactPhone(context);
    final isShort = AppResponsive.isShortScreen(context);
    final qrSize = (isCompact || isShort) ? 140.0 : 168.0;
    final labelWidth = isCompact ? 96.0 : 118.0;

    return Dialog(
      backgroundColor: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: AppResponsive.dialogInsetPadding(context),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(context, maxWidth: 440) + 36,
          maxHeight: AppResponsive.bottomSheetHeight(context, fraction: 0.88),
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 14 : 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Bar
              Row(
                children: [
                  Image.asset(
                    'assets/images/logo.webp',
                    height: 26,
                    width: 26,
                    errorBuilder: (_, _, _) => CircleAvatar(
                      radius: 13,
                      backgroundColor: AppTheme.greenDark,
                      child: Icon(Icons.qr_code_2, size: 15, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFromScanner
                              ? 'SCANNED QR PROFILE'
                              : 'SLPS VAPI • DIGITAL PASS',
                          style: GoogleFonts.dmSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.greenDark,
                          ),
                        ),
                        Text(
                          badgeText,
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20, color: AppTheme.muted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Divider(height: 18, color: AppTheme.line),

              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // QR Code Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.paper,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isFamily ? AppTheme.terracotta : AppTheme.greenDark,
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: QrImageView(
                                data: qrPayload,
                                version: QrVersions.auto,
                                size: qrSize,
                                eyeStyle: QrEyeStyle(
                                  eyeShape: QrEyeShape.square,
                                  color: isFamily
                                      ? AppTheme.terracotta
                                      : AppTheme.greenDark,
                                ),
                                dataModuleStyle: QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              identity.fullName,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isFamily
                                        ? AppTheme.terracottaLight
                                        : AppTheme.greenLight,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    isFamily ? fm!.relation : member!.role,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isFamily
                                          ? AppTheme.terracotta
                                          : AppTheme.greenDark,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceWhite,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: AppTheme.line),
                                  ),
                                  child: Text(
                                    'Blood: ${identity.bloodGroup}',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              identity.id,
                              style: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.muted,
                              ),
                            ),
                            if (head != null && isFamily)
                              Text(
                                'Family Head: ${head.fullName}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Person Information Table
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceWhite,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PERSON DETAILS',
                              style: GoogleFonts.dmSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: AppTheme.greenDark,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...rows.map(
                              (r) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: labelWidth,
                                      child: Text(
                                        r['label']!,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 11.5,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        r['value']!,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (isFromScanner &&
                          Repository.instance.isUserCommitteeOrAdmin &&
                          Repository.instance.events.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.greenDark,
                              foregroundColor: AppTheme.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(Icons.fact_check_outlined, size: 17),
                            label: const Text('Check In to Active Event'),
                            onPressed: () => _showQuickEventCheckIn(
                              context,
                              qrPayload: qrPayload,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B8E4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () => QrShareService.shareQrToWhatsApp(
                    context,
                    qrPayload: qrPayload,
                    fullName: identity.fullName,
                    id: identity.id,
                    subtitle: isFamily
                        ? 'Relation: ${fm!.relation}${identity.bloodGroup.isNotEmpty ? ' • Blood Group: ${identity.bloodGroup}' : ''}'
                        : 'Role: ${member!.role}${identity.bloodGroup.isNotEmpty ? ' • Blood Group: ${identity.bloodGroup}' : ''}',
                    eyeColor: isFamily ? AppTheme.terracotta : AppTheme.greenDark,
                  ),
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: const Text('Share QR to WhatsApp'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (onEditFamilyMember != null) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onEditFamilyMember!();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Edit Profile'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.ink,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuickEventCheckIn(
    BuildContext context, {
    required String qrPayload,
  }) async {
    final events = Repository.instance.events;
    if (events.isEmpty) return;
    final currentUser =
        Repository.instance.currentUser ?? Repository.demoMember;

    final selectedEvent = await showDialog<EventItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text(
          'Select Event for Check-In',
          style: GoogleFonts.dmSans(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: events.length,
            separatorBuilder: (_, _) => const Divider(height: 10),
            itemBuilder: (_, idx) {
              final e = events[idx];
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  e.title,
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                subtitle: Text(
                  '${e.date} • ${e.attendeeCount} Checked In',
                  style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted),
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppTheme.greenDark,
                ),
                onTap: () => Navigator.of(ctx).pop(e),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (selectedEvent == null || !context.mounted) return;

    final res = await Repository.instance.markEventAttendance(
      eventId: selectedEvent.id,
      qrData: qrPayload,
      markedByName: currentUser.fullName,
      markedByRole: currentUser.role,
    );
    if (!context.mounted) return;

    showGlassAlert(
      context,
      res['success'] == true
          ? 'Checked in ${identity.fullName} to ${selectedEvent.title}!'
          : (res['error']?.toString() ?? 'Could not mark attendance.'),
      isError: res['success'] != true,
    );
  }
}