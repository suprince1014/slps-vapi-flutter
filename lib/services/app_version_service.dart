import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'fcm_service.dart';
import 'sheet_api_service.dart';

class AppUpdateInfo {
  final String latestVersion;
  final int latestBuild;
  final String playStoreUrl;
  final String appStoreUrl;
  final String releaseNotes;
  final bool forceUpdate;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.playStoreUrl,
    required this.appStoreUrl,
    required this.releaseNotes,
    required this.forceUpdate,
  });

  String get versionTag => '$latestVersion+$latestBuild';

  String get targetStoreUrl {
    if (!kIsWeb && Platform.isIOS && appStoreUrl.trim().isNotEmpty) {
      return appStoreUrl.trim();
    }
    if (playStoreUrl.trim().isNotEmpty) {
      return playStoreUrl.trim();
    }
    return appStoreUrl.trim();
  }
}

/// Checks whether the installed app version is behind the published Play Store
/// / App Store version and triggers an in-app banner + local notification only
/// when the user is NOT up to date.
class AppVersionService extends ChangeNotifier {
  AppVersionService._();
  static final AppVersionService instance = AppVersionService._();

  /// Installed app version matching `pubspec.yaml` (`version: 1.0.7+7`).
  static const String currentVersion = '1.0.7';
  static const int currentBuild = 7;
  static String get currentVersionTag => '$currentVersion+$currentBuild';
  static String get displayVersion => currentVersion;

  static const String _notifiedVersionKey = 'slps_notified_update_version';

  @visibleForTesting
  String? debugCurrentVersionOverride;
  @visibleForTesting
  int? debugCurrentBuildOverride;

  String get installedVersion => debugCurrentVersionOverride ?? currentVersion;
  int get installedBuild => debugCurrentBuildOverride ?? currentBuild;

  AppUpdateInfo? _latestInfo;
  bool _dismissed = false;
  bool _isChecking = false;
  DateTime? _lastCheckedAt;

  AppUpdateInfo? get latestInfo => _latestInfo;
  bool get isDismissed => _dismissed;

  bool get isUpdateAvailable {
    final info = _latestInfo;
    if (info == null) return false;
    return isOutdatedVersion(
      latestVersion: info.latestVersion,
      latestBuild: info.latestBuild,
      currentVer: installedVersion,
      currentBld: installedBuild,
    );
  }

  bool get shouldShowBanner =>
      isUpdateAvailable && (!_dismissed || (_latestInfo?.forceUpdate ?? false));

  void dismissBanner() {
    if (_latestInfo?.forceUpdate ?? false) return;
    _dismissed = true;
    notifyListeners();
  }

  /// Returns `true` only when [latestVersion] / [latestBuild] is strictly newer
  /// than [currentVer] / [currentBld]. If the user is already up to date,
  /// returns `false`.
  static bool isOutdatedVersion({
    required String latestVersion,
    required int latestBuild,
    String currentVer = currentVersion,
    int currentBld = currentBuild,
  }) {
    final latestParts = _parseSemver(latestVersion);
    final currentParts = _parseSemver(currentVer);

    for (var i = 0; i < 3; i++) {
      if (currentParts[i] < latestParts[i]) return true;
      if (currentParts[i] > latestParts[i]) return false;
    }
    return currentBld < latestBuild;
  }

  static List<int> _parseSemver(String raw) {
    final cleaned = raw.split('+').first.replaceAll(RegExp(r'[^0-9.]'), '');
    final segments = cleaned.split('.').where((s) => s.isNotEmpty).toList();
    final out = <int>[0, 0, 0];
    for (var i = 0; i < 3 && i < segments.length; i++) {
      out[i] = int.tryParse(segments[i]) ?? 0;
    }
    return out;
  }

  Future<void> checkForUpdate({bool force = false}) async {
    if (_isChecking) return;
    if (!force &&
        _lastCheckedAt != null &&
        DateTime.now().difference(_lastCheckedAt!) <
            const Duration(minutes: 30)) {
      return;
    }

    _isChecking = true;
    try {
      final res = await SheetApiService.instance.fetchAppVersion();
      _lastCheckedAt = DateTime.now();
      if (res['status'] != 'success' || res['data'] is! Map) {
        return;
      }

      final data = Map<String, dynamic>.from(res['data'] as Map);
      final latestVersion = (data['latest_version'] ?? '').toString().trim();
      if (latestVersion.isEmpty) return;

      final latestBuild = data['latest_build'] is int
          ? data['latest_build'] as int
          : int.tryParse((data['latest_build'] ?? '1').toString()) ?? 1;

      final info = AppUpdateInfo(
        latestVersion: latestVersion,
        latestBuild: latestBuild,
        playStoreUrl: (data['play_store_url'] ?? '').toString().trim(),
        appStoreUrl: (data['app_store_url'] ?? '').toString().trim(),
        releaseNotes: (data['release_notes'] ?? '').toString().trim(),
        forceUpdate:
            data['force_update'] == true || data['force_update'] == '1',
      );

      final previousTag = _latestInfo?.versionTag;
      _latestInfo = info;
      if (previousTag != info.versionTag) {
        _dismissed = false;
      }
      notifyListeners();

      if (isUpdateAvailable) {
        await _notifyOnceIfOutdated(info);
      }
    } catch (_) {
      // Ignore silent network errors during background version check.
    } finally {
      _isChecking = false;
    }
  }

  Future<void> _notifyOnceIfOutdated(AppUpdateInfo info) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastNotified = prefs.getString(_notifiedVersionKey) ?? '';
      if (lastNotified == info.versionTag) return;

      await prefs.setString(_notifiedVersionKey, info.versionTag);
      await FcmService.instance.showAppUpdateNotification(
        version: info.latestVersion,
        releaseNotes: info.releaseNotes,
        storeUrl: info.targetStoreUrl,
      );
    } catch (_) {}
  }

  Future<bool> openStoreForUpdate([String? overrideUrl]) async {
    final rawUrl = (overrideUrl != null && overrideUrl.trim().isNotEmpty)
        ? overrideUrl.trim()
        : (_latestInfo?.targetStoreUrl ?? '');
    if (rawUrl.isEmpty) return false;
    try {
      final uri = Uri.parse(rawUrl);
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _latestInfo = null;
    _dismissed = false;
    _isChecking = false;
    _lastCheckedAt = null;
    debugCurrentVersionOverride = null;
    debugCurrentBuildOverride = null;
  }
}
