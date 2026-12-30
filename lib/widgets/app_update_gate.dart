import 'dart:io' show Platform;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/app_version_service.dart';
import '../theme/app_theme.dart';

/// Global non-dismissible gate that blocks the entire app with a system-styled
/// force-update popup whenever [AppVersionService.isUpdateAvailable] is true.
class AppUpdateGate extends StatelessWidget {
  final Widget child;

  const AppUpdateGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppVersionService.instance,
      builder: (context, _) {
        final service = AppVersionService.instance;
        final info = service.latestInfo;
        final showForcePopup =
            service.isUpdateAvailable && info != null && info.forceUpdate;

        return Stack(
          children: [
            child,
            if (showForcePopup)
              Positioned.fill(
                child: PopScope(
                  canPop: false,
                  child: _ForceUpdateOverlay(info: info),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ForceUpdateOverlay extends StatefulWidget {
  final AppUpdateInfo info;

  const _ForceUpdateOverlay({required this.info});

  @override
  State<_ForceUpdateOverlay> createState() => _ForceUpdateOverlayState();
}

class _ForceUpdateOverlayState extends State<_ForceUpdateOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  bool _isLaunchingStore = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutBack,
      ),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleUpdateTap() async {
    if (_isLaunchingStore) return;
    setState(() {
      _isLaunchingStore = true;
      _errorMessage = null;
    });
    final opened = await AppVersionService.instance.openStoreForUpdate();
    if (!mounted) return;
    setState(() {
      _isLaunchingStore = false;
      if (!opened) {
        _errorMessage =
            'Unable to open the store link. Please update the app from your device store.';
      }
    });
  }

  Future<void> _handleCancelTap() async {
    await AppVersionService.instance.closeAppForMandatoryUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark;
    final isIos = !kIsWeb && Platform.isIOS;
    final storeName = isIos ? 'App Store' : 'Play Store';
    final service = AppVersionService.instance;
    final info = widget.info;

    return FadeTransition(
      opacity: _fadeAnim,
      child: Stack(
        children: [
          // Non-dismissible dimmed & blurred backdrop matching showBlurredDialog
          ModalBarrier(
            dismissible: false,
            color: Colors.black.withValues(alpha: isDark ? 0.72 : 0.54),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 24,
                ),
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 410),
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF10131A)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF25324B)
                                : AppTheme.line,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.55 : 0.18,
                              ),
                              blurRadius: 32,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top Royal Blue System Header
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                22,
                                22,
                                20,
                              ),
                              decoration: BoxDecoration(
                                gradient: isDark
                                    ? const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFF0E1B33),
                                          Color(0xFF15294D),
                                        ],
                                      )
                                    : AppTheme.royalBlueGradient,
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.32,
                                        ),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.system_update_rounded,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'REQUIRED UPDATE',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Update Available',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.fraunces(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'A newer version of SLPS Vapi is required to continue using the application.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 13,
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Body
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                18,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Version Comparison Strip
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF161C28)
                                          : AppTheme.blueLight,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppTheme.primaryBlue.withValues(
                                          alpha: 0.22,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _VersionColumn(
                                          label: 'Current',
                                          version:
                                              info.latestVersion ==
                                                      service.installedVersion
                                                  ? 'v${service.installedVersion} (${service.installedBuild})'
                                                  : 'v${service.installedVersion}',
                                          isHighlighted: false,
                                        ),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: AppTheme.primaryBlue,
                                        ),
                                        _VersionColumn(
                                          label: 'Latest',
                                          version:
                                              info.latestVersion ==
                                                      service.installedVersion
                                                  ? 'Build ${info.latestBuild}'
                                                  : 'v${info.latestVersion}',
                                          isHighlighted: true,
                                        ),
                                      ],
                                    ),
                                  ),

                                  if (info.releaseNotes.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(13),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF141822)
                                            : AppTheme.paper,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppTheme.line,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.auto_awesome_rounded,
                                                size: 14,
                                                color: AppTheme.primaryBlue,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                "What's New",
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.ink,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            info.releaseNotes,
                                            style: GoogleFonts.dmSans(
                                              fontSize: 12.5,
                                              color: AppTheme.muted,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  if (_errorMessage != null) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.dangerLight,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppTheme.danger.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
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

                                  const SizedBox(height: 18),

                                  // Action Buttons: Update (Primary) & Cancel (Closes App)
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: OutlinedButton(
                                          onPressed: _isLaunchingStore
                                              ? null
                                              : _handleCancelTap,
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppTheme.muted,
                                            side: BorderSide(
                                              color: AppTheme.line,
                                              width: 1.2,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          child: Text(
                                            'Cancel',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 3,
                                        child: ElevatedButton.icon(
                                          onPressed: _isLaunchingStore
                                              ? null
                                              : _handleUpdateTap,
                                          icon: _isLaunchingStore
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : Icon(
                                                  isIos
                                                      ? Icons.apple_rounded
                                                      : Icons.shop_rounded,
                                                  size: 18,
                                                ),
                                          label: Text(
                                            _isLaunchingStore
                                                ? 'Opening...'
                                                : 'Update',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                AppTheme.primaryBlue,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Redirects to $storeName • Cancel closes the app',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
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
          ),
        ],
      ),
    );
  }
}

class _VersionColumn extends StatelessWidget {
  final String label;
  final String version;
  final bool isHighlighted;

  const _VersionColumn({
    required this.label,
    required this.version,
    required this.isHighlighted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          isHighlighted ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: GoogleFonts.dmSans(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          version,
          style: GoogleFonts.dmSans(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: isHighlighted ? AppTheme.primaryBlue : AppTheme.ink,
          ),
        ),
      ],
    );
  }
}
