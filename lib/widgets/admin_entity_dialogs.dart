import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/dashboard_models.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/launch_utils.dart';
import '../utils/responsive.dart';
import '../utils/text_formatters.dart';
import 'glass_toast.dart';
import 'profile_photo_picker_dialog.dart';
import 'trustee_photo_avatar.dart';

/// Opens the add/edit dialog for a [TrusteeMember] (Photo, Name, Designation)
/// and persists via [Repository.adminAddOrUpdateTrustee].
Future<void> showTrusteeFormDialog(
  BuildContext context, {
  TrusteeMember? editing,
}) async {
  final saved = await showDialog<TrusteeMember>(
    context: context,
    builder: (ctx) => TrusteeFormDialog(editing: editing),
  );
  if (saved == null || !context.mounted) return;
  showGlassAlert(
    context,
    editing != null
        ? '${saved.name} updated.'
        : '${saved.name} added to Board of Trustees.',
  );
}

/// Asks confirmation before removing [trustee] from Board of Trustees.
Future<bool> confirmRemoveTrusteeDialog(
  BuildContext context,
  TrusteeMember trustee,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.paper,
      title: Text(
        'Remove Trustee?',
        style: GoogleFonts.dmSans(
          fontWeight: FontWeight.w800,
          fontSize: 22,
        ),
      ),
      content: Text(
        trustee.memberId.isNotEmpty
            ? 'Remove "${trustee.name}" from the Board of Trustees? If they are a linked Samaj member, their role will be reverted to Member and synced live.'
            : 'Remove "${trustee.name}" from the Board of Trustees? This will sync across all devices.',
        style: GoogleFonts.dmSans(fontSize: 13.5, color: AppTheme.ink),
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
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class TrusteeFormDialog extends StatefulWidget {
  final TrusteeMember? editing;

  const TrusteeFormDialog({super.key, this.editing});

  @override
  State<TrusteeFormDialog> createState() => _TrusteeFormDialogState();
}

class _TrusteeFormDialogState extends State<TrusteeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _designationCtrl;
  late final TextEditingController _photoCtrl;
  String _selectedMemberId = '';
  String _selectedPhone = '';
  bool _isSaving = false;
  bool _isPickingPhoto = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    final initialDesignation = (e?.designation ?? '').trim();
    _designationCtrl = TextEditingController(
      text: initialDesignation.isNotEmpty ? initialDesignation : 'Trustee',
    );
    _photoCtrl = TextEditingController(text: e?.photo ?? '');
    _selectedMemberId = e?.memberId ?? '';
    _selectedPhone = e?.phone ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _designationCtrl.dispose();
    _photoCtrl.dispose();
    super.dispose();
  }

  String _normName(String v) =>
      v.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String _phoneTail10(String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
  }

  TrusteeMember? _findDuplicateTrustee({
    String? memberId,
    String? phone,
    required String name,
  }) {
    final editingRid = widget.editing?.resolvedId;
    final mid = (memberId ?? '').trim();
    final tail = _phoneTail10(phone ?? '');
    final nName = _normName(name);

    for (final t in Repository.instance.trustees) {
      if (editingRid != null && t.resolvedId == editingRid) continue;
      if (mid.isNotEmpty && t.memberId.trim() == mid) return t;
      if (tail.length == 10 && _phoneTail10(t.phone) == tail) return t;
      if (nName.isNotEmpty && _normName(t.name) == nName) return t;
    }
    return null;
  }

  Future<void> _pickPhotoFromGallery() async {
    if (_isPickingPhoto) return;
    setState(() => _isPickingPhoto = true);
    try {
      final previewName =
          _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Trustee';
      final nextPhoto = await pickAndAdjustProfilePhoto(
        context,
        currentPhoto: _photoCtrl.text,
        name: previewName,
        title: 'Edit Trustee Photo',
        isSquare: true,
      );
      if (!mounted || nextPhoto == null) return;
      setState(() => _photoCtrl.text = nextPhoto);
      showGlassAlert(
        context,
        nextPhoto.isEmpty ? 'Trustee photo cleared.' : 'Trustee photo updated.',
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingPhoto = false);
      }
    }
  }

  Future<void> _pickFromMembersList() async {
    final members = Repository.instance.allMembers;
    if (members.isEmpty) {
      showGlassAlert(context, 'No members available to select.', isError: true);
      return;
    }
    String query = '';
    final picked = await showDialog<dynamic>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) {
          final filtered = members.where((m) => m.matchesSearch(query)).toList();
          return AlertDialog(
            backgroundColor: AppTheme.surfaceWhite,
            insetPadding: AppResponsive.dialogInsetPadding(ctx),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              'Select Member as Trustee',
              style: GoogleFonts.dmSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            content: SizedBox(
              width: AppResponsive.dialogContentWidth(ctx, maxWidth: 420),
              height: 360,
              child: Column(
                children: [
                  TextField(
                    decoration: _fieldDecoration(
                      'Search member (first, middle, last name or ID)',
                    ),
                    onChanged: (v) => setPickerState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = filtered[i];
                        final dup = _findDuplicateTrustee(
                          memberId: m.id,
                          phone: m.phone,
                          name: m.fullName,
                        );
                        final isAlready = dup != null;
                        return ListTile(
                          dense: true,
                          leading: TrusteePhotoAvatar(
                            photo: m.avatar,
                            name: m.fullName,
                            width: 38,
                            height: 38,
                            borderRadius: 8,
                            fallbackBgColor: AppTheme.blueTint,
                            fallbackTextColor: AppTheme.royalBlue,
                            circleFallback: false,
                          ),
                          title: Text(
                            m.fullName,
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: isAlready ? AppTheme.muted : AppTheme.ink,
                            ),
                          ),
                          subtitle: Text(
                            isAlready
                                ? 'Already in Trustees (${dup.designation})'
                                : '${m.id} • ${m.phone}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color:
                                  isAlready ? AppTheme.danger : AppTheme.muted,
                              fontWeight:
                                  isAlready ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            if (isAlready) {
                              showGlassAlert(
                                ctx,
                                '${m.fullName} is already in the Board of Trustees. Duplicate entry is not allowed.',
                                isError: true,
                              );
                              return;
                            }
                            Navigator.of(ctx).pop(m);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedMemberId = picked.id;
      _selectedPhone = picked.phone;
      _nameCtrl.text = picked.fullName;
      if (_photoCtrl.text.trim().isEmpty && picked.avatar.trim().isNotEmpty) {
        _photoCtrl.text = picked.avatar;
      }
    });
  }

  InputDecoration _fieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: AppTheme.surfaceWhite,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppTheme.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppTheme.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppTheme.greenDark, width: 1.5),
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    final duplicate = _findDuplicateTrustee(
      memberId: _selectedMemberId,
      phone: _selectedPhone,
      name: _nameCtrl.text,
    );
    if (duplicate != null) {
      showGlassAlert(
        context,
        '"${duplicate.name}" is already listed in Trustees (${duplicate.designation}). Duplicate entries are not allowed.',
        isError: true,
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final editing = widget.editing;
      final designationText = _designationCtrl.text.trim();
      final candidate = TrusteeMember(
        id: editing?.id ?? '',
        memberId:
            _selectedMemberId.isNotEmpty ? _selectedMemberId : (editing?.memberId ?? ''),
        name: _nameCtrl.text.trim(),
        designation: designationText.isNotEmpty ? designationText : 'Trustee',
        appointed: editing?.appointed ?? '',
        photo: _photoCtrl.text.trim(),
        phone: _selectedPhone.isNotEmpty ? _selectedPhone : (editing?.phone ?? ''),
        email: editing?.email ?? '',
        address: editing?.address ?? '',
        bio: editing?.bio ?? '',
      );
      final saved = await Repository.instance.adminAddOrUpdateTrustee(candidate);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    final previewName =
        _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Trustee';

    return AlertDialog(
      backgroundColor: AppTheme.paper,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      title: Text(
        isEdit ? 'Edit Trustee' : 'Add New Trustee',
        style: GoogleFonts.dmSans(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppTheme.ink,
        ),
      ),
      content: SizedBox(
        width: AppResponsive.dialogContentWidth(context, maxWidth: 440),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Row(
                    children: [
                      TrusteePhotoAvatar(
                        photo: _photoCtrl.text,
                        name: previewName,
                        width: 76,
                        height: 76,
                        borderRadius: 10,
                        fallbackBgColor: AppTheme.goldLight,
                        fallbackTextColor: AppTheme.gold,
                        circleFallback: false,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Trustee Photo',
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Upload from gallery or enter an image URL below.',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppTheme.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _isPickingPhoto
                                      ? null
                                      : _pickPhotoFromGallery,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.greenDark,
                                    side: BorderSide(
                                      color: AppTheme.greenDark,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                  ),
                                  icon: _isPickingPhoto
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.photo_library_outlined,
                                          size: 16,
                                        ),
                                  label: Text(
                                    _isPickingPhoto ? 'Picking...' : 'Pick Photo',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (_photoCtrl.text.trim().isNotEmpty)
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _photoCtrl.clear()),
                                    child: Text(
                                      'Clear Photo',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11.5,
                                        color: AppTheme.danger,
                                        fontWeight: FontWeight.w600,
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
                ),
                const SizedBox(height: 10),
                if (!isEdit) ...[
                  OutlinedButton.icon(
                    onPressed: _pickFromMembersList,
                    icon: const Icon(Icons.person_search_outlined, size: 17),
                    label: const Text('Pick from Members List'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.royalBlue,
                      side: BorderSide(color: AppTheme.line),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _photoCtrl,
                  decoration: _fieldDecoration(
                    'Photo URL / Asset / Base64 (optional)',
                    hint: 'https://example.com/photo.jpg',
                  ),
                  style: GoogleFonts.dmSans(fontSize: 12.5),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: _fieldDecoration(
                    'Full Name *',
                    hint: 'e.g. Shri Rameshbhai K. Patel',
                  ),
                  textCapitalization: TextCapitalization.words,
                  style: GoogleFonts.dmSans(fontSize: 13),
                  onChanged: (_) => setState(() {}),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter full name' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _designationCtrl,
                  decoration: _fieldDecoration(
                    'Designation',
                    hint: 'Trustee',
                  ),
                  textCapitalization: TextCapitalization.words,
                  style: GoogleFonts.dmSans(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.greenDark,
            foregroundColor: AppTheme.onPrimary,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Text(isEdit ? 'Save Changes' : 'Add Trustee'),
        ),
      ],
    );
  }
}

/// Opens the add/edit dialog for a [JobProfile] and saves via [Repository].
Future<void> showAdminJobFormDialog(
  BuildContext context, {
  JobProfile? editing,
}) async {
  final isEdit = await showDialog<bool>(
    context: context,
    builder: (ctx) => _AdminJobFormDialog(editing: editing),
  );
  if (isEdit == null || !context.mounted) return;
  showGlassAlert(
    context,
    isEdit ? 'Job profile updated.' : 'Job profile added.',
  );
}

class _AdminJobFormDialog extends StatefulWidget {
  final JobProfile? editing;
  const _AdminJobFormDialog({this.editing});

  @override
  State<_AdminJobFormDialog> createState() => _AdminJobFormDialogState();
}

class _AdminJobFormDialogState extends State<_AdminJobFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _posCtrl;
  late final TextEditingController _compCtrl;
  late final TextEditingController _qualCtrl;
  late final TextEditingController _expCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _skillsCtrl;
  late final TextEditingController _salCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _posCtrl = TextEditingController(text: e?.position ?? '');
    _compCtrl = TextEditingController(text: e?.company ?? '');
    _qualCtrl = TextEditingController(text: e?.qualification ?? '');
    _expCtrl = TextEditingController(text: e?.experience ?? '');
    _locCtrl = TextEditingController(text: e?.location ?? 'Vapi');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _skillsCtrl = TextEditingController(text: e?.skills.join(', ') ?? '');
    _salCtrl = TextEditingController(text: e != null ? '${e.salary}' : '600000');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _posCtrl.dispose();
    _compCtrl.dispose();
    _qualCtrl.dispose();
    _expCtrl.dispose();
    _locCtrl.dispose();
    _phoneCtrl.dispose();
    _skillsCtrl.dispose();
    _salCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving ||
        _nameCtrl.text.trim().isEmpty ||
        _posCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final editing = widget.editing;
      final isEdit = editing != null;
      final item = JobProfile(
        id: editing?.id ?? 'JOB-${DateTime.now().millisecondsSinceEpoch}',
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        email: editing?.email ?? '',
        qualification: _qualCtrl.text.trim(),
        occupation: _posCtrl.text.trim(),
        skills: _skillsCtrl.text
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        experience: _expCtrl.text.trim(),
        company: _compCtrl.text.trim(),
        position: _posCtrl.text.trim(),
        location: _locCtrl.text.trim(),
        salary: int.tryParse(_salCtrl.text.trim()) ?? 0,
        ownerMemberId: editing?.ownerMemberId ?? Repository.instance.activeActorId,
      );
      if (isEdit) {
        await Repository.instance.updateJobProfile(item);
      } else {
        await Repository.instance.addJobProfile(item);
      }
      if (!mounted) return;
      Navigator.of(context).pop(isEdit);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      title: Text(
        isEdit ? 'Edit Job Profile' : 'Add Job Profile',
        style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      content: SizedBox(
        width: AppResponsive.dialogContentWidth(context, maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Candidate Name *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _posCtrl, decoration: const InputDecoration(labelText: 'Position / Role *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _compCtrl, decoration: const InputDecoration(labelText: 'Company', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _qualCtrl, decoration: const InputDecoration(labelText: 'Qualification', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _expCtrl, decoration: const InputDecoration(labelText: 'Experience', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _locCtrl, decoration: const InputDecoration(labelText: 'Location', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _skillsCtrl, decoration: const InputDecoration(labelText: 'Skills (comma separated)', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _salCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Annual Salary (INR)', isDense: true, border: OutlineInputBorder())),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEdit ? 'Save Changes' : 'Add Job Profile'),
        ),
      ],
    );
  }
}

/// Opens the add/edit dialog for a [MatrimonialProfile] and saves via [Repository].
Future<void> showAdminMatrimonialFormDialog(
  BuildContext context, {
  MatrimonialProfile? editing,
}) async {
  final isEdit = await showDialog<bool>(
    context: context,
    builder: (ctx) => _AdminMatrimonialFormDialog(editing: editing),
  );
  if (isEdit == null || !context.mounted) return;
  showGlassAlert(
    context,
    isEdit ? 'Biodata updated.' : 'Biodata added.',
  );
}

class _AdminMatrimonialFormDialog extends StatefulWidget {
  final MatrimonialProfile? editing;
  const _AdminMatrimonialFormDialog({this.editing});

  @override
  State<_AdminMatrimonialFormDialog> createState() =>
      _AdminMatrimonialFormDialogState();
}

class _AdminMatrimonialFormDialogState
    extends State<_AdminMatrimonialFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _qualCtrl;
  late final TextEditingController _occCtrl;
  late final TextEditingController _compCtrl;
  late final TextEditingController _nativeCtrl;
  late final TextEditingController _notesCtrl;
  late String _gender;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _dobCtrl = TextEditingController(text: formatDisplayDob(e?.dob ?? ''));
    _heightCtrl = TextEditingController(text: e?.height ?? '5 ft 8 in');
    _qualCtrl = TextEditingController(text: e?.qualification ?? '');
    _occCtrl = TextEditingController(text: e?.occupation ?? '');
    _compCtrl = TextEditingController(text: e?.company ?? '');
    _nativeCtrl = TextEditingController(text: e?.nativePlace ?? '');
    _notesCtrl = TextEditingController(text: e?.prefNotes ?? '');
    _gender = e?.gender == 'Female' ? 'Female' : 'Male';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _dobCtrl.dispose();
    _heightCtrl.dispose();
    _qualCtrl.dispose();
    _occCtrl.dispose();
    _compCtrl.dispose();
    _nativeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || _nameCtrl.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    try {
      final editing = widget.editing;
      final isEdit = editing != null;
      final item = MatrimonialProfile(
        id: editing?.id ?? 'MAT-${DateTime.now().millisecondsSinceEpoch}',
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        gender: _gender,
        dob: _dobCtrl.text.trim(),
        height: _heightCtrl.text.trim(),
        qualification: _qualCtrl.text.trim(),
        occupation: _occCtrl.text.trim(),
        company: _compCtrl.text.trim(),
        nativePlace: _nativeCtrl.text.trim(),
        prefNotes: _notesCtrl.text.trim(),
        ownerMemberId: editing?.ownerMemberId ?? Repository.instance.activeActorId,
      );
      if (isEdit) {
        await Repository.instance.updateMatrimonialProfile(item);
      } else {
        await Repository.instance.addMatrimonialProfile(item);
      }
      if (!mounted) return;
      Navigator.of(context).pop(isEdit);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      title: Text(
        isEdit ? 'Edit Matrimonial Biodata' : 'Add Matrimonial Biodata',
        style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      content: SizedBox(
        width: AppResponsive.dialogContentWidth(context, maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Candidate Name *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _gender,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Gender', isDense: true, border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _gender = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dobCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: const [DobInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Date of Birth (DD-MM-YYYY)',
                  hintText: 'DD-MM-YYYY',
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    tooltip: 'Pick Date of Birth',
                    onPressed: () async {
                      await showDobCalendarPicker(context, _dobCtrl);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(controller: _heightCtrl, decoration: const InputDecoration(labelText: 'Height', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _qualCtrl, decoration: const InputDecoration(labelText: 'Qualification *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _occCtrl, decoration: const InputDecoration(labelText: 'Occupation *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _compCtrl, decoration: const InputDecoration(labelText: 'Company / Business', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _nativeCtrl, decoration: const InputDecoration(labelText: 'Native Village *', isDense: true, border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: _notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Partner Preference / Notes', isDense: true, border: OutlineInputBorder())),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEdit ? 'Save Changes' : 'Add Biodata'),
        ),
      ],
    );
  }
}

/// Shared Business Add / Edit dialog for Admins and Chief Admins.
Future<void> showAdminBusinessFormDialog(
  BuildContext context, {
  BusinessItem? editing,
  VoidCallback? onSaved,
}) async {
  final isEdit = editing != null;
  final nameCtrl = TextEditingController(text: editing?.name ?? '');
  final holderCtrl = TextEditingController(text: editing?.holderName ?? '');
  final phoneCtrl = TextEditingController(text: editing?.phone ?? '');
  final emailCtrl = TextEditingController(text: editing?.email ?? '');
  final addrCtrl = TextEditingController(text: editing?.address ?? '');
  final cityCtrl = TextEditingController(text: editing?.city ?? 'Vapi');
  const categories = [
    'Textile',
    'IT & Software',
    'Manufacturing',
    'Food & Restaurant',
    'Real Estate',
    'Agriculture',
    'Retail & Trading',
    'Healthcare',
    'Education',
    'Other',
  ];
  String cat = categories.contains(editing?.category)
      ? editing!.category
      : 'Textile';

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          isEdit ? 'Edit Business Listing' : 'Add Business Listing',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: SizedBox(
          width: AppResponsive.dialogContentWidth(ctx, maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Business Name *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: holderCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Owner / Proprietor Name *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: cat,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Business Type / Category',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => cat = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'City',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.greenDark,
              foregroundColor: AppTheme.onPrimary,
            ),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty ||
                  holderCtrl.text.trim().isEmpty) {
                return;
              }
              final item = BusinessItem(
                id: editing?.id ??
                    'BIZ-${DateTime.now().millisecondsSinceEpoch}',
                name: nameCtrl.text.trim(),
                holderName: holderCtrl.text.trim(),
                category: cat,
                phone: phoneCtrl.text.trim(),
                email: emailCtrl.text.trim(),
                address: addrCtrl.text.trim(),
                city: cityCtrl.text.trim(),
                district: editing?.district ?? 'Valsad',
                pincode: editing?.pincode ?? '396191',
                ownerMemberId: editing?.ownerMemberId ??
                    Repository.instance.activeActorId,
              );
              if (isEdit) {
                await Repository.instance.updateBusiness(item);
              } else {
                await Repository.instance.addBusiness(item);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              onSaved?.call();
              if (context.mounted) {
                showGlassAlert(
                  context,
                  isEdit ? 'Business updated.' : 'Business added.',
                );
              }
            },
            child: Text(isEdit ? 'Save Changes' : 'Add Business'),
          ),
        ],
      ),
    ),
  );
}

Widget _ecoDetailRow(String label, String value, {VoidCallback? onTap}) {
  final text = value.trim().isNotEmpty ? value.trim() : 'Not provided';
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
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

/// Responsive Business Detail Sandbox (tap blank space or Close/Back to exit).
Future<void> showAdminBusinessDetailSandbox(
  BuildContext context,
  BusinessItem b, {
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.greenLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.storefront_outlined,
                color: AppTheme.greenDark, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.name,
                  style: GoogleFonts.dmSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                Text(
                  b.category,
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.greenDark,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 20, color: AppTheme.muted),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 460),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ecoDetailRow('Owner', b.holderName),
              _ecoDetailRow('Business Type', b.category),
              _ecoDetailRow('Phone', b.phone,
                  onTap: b.phone.isNotEmpty
                      ? () => launchPhoneCall(ctx, b.phone)
                      : null),
              _ecoDetailRow('Email', b.email,
                  onTap: b.email.isNotEmpty
                      ? () => launchEmailCompose(ctx, b.email)
                      : null),
              _ecoDetailRow('Address', b.address),
              _ecoDetailRow('City', b.city),
              _ecoDetailRow('District', b.district),
              _ecoDetailRow('Pincode', b.pincode),
            ],
          ),
        ),
      ),
      actions: [
        if (onDelete != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Delete'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onDelete();
            },
          ),
        if (onEdit != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onEdit();
            },
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Responsive Job Profile Detail Sandbox.
Future<void> showAdminJobDetailSandbox(
  BuildContext context,
  JobProfile j, {
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.blueLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.work_outline, color: AppTheme.blue, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  j.name,
                  style: GoogleFonts.dmSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                Text(
                  '${j.position} • ${j.company}',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.greenDark,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 20, color: AppTheme.muted),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 460),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ecoDetailRow('Position', j.position),
              _ecoDetailRow('Company', j.company),
              _ecoDetailRow('Qualification', j.qualification),
              _ecoDetailRow('Experience', j.experience),
              _ecoDetailRow('Location', j.location),
              _ecoDetailRow('Phone', j.phone,
                  onTap: j.phone.isNotEmpty
                      ? () => launchPhoneCall(ctx, j.phone)
                      : null),
              _ecoDetailRow('Email', j.email,
                  onTap: j.email.isNotEmpty
                      ? () => launchEmailCompose(ctx, j.email)
                      : null),
            ],
          ),
        ),
      ),
      actions: [
        if (onDelete != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Delete'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onDelete();
            },
          ),
        if (onEdit != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onEdit();
            },
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Responsive Matrimonial Biodata Detail Sandbox.
Future<void> showAdminMatrimonialDetailSandbox(
  BuildContext context,
  MatrimonialProfile m, {
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          ProfileAvatar(
            photo: m.photo,
            name: m.name,
            radius: 22,
            fallbackBgColor: AppTheme.terracottaLight,
            fallbackTextColor: AppTheme.terracotta,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  style: GoogleFonts.dmSans(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                Text(
                  '${m.gender} • ${m.height.isNotEmpty ? m.height : "Height N/A"} • ${m.bloodGroup.isNotEmpty ? "Blood: ${m.bloodGroup}" : ""}',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.greenDark,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 20, color: AppTheme.muted),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 460),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ecoDetailRow('Date of Birth', formatDisplayDob(m.dob)),
              _ecoDetailRow('Gender', m.gender),
              _ecoDetailRow('Height', m.height),
              _ecoDetailRow('Blood Group', m.bloodGroup),
              _ecoDetailRow('Qualification', m.qualification),
              _ecoDetailRow('Occupation', m.occupation),
              _ecoDetailRow('Company', m.company),
              _ecoDetailRow('Native Village', m.nativePlace),
              _ecoDetailRow('Father', m.fatherDetails),
              _ecoDetailRow('Mother', m.motherDetails),
              _ecoDetailRow('Family Address', m.familyAddress),
              _ecoDetailRow('Preferences', m.prefNotes),
            ],
          ),
        ),
      ),
      actions: [
        if (onDelete != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Delete'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onDelete();
            },
          ),
        if (onEdit != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onEdit();
            },
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}