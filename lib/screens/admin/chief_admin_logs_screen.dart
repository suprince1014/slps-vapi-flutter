import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/audit_log.dart';
import '../../services/app_version_service.dart';
import '../../services/repository.dart';
import '../../services/sheet_api_service.dart';
import '../../utils/responsive.dart';

const Color _kPlainBg = Color(0xFFFFFFFF);
const Color _kPlainSubtle = Color(0xFFF9FAFB);
const Color _kPlainBorder = Color(0xFFE5E7EB);
const Color _kPlainText = Color(0xFF111827);
const Color _kPlainMuted = Color(0xFF6B7280);
const Color _kSuspiciousRed = Color(0xFFC62828);
const Color _kSuspiciousBg = Color(0xFFFEF2F2);
const Color _kSuspiciousBorder = Color(0xFFFECACA);

/// Chief Admin -> Settings section (Credentials Management + Logs Access).
class ChiefAdminSettingsTab extends StatefulWidget {
  final bool isMobile;

  const ChiefAdminSettingsTab({
    super.key,
    required this.isMobile,
  });

  @override
  State<ChiefAdminSettingsTab> createState() => _ChiefAdminSettingsTabState();
}

class _ChiefAdminSettingsTabState extends State<ChiefAdminSettingsTab> {
  final _currentPasswordCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  final _updateVersionCtrl = TextEditingController(
    text: AppVersionService.currentVersion,
  );
  final _updateBuildCtrl = TextEditingController(
    text: '${AppVersionService.currentBuild}',
  );
  final _playStoreUrlCtrl = TextEditingController();
  final _appStoreUrlCtrl = TextEditingController();
  final _updateNotesCtrl = TextEditingController(
    text: 'New features, bug fixes, and performance improvements.',
  );
  bool _isPublishingUpdate = false;
  String? _updatePublishStatus;

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSavingCreds = false;
  bool _isRefreshingLogs = false;
  String? _credsError;
  String? _credsSuccess;

  @override
  void initState() {
    super.initState();
    _usernameCtrl.text = Repository.instance.chiefAdminUsername;
    Repository.instance.addListener(_onRepoUpdate);
    if (Repository.instance.isChiefAdmin) {
      unawaited(_syncLogsQuietly());
    }
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoUpdate);
    _currentPasswordCtrl.dispose();
    _usernameCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _updateVersionCtrl.dispose();
    _updateBuildCtrl.dispose();
    _playStoreUrlCtrl.dispose();
    _appStoreUrlCtrl.dispose();
    _updateNotesCtrl.dispose();
    super.dispose();
  }

  void _onRepoUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _syncLogsQuietly() async {
    if (_isRefreshingLogs) return;
    if (mounted) setState(() => _isRefreshingLogs = true);
    await Repository.instance.syncAuditLogsFromSheets();
    if (mounted) setState(() => _isRefreshingLogs = false);
  }

  Future<void> _saveCredentials() async {
    final currentPwd = _currentPasswordCtrl.text.trim();
    final nextUser = _usernameCtrl.text.trim();
    final newPwd = _newPasswordCtrl.text.trim();
    final confirmPwd = _confirmPasswordCtrl.text.trim();

    setState(() {
      _credsError = null;
      _credsSuccess = null;
    });

    if (currentPwd.isEmpty) {
      setState(() => _credsError = 'Enter your current password to confirm.');
      return;
    }
    if (nextUser.length < 3 || RegExp(r'\s').hasMatch(nextUser)) {
      setState(
        () => _credsError =
            'Username must be at least 3 characters without spaces.',
      );
      return;
    }
    if (newPwd.isNotEmpty) {
      if (newPwd.length < 6) {
        setState(
          () => _credsError = 'New password must be at least 6 characters.',
        );
        return;
      }
      if (newPwd != confirmPwd) {
        setState(
          () => _credsError = 'New password and confirm password do not match.',
        );
        return;
      }
    } else if (nextUser == Repository.instance.chiefAdminUsername) {
      setState(
        () => _credsError = 'Change username or enter a new password to save.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSavingCreds = true);

    final res = await Repository.instance.updateChiefAdminCredentials(
      currentPassword: currentPwd,
      newUsername: nextUser,
      newPassword: newPwd,
    );

    if (!mounted) return;
    setState(() => _isSavingCreds = false);

    if (res['success'] == true) {
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      _usernameCtrl.text = Repository.instance.chiefAdminUsername;
      setState(() {
        _credsError = null;
        _credsSuccess = res['message']?.toString() ??
            'Chief Admin credentials updated successfully.';
      });
    } else {
      setState(() {
        _credsError =
            res['message']?.toString() ?? 'Could not update credentials.';
      });
    }
  }

  void _openFullScreenLogs() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ChiefAdminLogsScreen(),
      ),
    );
  }

  InputDecoration _plainInputDecoration({
    required String hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.dmSans(fontSize: 13, color: _kPlainMuted),
      filled: true,
      fillColor: _kPlainSubtle,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: _kPlainBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: _kPlainBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: _kPlainText, width: 1.2),
      ),
    );
  }

  Widget _buildCredentialsCard() {
    return Container(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: _kPlainBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kPlainBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chief Admin Login Credentials',
            style: GoogleFonts.dmSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _kPlainText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Update Chief Admin username or password. Active username: ${Repository.instance.chiefAdminUsername}',
            style: GoogleFonts.dmSans(fontSize: 12, color: _kPlainMuted),
          ),
          const SizedBox(height: 14),
          const Divider(color: _kPlainBorder, height: 1),
          const SizedBox(height: 14),
          Text(
            'Current Password',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _kPlainText,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _currentPasswordCtrl,
            obscureText: _obscureCurrent,
            style: GoogleFonts.dmSans(fontSize: 13.5, color: _kPlainText),
            decoration: _plainInputDecoration(
              hint: 'Enter current Chief Admin password',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureCurrent
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                  color: _kPlainMuted,
                ),
                onPressed: () =>
                    setState(() => _obscureCurrent = !_obscureCurrent),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Username',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _kPlainText,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _usernameCtrl,
            style: GoogleFonts.dmSans(fontSize: 13.5, color: _kPlainText),
            decoration: _plainInputDecoration(
              hint: 'Enter new username or 10-digit number',
            ),
          ),
          const SizedBox(height: 12),
          if (widget.isMobile) ...[
            _buildNewPasswordField(),
            const SizedBox(height: 12),
            _buildConfirmPasswordField(),
          ] else
            Row(
              children: [
                Expanded(child: _buildNewPasswordField()),
                const SizedBox(width: 12),
                Expanded(child: _buildConfirmPasswordField()),
              ],
            ),
          if (_credsError != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: _kSuspiciousBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _kSuspiciousBorder),
              ),
              child: Text(
                _credsError!,
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kSuspiciousRed,
                ),
              ),
            ),
          ],
          if (_credsSuccess != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: _kPlainSubtle,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _kPlainText),
              ),
              child: Text(
                _credsSuccess!,
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kPlainText,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: widget.isMobile ? double.infinity : null,
            child: ElevatedButton(
              onPressed: _isSavingCreds ? null : _saveCredentials,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPlainText,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: _isSavingCreds
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Save Credentials',
                      style: GoogleFonts.dmSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'New Password (optional)',
          style: GoogleFonts.dmSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _kPlainText,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _newPasswordCtrl,
          obscureText: _obscureNew,
          style: GoogleFonts.dmSans(fontSize: 13.5, color: _kPlainText),
          decoration: _plainInputDecoration(
            hint: 'Leave blank to keep current',
            suffixIcon: IconButton(
              icon: Icon(
                _obscureNew
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: _kPlainMuted,
              ),
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Confirm New Password',
          style: GoogleFonts.dmSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _kPlainText,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _confirmPasswordCtrl,
          obscureText: _obscureConfirm,
          style: GoogleFonts.dmSans(fontSize: 13.5, color: _kPlainText),
          decoration: _plainInputDecoration(
            hint: 'Re-enter new password',
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirm
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: _kPlainMuted,
              ),
              onPressed: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogsSectionCard() {
    final logs = Repository.instance.auditLogs;
    final suspiciousCount = Repository.instance.suspiciousLogCount;
    final preview = logs.take(5).toList();

    return Container(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: _kPlainBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kPlainBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'System Activity & Surveillance Logs',
                      style: GoogleFonts.dmSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _kPlainText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '24x7 lifetime history • Chief Admin authorized only',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: _kPlainMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Logs',
                onPressed: _isRefreshingLogs ? null : _syncLogsQuietly,
                icon: _isRefreshingLogs
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _kPlainText,
                        ),
                      )
                    : const Icon(Icons.refresh, size: 19, color: _kPlainText),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(
                'Total Logs: ${logs.length}',
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _kPlainText,
                ),
              ),
              Text(
                'Suspicious Alerts: $suspiciousCount',
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: suspiciousCount > 0 ? _kSuspiciousRed : _kPlainMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: _kPlainBorder, height: 1),
          if (preview.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'No activity recorded yet.',
                style: GoogleFonts.dmSans(fontSize: 12.5, color: _kPlainMuted),
              ),
            )
          else
            Column(
              children: preview.map((entry) {
                final isRed = entry.suspicious;
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isRed ? _kSuspiciousBg : null,
                    border: const Border(
                      bottom: BorderSide(color: _kPlainBorder),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AuditLogEntry.shortLabelForAction(entry.action),
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isRed ? _kSuspiciousRed : _kPlainText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${entry.actor} — ${entry.details}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: isRed ? _kSuspiciousRed : _kPlainMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        entry.displayTime,
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          color: isRed ? _kSuspiciousRed : _kPlainMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: widget.isMobile ? double.infinity : null,
            child: OutlinedButton.icon(
              onPressed: _openFullScreenLogs,
              style: OutlinedButton.styleFrom(
                foregroundColor: _kPlainText,
                side: const BorderSide(color: _kPlainText),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              icon: const Icon(Icons.fullscreen, size: 18),
              label: Text(
                'Open Full Screen Logs',
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isChiefAdmin) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Access Denied. Chief Admin authorization is required.',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _kSuspiciousRed,
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: AppResponsive.pagePadding(context),
        right: AppResponsive.pagePadding(context),
        top: 18,
        bottom: AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chief Admin Settings',
            style: GoogleFonts.dmSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _kPlainText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Manage Chief Admin credentials and inspect 24x7 activity surveillance logs.',
            style: GoogleFonts.dmSans(fontSize: 12.5, color: _kPlainMuted),
          ),
          const SizedBox(height: 18),
          _buildCredentialsCard(),
          const SizedBox(height: 18),
          _buildLogsSectionCard(),
          const SizedBox(height: 18),
          _buildAppUpdatePublishCard(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _publishStoreUpdate() async {
    if (_isPublishingUpdate) return;
    final ver = _updateVersionCtrl.text.trim();
    final build = int.tryParse(_updateBuildCtrl.text.trim()) ?? 1;
    if (ver.isEmpty) {
      setState(() => _updatePublishStatus = 'Enter a version (e.g. 1.0.1).');
      return;
    }
    setState(() {
      _isPublishingUpdate = true;
      _updatePublishStatus = null;
    });
    final res = await SheetApiService.instance.publishAppUpdate(
      adminId: 'SLPS-ADMIN-01',
      latestVersion: ver,
      latestBuild: build,
      playStoreUrl: _playStoreUrlCtrl.text.trim(),
      appStoreUrl: _appStoreUrlCtrl.text.trim(),
      releaseNotes: _updateNotesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _isPublishingUpdate = false;
      _updatePublishStatus =
          (res['message'] ?? (res['status'] == 'success' ? 'Update published.' : 'Failed to publish update.'))
              .toString();
    });
    await AppVersionService.instance.checkForUpdate(force: true);
  }

  Widget _buildAppUpdatePublishCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kPlainBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kPlainBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.system_update_rounded, size: 19, color: _kPlainText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Play Store & App Store Update Alert',
                  style: GoogleFonts.dmSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kPlainText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Publish your new store version here. Only users on older app versions receive the update banner and notification; up-to-date users are skipped.',
            style: GoogleFonts.dmSans(fontSize: 12, color: _kPlainMuted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _updateVersionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Latest Version',
                    hintText: '1.0.1',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _updateBuildCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Build #',
                    hintText: '2',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _playStoreUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'Play Store URL (optional)',
              hintText: 'https://play.google.com/store/apps/details?id=...',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _appStoreUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'App Store URL (optional)',
              hintText: 'https://apps.apple.com/app/id...',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _updateNotesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'What\'s New / Update Message',
            ),
          ),
          if (_updatePublishStatus != null) ...[
            const SizedBox(height: 10),
            Text(
              _updatePublishStatus!,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _kPlainText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isPublishingUpdate ? null : _publishStoreUpdate,
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: Text(
                _isPublishingUpdate ? 'Publishing...' : 'Publish Update & Notify Outdated Users',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean, minimalist, responsive Full-Screen Surveillance & Activity Logs Viewer.
class ChiefAdminLogsScreen extends StatefulWidget {
  const ChiefAdminLogsScreen({super.key});

  @override
  State<ChiefAdminLogsScreen> createState() => _ChiefAdminLogsScreenState();
}

class _ChiefAdminLogsScreenState extends State<ChiefAdminLogsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all';
  bool _isSyncing = false;
  Timer? _autoSyncTimer;

  static const List<Map<String, String>> _filters = [
    {'key': 'all', 'label': 'All'},
    {'key': 'suspicious', 'label': 'Suspicious'},
    {'key': 'auth', 'label': 'Logins'},
    {'key': 'role', 'label': 'Roles'},
    {'key': 'profile', 'label': 'Profiles'},
    {'key': 'scan', 'label': 'Scans'},
    {'key': 'other', 'label': 'Other'},
  ];

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
    if (Repository.instance.isChiefAdmin) {
      _refreshLogs();
      _autoSyncTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _refreshLogs(silent: true),
      );
    } else {
      Repository.instance.recordAuditLog(
        action: 'UNAUTHORIZED_AUDIT_ACCESS',
        actor: Repository.instance.activeActorLabel,
        details: 'Unauthorized attempt to open Chief Admin Full-Screen Logs',
        category: 'security',
        suspicious: true,
      );
    }
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    Repository.instance.removeListener(_onRepoChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshLogs({bool silent = false}) async {
    if (_isSyncing) return;
    if (!silent && mounted) setState(() => _isSyncing = true);
    await Repository.instance.syncAuditLogsFromSheets();
    if (!silent && mounted) setState(() => _isSyncing = false);
  }

  bool _matchesFilter(AuditLogEntry entry) {
    switch (_selectedFilter) {
      case 'suspicious':
        return entry.suspicious;
      case 'auth':
        return entry.category == 'auth' ||
            entry.action.contains('LOGIN') ||
            entry.action.contains('LOGOUT') ||
            entry.action.contains('OTP') ||
            entry.action.contains('PASSWORD');
      case 'role':
        return entry.category == 'role' ||
            entry.action.contains('ROLE') ||
            entry.action.contains('VERIFICATION');
      case 'profile':
        return entry.category == 'profile' ||
            entry.category == 'member' ||
            entry.category == 'family';
      case 'scan':
        return entry.category == 'scan' || entry.category == 'event';
      case 'other':
        return !const ['auth', 'role', 'profile', 'member', 'family', 'scan', 'event']
            .contains(entry.category);
      default:
        return true;
    }
  }

  List<AuditLogEntry> _filteredLogs(List<AuditLogEntry> all) {
    final q = _searchQuery.trim().toLowerCase();
    return all.where((entry) {
      if (!_matchesFilter(entry)) return false;
      if (q.isEmpty) return true;
      final shortLabel = AuditLogEntry.shortLabelForAction(entry.action).toLowerCase();
      return entry.action.toLowerCase().contains(q) ||
          shortLabel.contains(q) ||
          entry.actor.toLowerCase().contains(q) ||
          entry.details.toLowerCase().contains(q) ||
          entry.displayTime.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _copyFilteredLogs(List<AuditLogEntry> logs) async {
    if (logs.isEmpty) return;
    final buffer = StringBuffer();
    for (final l in logs) {
      final flag = l.suspicious ? '[SUSPICIOUS] ' : '';
      buffer.writeln(
        '$flag${l.displayTime} | ${l.actor} | ${AuditLogEntry.shortLabelForAction(l.action)} | ${l.details}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${logs.length} log entries to clipboard.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showLogDetailDialog(AuditLogEntry entry) {
    final isRed = entry.suspicious;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kPlainBg,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: isRed ? _kSuspiciousRed : _kPlainBorder),
        ),
        title: Text(
          AuditLogEntry.shortLabelForAction(entry.action),
          style: GoogleFonts.dmSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: isRed ? _kSuspiciousRed : _kPlainText,
          ),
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
                if (isRed) ...[
                  Text(
                    'SUSPICIOUS ACTIVITY DETECTED',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _kSuspiciousRed,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                _detailRow('Time', entry.displayTime, isRed),
                _detailRow('Who', entry.actor, isRed),
                _detailRow('Action Code', entry.action, isRed),
                _detailRow('Details', entry.details, isRed),
                _detailRow('Log ID', entry.id, isRed),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: GoogleFonts.dmSans(
                color: _kPlainText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, bool isRed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _kPlainMuted,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(
            value.isNotEmpty ? value : '-',
            style: GoogleFonts.dmSans(
              fontSize: 13,
              color: isRed ? _kSuspiciousRed : _kPlainText,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!Repository.instance.isChiefAdmin) {
      return Scaffold(
        backgroundColor: _kPlainBg,
        appBar: AppBar(
          backgroundColor: _kPlainBg,
          foregroundColor: _kPlainText,
          elevation: 0,
          title: const Text('Activity Logs'),
        ),
        body: Center(
          child: Text(
            'Access Denied. Chief Admin authorization is required.',
            style: GoogleFonts.dmSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _kSuspiciousRed,
            ),
          ),
        ),
      );
    }

    final allLogs = Repository.instance.auditLogs;
    final filtered = _filteredLogs(allLogs);
    final suspiciousCount = allLogs.where((l) => l.suspicious).length;

    return Scaffold(
      backgroundColor: _kPlainBg,
      appBar: AppBar(
        backgroundColor: _kPlainBg,
        foregroundColor: _kPlainText,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kPlainBorder),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Activity Logs',
              style: GoogleFonts.dmSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _kPlainText,
              ),
            ),
            Text(
              '${allLogs.length} total • $suspiciousCount suspicious',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: suspiciousCount > 0 ? _kSuspiciousRed : _kPlainMuted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy Logs',
            icon: const Icon(Icons.copy_all_outlined, size: 20),
            onPressed:
                filtered.isEmpty ? null : () => _copyFilteredLogs(filtered),
          ),
          IconButton(
            tooltip: 'Refresh Logs',
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _kPlainText,
                    ),
                  )
                : const Icon(Icons.refresh, size: 20),
            onPressed: _isSyncing ? null : () => _refreshLogs(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 760;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search & Filter Bar
              Container(
                color: _kPlainSubtle,
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 24 : 12,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: GoogleFonts.dmSans(
                        fontSize: 13,
                        color: _kPlainText,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search by person, ID, time, or activity...',
                        hintStyle: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: _kPlainMuted,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 18,
                          color: _kPlainMuted,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: _kPlainMuted,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: _kPlainBg,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: _kPlainBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: _kPlainBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(
                            color: _kPlainText,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _filters.map((f) {
                          final key = f['key']!;
                          final label = f['label']!;
                          final selected = _selectedFilter == key;
                          final isSuspiciousFilter = key == 'suspicious';
                          final activeBg = isSuspiciousFilter
                              ? _kSuspiciousRed
                              : _kPlainText;

                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(4),
                              onTap: () => setState(() => _selectedFilter = key),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: selected ? activeBg : _kPlainBg,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: selected
                                        ? activeBg
                                        : (isSuspiciousFilter &&
                                                suspiciousCount > 0
                                            ? _kSuspiciousRed
                                            : _kPlainBorder),
                                  ),
                                ),
                                child: Text(
                                  isSuspiciousFilter && suspiciousCount > 0
                                      ? '$label ($suspiciousCount)'
                                      : label,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected
                                        ? Colors.white
                                        : (isSuspiciousFilter &&
                                                suspiciousCount > 0
                                            ? _kSuspiciousRed
                                            : _kPlainText),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: _kPlainBorder),

              // Desktop Table Header
              if (isDesktop && filtered.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 9,
                  ),
                  decoration: const BoxDecoration(
                    color: _kPlainSubtle,
                    border: Border(bottom: BorderSide(color: _kPlainBorder)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 175,
                        child: Text(
                          'TIME',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _kPlainMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 210,
                        child: Text(
                          'WHO',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _kPlainMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 180,
                        child: Text(
                          'ACTIVITY',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _kPlainMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'DETAILS',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _kPlainMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Logs List
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching activity logs.',
                          style: GoogleFonts.dmSans(
                            fontSize: 13.5,
                            color: _kPlainMuted,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: _kPlainText,
                        onRefresh: () => _refreshLogs(),
                        child: ListView.builder(
                          padding: EdgeInsets.only(
                            bottom: AppResponsive.scrollBottomPadding(context),
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final entry = filtered[index];
                            return isDesktop
                                ? _buildDesktopRow(entry)
                                : _buildMobileRow(entry);
                          },
                        ),
                      ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }

  Widget _buildDesktopRow(AuditLogEntry entry) {
    final isRed = entry.suspicious;
    final textColor = isRed ? _kSuspiciousRed : _kPlainText;
    final subColor = isRed ? _kSuspiciousRed : _kPlainMuted;

    return InkWell(
      onTap: () => _showLogDetailDialog(entry),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
        decoration: BoxDecoration(
          color: isRed ? _kSuspiciousBg : _kPlainBg,
          border: Border(
            left: BorderSide(
              color: isRed ? _kSuspiciousRed : Colors.transparent,
              width: isRed ? 3 : 0,
            ),
            bottom: const BorderSide(color: _kPlainBorder),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 175,
              child: Text(
                entry.displayTime,
                style: GoogleFonts.dmSans(fontSize: 12, color: subColor),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 210,
              child: Text(
                entry.actor.isNotEmpty ? entry.actor : 'System',
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 180,
              child: Text(
                isRed
                    ? '[SUSPICIOUS] ${AuditLogEntry.shortLabelForAction(entry.action)}'
                    : AuditLogEntry.shortLabelForAction(entry.action),
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                entry.details.isNotEmpty ? entry.details : '-',
                style: GoogleFonts.dmSans(fontSize: 12.5, color: textColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileRow(AuditLogEntry entry) {
    final isRed = entry.suspicious;
    final textColor = isRed ? _kSuspiciousRed : _kPlainText;
    final subColor = isRed ? _kSuspiciousRed : _kPlainMuted;

    return InkWell(
      onTap: () => _showLogDetailDialog(entry),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isRed ? _kSuspiciousBg : _kPlainBg,
          border: Border(
            left: BorderSide(
              color: isRed ? _kSuspiciousRed : Colors.transparent,
              width: isRed ? 3 : 0,
            ),
            bottom: const BorderSide(color: _kPlainBorder),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  isRed
                      ? '[SUSPICIOUS] ${AuditLogEntry.shortLabelForAction(entry.action)}'
                      : AuditLogEntry.shortLabelForAction(entry.action),
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                Text(
                  entry.displayTime,
                  style: GoogleFonts.dmSans(fontSize: 11, color: subColor),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              'Who: ${entry.actor.isNotEmpty ? entry.actor : "System"}',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: subColor,
              ),
            ),
            if (entry.details.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                entry.details,
                style: GoogleFonts.dmSans(fontSize: 12.5, color: textColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
