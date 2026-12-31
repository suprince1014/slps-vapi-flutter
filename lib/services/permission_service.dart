import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../theme/app_theme.dart';
import '../widgets/blurred_dialog.dart';

/// Central runtime permission gate for Files/Photos, Camera, and Notifications.
/// Ensures the app never accesses device files, camera, or notifications
/// unless the corresponding system permission is granted.
class AppPermissionService {
  AppPermissionService._();

  static bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Checks and requests Files / Photos permission before accessing device storage.
  /// Returns `true` only when permission is granted; otherwise shows a clear
  /// prompt and returns `false` so no device files can be read.
  static Future<bool> ensureFilesPermission(BuildContext context) async {
    if (!_isMobilePlatform) return true;

    try {
      var photosStatus = await Permission.photos.status;
      var storageStatus = await Permission.storage.status;
      if (photosStatus.isGranted ||
          photosStatus.isLimited ||
          storageStatus.isGranted) {
        return true;
      }

      if (!photosStatus.isPermanentlyDenied) {
        photosStatus = await Permission.photos.request();
        if (photosStatus.isGranted || photosStatus.isLimited) {
          return true;
        }
      }

      if (!storageStatus.isPermanentlyDenied) {
        storageStatus = await Permission.storage.request();
        if (storageStatus.isGranted) {
          return true;
        }
      }

      final permanentlyDenied =
          photosStatus.isPermanentlyDenied || storageStatus.isPermanentlyDenied;

      if (context.mounted) {
        await _showPermissionBlockedDialog(
          context,
          title: 'Files & Media Permission Required',
          message:
              'Please allow Files / Photos permission to browse and upload files from your device.',
          permanentlyDenied: permanentlyDenied,
        );
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Checks and requests Camera permission before opening any camera view.
  static Future<bool> ensureCameraPermission(BuildContext context) async {
    if (!_isMobilePlatform) return true;

    try {
      var status = await Permission.camera.status;
      if (status.isGranted) return true;

      if (!status.isPermanentlyDenied) {
        status = await Permission.camera.request();
        if (status.isGranted) return true;
      }

      if (context.mounted) {
        await _showPermissionBlockedDialog(
          context,
          title: 'Camera Permission Required',
          message:
              'Please allow Camera permission in your device settings before opening the scanner.',
          permanentlyDenied: status.isPermanentlyDenied,
        );
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Returns whether Notification permission is currently granted on mobile.
  static Future<bool> isNotificationGranted() async {
    if (!_isMobilePlatform) return true;
    try {
      final status = await Permission.notification.status;
      if (status.isGranted || status.isProvisional) return true;
      if (Platform.isIOS) {
        final settings =
            await FirebaseMessaging.instance.getNotificationSettings();
        return settings.authorizationStatus ==
                AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _showPermissionBlockedDialog(
    BuildContext context, {
    required String title,
    required String message,
    required bool permanentlyDenied,
  }) {
    return showBlurredDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        title: Text(
          title,
          style: GoogleFonts.dmSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
        ),
        content: Text(
          message,
          style: GoogleFonts.dmSans(
            fontSize: 13.5,
            color: AppTheme.muted,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Not Now'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              if (permanentlyDenied) {
                await openAppSettings();
              } else {
                await openAppSettings();
              }
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}
