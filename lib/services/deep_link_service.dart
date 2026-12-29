import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeepLinkTarget {
  final String type; // 'event' | 'notice' | 'social'
  final String id;

  const DeepLinkTarget({required this.type, required this.id});
}

/// Listens for incoming `slpsvapi://` and `https://.../open.php` deep links
/// from Android and exposes the latest [pendingTarget] to the UI.
class DeepLinkService {
  DeepLinkService._();
  static final DeepLinkService instance = DeepLinkService._();

  static const MethodChannel _channel = MethodChannel('slps.vapi/deeplink');

  final ValueNotifier<DeepLinkTarget?> pendingTarget =
      ValueNotifier<DeepLinkTarget?>(null);

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final raw = call.arguments?.toString() ?? '';
        _handleRawLink(raw);
      }
    });

    try {
      final initial = await _channel.invokeMethod<String>('getInitialLink');
      if (initial != null && initial.trim().isNotEmpty) {
        _handleRawLink(initial);
      }
    } catch (_) {}
  }

  void _handleRawLink(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return;
    final type = (uri.queryParameters['type'] ?? '').trim().toLowerCase();
    final id = (uri.queryParameters['id'] ?? '').trim();
    if (type.isNotEmpty) {
      pendingTarget.value = DeepLinkTarget(type: type, id: id);
    }
  }

  void clearPending() {
    pendingTarget.value = null;
  }
}
