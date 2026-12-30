import 'dart:convert';
import 'dart:io' show Platform, exit;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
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

  static const String defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.slpsvapi.app';

  String get targetStoreUrl {
    if (!kIsWeb && Platform.isIOS && appStoreUrl.trim().isNotEmpty) {
      return appStoreUrl.trim();
    }
    if (playStoreUrl.trim().isNotEmpty) {
      return playStoreUrl.trim();
    }
    if (appStoreUrl.trim().isNotEmpty) {
      return appStoreUrl.trim();
    }
    return defaultPlayStoreUrl;
  }
}

/// Checks whether the installed app version is behind the published Play Store
/// / App Store version and triggers an in-app banner + local notification only
/// when the user is NOT up to date.
class AppVersionService extends ChangeNotifier {
  AppVersionService._();
  static final AppVersionService instance = AppVersionService._();

  /// Installed app version fallback matching `pubspec.yaml` (`version: 1.2.1+10`).
  static const String currentVersion = '1.2.1';
  static const int currentBuild = 10;
  static const String iosBundleId = 'com.slpsvapi.app';
  static String get currentVersionTag => '$currentVersion+$currentBuild';
  static String get displayVersion => currentVersion;

  static const String _notifiedVersionKey = 'slps_notified_update_version';

  String? _runtimeVersion;
  int? _runtimeBuild;

  @visibleForTesting
  String? debugCurrentVersionOverride;
  @visibleForTesting
  int? debugCurrentBuildOverride;
  @visibleForTesting
  VoidCallback? debugExitAppOverride;
  @visibleForTesting
  Future<bool> Function(String url)? debugLaunchStoreOverride;
  @visibleForTesting
  Future<AppUpdateInfo?> Function()? debugPlayStoreCheckOverride;
  @visibleForTesting
  bool? debugForceIosPlatformForTesting;
  @visibleForTesting
  http.Client? debugHttpClientOverride;

  String get installedVersion =>
      debugCurrentVersionOverride ?? _runtimeVersion ?? currentVersion;
  int get installedBuild =>
      debugCurrentBuildOverride ?? _runtimeBuild ?? currentBuild;

  Future<void> _ensurePackageInfoLoaded() async {
    if (_runtimeVersion != null && _runtimeBuild != null) return;
    if (debugCurrentVersionOverride != null || debugCurrentBuildOverride != null) {
      return;
    }
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        _runtimeVersion = info.version.trim();
      }
      final parsedBuild = int.tryParse(info.buildNumber.trim());
      if (parsedBuild != null && parsedBuild > 0) {
        _runtimeBuild = parsedBuild;
      }
    } catch (_) {
      // Fallback to static constants in tests or unsupported environments.
    }
  }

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
      await _ensurePackageInfoLoaded();

      // 1. Automatic direct store check (Google Play on Android / App Store on iOS)
      AppUpdateInfo? storeInfo;
      final isAndroid = !kIsWeb &&
          (debugForceIosPlatformForTesting != true) &&
          Platform.isAndroid;
      final isIos = (!kIsWeb && Platform.isIOS) ||
          (debugForceIosPlatformForTesting == true);

      if (isAndroid || debugPlayStoreCheckOverride != null) {
        storeInfo = await _checkGooglePlayStore();
      } else if (isIos) {
        storeInfo = await _checkAppleAppStore();
      }

      // 2. Backend check (complementary / fallback for sideloaded APKs & custom alerts)
      AppUpdateInfo? backendInfo;
      try {
        final res = await SheetApiService.instance.fetchAppVersion();
        if (res['status'] == 'success' || res['data'] is Map) {
          if (res['status'] == 'success' && res['data'] is Map) {
            final data = Map<String, dynamic>.from(res['data'] as Map);
            final latestVersion = (data['latest_version'] ?? '').toString().trim();
            if (latestVersion.isNotEmpty) {
              final latestBuild = data['latest_build'] is int
                  ? data['latest_build'] as int
                  : int.tryParse((data['latest_build'] ?? '1').toString()) ?? 1;
              backendInfo = AppUpdateInfo(
                latestVersion: latestVersion,
                latestBuild: latestBuild,
                playStoreUrl: (data['play_store_url'] ?? '').toString().trim(),
                appStoreUrl: (data['app_store_url'] ?? '').toString().trim(),
                releaseNotes: (data['release_notes'] ?? '').toString().trim(),
                forceUpdate:
                    data['force_update'] == true || data['force_update'] == '1',
              );
            }
          }
        }
      } catch (_) {}

      _lastCheckedAt = DateTime.now();

      final chosenInfo = _pickBestUpdateInfo(storeInfo, backendInfo);
      if (chosenInfo == null) return;

      final previousTag = _latestInfo?.versionTag;
      _latestInfo = chosenInfo;
      if (previousTag != chosenInfo.versionTag) {
        _dismissed = false;
      }
      notifyListeners();

      if (isUpdateAvailable) {
        await _notifyOnceIfOutdated(chosenInfo);
      }
    } catch (_) {
      // Ignore silent network errors during background version check.
    } finally {
      _isChecking = false;
    }
  }

  AppUpdateInfo? _pickBestUpdateInfo(
    AppUpdateInfo? storeInfo,
    AppUpdateInfo? backendInfo,
  ) {
    if (storeInfo == null) return backendInfo;
    if (backendInfo == null) return storeInfo;

    final storeOutdated = isOutdatedVersion(
      latestVersion: storeInfo.latestVersion,
      latestBuild: storeInfo.latestBuild,
      currentVer: installedVersion,
      currentBld: installedBuild,
    );
    final backendOutdated = isOutdatedVersion(
      latestVersion: backendInfo.latestVersion,
      latestBuild: backendInfo.latestBuild,
      currentVer: installedVersion,
      currentBld: installedBuild,
    );

    if (storeOutdated && !backendOutdated) return storeInfo;
    if (backendOutdated && !storeOutdated) return backendInfo;
    if (storeOutdated && backendOutdated) {
      // Prefer store info for URL/version, enrich with backend release notes if empty
      return AppUpdateInfo(
        latestVersion: storeInfo.latestVersion.startsWith('Build ')
            ? backendInfo.latestVersion
            : storeInfo.latestVersion,
        latestBuild: storeInfo.latestBuild > backendInfo.latestBuild
            ? storeInfo.latestBuild
            : backendInfo.latestBuild,
        playStoreUrl: storeInfo.playStoreUrl.isNotEmpty
            ? storeInfo.playStoreUrl
            : backendInfo.playStoreUrl,
        appStoreUrl: storeInfo.appStoreUrl.isNotEmpty
            ? storeInfo.appStoreUrl
            : backendInfo.appStoreUrl,
        releaseNotes: storeInfo.releaseNotes.isNotEmpty
            ? storeInfo.releaseNotes
            : backendInfo.releaseNotes,
        forceUpdate: true,
      );
    }
    return storeInfo;
  }

  Future<AppUpdateInfo?> _checkGooglePlayStore() async {
    if (debugPlayStoreCheckOverride != null) {
      return await debugPlayStoreCheckOverride!.call();
    }
    try {
      final updateInfo = await InAppUpdate.checkForUpdate();
      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        final availableCode =
            updateInfo.availableVersionCode ?? (installedBuild + 1);
        return AppUpdateInfo(
          latestVersion: installedVersion,
          latestBuild: availableCode,
          playStoreUrl: AppUpdateInfo.defaultPlayStoreUrl,
          appStoreUrl: '',
          releaseNotes:
              'A new version (Build $availableCode) is available on Google Play.',
          forceUpdate: true,
        );
      }
    } catch (_) {
      // Expected on sideloaded APKs, emulators without Play Store, or offline.
    }
    return null;
  }

  Future<AppUpdateInfo?> _checkAppleAppStore() async {
    try {
      final uri = Uri.parse(
        'https://itunes.apple.com/lookup?bundleId=$iosBundleId&t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final client = debugHttpClientOverride ?? http.Client();
      final response = await client.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      final results = decoded['results'];
      if (results is! List || results.isEmpty || results.first is! Map) {
        return null;
      }

      final app = Map<String, dynamic>.from(results.first as Map);
      final storeVersion = (app['version'] ?? '').toString().trim();
      if (storeVersion.isEmpty) return null;

      final trackViewUrl = (app['trackViewUrl'] ?? '').toString().trim();
      final releaseNotes = (app['releaseNotes'] ?? '').toString().trim();

      // iTunes lookup returns semver (e.g. 1.0.9) without build number.
      // Only flag as update if storeVersion is strictly newer than installedVersion.
      final isNewer = isOutdatedVersion(
        latestVersion: storeVersion,
        latestBuild: installedBuild,
        currentVer: installedVersion,
        currentBld: installedBuild,
      );
      if (!isNewer) return null;

      return AppUpdateInfo(
        latestVersion: storeVersion,
        latestBuild: installedBuild + 1,
        playStoreUrl: '',
        appStoreUrl: trackViewUrl,
        releaseNotes: releaseNotes,
        forceUpdate: true,
      );
    } catch (_) {
      return null;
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
    if (debugLaunchStoreOverride != null) {
      return debugLaunchStoreOverride!(rawUrl);
    }
    try {
      final uri = Uri.parse(rawUrl);
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Closes the application when the user cancels a mandatory update.
  Future<void> closeAppForMandatoryUpdate() async {
    if (debugExitAppOverride != null) {
      debugExitAppOverride!.call();
      return;
    }
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await SystemNavigator.pop();
      return;
    }
    exit(0);
  }

  @visibleForTesting
  void resetForTesting() {
    _latestInfo = null;
    _dismissed = false;
    _isChecking = false;
    _lastCheckedAt = null;
    _runtimeVersion = null;
    _runtimeBuild = null;
    debugCurrentVersionOverride = null;
    debugCurrentBuildOverride = null;
    debugExitAppOverride = null;
    debugLaunchStoreOverride = null;
    debugPlayStoreCheckOverride = null;
    debugForceIosPlatformForTesting = null;
    debugHttpClientOverride = null;
  }
}
