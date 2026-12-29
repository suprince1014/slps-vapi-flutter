import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/glass_toast.dart';

const MethodChannel _emailChannel = MethodChannel('slps.vapi/email');

/// Opens the native dialer for [phone], showing a toast alert on failure when
/// [context] is mounted.
Future<void> launchPhoneCall(BuildContext context, String phone) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) return;
  final uri = Uri.parse('tel:$clean');
  try {
    final launched = await launchUrl(uri);
    if (!launched && context.mounted) {
      showGlassAlert(context, 'Could not launch dialer for $phone', isError: true);
    }
  } catch (_) {
    if (context.mounted) {
      showGlassAlert(context, 'Could not launch dialer for $phone', isError: true);
    }
  }
}

/// Opens Gmail directly on Android, or falls back to `mailto:` and Gmail Web.
Future<void> launchEmailCompose(BuildContext context, String email) async {
  final clean = email.trim();
  if (clean.isEmpty) return;

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      final opened = await _emailChannel.invokeMethod<bool>(
        'openGmail',
        {'email': clean},
      );
      if (opened == true) return;
    } catch (_) {}
  }

  final mailtoUri = Uri(scheme: 'mailto', path: clean);
  try {
    if (await launchUrl(mailtoUri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}

  final gmailWebUri = Uri.parse(
    'https://mail.google.com/mail/?view=cm&fs=1&to=${Uri.encodeComponent(clean)}',
  );
  try {
    if (await launchUrl(gmailWebUri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}

  if (context.mounted) {
    showGlassAlert(context, 'Could not open Gmail for $clean', isError: true);
  }
}

/// Opens an external social media or sponsor URL (Instagram, Facebook, etc.).
Future<void> launchExternalSocialUrl(
  BuildContext context,
  String rawUrl, {
  String label = 'link',
}) async {
  var clean = rawUrl.trim();
  if (clean.isEmpty) return;
  if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
    clean = 'https://$clean';
  }
  final uri = Uri.tryParse(clean);
  if (uri == null) {
    if (context.mounted) {
      showGlassAlert(context, 'Invalid $label URL', isError: true);
    }
    return;
  }
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      showGlassAlert(context, 'Could not open $label', isError: true);
    }
  } catch (_) {
    if (context.mounted) {
      showGlassAlert(context, 'Could not open $label', isError: true);
    }
  }
}
