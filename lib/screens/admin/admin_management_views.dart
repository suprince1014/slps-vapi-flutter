import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/dashboard_models.dart';
import '../../models/member.dart';
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/launch_utils.dart';
import '../../utils/responsive.dart';
import '../../utils/text_formatters.dart';
import '../../widgets/glass_toast.dart';
import '../../widgets/trustee_photo_avatar.dart';
import '../../widgets/profile_photo_picker_dialog.dart';
import '../../widgets/admin_entity_dialogs.dart';
import '../../widgets/admin_member_sandbox.dart';
import '../../widgets/notice_dialogs.dart';
import '../dashboard/dashboard_screen.dart' show MemberRoleStyle;
import 'admin_dashboard_screen.dart' show showAdminMemberFamilySheet;

Widget _inlineSpinner(Color color, {double size = 14, double strokeWidth = 2}) {
  return SizedBox(
    width: size,
    height: size,
    child: CircularProgressIndicator(
      strokeWidth: strokeWidth,
      valueColor: AlwaysStoppedAnimation<Color>(color),
    ),
  );
}

Future<void> _launchDialer(BuildContext context, String phone) =>
    launchPhoneCall(context, phone);

void _showMemberFullDetailsDialog(
  BuildContext context,
  Member m, {
  bool showApprovalActions = false,
  Future<void> Function()? onApprove,
  VoidCallback? onDecline,
}) {
  showAdminMemberSandboxDialog(context, member: m);
}

Future<void> _confirmAndDeleteMember(
  BuildContext context,
  Member member,
  VoidCallback onDeleted,
) async {
  bool isDeleting = false;
  String? errorMessage;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.danger,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Confirm Member Deletion?',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Warning: Are you sure you want to permanently delete ${member.fullName} (${member.id}) from the community database? This action cannot be undone.',
              style: GoogleFonts.dmSans(
                fontSize: 13,
                height: 1.45,
                color: AppTheme.muted,
              ),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.dangerLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
                ),
                child: Text(
                  errorMessage!,
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: isDeleting ? null : () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.dmSans(
                color: AppTheme.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onPressed: isDeleting
                ? null
                : () async {
                    setDialogState(() {
                      isDeleting = true;
                      errorMessage = null;
                    });
                    final messenger = ScaffoldMessenger.of(context);
                    final result =
                        await Repository.instance.adminDeleteMember(member.id);
                    if (result['success'] == true) {
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      onDeleted();
                      showGlassAlertWithMessenger(
                        messenger,
                        'Deleted ${member.fullName} from database.',
                      );
                    } else if (ctx.mounted) {
                      setDialogState(() {
                        isDeleting = false;
                        errorMessage = result['message']?.toString() ??
                            'Unable to delete member. Please try again.';
                      });
                    }
                  },
            child: isDeleting
                ? _inlineSpinner(Colors.white, size: 16)
                : const Text('Yes, Delete Member'),
          ),
        ],
      ),
    ),
  );
}

// ============================================================================
// 1. ADMIN MANAGE MEMBERS VIEW (Box Card Layout, CRUD, Roles, Verify, Delete)
// ============================================================================

class AdminManageMembersView extends StatefulWidget {
  const AdminManageMembersView({super.key});

  @override
  State<AdminManageMembersView> createState() => _AdminManageMembersViewState();
}

class _AdminManageMembersViewState extends State<AdminManageMembersView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  String _sortBy = 'Name';
  bool _isSyncing = false;
  final Set<String> _verifyingIds = {};
  final Set<String> _roleUpdatingIds = {};
  final Set<String> _resettingIds = {};

  List<Member> _getFilteredMembers(List<Member> allMembers) {
    final filtered = allMembers.where((m) {
      if (_searchQuery.trim().isNotEmpty && !m.matchesSearch(_searchQuery)) {
        return false;
      }
      if (_selectedFilter == 'Verified' && !m.verified) return false;
      if (_selectedFilter == 'Pending' && m.verified) return false;
      if (_selectedFilter == 'Member' &&
          Member.normalizeRole(m.role, membershipType: m.membershipType) !=
              'Member') {
        return false;
      }
      if (_selectedFilter == 'Committee' && !m.isCommitteeRole) return false;
      if (_selectedFilter == 'Trustee' && !m.isTrusteeRole) return false;
      if (_selectedFilter == 'Admin' && !m.isAdminRole) return false;
      return true;
    }).toList();

    if (_sortBy == 'Name') {
      filtered.sort(
        (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      );
    } else {
      filtered.sort((a, b) => a.id.compareTo(b.id));
    }

    return filtered;
  }

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshMembers() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      await Repository.instance.syncWithGoogleSheets();
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _openMemberModal({Member? member}) {
    showAdminFullMemberEditorSheet(
      context,
      member: member,
      onSaved: (saved, isEdit) {
        if (!mounted) return;
        setState(() {});
        showGlassAlert(
          context,
          isEdit
              ? 'Updated ${saved.fullName} successfully!'
              : 'Added ${saved.fullName} successfully!',
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final allMembers = Repository.instance.allMembers;
    final filtered = _getFilteredMembers(allMembers);

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MANAGE MEMBERS',
                        style: GoogleFonts.dmSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        'Assign roles, verify profiles, edit or delete member records',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 15),
                    label: Text(
                      'Add Member',
                      style: GoogleFonts.dmSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => _openMemberModal(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
                      decoration: InputDecoration(
                        hintText: 'Search name, ID, phone, village…',
                        hintStyle: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 18,
                          color: AppTheme.muted,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 17),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppTheme.paper,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.line),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sortBy,
                        items: ['Name', 'ID']
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  'Sort: $s',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _sortBy = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    'All',
                    'Verified',
                    'Pending',
                    'Member',
                    'Committee',
                    'Trustee',
                    'Admin',
                  ].map((f) {
                    final sel = _selectedFilter == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        selected: sel,
                        label: Text(f),
                        labelStyle: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                          color: sel ? Colors.white : AppTheme.ink,
                        ),
                        selectedColor: AppTheme.greenDark,
                        backgroundColor: AppTheme.paper,
                        checkmarkColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                          side: BorderSide(
                            color: sel ? AppTheme.greenDark : AppTheme.line,
                          ),
                        ),
                        onSelected: (_) => setState(() => _selectedFilter = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing ${filtered.length} of ${allMembers.length} members',
                style: GoogleFonts.dmSans(
                  fontSize: 11.5,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (_selectedFilter != 'All' || _searchQuery.isNotEmpty)
                InkWell(
                  onTap: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                      _selectedFilter = 'All';
                    });
                  },
                  child: Text(
                    'Clear filters',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshMembers,
            color: AppTheme.greenDark,
            child: filtered.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Text(
                          'No matching members found.',
                          style: GoogleFonts.dmSans(
                            fontSize: 13.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      4,
                      14,
                      AppResponsive.scrollBottomPadding(context, extra: 24),
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) => _buildMemberBoxCard(filtered[index]),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildMemberBoxCard(Member m) {
    final roleStyle = MemberRoleStyle.fromRole(m.role);
    final currentCanonical =
        Member.normalizeRole(m.role, membershipType: m.membershipType);
    final isLockedAdmin =
        !Repository.instance.isChiefAdmin && currentCanonical == 'Admin';
    final allowedRoles = Repository.instance.assignableRoles;
    final dropdownValues = allowedRoles.contains(currentCanonical)
        ? allowedRoles
        : [currentCanonical, ...allowedRoles];

    return Material(
      color: AppTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showAdminMemberSandboxDialog(
          context,
          member: m,
          onChanged: () {
            if (mounted) setState(() {});
          },
          onEdit: () => _openMemberModal(member: m),
          onOpenFamily: () => showAdminMemberFamilySheet(
            context,
            member: m,
            onChanged: () {
              if (mounted) setState(() {});
            },
          ),
          onDelete: () => _confirmAndDeleteMember(context, m, () {
            if (mounted) setState(() {});
          }),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: m.verified ? AppTheme.line : AppTheme.terracottaBorder,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.ink.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileAvatar(
                photo: m.avatar,
                name: m.fullName,
                radius: 22,
                fallbackBgColor: roleStyle.accentColor.withValues(alpha: 0.14),
                fallbackTextColor: roleStyle.accentColor,
                showEditBadge: true,
                onTap: () async {
                  final nextPhoto = await pickAndAdjustProfilePhoto(
                    context,
                    currentPhoto: m.avatar,
                    name: m.fullName,
                    title: 'Manage Member Photo',
                  );
                  if (nextPhoto == null || !mounted) return;
                  final messenger = ScaffoldMessenger.of(context);
                  final res = await Repository.instance.updateMemberAvatar(
                    memberId: m.id,
                    avatarDataUri: nextPhoto,
                  );
                  if (!mounted) return;
                  setState(() {});
                  showGlassAlertWithMessenger(
                    messenger,
                    res['message']?.toString() ??
                        (res['success'] == true
                            ? 'Member photo updated!'
                            : 'Failed to update member photo.'),
                    isError: res['success'] != true,
                  );
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            m.fullName,
                            style: GoogleFonts.dmSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (m.verified)
                          const Icon(
                            Icons.verified,
                            size: 15,
                            color: Color(0xFF2E7D32),
                          )
                        else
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
                              'PENDING',
                              style: GoogleFonts.dmSans(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.terracotta,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.paper,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Text(
                            m.id,
                            style: GoogleFonts.dmSans(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        if (isLockedAdmin)
                          Tooltip(
                            message: 'Only Chief Admin can modify Admin roles',
                            child: Container(
                              height: 22,
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                              decoration: BoxDecoration(
                                color: roleStyle.accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: roleStyle.accentColor.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 11,
                                    color: roleStyle.accentColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Admin',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: roleStyle.accentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Container(
                            height: 22,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: roleStyle.accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: roleStyle.accentColor.withValues(alpha: 0.4),
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: currentCanonical,
                                dropdownColor: AppTheme.surfaceWhite,
                                isDense: true,
                                icon: _roleUpdatingIds.contains(m.id)
                                    ? Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: _inlineSpinner(
                                          roleStyle.accentColor,
                                          size: 11,
                                          strokeWidth: 1.8,
                                        ),
                                      )
                                    : Icon(
                                        Icons.arrow_drop_down,
                                        size: 16,
                                        color: roleStyle.accentColor,
                                      ),
                                style: GoogleFonts.dmSans(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: roleStyle.accentColor,
                                ),
                                items: dropdownValues
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(r),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _roleUpdatingIds.contains(m.id)
                                    ? null
                                    : (newRole) async {
                                        if (newRole != null &&
                                            newRole != currentCanonical) {
                                          setState(
                                            () => _roleUpdatingIds.add(m.id),
                                          );
                                          try {
                                            final res = await Repository.instance
                                                .adminChangeMemberRole(
                                              m.id,
                                              newRole,
                                            );
                                            if (mounted) {
                                              final ok = res['success'] == true;
                                              showGlassAlert(
                                                context,
                                                ok
                                                    ? 'Updated ${m.fullName}\'s role to $newRole'
                                                    : (res['message']
                                                            ?.toString() ??
                                                        'Unable to update role.'),
                                                isError: !ok,
                                              );
                                            }
                                          } finally {
                                            if (mounted) {
                                              setState(
                                                () => _roleUpdatingIds
                                                    .remove(m.id),
                                              );
                                            }
                                          }
                                        }
                                      },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.paper,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _tag(
                  Icons.location_on_outlined,
                  m.nativePlace.isNotEmpty ? m.nativePlace : 'Native N/A',
                ),
                _tag(
                  Icons.bloodtype_outlined,
                  m.bloodGroup.isNotEmpty ? 'Blood: ${m.bloodGroup}' : 'Blood: N/A',
                ),
                _tag(
                  Icons.work_outline,
                  m.occupation.isNotEmpty ? m.occupation : 'Member',
                ),
                if (m.phone.isNotEmpty)
                  InkWell(
                    onTap: () => _launchDialer(context, m.phone),
                    child: _tag(Icons.phone_outlined, m.phone, color: AppTheme.greenDark),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: _verifyingIds.contains(m.id)
                    ? _inlineSpinner(
                        m.verified ? AppTheme.muted : AppTheme.greenDark,
                        size: 12,
                      )
                    : Icon(
                        m.verified
                            ? Icons.cancel_outlined
                            : Icons.check_circle_outline,
                        size: 14,
                        color: m.verified ? AppTheme.muted : AppTheme.greenDark,
                      ),
                label: Text(
                  _verifyingIds.contains(m.id)
                      ? 'Updating...'
                      : (m.verified ? 'Unverify' : 'Verify'),
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: m.verified ? AppTheme.muted : AppTheme.greenDark,
                  ),
                ),
                onPressed: _verifyingIds.contains(m.id)
                    ? null
                    : () async {
                        setState(() => _verifyingIds.add(m.id));
                        try {
                          await Repository.instance
                              .adminToggleMemberVerification(m.id, !m.verified);
                          if (mounted) {
                            showGlassAlert(
                              context,
                              !m.verified
                                  ? '${m.fullName} verified!'
                                  : '${m.fullName} moved to pending.',
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _verifyingIds.remove(m.id));
                        }
                      },
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.visibility_outlined,
                  size: 14,
                  color: AppTheme.ink,
                ),
                label: Text(
                  'Details',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
                onPressed: () => _showMemberFullDetailsDialog(context, m),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.family_restroom_outlined,
                  size: 14,
                  color: AppTheme.terracotta,
                ),
                label: Text(
                  'Family',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.terracotta,
                  ),
                ),
                onPressed: () => showAdminMemberFamilySheet(
                  context,
                  member: m,
                  onChanged: () {
                    if (mounted) setState(() {});
                  },
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 14,
                  color: AppTheme.blue,
                ),
                label: Text(
                  'Edit',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.blue,
                  ),
                ),
                onPressed: () => _openMemberModal(member: m),
              ),
              IconButton(
                icon: Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: AppTheme.primaryBlue,
                ),
                tooltip: 'Change Member Password',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: () async {
                    final pwdCtrl = TextEditingController();
                    final newPwd = await showDialog<String>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: AppTheme.surfaceWhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        title: Text(
                          'Change Password (${m.id})',
                          style: GoogleFonts.dmSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        content: TextField(
                          controller: pwdCtrl,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'New Password',
                            hintText: 'Enter new password',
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
                            onPressed: () =>
                                Navigator.of(ctx).pop(pwdCtrl.text.trim()),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryBlue,
                              foregroundColor: AppTheme.onPrimary,
                            ),
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    );
                    pwdCtrl.dispose();
                    if (newPwd == null || newPwd.isEmpty) return;
                    final res = await Repository.instance
                        .adminSetMemberPassword(m.id, newPwd);
                    if (!mounted) return;
                    showGlassAlert(
                      context,
                      res['success'] == true
                          ? 'Password updated for ${m.fullName}'
                          : (res['message']?.toString() ??
                              'Unable to update password.'),
                      isError: res['success'] != true,
                    );
                  },
                ),
              IconButton(
                icon: _resettingIds.contains(m.id)
                    ? _inlineSpinner(AppTheme.ink, size: 13)
                    : Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: AppTheme.ink,
                      ),
                tooltip: 'Reset Password to SLPS2026-NEW',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: _resettingIds.contains(m.id)
                    ? null
                    : () async {
                        setState(() => _resettingIds.add(m.id));
                        try {
                          final res = await Repository.instance
                              .adminResetMemberPassword(m.id);
                          if (mounted) {
                            showGlassAlert(
                              context,
                              res['success'] == true
                                  ? 'Password reset for ${m.fullName}'
                                  : (res['message']?.toString() ??
                                      'Unable to reset password.'),
                              isError: res['success'] != true,
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _resettingIds.remove(m.id));
                        }
                      },
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: AppTheme.danger,
                ),
                tooltip: 'Delete Member',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: () => _confirmAndDeleteMember(context, m, () {
                  if (mounted) setState(() {});
                }),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }

  Widget _tag(IconData icon, String text, {Color? color}) {
    final effectiveColor = color ?? AppTheme.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: effectiveColor),
        const SizedBox(width: 4),
        Text(
          text,
          style: GoogleFonts.dmSans(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: effectiveColor == AppTheme.muted ? AppTheme.ink : effectiveColor,
          ),
        ),
      ],
    );
  }
}

class _AdminMemberEditorSheet extends StatefulWidget {
  final Member? member;
  final void Function(String message) onSaved;

  const _AdminMemberEditorSheet({
    required this.member,
    required this.onSaved,
  });

  @override
  State<_AdminMemberEditorSheet> createState() =>
      _AdminMemberEditorSheetState();
}

class _AdminMemberEditorSheetState extends State<_AdminMemberEditorSheet> {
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

  late final TextEditingController _fNameCtrl;
  late final TextEditingController _mNameCtrl;
  late final TextEditingController _lNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _nativeCtrl;
  late final TextEditingController _occCtrl;
  late final TextEditingController _qualCtrl;
  late String _roleVal;
  late String _bloodVal;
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
    _nativeCtrl = TextEditingController(text: m?.nativePlace ?? '');
    _occCtrl = TextEditingController(text: m?.occupation ?? '');
    _qualCtrl = TextEditingController(text: m?.qualification ?? '');
    _roleVal = Member.normalizeRole(m?.role, membershipType: m?.membershipType);
    _bloodVal = _bloodGroups.contains(m?.bloodGroup) ? m!.bloodGroup : 'B+';
  }

  @override
  void dispose() {
    _fNameCtrl.dispose();
    _mNameCtrl.dispose();
    _lNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _nativeCtrl.dispose();
    _occCtrl.dispose();
    _qualCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (_fNameCtrl.text.trim().isEmpty || _lNameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'First Name and Last Name are required.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      if (_isEditing) {
        final updated = widget.member!.copyWith(
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          role: _roleVal,
          bloodGroup: _bloodVal,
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
        widget.onSaved('Updated ${updated.fullName} successfully!');
      } else {
        final newId = Repository.instance.generateNextMemberId();
        final newM = Member(
          id: newId,
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          dateOfBirth: '2000-01-01',
          gender: 'Male',
          bloodGroup: _bloodVal,
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          role: _roleVal,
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
        widget.onSaved('Added ${newM.fullName} successfully!');
      }
    } finally {
      if (mounted && _isSaving) setState(() => _isSaving = false);
    }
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
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            height: AppResponsive.bottomSheetHeight(context, fraction: 0.88),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              top: 16,
              left: 18,
              right: 18,
              bottom: MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit Member Details' : 'Add New Member',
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
                      _field(
                        'First Name *',
                        _fNameCtrl,
                        formatters: const [FirstLetterUpperCaseFormatter()],
                      ),
                      const SizedBox(height: 10),
                      _field(
                        'Middle Name',
                        _mNameCtrl,
                        formatters: const [FirstLetterUpperCaseFormatter()],
                      ),
                      const SizedBox(height: 10),
                      _field(
                        'Last Name *',
                        _lNameCtrl,
                        formatters: const [FirstLetterUpperCaseFormatter()],
                      ),
                      const SizedBox(height: 10),
                      _field(
                        'Phone Number',
                        _phoneCtrl,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 10),
                      _field(
                        'Email Address',
                        _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 10),
                      _field('Native Village', _nativeCtrl),
                      const SizedBox(height: 10),
                      _field('Occupation', _occCtrl),
                      const SizedBox(height: 10),
                      _field('Qualification', _qualCtrl),
                      const SizedBox(height: 12),
                      ResponsiveFormPair(
                        first: DropdownButtonFormField<String>(
                          value: _roleVal,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Member Role',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: roleOptions
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(r, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: isLockedRole
                              ? null
                              : (v) {
                                  if (v != null) setState(() => _roleVal = v);
                                },
                        ),
                        second: DropdownButtonFormField<String>(
                          value: _bloodVal,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Blood Group',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: _bloodGroups
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b,
                                  child: Text(b, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _bloodVal = v);
                          },
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenDark,
                  foregroundColor: AppTheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: _isSaving ? null : _submit,
                child: _isSaving
                    ? _inlineSpinner(Colors.white, size: 18)
                    : Text(
                        _isEditing ? 'Save Member Changes' : 'Add Member',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? formatters,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

// ============================================================================
// 2. ADMIN APPROVALS VIEW (Approve / Decline Pending Registrations)
// ============================================================================

class AdminApprovalsView extends StatefulWidget {
  const AdminApprovalsView({super.key});

  @override
  State<AdminApprovalsView> createState() => _AdminApprovalsViewState();
}

class _AdminApprovalsViewState extends State<AdminApprovalsView> {
  final Set<String> _verifyingIds = {};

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

  Future<void> _approveMember(Member m) async {
    setState(() => _verifyingIds.add(m.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Repository.instance.adminToggleMemberVerification(m.id, true);
      if (!mounted) return;
      showGlassAlertWithMessenger(
        messenger,
        '${m.fullName} verified and approved!',
      );
    } finally {
      if (mounted) setState(() => _verifyingIds.remove(m.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending =
        Repository.instance.allMembers.where((m) => !m.verified).toList();

    if (pending.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.done_all_rounded,
                  color: AppTheme.greenDark,
                  size: 40,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Approvals Queue Clear',
                style: GoogleFonts.dmSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'All registered members are currently verified.\nNew registrations will appear here for approval.',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        14,
        14,
        14,
        AppResponsive.scrollBottomPadding(context, extra: 24),
      ),
      itemCount: pending.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, index) {
        final m = pending[index];
        return InkWell(
          onTap: () => _showMemberFullDetailsDialog(
            context,
            m,
            showApprovalActions: true,
            onApprove: () => _approveMember(m),
            onDecline: () => _confirmAndDeleteMember(context, m, () {
              if (mounted) setState(() {});
            }),
          ),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.terracottaBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.terracottaLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'PENDING VERIFICATION',
                        style: GoogleFonts.dmSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.terracotta,
                        ),
                      ),
                    ),
                    Text(
                      'Tap for profile • Joined: ${m.joinedDate}',
                      style: GoogleFonts.dmSans(
                        fontSize: 10.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  m.fullName,
                  style: GoogleFonts.dmSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${m.phone} • Native: ${m.nativePlace} • ${m.occupation.isNotEmpty ? m.occupation : "Member"}',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                  ),
                ),
                Divider(color: AppTheme.line, height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.danger,
                          side: BorderSide(color: AppTheme.danger),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        onPressed: _verifyingIds.contains(m.id)
                            ? null
                            : () => _confirmAndDeleteMember(context, m, () {
                                  if (mounted) setState(() {});
                                }),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Decline Record',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.greenDark,
                          foregroundColor: AppTheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        icon: _verifyingIds.contains(m.id)
                            ? _inlineSpinner(Colors.white, size: 14)
                            : const Icon(Icons.check_circle_outline, size: 16),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _verifyingIds.contains(m.id)
                                ? 'Verifying...'
                                : 'Approve & Verify',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        onPressed: _verifyingIds.contains(m.id)
                            ? null
                            : () => _approveMember(m),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================================
// 3. ADMIN MANAGE NOTICES VIEW (Create, Edit, Delete Notices)
// ============================================================================

class AdminManageNoticesView extends StatefulWidget {
  const AdminManageNoticesView({super.key});

  @override
  State<AdminManageNoticesView> createState() => _AdminManageNoticesViewState();
}

class _AdminManageNoticesViewState extends State<AdminManageNoticesView> {
  final Set<String> _deletingIds = {};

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

  void _openNoticeModal({AnnouncementItem? editingNotice}) {
    showAdminNoticeEditorSheet(
      context,
      editingNotice: editingNotice,
      onSaved: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _confirmDeleteNotice(AnnouncementItem a) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.danger,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Delete Notice?',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${a.title}" from the Notice Board?',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              setState(() => _deletingIds.add(a.id));
              try {
                await Repository.instance.adminDeleteAnnouncement(a.id);
                if (mounted) showGlassAlert(context, 'Notice deleted.');
              } finally {
                if (mounted) setState(() => _deletingIds.remove(a.id));
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final announcements = List<AnnouncementItem>.from(
      Repository.instance.announcements,
    )..sort((a, b) {
        if (a.pinned == b.pinned) return 0;
        return a.pinned ? -1 : 1;
      });

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Manage Notices (${announcements.length})',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenDark,
                  foregroundColor: AppTheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  'New Notice',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                onPressed: () => _openNoticeModal(),
              ),
            ],
          ),
        ),
        Expanded(
          child: announcements.isEmpty
              ? Center(
                  child: Text(
                    'No notices found.',
                    style: GoogleFonts.dmSans(color: AppTheme.muted),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    14,
                    14,
                    AppResponsive.scrollBottomPadding(context, extra: 24),
                  ),
                  itemCount: announcements.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final a = announcements[index];
                    final isUrgent = a.priority.toLowerCase() == 'urgent';
                    final isImportant = a.priority.toLowerCase() == 'important';
                    return Material(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showNoticeDetailDialog(context, a),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isUrgent
                                          ? AppTheme.dangerLight
                                          : isImportant
                                              ? AppTheme.terracottaLight
                                              : AppTheme.greenLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      a.priority.toUpperCase(),
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: isUrgent
                                            ? AppTheme.danger
                                            : isImportant
                                                ? AppTheme.terracotta
                                                : AppTheme.greenDark,
                                      ),
                                    ),
                                  ),
                                  if (a.pinned) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.goldLight,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'PINNED',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.gold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                      color: AppTheme.blue,
                                    ),
                                    tooltip: 'Edit Notice',
                                    constraints: AppResponsive.accessibleIconConstraints,
                                    padding: const EdgeInsets.all(6),
                                    onPressed: () =>
                                        _openNoticeModal(editingNotice: a),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: _deletingIds.contains(a.id)
                                        ? _inlineSpinner(
                                            AppTheme.danger,
                                            size: 14,
                                          )
                                        : Icon(
                                            Icons.delete_outline,
                                            size: 16,
                                            color: AppTheme.danger,
                                          ),
                                    tooltip: 'Delete Notice',
                                    constraints: AppResponsive.accessibleIconConstraints,
                                    padding: const EdgeInsets.all(6),
                                    onPressed: _deletingIds.contains(a.id)
                                        ? null
                                        : () => _confirmDeleteNotice(a),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            a.title,
                            style: GoogleFonts.dmSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.description,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              height: 1.45,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Published by ${a.publishedBy} • ${a.publishedDate}',
                            style: GoogleFonts.dmSans(
                              fontSize: 10.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ==========================================================
// ADMIN MANAGEMENT PAGE 5: MANAGE TRUSTEES (Add / Edit / Remove)
// ==========================================================
class AdminManageTrusteesView extends StatefulWidget {
  const AdminManageTrusteesView({super.key});

  @override
  State<AdminManageTrusteesView> createState() =>
      _AdminManageTrusteesViewState();
}

class _AdminManageTrusteesViewState extends State<AdminManageTrusteesView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  final Set<String> _removingIds = {};

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _removeTrustee(TrusteeMember t) async {
    final confirmed = await confirmRemoveTrusteeDialog(context, t);
    if (!confirmed || !mounted) return;
    final rid = t.resolvedId;
    setState(() => _removingIds.add(rid));
    try {
      await Repository.instance.adminRemoveTrustee(t);
      if (mounted) {
        showGlassAlert(context, '${t.name} removed from Trustees.');
      }
    } finally {
      if (mounted) setState(() => _removingIds.remove(rid));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isUserAdmin) {
      return const Center(child: Text('Admin Access Required'));
    }

    final all = Repository.instance.trustees;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where(
              (t) =>
                  t.name.toLowerCase().contains(q) ||
                  t.designation.toLowerCase().contains(q),
            )
            .toList();

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manage Trustees (${all.length})',
                        style: GoogleFonts.dmSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        'Add with photo, edit designations, or remove Trustees.',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => showTrusteeFormDialog(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                    label: const Text('Add Trustee'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search trustees by name or designation...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
                style: GoogleFonts.dmSans(fontSize: 13),
                onChanged: (v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    q.isEmpty
                        ? 'No trustees recorded yet.'
                        : 'No trustees match "$q".',
                    style: GoogleFonts.dmSans(color: AppTheme.muted),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    AppResponsive.scrollBottomPadding(context, extra: 24),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final t = filtered[index];
                    final rid = t.resolvedId;
                    final isRemoving = _removingIds.contains(rid);
                    final designation = t.designation.trim().isNotEmpty
                        ? t.designation.trim()
                        : 'Trustee';

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          TrusteePhotoAvatar(
                            photo: t.photo,
                            name: t.name,
                            width: 60,
                            height: 60,
                            borderRadius: 10,
                            fallbackBgColor: AppTheme.goldLight,
                            fallbackTextColor: AppTheme.gold,
                            circleFallback: false,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t.name,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  designation,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.greenDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Trustee',
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppTheme.blue,
                            ),
                            onPressed: isRemoving
                                ? null
                                : () =>
                                    showTrusteeFormDialog(context, editing: t),
                          ),
                          IconButton(
                            tooltip: 'Remove Trustee',
                            icon: isRemoving
                                ? _inlineSpinner(AppTheme.danger, size: 15)
                                : Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppTheme.danger,
                                  ),
                            onPressed:
                                isRemoving ? null : () => _removeTrustee(t),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ==========================================================
// ADMIN MANAGEMENT PAGE 6: MANAGE JOB PORTAL (Full CRUD)
// ==========================================================
class AdminManageJobsView extends StatefulWidget {
  const AdminManageJobsView({super.key});

  @override
  State<AdminManageJobsView> createState() => _AdminManageJobsViewState();
}

class _AdminManageJobsViewState extends State<AdminManageJobsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  final Set<String> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _confirmDeleteJob(JobProfile j) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        title: const Text('Delete Job Profile?'),
        content: Text(
          'Permanently remove "${j.name} - ${j.position}" from the Job Portal?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingIds.add(j.id));
    try {
      await Repository.instance.deleteJobProfile(j.id);
      if (mounted) showGlassAlert(context, 'Job profile deleted.');
    } finally {
      if (mounted) setState(() => _deletingIds.remove(j.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isUserAdmin) {
      return const Center(child: Text('Admin Access Required'));
    }

    final all = Repository.instance.jobs;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where(
              (j) =>
                  j.name.toLowerCase().contains(q) ||
                  j.position.toLowerCase().contains(q) ||
                  j.company.toLowerCase().contains(q) ||
                  j.location.toLowerCase().contains(q),
            )
            .toList();

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manage Job Portal (${all.length})',
                        style: GoogleFonts.dmSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        'Add, update, or remove candidate profiles in the Job Portal.',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => showAdminJobFormDialog(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Job'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by candidate, role, company, or location...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
                style: GoogleFonts.dmSans(fontSize: 13),
                onChanged: (v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    q.isEmpty
                        ? 'No job portal profiles recorded yet.'
                        : 'No job profiles match "$q".',
                    style: GoogleFonts.dmSans(color: AppTheme.muted),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    AppResponsive.scrollBottomPadding(context, extra: 24),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final j = filtered[index];
                    final isDeleting = _deletingIds.contains(j.id);
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.blueLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.work_outline,
                              color: AppTheme.blue,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  j.name,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                Text(
                                  '${j.position} • ${j.company}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11.5,
                                    color: AppTheme.greenDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  [
                                    if (j.qualification.isNotEmpty) j.qualification,
                                    if (j.experience.isNotEmpty) j.experience,
                                    if (j.location.isNotEmpty) j.location,
                                    if (j.phone.isNotEmpty) j.phone,
                                  ].join(' • '),
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Job Profile',
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppTheme.blue,
                            ),
                            onPressed: isDeleting
                                ? null
                                : () => showAdminJobFormDialog(
                                      context,
                                      editing: j,
                                    ),
                          ),
                          IconButton(
                            tooltip: 'Delete Job Profile',
                            icon: isDeleting
                                ? _inlineSpinner(AppTheme.danger, size: 15)
                                : Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppTheme.danger,
                                  ),
                            onPressed:
                                isDeleting ? null : () => _confirmDeleteJob(j),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ==========================================================
// ADMIN MANAGEMENT PAGE 7: MANAGE MATRIMONIAL PROFILES (Full CRUD)
// ==========================================================
class AdminManageMatrimonialView extends StatefulWidget {
  const AdminManageMatrimonialView({super.key});

  @override
  State<AdminManageMatrimonialView> createState() =>
      _AdminManageMatrimonialViewState();
}

class _AdminManageMatrimonialViewState
    extends State<AdminManageMatrimonialView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _genderFilter = 'All';
  final Set<String> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _confirmDeleteBiodata(MatrimonialProfile m) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        title: const Text('Delete Matrimonial Biodata?'),
        content: Text(
          'Permanently remove "${m.name}" from the Matrimonial register?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingIds.add(m.id));
    try {
      await Repository.instance.deleteMatrimonialProfile(m.id);
      if (mounted) showGlassAlert(context, 'Matrimonial profile deleted.');
    } finally {
      if (mounted) setState(() => _deletingIds.remove(m.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isUserAdmin) {
      return const Center(child: Text('Admin Access Required'));
    }

    final all = Repository.instance.matrimonialProfiles;
    final q = _query.trim().toLowerCase();
    final filtered = all.where((m) {
      if (_genderFilter != 'All' && m.gender != _genderFilter) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.occupation.toLowerCase().contains(q) ||
          m.qualification.toLowerCase().contains(q) ||
          m.nativePlace.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manage Matrimonial (${all.length})',
                        style: GoogleFonts.dmSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        'Add, edit, or remove community matrimonial biodata.',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => showAdminMatrimonialFormDialog(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Biodata'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by name, occupation, or native village...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
                style: GoogleFonts.dmSans(fontSize: 13),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final g in ['All', 'Male', 'Female'])
                    ChoiceChip(
                      label: Text(g),
                      selected: _genderFilter == g,
                      onSelected: (_) => setState(() => _genderFilter = g),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    q.isEmpty
                        ? 'No matrimonial profiles recorded yet.'
                        : 'No biodata match "$q".',
                    style: GoogleFonts.dmSans(color: AppTheme.muted),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    AppResponsive.scrollBottomPadding(context, extra: 24),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final m = filtered[index];
                    final isDeleting = _deletingIds.contains(m.id);
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.terracottaLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              m.gender == 'Male' ? Icons.face : Icons.face_3,
                              color: AppTheme.terracotta,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                Text(
                                  '${m.gender} • ${m.qualification} • ${m.occupation}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11.5,
                                    color: AppTheme.greenDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Native: ${m.nativePlace} • Height: ${m.height}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Biodata',
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppTheme.blue,
                            ),
                            onPressed: isDeleting
                                ? null
                                : () => showAdminMatrimonialFormDialog(
                                      context,
                                      editing: m,
                                    ),
                          ),
                          IconButton(
                            tooltip: 'Delete Biodata',
                            icon: isDeleting
                                ? _inlineSpinner(AppTheme.danger, size: 15)
                                : Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppTheme.danger,
                                  ),
                            onPressed: isDeleting
                                ? null
                                : () => _confirmDeleteBiodata(m),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ==========================================================
// ADMIN MANAGEMENT PAGE 8: MANAGE BUSINESSES (Full CRUD + Search)
// ==========================================================
class AdminManageBusinessesView extends StatefulWidget {
  const AdminManageBusinessesView({super.key});

  @override
  State<AdminManageBusinessesView> createState() =>
      _AdminManageBusinessesViewState();
}

class _AdminManageBusinessesViewState extends State<AdminManageBusinessesView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  final Set<String> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _confirmDeleteBusiness(BusinessItem b) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        title: const Text('Delete Business Listing?'),
        content: Text(
          'Permanently remove "${b.name}" (${b.holderName}) from the Business Directory?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingIds.add(b.id));
    try {
      await Repository.instance.deleteBusiness(b.id);
      if (mounted) {
        showGlassAlert(context, 'Business listing deleted.');
      }
    } finally {
      if (mounted) setState(() => _deletingIds.remove(b.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = Repository.instance.businesses;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all.where((b) {
            return b.name.toLowerCase().contains(q) ||
                b.holderName.toLowerCase().contains(q) ||
                b.category.toLowerCase().contains(q) ||
                b.city.toLowerCase().contains(q);
          }).toList();

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MANAGE BUSINESSES (${all.length})',
                        style: GoogleFonts.dmSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppTheme.greenDark,
                        ),
                      ),
                      Text(
                        'Search by business name, owner name, or business type.',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    icon: const Icon(Icons.add_business_outlined, size: 15),
                    label: Text(
                      'Add Business',
                      style: GoogleFonts.dmSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => showAdminBusinessFormDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                style: GoogleFonts.dmSans(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search business name, owner name, or type...',
                  hintStyle:
                      GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
                  prefixIcon:
                      Icon(Icons.search, size: 18, color: AppTheme.muted),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppTheme.paper,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: AppTheme.line),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No businesses match your search.',
                    style: GoogleFonts.dmSans(color: AppTheme.muted),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    12,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 30),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final b = filtered[index];
                    final isDeleting = _deletingIds.contains(b.id);
                    return Material(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showAdminBusinessDetailSandbox(
                          context,
                          b,
                          onEdit: () =>
                              showAdminBusinessFormDialog(context, editing: b),
                          onDelete: () => _confirmDeleteBusiness(b),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppTheme.greenLight,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.storefront_outlined,
                                  color: AppTheme.greenDark,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.name,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    Text(
                                      'Owner: ${b.holderName} • ${b.category}',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11.5,
                                        color: AppTheme.greenDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      [
                                        if (b.city.isNotEmpty) b.city,
                                        if (b.phone.isNotEmpty) b.phone,
                                      ].join(' • '),
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit Business',
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.blue,
                                ),
                                onPressed: isDeleting
                                    ? null
                                    : () => showAdminBusinessFormDialog(
                                          context,
                                          editing: b,
                                        ),
                              ),
                              IconButton(
                                tooltip: 'Delete Business',
                                icon: isDeleting
                                    ? _inlineSpinner(AppTheme.danger, size: 15)
                                    : Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: AppTheme.danger,
                                      ),
                                onPressed: isDeleting
                                    ? null
                                    : () => _confirmDeleteBusiness(b),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}