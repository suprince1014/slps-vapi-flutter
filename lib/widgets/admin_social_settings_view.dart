import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/dashboard_models.dart';
import '../services/repository.dart';
import '../services/sheet_api_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'glass_card.dart';
import 'glass_toast.dart';
import 'profile_photo_picker_dialog.dart';

/// Admin & Chief Admin view for configuring Meta Graph API (Facebook Page +
/// Instagram Business), testing feed sync, and publishing quick social posts.
class AdminSocialSettingsView extends StatefulWidget {
  const AdminSocialSettingsView({super.key});

  @override
  State<AdminSocialSettingsView> createState() =>
      _AdminSocialSettingsViewState();
}

class _AdminSocialSettingsViewState extends State<AdminSocialSettingsView> {
  final _fbPageIdCtrl = TextEditingController();
  final _igAccountIdCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _fbUrlCtrl = TextEditingController();
  final _igHandleCtrl = TextEditingController();

  final _postMsgCtrl = TextEditingController();
  final _postImgCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _syncing = false;
  bool _publishing = false;
  bool _obscureToken = true;

  bool _hasSavedToken = false;
  String _tokenPreview = '';
  String _lastSyncAt = '';
  bool _autopostNotices = false;
  bool _autopostEvents = false;

  bool _quickPostFb = true;
  bool _quickPostIg = true;
  String _quickImageSource = '';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _fbPageIdCtrl.dispose();
    _igAccountIdCtrl.dispose();
    _tokenCtrl.dispose();
    _fbUrlCtrl.dispose();
    _igHandleCtrl.dispose();
    _postMsgCtrl.dispose();
    _postImgCtrl.dispose();
    super.dispose();
  }

  static String _formatLastSynced(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final dt = DateTime.tryParse(trimmed)?.toLocal();
    if (dt == null) return trimmed;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}-${two(dt.month)}-${dt.year} : ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  Future<void> _loadSettings() async {
    if (!Repository.instance.isUserAdmin) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await SheetApiService.instance.getSocialSettings(
        adminId: Repository.instance.activeActorId,
      );
      if (!mounted) return;
      if (res['status'] == 'success' && res['data'] is Map) {
        final cfg = SocialSettings.fromJson(
          Map<String, dynamic>.from(res['data'] as Map),
        );
        _fbPageIdCtrl.text = cfg.fbPageId;
        _igAccountIdCtrl.text = cfg.igAccountId;
        _fbUrlCtrl.text = cfg.fbPageUrl;
        _igHandleCtrl.text = cfg.igHandle;
        _hasSavedToken = cfg.hasToken;
        _tokenPreview = cfg.tokenPreview;
        _autopostNotices = cfg.autopostNotices;
        _autopostEvents = cfg.autopostEvents;
        _lastSyncAt = cfg.lastSyncAt;
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final res = await SheetApiService.instance.saveSocialSettings(
        adminId: Repository.instance.activeActorId,
        fbPageId: _fbPageIdCtrl.text.trim(),
        igAccountId: _igAccountIdCtrl.text.trim(),
        pageAccessToken: _tokenCtrl.text.trim(),
        fbPageUrl: _fbUrlCtrl.text.trim(),
        igHandle: _igHandleCtrl.text.trim().replaceFirst(RegExp(r'^@+'), ''),
        autopostNotices: _autopostNotices,
        autopostEvents: _autopostEvents,
      );
      if (!mounted) return;
      if (res['status'] == 'success') {
        if (_tokenCtrl.text.trim().isNotEmpty) {
          _tokenCtrl.clear();
        }
        showGlassAlert(context, 'Social media settings saved!');
        await _loadSettings();
      } else {
        showGlassAlert(
          context,
          res['message']?.toString() ?? 'Could not save settings.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final res = await SheetApiService.instance.syncSocialFeed(
        adminId: Repository.instance.activeActorId,
      );
      await Repository.instance.syncSocialFeedFromBackend();
      if (!mounted) return;
      final ok = res['status'] == 'success';
      showGlassAlert(
        context,
        res['message']?.toString() ??
            (ok ? 'Social feed synced!' : 'Sync failed.'),
        isError: !ok,
      );
      if (ok) await _loadSettings();
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _pickQuickImage() async {
    final edited = await pickAndEditBannerImage(
      context,
      currentImage: _quickImageSource,
      title: 'Social Post Image',
      initialAspectRatio: 1.0,
    );
    if (!mounted || edited == null || edited.isEmpty) return;
    setState(() {
      _quickImageSource = edited;
      _postImgCtrl.clear();
    });
  }

  Future<void> _publishQuickPost() async {
    if (_publishing) return;
    FocusScope.of(context).unfocus();
    final msg = _postMsgCtrl.text.trim();
    final img = _quickImageSource.trim().isNotEmpty
        ? _quickImageSource.trim()
        : _postImgCtrl.text.trim();

    if (!_quickPostFb && !_quickPostIg) {
      showGlassAlert(context, 'Select Facebook and/or Instagram.', isError: true);
      return;
    }
    if (msg.isEmpty && img.isEmpty) {
      showGlassAlert(
        context,
        'Enter a caption/message or select an image.',
        isError: true,
      );
      return;
    }
    if (_quickPostIg && img.isEmpty) {
      showGlassAlert(
        context,
        'Instagram requires an image. Add an image or uncheck Instagram.',
        isError: true,
      );
      return;
    }

    setState(() => _publishing = true);
    try {
      final res = await SheetApiService.instance.publishToSocial(
        adminId: Repository.instance.activeActorId,
        message: msg,
        imageUrl: img,
        postToFacebook: _quickPostFb,
        postToInstagram: _quickPostIg,
      );
      if (!mounted) return;
      if (res['status'] == 'success') {
        _postMsgCtrl.clear();
        _postImgCtrl.clear();
        setState(() => _quickImageSource = '');
        await Repository.instance.syncSocialFeedFromBackend();
        if (!mounted) return;
        final results = res['results'];
        final fbFailed = results is Map &&
            results['facebook'] is Map &&
            results['facebook']['ok'] != true;
        showGlassAlert(
          context,
          res['message']?.toString() ?? 'Published to social media!',
          isError: fbFailed,
        );
      } else {
        showGlassAlert(
          context,
          res['message']?.toString() ?? 'Failed to publish.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isUserAdmin) {
      return GlassCard(
        padding: EdgeInsets.all(AppResponsive.cardPadding(context)),
        borderRadius: 16,
        colorSpec: AppTheme.cardSpecAt(0),
        child: Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: AppTheme.danger, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Only Admins and Chief Admins can manage Facebook & Instagram settings.',
                style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
              ),
            ),
          ],
        ),
      );
    }

    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final pad = AppResponsive.cardPadding(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: EdgeInsets.all(pad),
          borderRadius: 16,
          colorSpec: AppTheme.cardSpecAt(0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.blueTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.secondarySlateBorder),
                    ),
                    child: Icon(
                      Icons.hub_outlined,
                      color: AppTheme.primaryBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Facebook & Instagram Integration',
                          style: GoogleFonts.dmSans(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          'Connect your Meta Page ID, IG Business ID & Token',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _fbPageIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Facebook Page ID',
                  hintText: 'e.g. 1435993092940636',
                  prefixIcon: Icon(Icons.facebook_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _igAccountIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Instagram Business Account ID',
                  hintText: 'e.g. 17841400...',
                  prefixIcon: Icon(Icons.camera_alt_outlined, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tokenCtrl,
                obscureText: _obscureToken,
                decoration: InputDecoration(
                  labelText: _hasSavedToken
                      ? 'Page / System User Token (Saved: $_tokenPreview)'
                      : 'Page / System User Access Token',
                  hintText: _hasSavedToken
                      ? 'Leave blank to keep existing token'
                      : 'Paste Meta Access Token',
                  prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _obscureToken = !_obscureToken),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _fbUrlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Public Facebook Page URL (optional)',
                  hintText: 'https://facebook.com/...',
                  prefixIcon: Icon(Icons.link_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _igHandleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Instagram Handle',
                  hintText: 'slpsvapi.2007',
                  prefixIcon: Icon(Icons.alternate_email_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Auto-post new Notices to FB & IG by default',
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                value: _autopostNotices,
                onChanged: (v) => setState(() => _autopostNotices = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Auto-post new Events to FB & IG by default',
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                value: _autopostEvents,
                onChanged: (v) => setState(() => _autopostEvents = v),
              ),
              if (_lastSyncAt.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.blueTint.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppTheme.secondarySlateBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: AppTheme.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Last Synced: ${_formatLastSynced(_lastSyncAt)}',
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
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _saveSettings,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: Text(_saving ? 'Saving...' : 'Save'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _syncing ? null : _syncNow,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: Text(_syncing ? 'Syncing...' : 'Sync'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassCard(
          padding: EdgeInsets.all(pad),
          borderRadius: 16,
          colorSpec: AppTheme.cardSpecAt(1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Post to Facebook & Instagram',
                style: GoogleFonts.dmSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Publish an update directly to your connected pages.',
                style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _postMsgCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Post Caption / Message',
                  hintText: 'Write an announcement for Facebook & Instagram...',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _postImgCtrl,
                      keyboardType: TextInputType.url,
                      onChanged: (_) {
                        if (_quickImageSource.isNotEmpty) {
                          setState(() => _quickImageSource = '');
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Image URL (required for Instagram)',
                        hintText: 'https://... or pick an image',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _pickQuickImage,
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                    label: Text(
                      _quickImageSource.isNotEmpty ? 'Picked' : 'Pick',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _GlassPlatformToggleBar(
                facebookSelected: _quickPostFb,
                instagramSelected: _quickPostIg,
                onToggleFacebook: () =>
                    setState(() => _quickPostFb = !_quickPostFb),
                onToggleInstagram: () =>
                    setState(() => _quickPostIg = !_quickPostIg),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _publishing ? null : _publishQuickPost,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _publishing ? 'Publishing...' : 'Publish to Social Media',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlassPlatformToggleBar extends StatelessWidget {
  final bool facebookSelected;
  final bool instagramSelected;
  final VoidCallback onToggleFacebook;
  final VoidCallback onToggleInstagram;

  const _GlassPlatformToggleBar({
    required this.facebookSelected,
    required this.instagramSelected,
    required this.onToggleFacebook,
    required this.onToggleInstagram,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = AppResponsive.isCompactPhone(context);
    final fontSize = isCompact ? 12.0 : 12.5;

    Widget buildToggle({
      required String label,
      required IconData icon,
      required bool selected,
      required Color activeColor,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? activeColor.withValues(alpha: 0.92)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? Colors.white : activeColor,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: GoogleFonts.dmSans(
                      fontSize: fontSize,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? Colors.white : AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          buildToggle(
            label: 'Facebook',
            icon: Icons.facebook_rounded,
            selected: facebookSelected,
            activeColor: const Color(0xFF1877F2),
            onTap: onToggleFacebook,
          ),
          const SizedBox(width: 4),
          buildToggle(
            label: 'Instagram',
            icon: Icons.camera_alt_outlined,
            selected: instagramSelected,
            activeColor: const Color(0xFFE1306C),
            onTap: onToggleInstagram,
          ),
        ],
      ),
    );
  }
}
