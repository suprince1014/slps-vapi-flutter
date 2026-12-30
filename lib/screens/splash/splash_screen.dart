import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../../services/app_version_service.dart';
import '../../services/repository.dart';
import '../../widgets/glass_card.dart';
import '../admin/admin_dashboard_screen.dart';
import '../auth/login_screen.dart';
import '../dashboard/dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoAnimController;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoFadeAnimation;

  late AnimationController _progressAnimController;
  late Animation<double> _progressAnimation;

  int _displayPercent = 0;
  String _statusText = 'Initializing heritage portal...';

  @override
  void initState() {
    super.initState();

    // 1. Logo entrance animation
    _logoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _logoScaleAnimation = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoAnimController,
        curve: Curves.easeOutBack,
      ),
    );

    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoAnimController,
        curve: Curves.easeOut,
      ),
    );

    // 2. 0 to 100 Smooth Progress Bar Animation
    _progressAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );

    _progressAnimation = CurvedAnimation(
      parent: _progressAnimController,
      curve: Curves.easeInOutCubic,
    );

    _progressAnimController.addListener(() {
      final currentVal = (_progressAnimation.value * 100).toInt();
      if (currentVal != _displayPercent) {
        setState(() {
          _displayPercent = currentVal;
          if (_displayPercent < 25) {
            _statusText = 'Connecting to community network...';
          } else if (_displayPercent < 55) {
            _statusText = 'Loading member directory & records...';
          } else if (_displayPercent < 85) {
            _statusText = 'Syncing cultural notices & events...';
          } else if (_displayPercent < 100) {
            _statusText = 'Finalizing portal environment...';
          } else {
            _statusText = 'Welcome to SLPS Vapi';
          }
        });
      }
    });

    _startSequence();
  }

  void _startSequence() async {
    // Trigger version check immediately on app open in parallel with splash
    final versionCheckFuture = AppVersionService.instance.checkForUpdate(
      force: true,
    );

    // Start logo entrance
    _logoAnimController.forward();

    // Start progress bar with slight offset for realistic pacing
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    await _progressAnimController.forward();
    if (!mounted) return;

    // Wait briefly if version check is still in flight (max 1.5s)
    await versionCheckFuture.timeout(
      const Duration(milliseconds: 1500),
      onTimeout: () {},
    );
    if (!mounted) return;

    // Brief pause at 100% before cross-fading directly to next screen
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    _navigateToNext();
  }

  void _navigateToNext() {
    final user = Repository.instance.currentUser;
    final Widget nextScreen;
    if (Repository.instance.isChiefAdmin) {
      nextScreen = const AdminDashboardScreen();
    } else if (Repository.instance.isLoggedIn && (user?.verified ?? false)) {
      nextScreen = const DashboardScreen();
    } else {
      nextScreen = const LoginScreen();
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _logoAnimController.dispose();
    _progressAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: ReflectiveBlueBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final isShort = size.height < 640;
              final isCompact = size.width < 360;
              final emblemSize = isShort ? 88.0 : (isCompact ? 96.0 : 110.0);
              final auraSize = math.min(
                380.0,
                math.min(size.width * 0.92, size.height * 0.72),
              );

              return Stack(
                children: [
                  // Subtle background heritage pattern / radial aura
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        width: auraSize,
                        height: auraSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppTheme.surfaceAlt.withOpacity(0.85),
                              AppTheme.paper.withOpacity(0.0),
                            ],
                            radius: 0.75,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Scroll-safe layout so short screens (SE / S8 Active / landscape)
                  // never overflow or overlap the bottom credit pill.
                  SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: size.height),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.pagePadding(context) + 12,
                          vertical: isShort ? 12 : 24,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(height: 8),

                            // Main Centered Content
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // 1. APPLICATION LOGO WITH REVEAL ANIMATION
                                    AnimatedBuilder(
                                      animation: _logoAnimController,
                                      builder: (context, child) {
                                        return Opacity(
                                          opacity: _logoFadeAnimation.value,
                                          child: Transform.scale(
                                            scale: _logoScaleAnimation.value,
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: Column(
                                        children: [
                                          Container(
                                            width: emblemSize,
                                            height: emblemSize,
                                            padding: EdgeInsets.all(
                                              isShort ? 12 : 16,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.surfaceWhite,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: AppTheme.line,
                                                width: 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppTheme.ink
                                                      .withOpacity(0.06),
                                                  blurRadius: 24,
                                                  offset: const Offset(0, 8),
                                                ),
                                                BoxShadow(
                                                  color: AppTheme.terracotta
                                                      .withOpacity(0.06),
                                                  blurRadius: 36,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: Image.asset(
                                                'assets/images/logo.webp',
                                                fit: BoxFit.contain,
                                                errorBuilder:
                                                    (context, error, stackTrace) =>
                                                        Container(
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.greenDark,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    'SLPS',
                                                    style: GoogleFonts.dmSans(
                                                      color: Colors.white,
                                                      fontSize: 22,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(height: isShort ? 14 : 22),
                                          Text(
                                            'SLPS VAPI',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.dmSans(
                                              fontSize: isCompact ? 23 : 26,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 2.2,
                                              color: AppTheme.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'SAURASHTRA LEUVA PATEL SAMAJ',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.dmSans(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.8,
                                              color: AppTheme.green,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                width: 24,
                                                height: 1,
                                                color: AppTheme.terracotta,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'ESTD. 2007',
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.muted,
                                                  letterSpacing: 1.2,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                width: 24,
                                                height: 1,
                                                color: AppTheme.terracotta,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),

                                    SizedBox(height: isShort ? 24 : 44),

                                    // 2. 0 TO 100 SMOOTH ANIMATION BAR
                                    AnimatedBuilder(
                                      animation: _progressAnimController,
                                      builder: (context, child) {
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    _statusText,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.dmSans(
                                                      fontSize: 11.5,
                                                      color: AppTheme.muted,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  '$_displayPercent%',
                                                  style: GoogleFonts.dmSans(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.ink,
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Container(
                                              height: 5,
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: AppTheme.line,
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                              child: LayoutBuilder(
                                                builder:
                                                    (context, barConstraints) {
                                                  final fillWidth =
                                                      barConstraints.maxWidth *
                                                          _progressAnimation
                                                              .value;
                                                  return Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Container(
                                                      width: fillWidth,
                                                      height: 5,
                                                      decoration: BoxDecoration(
                                                        gradient:
                                                            LinearGradient(
                                                          colors: [
                                                            AppTheme.green,
                                                            AppTheme.greenDark,
                                                          ],
                                                        ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                          3,
                                                        ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: AppTheme
                                                                .greenDark
                                                                .withOpacity(
                                                              0.25,
                                                            ),
                                                            blurRadius: 4,
                                                            offset:
                                                                const Offset(
                                                              0,
                                                              1,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Bottom branding credit (subtle transparent text, no box)
                            Padding(
                              padding: const EdgeInsets.only(top: 18, bottom: 6),
                              child: Center(
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Powered By : ',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.4,
                                        color: AppTheme.muted.withValues(
                                          alpha: 0.55,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Suprince Kakadiya',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.4,
                                        color: AppTheme.greenDark.withValues(
                                          alpha: 0.65,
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
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
