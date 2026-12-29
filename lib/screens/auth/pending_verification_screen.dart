import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/member.dart';
import '../../services/repository.dart';
import '../../services/sheet_api_service.dart';
import '../../services/fcm_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_toast.dart';
import '../dashboard/dashboard_screen.dart';
import 'login_screen.dart';

class PendingVerificationScreen extends StatefulWidget {
  final Member? pendingMember;
  final String phone10;

  const PendingVerificationScreen({
    super.key,
    this.pendingMember,
    required this.phone10,
  });

  @override
  State<PendingVerificationScreen> createState() =>
      _PendingVerificationScreenState();
}

class _PendingVerificationScreenState extends State<PendingVerificationScreen> {
  static const String _adminPhone = '+91 9408191506';
  static const String _adminPhoneRaw = '919408191506';
  static const String _adminEmail = 'kakadiyasuprince@gmail.com';

  bool _isChecking = false;
  String? _statusMessage;
  bool _isError = false;
  Timer? _autoPollTimer;

  @override
  void initState() {
    super.initState();
    final pendingId = widget.pendingMember?.id;
    if (pendingId != null && pendingId.trim().isNotEmpty) {
      FcmService.instance.syncTokenWithBackend(
        overrideMemberId: pendingId.trim(),
        overrideRole: 'Member',
      );
    }
    _autoPollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _pollVerificationSilently(),
    );
  }

  @override
  void dispose() {
    _autoPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollVerificationSilently() async {
    if (_isChecking || !mounted) return;
    try {
      final resp = await SheetApiService.instance.getMember(
        phone: widget.phone10,
      );
      if (!mounted) return;
      if (resp['status'] == 'success' && resp['member'] is Map) {
        final member = Member.fromJson(
          Map<String, dynamic>.from(resp['member'] as Map),
        );
        await Repository.instance.upsertMemberInCache(member);
        if (member.verified && mounted) {
          await Repository.instance.setLoggedInUser(member);
          if (!mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const DashboardScreen()),
            (route) => false,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _launchCall() async {
    final uri = Uri.parse('tel:+919408191506');
    try {
      await launchUrl(uri);
    } catch (_) {
      _showSnack('Could not open dialer. Please call $_adminPhone');
    }
  }

  Future<void> _launchWhatsApp() async {
    final msg = Uri.encodeComponent(
      'Hello SLPS App Administration, I have registered my account (+91 ${widget.phone10}) and would like to request account verification.',
    );
    final nativeUri = Uri.parse(
      'whatsapp://send?phone=$_adminPhoneRaw&text=$msg',
    );
    final webUri = Uri.parse('https://wa.me/$_adminPhoneRaw?text=$msg');
    try {
      if (await launchUrl(nativeUri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    try {
      if (await launchUrl(webUri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    _showSnack('Could not open WhatsApp. Please contact $_adminPhone');
  }

  Future<void> _launchEmail() async {
    final subject = Uri.encodeComponent(
      'SLPS App Account Verification Request',
    );
    final body = Uri.encodeComponent(
      'Hello SLPS App Administration,\n\nI have completed my registration with mobile number +91 ${widget.phone10}. Please verify my account so I can access the dashboard.\n\nThank you.',
    );
    final uri = Uri.parse('mailto:$_adminEmail?subject=$subject&body=$body');
    try {
      await launchUrl(uri);
    } catch (_) {
      _showSnack('Could not open email app. Please write to $_adminEmail');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    showGlassAlert(context, msg, isError: true);
  }

  Future<void> _checkVerificationStatus() async {
    setState(() {
      _isChecking = true;
      _statusMessage = null;
      _isError = false;
    });

    final resp = await SheetApiService.instance.getMember(
      phone: widget.phone10,
    );

    if (!mounted) return;
    setState(() => _isChecking = false);

    if (resp['status'] == 'success' && resp['member'] is Map) {
      final member = Member.fromJson(
        Map<String, dynamic>.from(resp['member'] as Map),
      );
      await Repository.instance.upsertMemberInCache(member);

      if (member.verified) {
        await Repository.instance.setLoggedInUser(member);
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 550),
            pageBuilder: (context, animation, secondaryAnimation) =>
                const DashboardScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(
                    opacity: CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeInOut,
                    ),
                    child: child,
                  );
                },
          ),
          (route) => false,
        );
        return;
      }

      setState(() {
        _statusMessage = 'Your account is still in the unverified queue. Please contact SLPS App Administration to complete verification.';
        _isError = false;
      });
    } else {
      setState(() {
        _statusMessage =
            resp['message']?.toString() ??
            'Unable to check verification status right now. Please try again.';
        _isError = true;
      });
    }
  }

  void _backToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const LoginScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOut,
            ),
            child: child,
          );
        },
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final memberName = widget.pendingMember?.fullName.trim() ?? '';

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: ReflectiveBlueBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: AppResponsive.pagePadding(context),
                vertical: AppResponsive.isShortScreen(context) ? 14 : 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: GlassCard(
                  padding: EdgeInsets.all(
                    AppResponsive.isCompactPhone(context) ? 16 : 24,
                  ),
                  borderRadius: 16,
                  colorSpec: AppTheme.cardSpecAt(1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: AppTheme.terracottaLight,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.terracottaBorder,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.verified_user_outlined,
                            color: AppTheme.terracotta,
                            size: 32,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.terracottaLight,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.terracottaBorder,
                            ),
                          ),
                          child: Text(
                            'ADMINISTRATION VERIFICATION REQUIRED',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                              color: AppTheme.terracotta,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Dashboard Access Pending',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        memberName.isNotEmpty
                            ? 'Thank you, $memberName. Your registration for (+91 ${widget.phone10}) has been submitted, and your profile has been placed in the unverified section. Contact SLPS App Administration to get verification done and access your dashboard.'
                            : 'Your registration for (+91 ${widget.phone10}) has been submitted, and your profile is currently unverified. Please contact SLPS App Administration to get your verification done and access the dashboard.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppTheme.muted,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Administration Contact Box
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.greenLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.green.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.admin_panel_settings_outlined,
                                  color: AppTheme.greenDark,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'SLPS App Administration',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.greenDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: _launchCall,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 17,
                                      color: AppTheme.ink,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Contact Number',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 10.5,
                                              color: AppTheme.muted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            _adminPhone,
                                            style: GoogleFonts.dmSans(
                                              fontSize: 13.5,
                                              color: AppTheme.ink,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.call_made_rounded,
                                      size: 16,
                                      color: AppTheme.greenDark,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Divider(height: 14),
                            InkWell(
                              onTap: _launchEmail,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.email_outlined,
                                      size: 17,
                                      color: AppTheme.ink,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Email',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 10.5,
                                              color: AppTheme.muted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            _adminEmail,
                                            style: GoogleFonts.dmSans(
                                              fontSize: 13.5,
                                              color: AppTheme.ink,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.open_in_new_rounded,
                                      size: 16,
                                      color: AppTheme.greenDark,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final canFitThree =
                              constraints.maxWidth >= 300 &&
                              AppResponsive.textScale(context) <= 1.15;
                          final btnStyle = OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 44),
                          );
                          final callBtn = OutlinedButton.icon(
                            onPressed: _launchCall,
                            style: btnStyle,
                            icon: const Icon(Icons.call_outlined, size: 15),
                            label: const Text('Call'),
                          );
                          final waBtn = OutlinedButton.icon(
                            onPressed: _launchWhatsApp,
                            style: btnStyle,
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 15,
                            ),
                            label: const Text('WhatsApp'),
                          );
                          final emailBtn = OutlinedButton.icon(
                            onPressed: _launchEmail,
                            style: btnStyle,
                            icon: const Icon(Icons.email_outlined, size: 15),
                            label: const Text('Email'),
                          );

                          if (canFitThree) {
                            return Row(
                              children: [
                                Expanded(child: callBtn),
                                const SizedBox(width: 8),
                                Expanded(child: waBtn),
                                const SizedBox(width: 8),
                                Expanded(child: emailBtn),
                              ],
                            );
                          }
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [callBtn, waBtn, emailBtn],
                          );
                        },
                      ),

                      if (_statusMessage != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _isError
                                ? AppTheme.dangerLight
                                : AppTheme.terracottaLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _isError
                                  ? AppTheme.danger.withValues(alpha: 0.35)
                                  : AppTheme.terracottaBorder,
                            ),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: _isError
                                  ? AppTheme.danger
                                  : AppTheme.terracotta,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _isChecking
                            ? null
                            : _checkVerificationStatus,
                        icon: _isChecking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          _isChecking
                              ? 'Checking Status...'
                              : 'Check Verification Status',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _backToLogin,
                        child: Text(
                          '← Back to Member Login',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
