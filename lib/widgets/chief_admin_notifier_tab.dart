import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/repository.dart';
import '../services/sheet_api_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'glass_card.dart';
import 'glass_toast.dart';

/// Chief Admin-only custom notification composer and repeatable template manager.
class ChiefAdminNotifierTab extends StatefulWidget {
  const ChiefAdminNotifierTab({super.key});

  @override
  State<ChiefAdminNotifierTab> createState() => _ChiefAdminNotifierTabState();
}

class _ChiefAdminNotifierTabState extends State<ChiefAdminNotifierTab> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

  String _targetRole = 'all';
  String? _editingId;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _sendingId;
  List<Map<String, dynamic>> _templates = <Map<String, dynamic>>[];

  static const Map<String, String> _audienceLabels = <String, String>{
    'all': 'All Members',
    'member': 'Members Only',
    'committee': 'Committee Members',
    'admin_only': 'Admins Only',
  };

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  String get _actorId => Repository.instance.activeActorId;

  Future<void> _loadTemplates() async {
    if (!Repository.instance.isChiefAdmin) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    final rows = await SheetApiService.instance.getCustomNotifications(
      actorId: _actorId,
    );
    if (!mounted) return;
    setState(() {
      if (rows != null) _templates = rows;
      _isLoading = false;
    });
  }

  void _clearComposer() {
    setState(() {
      _editingId = null;
      _titleCtrl.clear();
      _bodyCtrl.clear();
      _targetRole = 'all';
    });
  }

  void _loadForEdit(Map<String, dynamic> item) {
    setState(() {
      _editingId = item['id']?.toString();
      _titleCtrl.text = (item['title'] ?? '').toString();
      _bodyCtrl.text = (item['body'] ?? '').toString();
      final role = (item['target_role'] ?? 'all').toString();
      _targetRole = _audienceLabels.containsKey(role) ? role : 'all';
    });
  }

  Future<void> _saveTemplate({required bool sendNow}) async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      showGlassAlert(
        context,
        'Please enter both Notification Title and Message.',
        isError: true,
      );
      return;
    }
    if (_isSaving) return;

    setState(() => _isSaving = true);
    final res = await SheetApiService.instance.saveCustomNotification(
      actorId: _actorId,
      id: _editingId,
      title: title,
      body: body,
      targetRole: _targetRole,
      sendNow: sendNow,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res['status'] == 'success') {
      final msg =
          res['message']?.toString() ??
          (sendNow ? 'Notification saved and sent!' : 'Template saved.');
      showGlassAlert(context, msg);
      _clearComposer();
      await _loadTemplates();
    } else {
      showGlassAlert(
        context,
        res['message']?.toString() ?? 'Failed to save notification.',
        isError: true,
      );
    }
  }

  Future<void> _repeatSend(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    if (id.isEmpty || _sendingId != null) return;

    setState(() => _sendingId = id);
    final res = await SheetApiService.instance.sendCustomNotification(
      actorId: _actorId,
      id: id,
    );
    if (!mounted) return;
    setState(() => _sendingId = null);

    if (res['status'] == 'success') {
      showGlassAlert(
        context,
        res['message']?.toString() ?? 'Notification sent!',
      );
      await _loadTemplates();
    } else {
      showGlassAlert(
        context,
        res['message']?.toString() ?? 'Failed to send notification.',
        isError: true,
      );
    }
  }

  Future<void> _deleteTemplate(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    final title = (item['title'] ?? '').toString();
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text(
          'Delete Notification Template?',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(
          'Remove "$title" from saved notifications?',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.terracotta,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final res = await SheetApiService.instance.deleteCustomNotification(
      actorId: _actorId,
      id: id,
    );
    if (!mounted) return;
    if (res['status'] == 'success') {
      if (_editingId == id) _clearComposer();
      showGlassAlert(context, 'Notification template deleted.');
      await _loadTemplates();
    } else {
      showGlassAlert(
        context,
        res['message']?.toString() ?? 'Failed to delete.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isChiefAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Access Restricted: Only Chief Admin can access Notifier.',
            style: GoogleFonts.dmSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
        ),
      );
    }

    final pad = AppResponsive.pagePadding(context);

    return RefreshIndicator(
      onRefresh: _loadTemplates,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          pad,
          16,
          pad,
          AppResponsive.scrollBottomPadding(context, extra: 30),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.notifications_active_rounded,
                          color: AppTheme.primaryBlue,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _editingId == null
                                  ? 'New Custom Notification'
                                  : 'Edit Saved Notification',
                              style: GoogleFonts.dmSans(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            Text(
                              'Save a message to send immediately and repeat anytime.',
                              style: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_editingId != null)
                        TextButton(
                          onPressed: _clearComposer,
                          child: const Text('New'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notification Title *',
                      hintText: 'e.g. Membership ID Support',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Notification Message *',
                      hintText:
                          'e.g. Su tame haji membership ID ma problem ave che? Hamna admin ne contact karo.',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _targetRole,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Send To',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _audienceLabels.entries
                        .map(
                          (e) => DropdownMenuItem<String>(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _targetRole = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _saveTemplate(sendNow: true),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          _isSaving ? 'Sending...' : 'Save & Send Now',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _saveTemplate(sendNow: false),
                        icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                        label: const Text('Save Only'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'SAVED MESSAGES (${_templates.length})',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: AppTheme.muted,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh saved messages',
                  onPressed: _loadTemplates,
                  icon: Icon(Icons.refresh_rounded, size: 18, color: AppTheme.muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_templates.isEmpty)
              GlassCard(
                padding: const EdgeInsets.all(20),
                borderRadius: 12,
                child: Text(
                  'No saved custom notifications yet. Create one above and tap "Save & Send Now".',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    color: AppTheme.muted,
                  ),
                ),
              )
            else
              ..._templates.map((item) {
                final id = (item['id'] ?? '').toString();
                final title = (item['title'] ?? '').toString();
                final body = (item['body'] ?? '').toString();
                final role = (item['target_role'] ?? 'all').toString();
                final sentCount = item['sent_count'] is int
                    ? item['sent_count'] as int
                    : int.tryParse((item['sent_count'] ?? '0').toString()) ?? 0;
                final lastSent = (item['last_sent_at'] ?? '').toString();
                final isSendingThis = _sendingId == id;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.all(14),
                    borderRadius: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    body,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12.5,
                                      color: AppTheme.ink.withValues(alpha: 0.85),
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (val) {
                                if (val == 'edit') _loadForEdit(item);
                                if (val == 'delete') _deleteTemplate(item);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit Message'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBlue.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _audienceLabels[role] ?? 'All Members',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.greenDark.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Sent $sentCount×${lastSent.isNotEmpty ? ' • ${lastSent.split('T').first}' : ''}',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.greenDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            ElevatedButton.icon(
                              onPressed: isSendingThis
                                  ? null
                                  : () => _repeatSend(item),
                              icon: isSendingThis
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.repeat_rounded, size: 15),
                              label: Text(
                                isSendingThis ? 'Sending...' : 'Repeat / Send',
                              ),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                textStyle: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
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
      ),
    );
  }
}
