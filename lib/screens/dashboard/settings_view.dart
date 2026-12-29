import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/app_version_service.dart';
import '../../services/repository.dart';
import '../../services/sheet_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/launch_utils.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_toast.dart';

class SettingsView extends StatefulWidget {
  final VoidCallback onOpenTermsPolicy;

  const SettingsView({
    super.key,
    required this.onOpenTermsPolicy,
  });

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleChangePassword() async {
    final currentPwd = _currentPasswordCtrl.text;
    final newPwd = _newPasswordCtrl.text;
    final confirmPwd = _confirmPasswordCtrl.text;

    if (currentPwd.isEmpty || newPwd.isEmpty || confirmPwd.isEmpty) {
      setState(() {
        _errorMessage = 'Please fill in current password, new password, and re-enter password.';
      });
      return;
    }

    if (newPwd.length < 6) {
      setState(() {
        _errorMessage = 'New password must be at least 6 characters long.';
      });
      return;
    }

    if (newPwd != confirmPwd) {
      setState(() {
        _errorMessage = 'New password and re-entered password do not match.';
      });
      return;
    }

    if (newPwd == currentPwd) {
      setState(() {
        _errorMessage = 'New password must be different from your current password.';
      });
      return;
    }

    final user = Repository.instance.currentUser;
    if (user == null) {
      setState(() {
        _errorMessage = 'Session not found. Please log in again.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final resp = await SheetApiService.instance.changePassword(
      phone: user.phone,
      memberId: user.id,
      currentPassword: currentPwd,
      newPassword: newPwd,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (resp['status'] == 'success') {
      await Repository.instance.recordAuditLog(
        action: 'CHANGE_PASSWORD',
        actor: '${user.fullName} (${user.id})',
        details: '${user.fullName} (${user.id}) changed their account password',
        category: 'auth',
        suspicious: false,
        backendAlreadyLogs: true,
      );
      if (!mounted) return;
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      setState(() {
        _errorMessage = null;
      });
      showGlassAlert(
        context,
        resp['message']?.toString() ?? 'Password changed successfully!',
        duration: const Duration(seconds: 3),
      );
    } else {
      setState(() {
        _errorMessage = resp['message']?.toString() ??
            'Could not change password. Please verify your current password.';
      });
    }
  }

  Future<void> _callPhone(String phone) => launchPhoneCall(context, phone);

  Future<void> _emailAdministration(String email) =>
      launchEmailCompose(context, email);

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback onToggleObscure,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.ink,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          obscureText: obscure,
          onChanged: (_) {
            if (_errorMessage != null) {
              setState(() => _errorMessage = null);
            }
          },
          style: GoogleFonts.dmSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppTheme.muted,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: AppTheme.muted,
              ),
              onPressed: onToggleObscure,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pad,
        pad,
        pad,
        AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      child: ResponsiveContentFrame(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          GlassCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 12,
            colorSpec: AppTheme.cardSpecAt(0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.greenLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.settings_outlined,
                    color: AppTheme.greenDark,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App Settings',
                        style: GoogleFonts.dmSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Manage your preferences, account security, and app policies.',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Appearance / Black Theme Toggle
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppTheme.themeModeNotifier,
            builder: (context, mode, _) {
              final isDark = mode == ThemeMode.dark;
              return GlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                borderRadius: 12,
                colorSpec: AppTheme.cardSpecAt(1),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1D283A)
                            : AppTheme.blueTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: AppTheme.primaryBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dark Mode (Black Theme)',
                            style: GoogleFonts.dmSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isDark
                                ? 'Pitch-black obsidian theme is active'
                                : 'Switch the entire app to pure black theme',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: isDark,
                      onChanged: (val) {
                        HapticFeedback.selectionClick();
                        AppTheme.setDarkMode(val);
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Security & Change Password Section
          GlassCard(
            padding: const EdgeInsets.all(16),
            borderRadius: 12,
            colorSpec: AppTheme.cardSpecAt(1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.greenLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.lock_reset_outlined,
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
                            'Change Password',
                            style: GoogleFonts.dmSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            'Update your account login password',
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
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 14),

                if (Repository.instance.isFamilyMemberSession) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 18,
                          color: AppTheme.greenDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Family Member Account (${Repository.instance.currentFamilyMember?.id ?? ''})\nPassword is tied to your Family Head\'s Date of Birth (${Repository.instance.effectiveHeadMemberId}) and cannot be changed from a family account.',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.muted,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                _buildPasswordField(
                  label: 'Current Password',
                  hint: 'Enter your current password',
                  controller: _currentPasswordCtrl,
                  obscure: _obscureCurrent,
                  onToggleObscure: () =>
                      setState(() => _obscureCurrent = !_obscureCurrent),
                ),
                const SizedBox(height: 12),

                _buildPasswordField(
                  label: 'New Password',
                  hint: 'Minimum 6 characters',
                  controller: _newPasswordCtrl,
                  obscure: _obscureNew,
                  onToggleObscure: () =>
                      setState(() => _obscureNew = !_obscureNew),
                ),
                const SizedBox(height: 12),

                _buildPasswordField(
                  label: 'Re-enter New Password',
                  hint: 'Re-enter your new password',
                  controller: _confirmPasswordCtrl,
                  obscure: _obscureConfirm,
                  onToggleObscure: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 17,
                          color: AppTheme.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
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
                ],

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _handleChangePassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Change Password',
                            style: GoogleFonts.dmSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                ],

                // Administration Support Note
                InkWell(
                  onTap: () => _callPhone('+919408191506'),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.terracottaLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.terracottaBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppTheme.terracotta,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Note: If you cannot change your password or have forgotten it, please contact the Administration Team: Suprince Kakadiya (+91 9408191506).',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.ink,
                              fontWeight: FontWeight.w500,
                              height: 1.45,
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
          const SizedBox(height: 14),

          // Legal & About Section
          GlassCard(
            borderRadius: 12,
            colorSpec: AppTheme.cardSpecAt(3),
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.greenLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.policy_outlined,
                      color: AppTheme.greenDark,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    'Terms & Policy',
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  subtitle: Text(
                    'Terms of Use and Privacy Policy',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                  ),
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppTheme.muted,
                  ),
                  onTap: widget.onOpenTermsPolicy,
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'App Version',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                      Text(
                        'SLPSVapi • ${AppVersionService.currentVersionTag}',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Administrative Contact Information (Bottom Section)
          GlassCard(
            borderRadius: 12,
            colorSpec: AppTheme.cardSpecAt(2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppTheme.greenLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          Icons.support_agent_rounded,
                          color: AppTheme.greenDark,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Administrative Contact',
                              style: GoogleFonts.dmSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            Text(
                              'Saurashtra Leuva Patel Samaj Vapi',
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
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.blueLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.email_outlined,
                      color: AppTheme.blue,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    'Administrative Gmail',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                  ),
                  subtitle: Text(
                    'slpsvapi2268@gmail.com',
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 15,
                    color: AppTheme.muted,
                  ),
                  onTap: () => _emailAdministration('slpsvapi2268@gmail.com'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.greenLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.phone_outlined,
                      color: AppTheme.greenDark,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    'Administrative Phone Number',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                  ),
                  subtitle: Text(
                    '6356555500',
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  trailing: Icon(
                    Icons.call_outlined,
                    size: 16,
                    color: AppTheme.greenDark,
                  ),
                  onTap: () => _callPhone('+916356555500'),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}