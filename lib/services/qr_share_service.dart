import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_toast.dart';
import '../widgets/processing_overlay.dart';

class QrShareService {
  static const MethodChannel _channel = MethodChannel('slps.vapi/media');

  static String buildShareCaption({
    required String fullName,
    required String id,
    String subtitle = '',
  }) {
    final lines = <String>[
      '*SLPS VAPI Digital ID Pass*',
      'Name: $fullName',
      'ID: $id',
      if (subtitle.trim().isNotEmpty) subtitle.trim(),
      'Present this QR code or ID at SLPS Vapi events for quick check-in.',
    ];
    return lines.join('\n');
  }

  /// Renders a high-contrast white-padded PNG image of [qrPayload].
  static Future<Uint8List?> buildQrPngBytes(
    String qrPayload, {
    Color? eyeColor,
    double size = 560,
  }) async {
    try {
      const padding = 40.0;
      final qrSize = size - padding * 2;
      final painter = QrPainter(
        data: qrPayload,
        version: QrVersions.auto,
        gapless: false,
        eyeStyle: QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: eyeColor ?? AppTheme.greenDark,
        ),
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: AppTheme.ink,
        ),
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size, size),
        Paint()..color = Colors.white,
      );
      canvas.save();
      canvas.translate(padding, padding);
      painter.paint(canvas, Size(qrSize, qrSize));
      canvas.restore();

      final picture = recorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Shares the rendered QR code image + caption to WhatsApp on Android,
  /// falling back to a WhatsApp text link (`wa.me`) if needed.
  static Future<void> shareQrToWhatsApp(
    BuildContext context, {
    required String qrPayload,
    required String fullName,
    required String id,
    String subtitle = '',
    Color? eyeColor,
  }) async {
    final caption = buildShareCaption(
      fullName: fullName,
      id: id,
      subtitle: subtitle,
    );

    final shared = await ProcessingController.run(() async {
      final bytes = await buildQrPngBytes(qrPayload, eyeColor: eyeColor);
      if (bytes != null && bytes.isNotEmpty) {
        try {
          final ok = await _channel.invokeMethod<bool>(
            'shareImageToWhatsApp',
            {
              'bytes': bytes,
              'fileName': 'slps_qr_${id.isNotEmpty ? id : fullName}',
              'text': caption,
            },
          );
          if (ok == true) return true;
        } on MissingPluginException {
          // Fallback to URL launch on non-Android targets
        } on PlatformException {
          // Fallback to URL launch
        }
      }

      final uri = Uri.parse(
        'https://wa.me/?text=${Uri.encodeComponent(caption)}',
      );
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return true;
        }
      } catch (_) {}
      return false;
    });

    if (!shared && context.mounted) {
      showGlassAlert(
        context,
        'Could not open WhatsApp on this device.',
        isError: true,
      );
    }
  }
}
