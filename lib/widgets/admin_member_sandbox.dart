import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/member.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/launch_utils.dart';
import '../utils/responsive.dart';
import '../utils/text_formatters.dart';
import 'family_qr_widgets.dart';
import 'blurred_dialog.dart';
import 'glass_toast.dart';
import 'profile_photo_picker_dialog.dart';

/// Shared dialog for both Admins and Chief Admins to set a custom password
/// (lock) for a member.
Future<void> showAdminSetMemberPasswordDialog(
  BuildContext context,
  Member member,
) async {
  final pwdCtrl = TextEditingController();
  final newPwd = await showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.lock_outline_rounded,
              size: 20, color: AppTheme.primaryBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Set Password (${member.id})',
              style:
                  GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: TextField(
        controller: pwdCtrl,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'New Password',
          hintText: 'Enter custom password',
          prefixIcon: Icon(Icons.lock_outline_rounded, size: 18),
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(pwdCtrl.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryBlue,
            foregroundColor: AppTheme.onPrimary,
          ),
          child: const Text('Save Password'),
        ),
      ],
    ),
  );
  if (newPwd == null || newPwd.isEmpty || !context.mounted) return;
  final res = await Repository.instance.adminSetMemberPassword(member.id, newPwd);
  if (!context.mounted) return;
  showGlassAlert(
    context,
    res['message']?.toString() ?? 'Password updated.',
    isError: res['success'] != true,
  );
}

/// Responsive Member Detail Sandbox for Admins and Chief Admins.
/// Tapping outside (blank space) or pressing Back/Close dismisses it.
Future<void> showAdminMemberSandboxDialog(
  BuildContext context, {
  required Member member,
  VoidCallback? onChanged,
  VoidCallback? onOpenFamily,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) async {
  await showBlurredDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _AdminMemberSandboxDialog(
      initialMember: member,
      onChanged: onChanged,
      onOpenFamily: onOpenFamily,
      onEdit: onEdit,
      onDelete: onDelete,
    ),
  );
}

class _AdminMemberSandboxDialog extends StatefulWidget {
  final Member initialMember;
  final VoidCallback? onChanged;
  final VoidCallback? onOpenFamily;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _AdminMemberSandboxDialog({
    required this.initialMember,
    this.onChanged,
    this.onOpenFamily,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<_AdminMemberSandboxDialog> createState() =>
      _AdminMemberSandboxDialogState();
}

class _AdminMemberSandboxDialogState extends State<_AdminMemberSandboxDialog> {
  bool _isUpdatingPhoto = false;
  bool _isUpdatingRole = false;
  bool _isVerifying = false;
  bool _isResettingPwd = false;

  Member get _member {
    for (final m in Repository.instance.allMembers) {
      if (m.id == widget.initialMember.id) return m;
    }
    return widget.initialMember;
  }

  Future<void> _changePhoto() async {
    if (_isUpdatingPhoto) return;
    final m = _member;
    final nextPhoto = await pickAndAdjustProfilePhoto(
      context,
      currentPhoto: m.avatar,
      name: m.fullName,
      title: 'Update Member Photo',
    );
    if (nextPhoto == null || !mounted) return;
    setState(() => _isUpdatingPhoto = true);
    try {
      final res = await Repository.instance.adminUpdateMember(
        m.copyWith(avatar: nextPhoto),
      );
      if (!mounted) return;
      if (res['success'] == true) {
        widget.onChanged?.call();
        showGlassAlert(
          context,
          nextPhoto.isEmpty
              ? 'Profile photo removed.'
              : 'Profile photo updated!',
        );
      } else {
        showGlassAlert(
          context,
          res['message']?.toString() ?? 'Could not update photo.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _member;
    final currentRole =
        Member.normalizeRole(m.role, membershipType: m.membershipType);
    final isLockedAdmin = !Repository.instance.isChiefAdmin && m.isAdminRole;
    final allowedRoles = Repository.instance.assignableRoles;
    final roleItems = isLockedAdmin
        ? <String>[currentRole]
        : (allowedRoles.contains(currentRole)
            ? allowedRoles
            : <String>[currentRole, ...allowedRoles]);

    return Dialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(context, maxWidth: 520),
          maxHeight: AppResponsive.bottomSheetHeight(context, fraction: 0.88),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar with Back / Close & Profile Avatar
            Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              decoration: BoxDecoration(
                color: AppTheme.paper,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(bottom: BorderSide(color: AppTheme.line)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded,
                        size: 20, color: AppTheme.ink),
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  ProfileAvatar(
                    photo: m.avatar,
                    name: m.fullName,
                    radius: 26,
                    fallbackBgColor: AppTheme.greenLight,
                    fallbackTextColor: AppTheme.greenDark,
                    showEditBadge: true,
                    onTap: _changePhoto,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.fullName,
                          style: GoogleFonts.dmSans(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              m.id,
                              style: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.muted,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: m.verified
                                    ? AppTheme.greenLight
                                    : AppTheme.terracottaLight,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                m.verified ? 'Verified' : 'Pending',
                                style: GoogleFonts.dmSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: m.verified
                                      ? AppTheme.greenDark
                                      : AppTheme.terracotta,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon:
                        Icon(Icons.close, size: 20, color: AppTheme.muted),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Body: Quick Role + Details
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Quick Role Promote / Demote Row (tapping anywhere opens dropdown)
                    PopupMenuButton<String>(
                      enabled: !isLockedAdmin && !_isUpdatingRole,
                      color: AppTheme.surfaceWhite,
                      onSelected: (nextRole) async {
                        if (nextRole == currentRole) return;
                        setState(() => _isUpdatingRole = true);
                        try {
                          final res = await Repository.instance
                              .adminChangeMemberRole(m.id, nextRole);
                          if (!context.mounted) return;
                          final ok = res['success'] == true;
                          if (ok) {
                            widget.onChanged?.call();
                          }
                          showGlassAlert(
                            context,
                            ok
                                ? 'Updated ${m.fullName} to $nextRole'
                                : (res['message']?.toString() ??
                                    'Unable to update role.'),
                            isError: !ok,
                          );
                        } finally {
                          if (mounted) {
                            setState(() => _isUpdatingRole = false);
                          }
                        }
                      },
                      itemBuilder: (_) => roleItems
                          .map(
                            (r) => PopupMenuItem<String>(
                              value: r,
                              child: Row(
                                children: [
                                  Icon(
                                    r == currentRole
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 16,
                                    color: r == currentRole
                                        ? AppTheme.primaryBlue
                                        : AppTheme.muted,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    r,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 13,
                                      fontWeight: r == currentRole
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.paper,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.admin_panel_settings_outlined,
                                size: 18, color: AppTheme.greenDark),
                            const SizedBox(width: 8),
                            Text(
                              'Samaj Role:',
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isLockedAdmin
                                    ? '$currentRole (Chief Admin Only)'
                                    : currentRole,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: isLockedAdmin
                                      ? AppTheme.muted
                                      : AppTheme.primaryBlue,
                                ),
                              ),
                            ),
                            if (!isLockedAdmin)
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 22,
                                color: AppTheme.ink,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    _infoRow('Phone', m.phone,
                        onTap: m.phone.isNotEmpty
                            ? () => launchPhoneCall(context, m.phone)
                            : null),
                    _infoRow('Email', m.email,
                        onTap: m.email.isNotEmpty
                            ? () => launchEmailCompose(context, m.email)
                            : null),
                    _infoRow('Date of Birth', formatDisplayDob(m.dateOfBirth)),
                    _infoRow('Gender', m.gender),
                    _infoRow('Marital Status', m.maritalStatus),
                    _infoRow('Blood Group', m.bloodGroup),
                    _infoRow('Qualification', m.qualification),
                    _infoRow('Occupation', m.occupation),
                    _infoRow('Native Place', m.nativePlace),
                    Divider(color: AppTheme.line, height: 18),
                    _infoRow('Permanent Address',
                        m.permanentAddress.fullAddress),
                    _infoRow('Native Address', m.nativeAddress.fullAddress),
                    const SizedBox(height: 12),

                    // Compact Action Buttons inside Sandbox
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _compactOutlinedBtn(
                          icon: Icons.qr_code_2_rounded,
                          label: 'QR Code',
                          onPressed: () {
                            ProfileQrPassDialog.showForMember(
                              context,
                              member: m,
                            );
                          },
                        ),
                        _compactOutlinedBtn(
                          icon: Icons.photo_camera_outlined,
                          label: _isUpdatingPhoto ? 'Saving...' : 'Photo',
                          onPressed: _isUpdatingPhoto ? null : _changePhoto,
                        ),
                        if (widget.onEdit != null)
                          _compactOutlinedBtn(
                            icon: Icons.edit_outlined,
                            label: 'Edit',
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onEdit?.call();
                            },
                          ),
                        if (widget.onOpenFamily != null)
                          _compactOutlinedBtn(
                            icon: Icons.family_restroom_outlined,
                            label: 'Family',
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onOpenFamily?.call();
                            },
                          ),
                        _compactOutlinedBtn(
                          icon: Icons.lock_outline_rounded,
                          label: 'Set Lock',
                          color: AppTheme.primaryBlue,
                          onPressed: () =>
                              showAdminSetMemberPasswordDialog(context, m),
                        ),
                        _compactOutlinedBtn(
                          icon: Icons.refresh_rounded,
                          label: _isResettingPwd ? 'Resetting...' : 'Reset Pwd',
                          onPressed: _isResettingPwd
                              ? null
                              : () async {
                                  setState(() => _isResettingPwd = true);
                                  try {
                                    final res = await Repository.instance
                                        .adminResetMemberPassword(m.id);
                                    if (!context.mounted) return;
                                    showGlassAlert(
                                      context,
                                      res['message']?.toString() ??
                                          'Password reset.',
                                      isError: res['success'] != true,
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isResettingPwd = false);
                                    }
                                  }
                                },
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: m.verified
                                ? AppTheme.muted
                                : AppTheme.greenDark,
                            foregroundColor: AppTheme.onPrimary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: GoogleFonts.dmSans(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: Icon(
                            m.verified
                                ? Icons.cancel_outlined
                                : Icons.check_circle_outline,
                            size: 14,
                          ),
                          label: Text(
                            _isVerifying
                                ? 'Updating...'
                                : (m.verified ? 'Unverify' : 'Verify'),
                          ),
                          onPressed: _isVerifying
                              ? null
                              : () async {
                                  setState(() => _isVerifying = true);
                                  try {
                                    await Repository.instance
                                        .adminToggleMemberVerification(
                                            m.id, !m.verified);
                                    if (!context.mounted) return;
                                    widget.onChanged?.call();
                                    showGlassAlert(
                                      context,
                                      !m.verified
                                          ? '${m.fullName} verified!'
                                          : '${m.fullName} moved to pending.',
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isVerifying = false);
                                    }
                                  }
                                },
                        ),
                        if (widget.onDelete != null)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.danger,
                              side: BorderSide(
                                  color: AppTheme.danger.withValues(alpha: 0.45)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: GoogleFonts.dmSans(
                                  fontSize: 11.5, fontWeight: FontWeight.w700),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.delete_outline, size: 14),
                            label: const Text('Delete'),
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onDelete?.call();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Footer Close button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.line)),
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _compactOutlinedBtn({
    required IconData icon,
    required String label,
    Color? color,
    VoidCallback? onPressed,
  }) {
    final effectiveColor = color ?? AppTheme.ink;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: effectiveColor,
        side: BorderSide(color: AppTheme.line),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle:
            GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 14, color: effectiveColor),
      label: Text(label),
      onPressed: onPressed,
    );
  }

  Widget _infoRow(String label, String value, {VoidCallback? onTap}) {
    final text = value.trim().isNotEmpty ? value.trim() : 'Not provided';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
          ),
          Expanded(
            child: onTap != null
                ? InkWell(
                    onTap: onTap,
                    child: Text(
                      text,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.greenDark,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  )
                : Text(
                    text,
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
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

/// Full-profile Add / Edit Member sheet shared by both Admin and Chief Admin.
Future<void> showAdminFullMemberEditorSheet(
  BuildContext context, {
  Member? member,
  void Function(Member saved, bool isEdit)? onSaved,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AdminFullMemberEditorSheet(
      member: member,
      onSaved: onSaved,
    ),
  );
}

class _AdminFullMemberEditorSheet extends StatefulWidget {
  final Member? member;
  final void Function(Member saved, bool isEdit)? onSaved;

  const _AdminFullMemberEditorSheet({
    required this.member,
    this.onSaved,
  });

  @override
  State<_AdminFullMemberEditorSheet> createState() =>
      _AdminFullMemberEditorSheetState();
}

class _AdminFullMemberEditorSheetState
    extends State<_AdminFullMemberEditorSheet> {
  static const _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  ];
  static const _genders = ['Male', 'Female', 'Other'];
  static const _maritalOptions = ['Single', 'Married', 'Divorced', 'Widowed'];
  static const _memberTypes = [
    'Active Life Member',
    'Patron Member',
    'Honorary Trustee',
    'Associate Member',
  ];

  late final TextEditingController _fNameCtrl;
  late final TextEditingController _mNameCtrl;
  late final TextEditingController _lNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _nativeCtrl;
  late final TextEditingController _occCtrl;
  late final TextEditingController _qualCtrl;
  late final TextEditingController _permHouseCtrl;
  late final TextEditingController _permStreetCtrl;
  late final TextEditingController _permCityCtrl;
  late final TextEditingController _permDistCtrl;
  late final TextEditingController _permStateCtrl;
  late final TextEditingController _permPinCtrl;
  late final TextEditingController _natHouseCtrl;
  late final TextEditingController _natStreetCtrl;
  late final TextEditingController _natCityCtrl;
  late final TextEditingController _natDistCtrl;
  late final TextEditingController _natStateCtrl;
  late final TextEditingController _natPinCtrl;

  late String _roleVal;
  late String _bloodVal;
  late String _genderVal;
  String? _maritalVal;
  late String _memberTypeVal;
  late String _avatar;
  bool _isSaving = false;
  String? _error;

  bool get _isEditing => widget.member != null;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    _fNameCtrl = TextEditingController(text: m?.firstName ?? '');
    _mNameCtrl = TextEditingController(text: m?.middleName ?? '');
    _lNameCtrl = TextEditingController(text: m?.lastName ?? '');
    _phoneCtrl = TextEditingController(text: m?.phone ?? '');
    _emailCtrl = TextEditingController(text: m?.email ?? '');
    _dobCtrl =
        TextEditingController(text: formatDisplayDob(m?.dateOfBirth ?? ''));
    _nativeCtrl = TextEditingController(text: m?.nativePlace ?? '');
    _occCtrl = TextEditingController(text: m?.occupation ?? '');
    _qualCtrl = TextEditingController(text: m?.qualification ?? '');

    _permHouseCtrl = TextEditingController(text: m?.permanentAddress.house ?? '');
    _permStreetCtrl =
        TextEditingController(text: m?.permanentAddress.street ?? '');
    _permCityCtrl =
        TextEditingController(text: m?.permanentAddress.city ?? 'Vapi');
    _permDistCtrl =
        TextEditingController(text: m?.permanentAddress.district ?? 'Valsad');
    _permStateCtrl =
        TextEditingController(text: m?.permanentAddress.state ?? 'Gujarat');
    _permPinCtrl =
        TextEditingController(text: m?.permanentAddress.pincode ?? '');

    _natHouseCtrl = TextEditingController(text: m?.nativeAddress.house ?? '');
    _natStreetCtrl = TextEditingController(text: m?.nativeAddress.street ?? '');
    _natCityCtrl = TextEditingController(text: m?.nativeAddress.city ?? '');
    _natDistCtrl = TextEditingController(text: m?.nativeAddress.district ?? '');
    _natStateCtrl =
        TextEditingController(text: m?.nativeAddress.state ?? 'Gujarat');
    _natPinCtrl = TextEditingController(text: m?.nativeAddress.pincode ?? '');

    _roleVal = Member.normalizeRole(m?.role, membershipType: m?.membershipType);
    _bloodVal = _bloodGroups.contains(m?.bloodGroup) ? m!.bloodGroup : 'B+';
    _genderVal = _genders.contains(m?.gender) ? m!.gender : 'Male';
    _maritalVal =
        _maritalOptions.contains(m?.maritalStatus) ? m!.maritalStatus : null;
    _memberTypeVal = _memberTypes.contains(m?.membershipType)
        ? m!.membershipType
        : 'Active Life Member';
    _avatar = m?.avatar ?? '';
  }

  @override
  void dispose() {
    _fNameCtrl.dispose();
    _mNameCtrl.dispose();
    _lNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _nativeCtrl.dispose();
    _occCtrl.dispose();
    _qualCtrl.dispose();
    _permHouseCtrl.dispose();
    _permStreetCtrl.dispose();
    _permCityCtrl.dispose();
    _permDistCtrl.dispose();
    _permStateCtrl.dispose();
    _permPinCtrl.dispose();
    _natHouseCtrl.dispose();
    _natStreetCtrl.dispose();
    _natCityCtrl.dispose();
    _natDistCtrl.dispose();
    _natStateCtrl.dispose();
    _natPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (_fNameCtrl.text.trim().isEmpty || _lNameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'First Name and Last Name are required.');
      return;
    }
    String normalizedDob = _dobCtrl.text.trim();
    if (normalizedDob.isNotEmpty) {
      final parsed = parseFlexibleDate(normalizedDob);
      if (parsed == null) {
        setState(() => _error =
            'Please enter a valid Date of Birth (DD-MM-YYYY or YYYY-MM-DD).');
        return;
      }
      normalizedDob = formatIsoDate(parsed);
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final permAddr = Address(
      house: _permHouseCtrl.text.trim(),
      street: _permStreetCtrl.text.trim(),
      city: _permCityCtrl.text.trim(),
      district: _permDistCtrl.text.trim(),
      state: _permStateCtrl.text.trim(),
      pincode: _permPinCtrl.text.trim(),
    );
    final natAddr = Address(
      house: _natHouseCtrl.text.trim(),
      street: _natStreetCtrl.text.trim(),
      city: _natCityCtrl.text.trim(),
      district: _natDistCtrl.text.trim(),
      state: _natStateCtrl.text.trim(),
      pincode: _natPinCtrl.text.trim(),
    );

    try {
      if (_isEditing) {
        final updated = widget.member!.copyWith(
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          dateOfBirth: normalizedDob,
          gender: _genderVal,
          maritalStatus: _maritalVal ?? '',
          bloodGroup: _bloodVal,
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          membershipType: _memberTypeVal,
          role: _roleVal,
          avatar: _avatar,
          permanentAddress: permAddr,
          nativeAddress: natAddr,
        );
        final res = await Repository.instance.adminUpdateMember(updated);
        if (res['success'] != true) {
          if (mounted) {
            setState(() {
              _isSaving = false;
              _error = res['message']?.toString() ?? 'Unable to update member.';
            });
          }
          return;
        }
        if (mounted) Navigator.of(context).pop();
        widget.onSaved?.call(updated, true);
      } else {
        final newId = Repository.instance.generateNextMemberId();
        final newM = Member(
          id: newId,
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          dateOfBirth: normalizedDob.isNotEmpty ? normalizedDob : '2000-01-01',
          gender: _genderVal,
          maritalStatus: _maritalVal ?? '',
          bloodGroup: _bloodVal,
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          membershipType: _memberTypeVal,
          role: _roleVal,
          avatar: _avatar,
          permanentAddress: permAddr,
          nativeAddress: natAddr,
          verified: true,
        );
        final res = await Repository.instance.adminAddMember(newM);
        if (res['success'] != true) {
          if (mounted) {
            setState(() {
              _isSaving = false;
              _error = res['message']?.toString() ?? 'Unable to add member.';
            });
          }
          return;
        }
        if (mounted) Navigator.of(context).pop();
        widget.onSaved?.call(newM, false);
      }
    } finally {
      if (mounted && _isSaving) setState(() => _isSaving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        textCapitalization: textCapitalization,
        style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: AppTheme.surfaceAlt,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text.toUpperCase(),
          style: GoogleFonts.dmSans(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppTheme.greenDark,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLockedRole = !Repository.instance.isChiefAdmin &&
        _isEditing &&
        widget.member!.isAdminRole;
    final allowedRoles = Repository.instance.assignableRoles;
    final roleOptions = isLockedRole
        ? <String>[_roleVal]
        : (allowedRoles.contains(_roleVal)
            ? allowedRoles
            : <String>[_roleVal, ...allowedRoles]);

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Container(
            height: AppResponsive.bottomSheetHeight(context, fraction: 0.90),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              top: 14,
              left: 18,
              right: 18,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit Complete Member Profile' : 'Add New Member',
                        style: GoogleFonts.dmSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Divider(color: AppTheme.line),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Center(
                          child: Column(
                            children: [
                              ProfileAvatar(
                                photo: _avatar,
                                name:
                                    '${_fNameCtrl.text} ${_lNameCtrl.text}'.trim().isEmpty
                                        ? 'Member'
                                        : '${_fNameCtrl.text} ${_lNameCtrl.text}',
                                radius: 34,
                                fallbackBgColor: AppTheme.greenLight,
                                fallbackTextColor: AppTheme.greenDark,
                                showEditBadge: true,
                                onTap: () async {
                                  final next = await pickAndAdjustProfilePhoto(
                                    context,
                                    currentPhoto: _avatar,
                                    name:
                                        '${_fNameCtrl.text} ${_lNameCtrl.text}',
                                    title: 'Member Profile Photo',
                                  );
                                  if (next != null && mounted) {
                                    setState(() => _avatar = next);
                                  }
                                },
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap photo to upload or adjust',
                                style: GoogleFonts.dmSans(
                                    fontSize: 11, color: AppTheme.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _sectionLabel('Personal & Contact'),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field(
                            'First Name *',
                            _fNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter()
                            ],
                          ),
                          second: _field(
                            'Middle Name',
                            _mNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter()
                            ],
                          ),
                        ),
                        _field(
                          'Last Name *',
                          _lNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          inputFormatters: const [
                            FirstLetterUpperCaseFormatter()
                          ],
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('Mobile Number', _phoneCtrl,
                              keyboardType: TextInputType.phone),
                          second: _field('Email Address', _emailCtrl,
                              keyboardType: TextInputType.emailAddress),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: TextField(
                              controller: _dobCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: const [DobInputFormatter()],
                              style: GoogleFonts.dmSans(
                                  fontSize: 13, color: AppTheme.ink),
                              decoration: InputDecoration(
                                labelText: 'Date of Birth (DD-MM-YYYY)',
                                hintText: 'DD-MM-YYYY',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                suffixIcon: IconButton(
                                  icon: const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18),
                                  tooltip: 'Pick Date of Birth',
                                  onPressed: () async {
                                    await showDobCalendarPicker(
                                        context, _dobCtrl);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                          ),
                          second: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: _genderVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Gender',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: _genders
                                  .map((g) => DropdownMenuItem(
                                      value: g, child: Text(g)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _genderVal = v);
                              },
                            ),
                          ),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: _maritalVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Marital Status',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: _maritalOptions
                                  .map((m) => DropdownMenuItem(
                                      value: m, child: Text(m)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _maritalVal = v),
                            ),
                          ),
                          second: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: _bloodVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Blood Group',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: _bloodGroups
                                  .map((b) => DropdownMenuItem(
                                      value: b, child: Text(b)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _bloodVal = v);
                              },
                            ),
                          ),
                        ),
                        _sectionLabel('Education, Work & Role'),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('Qualification', _qualCtrl),
                          second: _field('Occupation', _occCtrl),
                        ),
                        _field('Native Place / Village', _nativeCtrl),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: _roleVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: isLockedRole
                                    ? 'Samaj Role (Chief Admin Only)'
                                    : 'Samaj Role',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: roleOptions
                                  .map((r) => DropdownMenuItem(
                                      value: r, child: Text(r)))
                                  .toList(),
                              onChanged: isLockedRole
                                  ? null
                                  : (v) {
                                      if (v != null) {
                                        setState(() => _roleVal = v);
                                      }
                                    },
                            ),
                          ),
                          second: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DropdownButtonFormField<String>(
                              value: _memberTypeVal,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Membership Type',
                                isDense: true,
                                filled: true,
                                fillColor: AppTheme.surfaceAlt,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: _memberTypes
                                  .map((t) => DropdownMenuItem(
                                      value: t, child: Text(t)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _memberTypeVal = v);
                                }
                              },
                            ),
                          ),
                        ),
                        _sectionLabel('Permanent Address'),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('House / Flat No.', _permHouseCtrl),
                          second: _field('Street / Society', _permStreetCtrl),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('City', _permCityCtrl),
                          second: _field('District', _permDistCtrl),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('State', _permStateCtrl),
                          second: _field('Pincode', _permPinCtrl,
                              keyboardType: TextInputType.number),
                        ),
                        _sectionLabel('Native Address'),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('House / Faliyu', _natHouseCtrl),
                          second: _field('Street / Village', _natStreetCtrl),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('Native City / Taluka', _natCityCtrl),
                          second: _field('Native District', _natDistCtrl),
                        ),
                        ResponsiveFormPair(
                          spacing: 10,
                          first: _field('Native State', _natStateCtrl),
                          second: _field('Native Pincode', _natPinCtrl,
                              keyboardType: TextInputType.number),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _error!,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.danger,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.greenDark,
                    foregroundColor: AppTheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          _isEditing ? 'Save Complete Profile' : 'Create Member',
                          style: GoogleFonts.dmSans(
                              fontSize: 13.5, fontWeight: FontWeight.w700),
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