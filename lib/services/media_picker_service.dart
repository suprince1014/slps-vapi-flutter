import 'package:flutter/services.dart';

class MediaPickerService {
  static const MethodChannel _channel = MethodChannel('slps.vapi/media');

  /// Picks an image from the device gallery (Android) and returns a compact
  /// `data:image/jpeg;base64,...` URI suitable for storing in Google Sheets
  /// and rendering across devices. Returns `null` if cancelled or unsupported.
  static Future<String?> pickImageAsDataUri() async {
    try {
      final result = await _channel.invokeMethod<String>('pickImageBase64');
      if (result == null || result.trim().isEmpty) return null;
      return result.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
