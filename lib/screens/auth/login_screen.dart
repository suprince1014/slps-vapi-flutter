import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/dashboard_models.dart';
import '../../models/member.dart';
import '../../services/repository.dart';
import '../../services/sheet_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/processing_overlay.dart';
import '../admin/admin_dashboard_screen.dart';
import '../../widgets/auth_transition_overlay.dart';
import '../dashboard/dashboard_screen.dart';
import 'pending_verification_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _familyIdController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isFamilyLoginMode = false;
  bool _useOtpMode = false; // Default selected to Password
  bool _obscurePassword = true;
  bool _otpRequested = false;
  bool _isSendingOtp = false;
  bool _isVerifying = false;
  String? _statusMessage;
  bool _isError = false;

  int _cooldownSeconds = 0;
  int _expirySeconds = 0;
  Timer? _countdownTimer;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _scrollController.dispose();
    _phoneController.dispose();
    _familyIdController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _toggleFamilyLoginMode() {
    FocusScope.of(context).unfocus();
    setState(() {
      _isFamilyLoginMode = !_isFamilyLoginMode;
      if (_isFamilyLoginMode) {
        _useOtpMode = false;
      }
      _statusMessage = null;
      _isError = false;
    });
  }

  void _startTimers({int cooldown = 60, int expiry = 300}) {
    _countdownTimer?.cancel();
    setState(() {
      _cooldownSeconds = cooldown;
      _expirySeconds = expiry;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_cooldownSeconds > 0) _cooldownSeconds--;
        if (_expirySeconds > 0) _expirySeconds--;
        if (_cooldownSeconds == 0 && _expirySeconds == 0) {
          timer.cancel();
        }
      });
    });
  }

  String _formatMmSs(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String? _validatePhone10() {
    final raw = _phoneController.text.trim();
    if (Repository.isChiefAdminPhone(raw)) {
      return null;
    }
    if (!RegExp(r'^\d{10}$').hasMatch(raw)) {
      return 'Please enter a valid 10-digit mobile number.';
    }
    return null;
  }

  Future<void> _handleGetCode() async {
    final phoneErr = _validatePhone10();
    if (phoneErr != null) {
      setState(() {
        _statusMessage = phoneErr;
        _isError = true;
      });
      return;
    }

    final phone10 = _phoneController.text.trim();
    if (Repository.isChiefAdminPhone(phone10)) {
      Repository.instance.recordAuditLog(
        action: 'CHIEF_ADMIN_OTP_BLOCKED',
        actor: phone10,
        details: 'Blocked OTP request attempt for Chief Admin ($phone10)',
        category: 'security',
        suspicious: true,
      );
      setState(() {
        _statusMessage =
            'OTP login is disabled for Chief Admin ($phone10). Please sign in using Password.';
        _isError = true;
      });
      return;
    }
    if (_cooldownSeconds > 0 || _isSendingOtp) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSendingOtp = true;
      _statusMessage = null;
      _isError = false;
    });

    final resp = await ProcessingController.run(
      () =>
          SheetApiService.instance.sendOtp(phone10: phone10, purpose: 'login'),
    );

    if (!mounted) return;
    setState(() => _isSendingOtp = false);

    if (resp['status'] == 'success') {
      final cooldown = (resp['cooldown_seconds'] is num)
          ? (resp['cooldown_seconds'] as num).toInt()
          : 60;
      final expiry = (resp['expires_in_seconds'] is num)
          ? (resp['expires_in_seconds'] as num).toInt()
          : 300;
      _otpRequested = true;
      _startTimers(cooldown: cooldown, expiry: expiry);
      setState(() {
        _statusMessage =
            resp['message']?.toString() ??
            '6-digit OTP sent to +91 $phone10. Valid for 5 minutes.';
        _isError = false;
      });
    } else {
      if (resp['code'] == 'COOLDOWN_ACTIVE' &&
          resp['cooldown_remaining'] is num) {
        final rem = (resp['cooldown_remaining'] as num).toInt();
        if (rem > 0) {
          _startTimers(cooldown: rem, expiry: _expirySeconds);
        }
      }
      setState(() {
        _statusMessage =
            resp['message']?.toString() ??
            'Unable to send OTP. Please try again.';
        _isError = true;
      });
    }
  }

  Future<void> _switchToOtpMode() async {
    final phone10 = _phoneController.text.trim();
    if (Repository.isChiefAdminPhone(phone10)) {
      Repository.instance.recordAuditLog(
        action: 'CHIEF_ADMIN_OTP_BLOCKED',
        actor: phone10,
        details: 'Blocked OTP mode switch attempt for Chief Admin ($phone10)',
        category: 'security',
        suspicious: true,
      );
      setState(() {
        _useOtpMode = false;
        _statusMessage =
            'OTP login is disabled for Chief Admin ($phone10). Please use Password login.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _useOtpMode = true;
      _statusMessage = null;
      _isError = false;
    });

    if (RegExp(r'^\d{10}$').hasMatch(phone10)) {
      if (_cooldownSeconds == 0 && !_isSendingOtp) {
        await _handleGetCode();
      }
    } else {
      setState(() {
        _statusMessage = 'Enter your 10-digit mobile number to receive an OTP.';
        _isError = false;
      });
    }
  }

  void _switchToPasswordMode() {
    setState(() {
      _useOtpMode = false;
      _statusMessage = null;
      _isError = false;
    });
  }

  Future<void> _showForgotPasswordDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Icon(Icons.lock_reset_rounded, color: AppTheme.greenDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Forgot Password?',
                style: GoogleFonts.dmSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 420),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You can log in immediately using OTP verification, or contact the Administration Team to get a new password.',
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: AppTheme.ink,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.greenLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.green.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SLPS App Administration',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.greenDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Suprince Kakadiya : +91 9408191506',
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
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          OutlinedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await launchUrl(Uri.parse('tel:+919408191506'));
              } catch (_) {}
            },
            child: const Text('Call Admin'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _switchToOtpMode();
            },
            child: const Text('Use OTP'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_isFamilyLoginMode) {
      await _handleFamilyMemberLogin();
      return;
    }

    final phoneErr = _validatePhone10();
    if (phoneErr != null) {
      setState(() {
        _statusMessage = phoneErr;
        _isError = true;
      });
      return;
    }

    final phone10 = _phoneController.text.trim();
    Map<String, dynamic> resp;

    if (Repository.isChiefAdminPhone(phone10)) {
      if (_useOtpMode) {
        Repository.instance.recordAuditLog(
          action: 'CHIEF_ADMIN_OTP_BLOCKED',
          actor: phone10,
          details:
              'Blocked OTP login submit attempt for Chief Admin ($phone10)',
          category: 'security',
          suspicious: true,
        );
        setState(() {
          _statusMessage =
              'OTP login is disabled for Chief Admin ($phone10). Only Password access is allowed.';
          _isError = true;
        });
        return;
      }

      final password = _passwordController.text;
      if (password.isEmpty) {
        setState(() {
          _statusMessage = 'Please enter your password.';
          _isError = true;
        });
        return;
      }

      final authed = await Repository.instance.authenticateChiefAdminWithRemote(
        phone10,
        password,
      );
      if (authed) {
        if (!mounted) return;
        FocusScope.of(context).unfocus();
        _countdownTimer?.cancel();
        unawaited(Repository.instance.syncWithGoogleSheets());
        if (!mounted) return;
        _fadeNavigateReplace(const AdminDashboardScreen());
      } else {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Incorrect Chief Admin password. OTP login is disabled for this number.';
          _isError = true;
        });
      }
      return;
    }

    if (_useOtpMode) {
      if (!_otpRequested) {
        setState(() {
          _statusMessage = 'Please tap "Get Code" to receive your 6-digit OTP.';
          _isError = true;
        });
        return;
      }

      final otp = _otpController.text.trim();
      if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
        setState(() {
          _statusMessage = 'Please enter a valid 6-digit OTP code.';
          _isError = true;
        });
        return;
      }

      FocusScope.of(context).unfocus();
      setState(() {
        _isVerifying = true;
        _statusMessage = null;
        _isError = false;
      });

      resp = await ProcessingController.run(
        () => SheetApiService.instance.verifyOtp(
          phone10: phone10,
          otp: otp,
          purpose: 'login',
        ),
      );
    } else {
      final password = _passwordController.text;
      if (password.isEmpty) {
        setState(() {
          _statusMessage = 'Please enter your password.';
          _isError = true;
        });
        return;
      }

      FocusScope.of(context).unfocus();
      setState(() {
        _isVerifying = true;
        _statusMessage = null;
        _isError = false;
      });

      resp = await ProcessingController.run(
        () => SheetApiService.instance.loginWithPassword(
          phone10: phone10,
          password: password,
        ),
      );
    }

    if (!mounted) return;
    setState(() => _isVerifying = false);

    if (resp['status'] != 'success' || resp['member'] is! Map) {
      final errCode = (resp['code'] ?? '').toString().toUpperCase();
      final isSuspicious =
          errCode == 'PASSWORD_LOCKED' ||
          errCode == 'MAX_ATTEMPTS_EXCEEDED' ||
          errCode == 'INVALID_PASSWORD' ||
          errCode == 'INVALID_OTP' ||
          errCode == 'OTP_DISABLED';
      unawaited(
        Repository.instance.recordAuditLog(
          action: _useOtpMode ? 'OTP_VERIFY_FAILED' : 'LOGIN_FAILED',
          actor: '+91 $phone10',
          details:
              'Failed ${_useOtpMode ? "OTP" : "Password"} login for +91 $phone10 (${resp['message'] ?? errCode})',
          category: isSuspicious ? 'security' : 'auth',
          suspicious: isSuspicious,
          backendAlreadyLogs: true,
        ),
      );
      setState(() {
        _statusMessage =
            resp['message']?.toString() ??
            (_useOtpMode
                ? 'OTP verification failed. Please check the code and try again.'
                : 'Login failed. Please check your mobile number and password.');
        _isError = true;
      });
      return;
    }

    final member = Member.fromJson(
      Map<String, dynamic>.from(resp['member'] as Map),
    );
    await Repository.instance.upsertMemberInCache(member);
    unawaited(
      Repository.instance.recordAuditLog(
        action: _useOtpMode ? 'OTP_LOGIN_VERIFIED' : 'PASSWORD_LOGIN',
        actor: '${member.fullName} (${member.id})',
        details:
            '${member.fullName} (${member.id}) logged in via ${_useOtpMode ? "OTP" : "Password"} (+91 $phone10)',
        category: 'auth',
        suspicious: false,
        backendAlreadyLogs: true,
      ),
    );
    _countdownTimer?.cancel();

    if (!mounted) return;

    // Unverified accounts cannot access the dashboard
    if (!member.verified) {
      _fadeNavigateReplace(
        PendingVerificationScreen(pendingMember: member, phone10: phone10),
      );
      return;
    }

    await Repository.instance.setLoggedInUser(member);
    if (!mounted) return;

    _fadeNavigateReplace(const DashboardScreen());
  }

  Future<void> _handleFamilyMemberLogin() async {
    final familyId = _familyIdController.text.trim().toUpperCase();
    if (familyId.isEmpty) {
      setState(() {
        _statusMessage = 'Please enter your Family ID (e.g. S1528A).';
        _isError = true;
      });
      return;
    }

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() {
        _statusMessage =
            'Please enter your Family Head\'s Date of Birth (ddmmyyyy).';
        _isError = true;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _statusMessage = null;
      _isError = false;
    });

    final resp = await ProcessingController.run(
      () => SheetApiService.instance.loginFamilyMember(
        familyId: familyId,
        password: password,
      ),
    );

    if (!mounted) return;
    setState(() => _isVerifying = false);

    if (resp['status'] != 'success' ||
        resp['family_member'] is! Map ||
        resp['head_member'] is! Map) {
      final errCode = (resp['code'] ?? '').toString().toUpperCase();
      final isSuspicious =
          errCode == 'PASSWORD_LOCKED' ||
          errCode == 'INVALID_PASSWORD' ||
          errCode == 'HEAD_NOT_FOUND';
      unawaited(
        Repository.instance.recordAuditLog(
          action: 'FAMILY_LOGIN_FAILED',
          actor: familyId,
          details:
              'Failed family login for $familyId (${resp['message'] ?? errCode})',
          category: isSuspicious ? 'security' : 'auth',
          suspicious: isSuspicious,
          backendAlreadyLogs: true,
        ),
      );
      setState(() {
        _statusMessage =
            resp['message']?.toString() ??
            'Family login failed. Please check your Family ID and password.';
        _isError = true;
      });
      return;
    }

    final familyMember = FamilyMember.fromJson(
      Map<String, dynamic>.from(resp['family_member'] as Map),
    );
    final headMember = Member.fromJson(
      Map<String, dynamic>.from(resp['head_member'] as Map),
    );
    await Repository.instance.upsertMemberInCache(headMember);

    unawaited(
      Repository.instance.recordAuditLog(
        action: 'FAMILY_LOGIN',
        actor: '${familyMember.name} (${familyMember.id})',
        details:
            'Family member ${familyMember.name} (${familyMember.id}) logged in under Family Head ${headMember.fullName} (${headMember.id})',
        category: 'auth',
        suspicious: false,
        backendAlreadyLogs: true,
      ),
    );
    _countdownTimer?.cancel();

    if (!mounted) return;
    if (!headMember.verified) {
      _fadeNavigateReplace(
        PendingVerificationScreen(
          pendingMember: headMember,
          phone10: headMember.phone,
        ),
      );
      return;
    }

    await Repository.instance.setLoggedInFamilyMember(familyMember, headMember);
    if (!mounted) return;
    _fadeNavigateReplace(const DashboardScreen());
  }

  Route<T> _buildSmoothRoute<T>(Widget destination, {int durationMs = 480}) {
    return PageRouteBuilder<T>(
      transitionDuration: Duration(milliseconds: durationMs),
      reverseTransitionDuration: Duration(milliseconds: (durationMs * 0.85).round()),
      pageBuilder: (context, animation, secondaryAnimation) => destination,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 0.035),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Future<void> _fadeNavigateReplace(Widget destination) async {
    final actor = Repository.instance.activeActorLabel;
    final subtitle = actor.isNotEmpty
        ? 'Welcome, $actor • Entering Dashboard...'
        : 'Entering SLPS Vapi Dashboard...';
    await AuthTransitionOverlay.playConfirm(
      context,
      title: 'Authentication Confirmed',
      subtitle: subtitle,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      _buildSmoothRoute(destination, durationMs: 520),
    );
  }

  void _openRegister() {
    Navigator.of(context).push(
      _buildSmoothRoute(const RegisterScreen(), durationMs: 440),
    );
  }

  Widget _buildSlidingToggle({
    required bool isSecondSelected,
    required String firstLabel,
    required String secondLabel,
    IconData? firstIcon,
    IconData? secondIcon,
    VoidCallback? onFirstTap,
    VoidCallback? onSecondTap,
    bool isSecondLoading = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pillWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: isSecondSelected
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    width: pillWidth,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue,
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onFirstTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (firstIcon != null) ...[
                              Icon(
                                firstIcon,
                                size: 15,
                                color: !isSecondSelected
                                    ? Colors.white
                                    : AppTheme.ink,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 220),
                                style: GoogleFonts.dmSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: !isSecondSelected
                                      ? Colors.white
                                      : AppTheme.ink,
                                ),
                                child: Text(
                                  firstLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onSecondTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: isSecondLoading
                            ? const Center(
                                child: SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (secondIcon != null) ...[
                                    Icon(
                                      secondIcon,
                                      size: 15,
                                      color: isSecondSelected
                                          ? Colors.white
                                          : AppTheme.ink,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: AnimatedDefaultTextStyle(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: isSecondSelected
                                            ? Colors.white
                                            : AppTheme.ink,
                                      ),
                                      child: Text(
                                        secondLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pagePad = AppResponsive.pagePadding(context);
    final cardPad = AppResponsive.isCompactPhone(context) ? 16.0 : 24.0;
    final isCompact = AppResponsive.isCompactPhone(context);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: ReflectiveBlueBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: pagePad,
                vertical: AppResponsive.isShortScreen(context) ? 14 : 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: GlassCard(
                  padding: EdgeInsets.all(cardPad),
                  borderRadius: 18,
                  enableBlur: false,
                  colorSpec: AppTheme.cardSpecAt(0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Emblem & Brand Header
                      Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.paper,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.line,
                              width: 1.2,
                            ),
                          ),
                          child: Image.asset(
                            'assets/images/logo.webp',
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Container(
                              decoration: BoxDecoration(
                                color: AppTheme.greenDark,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'SLPS',
                                style: GoogleFonts.dmSans(
                                  color: Colors.white,
                                  fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      const SizedBox(height: 14),
                      Text(
                        'SLPS VAPI',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Saurashtra Leuva Patel Samaj',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: AppTheme.green,
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 14),

                    // Clean 2-Tab Switcher: Member Login vs Family Login
                    _buildSlidingToggle(
                      isSecondSelected: _isFamilyLoginMode,
                      firstLabel: 'Member Login',
                      secondLabel: 'Family Login',
                      firstIcon: Icons.person_outline_rounded,
                      secondIcon: Icons.family_restroom_outlined,
                      onFirstTap: (_isVerifying || !_isFamilyLoginMode)
                          ? null
                          : _toggleFamilyLoginMode,
                      onSecondTap: (_isVerifying || _isFamilyLoginMode)
                          ? null
                          : _toggleFamilyLoginMode,
                    ),
                    const SizedBox(height: 16),

                    AnimatedSize(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) {
                          return FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: Offset(
                                  _isFamilyLoginMode ? 0.04 : -0.04,
                                  0.0,
                                ),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          );
                        },
                        child: Column(
                          key: ValueKey('mode-$_isFamilyLoginMode-$_useOtpMode'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                          Text(
                            _isFamilyLoginMode ? 'Family Login' : 'Member Login',
                            style: GoogleFonts.dmSans(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isFamilyLoginMode
                                ? 'Sign in with your Family ID and your Family Head\'s Date of Birth.'
                                : (_useOtpMode
                                    ? 'Verify your 10-digit mobile number with OTP to continue.'
                                    : 'Sign in with your 10-digit mobile number and password.'),
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                          const SizedBox(height: 16),

                      if (_isFamilyLoginMode) ...[
                        Text(
                          'Family ID',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _familyIdController,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(24),
                          ],
                          decoration: InputDecoration(
                            hintText: 'e.g. S1528A',
                            prefixIcon: Icon(
                              Icons.badge_outlined,
                              size: 18,
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                      ] else ...[
                        // Mobile Number Input (+ Get Code button when in OTP mode)
                        Text(
                          Repository.instance.isChiefAdminUsernameNumeric
                              ? 'Phone Number'
                              : 'Phone Number / Username',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _phoneController,
                                keyboardType:
                                    Repository
                                        .instance
                                        .isChiefAdminUsernameNumeric
                                    ? TextInputType.number
                                    : TextInputType.text,
                                inputFormatters:
                                    Repository
                                        .instance
                                        .isChiefAdminUsernameNumeric
                                    ? [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(10),
                                      ]
                                    : [LengthLimitingTextInputFormatter(32)],
                                decoration: InputDecoration(
                                  hintText:
                                      Repository
                                          .instance
                                          .isChiefAdminUsernameNumeric
                                      ? '10-digit mobile'
                                      : '10-digit mobile or username',
                                  prefixIcon: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 12,
                                      right: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '+91',
                                          style: GoogleFonts.dmSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 1,
                                          height: 20,
                                          color: AppTheme.line,
                                        ),
                                      ],
                                    ),
                                  ),
                                  prefixIconConstraints: const BoxConstraints(
                                    minWidth: 0,
                                    minHeight: 0,
                                  ),
                                ),
                              ),
                            ),
                            if (_useOtpMode) ...[
                              SizedBox(width: isCompact ? 8 : 10),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 76,
                                  minHeight: 50,
                                ),
                                child: ElevatedButton(
                                  onPressed:
                                      (_isSendingOtp || _cooldownSeconds > 0)
                                      ? null
                                      : _handleGetCode,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.greenDark,
                                    foregroundColor: AppTheme.onPrimary,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompact ? 10 : 14,
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: _isSendingOtp
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _cooldownSeconds > 0
                                                ? '${_cooldownSeconds}s'
                                                : (_otpRequested
                                                      ? 'Resend'
                                                      : 'Get Code'),
                                            style: GoogleFonts.dmSans(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),

                      if (!_useOtpMode || _isFamilyLoginMode) ...[
                        // Password Field (Default)
                        Text(
                          _isFamilyLoginMode
                              ? 'Password (Family Head DOB)'
                              : 'Password',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          onSubmitted: (_) => _handleLogin(),
                          style: GoogleFonts.dmSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                          decoration: InputDecoration(
                            prefixIcon: Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: AppTheme.muted,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 18,
                                color: AppTheme.muted,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            hintText: _isFamilyLoginMode
                                ? 'Enter Family Head DOB (ddmmyyyy)'
                                : 'Enter password (ddmmyyyy)',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isFamilyLoginMode
                              ? 'Use your Family Head\'s Date of Birth in ddmmyyyy format (e.g., 01112006 for 1 November 2006).'
                              : 'Password format: Date of Birth in ddmmyyyy (e.g., 01112006 for 1 November 2006).',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.muted,
                            height: 1.35,
                          ),
                        ),
                        if (!_isFamilyLoginMode) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotPasswordDialog,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Forget password ?',
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ] else ...[
                        // 6-digit OTP Box (OTP Mode)
                        Text(
                          '6-Digit OTP Code',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onSubmitted: (_) => _handleLogin(),
                          style: GoogleFonts.dmSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 5,
                            color: AppTheme.ink,
                          ),
                          decoration: InputDecoration(
                            prefixIcon: Icon(
                              Icons.password_rounded,
                              size: 18,
                              color: AppTheme.muted,
                            ),
                            hintText: '• • • • • •',
                          ),
                        ),

                        if (_otpRequested) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                _expirySeconds > 0
                                    ? 'OTP expires in ${_formatMmSs(_expirySeconds)}'
                                    : 'OTP expired — tap Resend OTP',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _expirySeconds > 0
                                      ? AppTheme.green
                                      : AppTheme.danger,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: (_cooldownSeconds == 0 && !_isSendingOtp)
                                    ? _handleGetCode
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    _cooldownSeconds > 0
                                        ? 'Resend in ${_cooldownSeconds}s'
                                        : 'Resend OTP',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _cooldownSeconds > 0
                                          ? AppTheme.muted
                                          : AppTheme.greenDark,
                                      decoration: _cooldownSeconds > 0
                                          ? TextDecoration.none
                                          : TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],

                      if (!_isFamilyLoginMode) ...[
                        const SizedBox(height: 12),

                        // Password / OTP Toggle (Default selected to Password)
                        _buildSlidingToggle(
                          isSecondSelected: _useOtpMode,
                          firstLabel: 'Password',
                          secondLabel: 'OTP',
                          onFirstTap: _switchToPasswordMode,
                          onSecondTap: _isSendingOtp ? null : _switchToOtpMode,
                          isSecondLoading: _isSendingOtp,
                        ),
                      ],

                      // Inline Success / Error Feedback
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _isError
                                ? AppTheme.dangerLight
                                : AppTheme.greenLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _isError
                                  ? AppTheme.danger.withValues(alpha: 0.35)
                                  : AppTheme.green.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _isError
                                    ? Icons.error_outline_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 18,
                                color: _isError
                                    ? AppTheme.danger
                                    : AppTheme.greenDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _statusMessage!,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    color: _isError
                                        ? AppTheme.danger
                                        : AppTheme.greenDark,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isVerifying ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.greenDark,
                            foregroundColor: AppTheme.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _isVerifying
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Login',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 16),
                      if (_isFamilyLoginMode)
                        Text(
                          'Family accounts are login-only (added by your Family Head).',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              "Didn't have an account? ",
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                color: AppTheme.muted,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: _openRegister,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                child: Text(
                                  'Register here',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.greenDark,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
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