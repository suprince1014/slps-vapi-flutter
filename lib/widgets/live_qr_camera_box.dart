import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';

/// Live camera QR code scanner box with permission handling, laser animation,
/// torch toggle, and camera flip controls.
class LiveQrCameraBox extends StatefulWidget {
  final ValueChanged<String> onQrDetected;
  final String permissionSubtitle;
  final String activePillText;
  final double? height;

  const LiveQrCameraBox({
    super.key,
    required this.onQrDetected,
    this.permissionSubtitle =
        'Camera access is required to scan member Digital ID cards',
    this.activePillText = 'Camera Active • Align Member or Family QR',
    this.height,
  });

  @override
  State<LiveQrCameraBox> createState() => _LiveQrCameraBoxState();
}

class _LiveQrCameraBoxState extends State<LiveQrCameraBox>
    with SingleTickerProviderStateMixin {
  MobileScannerController? _controller;
  late AnimationController _laserCtrl;
  bool _hasPermission = false;
  bool _checkedPermission = false;
  bool _isProcessing = false;
  bool _isTorchOn = false;

  @override
  void initState() {
    super.initState();
    _laserCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _checkAndInitCamera();
  }

  Future<void> _checkAndInitCamera() async {
    final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    if (!isMobile) {
      _setupController();
      return;
    }
    try {
      final status = await Permission.camera.status;
      if (status.isGranted) {
        _setupController();
      } else {
        final req = await Permission.camera.request();
        if (req.isGranted) {
          _setupController();
        } else if (mounted) {
          setState(() {
            _hasPermission = false;
            _checkedPermission = true;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasPermission = false;
          _checkedPermission = true;
        });
      }
    }
  }

  void _setupController() {
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
      autoStart: true,
    );
    if (mounted) {
      setState(() {
        _hasPermission = true;
        _checkedPermission = true;
      });
    }
  }

  @override
  void dispose() {
    _laserCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final boxHeight = widget.height ?? AppResponsive.qrCameraHeight(context);
    final laserTravel = (boxHeight - 70).clamp(40.0, 140.0);

    if (!_checkedPermission) {
      return Container(
        height: boxHeight,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF141A16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.line),
        ),
        child: Center(
          child: CircularProgressIndicator(
            color: AppTheme.green,
            strokeWidth: 2.5,
          ),
        ),
      );
    }

    if (!_hasPermission) {
      return Container(
        height: boxHeight,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF141A16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.line),
        ),
        padding: const EdgeInsets.all(14),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.camera_alt_outlined,
                  color: Color(0xFFF87171),
                  size: 32,
                ),
                const SizedBox(height: 6),
                Text(
                  'Camera Permission Required',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.permissionSubtitle,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.greenDark,
                        foregroundColor: AppTheme.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      icon: const Icon(Icons.check, size: 14),
                      label: Text(
                        'Allow Access',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () async {
                        final res = await Permission.camera.request();
                        if (res.isGranted) {
                          _setupController();
                        } else if (res.isPermanentlyDenied) {
                          await openAppSettings();
                        }
                      },
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white30),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: () => openAppSettings(),
                      child: Text(
                        'Settings',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: boxHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF141A16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_controller != null)
              MobileScanner(
                controller: _controller,
                fit: BoxFit.cover,
                errorBuilder: (context, error) {
                  return Container(
                    color: const Color(0xFF141A16),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.videocam_off_outlined,
                          color: Colors.white70,
                          size: 36,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Camera Feed Unavailable',
                          style: GoogleFonts.dmSans(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Use manual ID lookup below to scan a profile.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(
                            color: Colors.white60,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  );
                },
                onDetect: (capture) {
                  if (_isProcessing) return;
                  final barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty) {
                    final raw = barcodes.first.rawValue;
                    if (raw != null && raw.trim().isNotEmpty) {
                      _isProcessing = true;
                      widget.onQrDetected(raw.trim());
                    }
                  }
                },
              ),

            // Reticle Corner Borders
            Positioned(
              top: 22,
              left: 32,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Color(0xFF4ADE80), width: 3),
                    left: BorderSide(color: Color(0xFF4ADE80), width: 3),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 22,
              right: 32,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Color(0xFF4ADE80), width: 3),
                    right: BorderSide(color: Color(0xFF4ADE80), width: 3),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 22,
              left: 32,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF4ADE80), width: 3),
                    left: BorderSide(color: Color(0xFF4ADE80), width: 3),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 22,
              right: 32,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF4ADE80), width: 3),
                    right: BorderSide(color: Color(0xFF4ADE80), width: 3),
                  ),
                ),
              ),
            ),

            // Scanning Laser Line
            AnimatedBuilder(
              animation: _laserCtrl,
              builder: (context, child) {
                return Positioned(
                  top: 28 + (laserTravel * _laserCtrl.value),
                  left: 40,
                  right: 40,
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4ADE80),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4ADE80).withOpacity(0.85),
                          blurRadius: 8,
                          spreadRadius: 1.5,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // Flashlight & Camera Flip Controls
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Flashlight',
                      icon: Icon(
                        _isTorchOn ? Icons.flash_on : Icons.flash_off,
                        color: _isTorchOn
                            ? const Color(0xFFFBBF24)
                            : Colors.white,
                        size: 18,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: const EdgeInsets.all(6),
                      onPressed: () async {
                        try {
                          await _controller?.toggleTorch();
                          setState(() => _isTorchOn = !_isTorchOn);
                        } catch (_) {}
                      },
                    ),
                    IconButton(
                      tooltip: 'Flip Camera',
                      icon: const Icon(
                        Icons.flip_camera_ios,
                        color: Colors.white,
                        size: 18,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: const EdgeInsets.all(6),
                      onPressed: () async {
                        try {
                          await _controller?.switchCamera();
                        } catch (_) {}
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Live Indicator Pill
            Positioned(
              bottom: 8,
              left: 12,
              right: 12,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24, width: 0.6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.activePillText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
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
      ),
    );
  }
}