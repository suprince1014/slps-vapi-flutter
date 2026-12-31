import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../main.dart' show rootNavigatorKey;
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/chief_admin_logs_screen.dart';
import '../screens/attendance/events_card_list_view.dart';
import 'app_version_service.dart';
import 'permission_service.dart';
import 'repository.dart';
import 'sheet_api_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging (FCM) initialization, token registration
/// with the Google Apps Script backend, foreground heads-up notifications, and
/// tap-to-navigate routing.
class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  static const String _androidChannelId = 'slps_alerts';
  static const String _androidChannelName = 'SLPS Community Alerts';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _firebaseReady = false;
  String? _lastMemberId;
  String? _lastRole;
  final Map<String, DateTime> _recentPushTypes = <String, DateTime>{};

  bool wasRecentlyPushed(String type, {Duration window = const Duration(seconds: 20)}) {
    final ts = _recentPushTypes[type.toLowerCase()];
    if (ts == null) return false;
    return DateTime.now().difference(ts) < window;
  }

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!_isSupportedPlatform) return;

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      _firebaseReady = false;
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _localNotifications.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          try {
            final decoded = jsonDecode(payload);
            if (decoded is Map) {
              handleNotificationRoute(Map<String, dynamic>.from(decoded));
            }
          } catch (_) {}
        }
      },
    );

    const channel = AndroidNotificationChannel(
      _androidChannelId,
      _androidChannelName,
      description: 'Live notices, verification status, events, and admin alerts.',
      importance: Importance.high,
    );
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(channel);
    await androidPlugin?.requestNotificationsPermission();

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((msg) {
      handleNotificationRoute(msg.data);
    });
    messaging.onTokenRefresh.listen((newToken) {
      final repo = Repository.instance;
      final memberId = _lastMemberId ??
          (repo.isChiefAdmin
              ? 'SLPS-ADMIN-01'
              : (repo.isFamilyMemberSession
                  ? repo.currentFamilyMember?.id
                  : repo.currentUser?.id));
      if (memberId != null && memberId.isNotEmpty) {
        _sendTokenToBackend(
          token: newToken,
          memberId: memberId,
          role: _lastRole ?? _resolveCurrentRole(),
        );
      }
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        handleNotificationRoute(initialMessage.data);
      });
    }
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    final type = (message.data['type'] ?? '').toString().trim().toLowerCase();
    if (type.isNotEmpty) {
      _recentPushTypes[type] = DateTime.now();
    }

    // On iOS, setForegroundNotificationPresentationOptions(alert: true)
    // already renders messages that include a `notification` payload.
    // Showing a second local notification would duplicate it.
    if (Platform.isIOS && message.notification != null) {
      return;
    }

    final notification = message.notification;
    final title =
        notification?.title ?? message.data['title']?.toString() ?? '';
    final body =
        notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;

    await showLocalNotification(
      id: message.hashCode,
      title: title.isNotEmpty ? title : 'SLPS Vapi',
      body: body,
      data: message.data,
    );
  }

  /// Displays a heads-up local notification on Android/iOS.
  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    if (!_isSupportedPlatform) return;
    if (!await AppPermissionService.isNotificationGranted()) return;
    try {
      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            _androidChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: jsonEncode(data ?? const <String, dynamic>{}),
      );
    } catch (_) {}
  }

  String _resolveCurrentRole() {
    final repo = Repository.instance;
    if (repo.isChiefAdmin) return 'chief_admin';
    if (repo.isFamilyMemberSession) {
      return repo.currentFamilyMember?.role ?? 'Family Member';
    }
    return repo.currentUser?.role ?? 'Member';
  }

  /// Requests OS notification permission via FirebaseMessaging and syncs token.
  Future<bool> requestAndSyncNotificationPermission() async {
    if (!_firebaseReady || !_isSupportedPlatform) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (granted) {
        await syncTokenWithBackend();
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  /// Registers the current device's FCM token with the backend for the active
  /// user (or a newly registered pending member).
  Future<void> syncTokenWithBackend({
    String? overrideMemberId,
    String? overrideRole,
  }) async {
    if (!_firebaseReady || !_isSupportedPlatform) return;
    if (!await AppPermissionService.isNotificationGranted()) return;

    final repo = Repository.instance;
    final memberId =
        overrideMemberId ??
        (repo.isChiefAdmin
            ? 'SLPS-ADMIN-01'
            : (repo.isFamilyMemberSession
                ? repo.currentFamilyMember?.id
                : repo.currentUser?.id));
    if (memberId == null || memberId.trim().isEmpty) return;

    final role = overrideRole ?? _resolveCurrentRole();
    _lastMemberId = memberId.trim();
    _lastRole = role;

    try {
      if (Platform.isIOS) {
        // On iOS, APNs token is registered asynchronously after permission grant.
        String? apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        for (var i = 0; i < 12 && apnsToken == null; i++) {
          await Future.delayed(const Duration(milliseconds: 500));
          apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        }
        if (apnsToken == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return;
      await _sendTokenToBackend(
        token: token.trim(),
        memberId: _lastMemberId!,
        role: role,
      );
    } catch (_) {}
  }

  Future<void> _sendTokenToBackend({
    required String token,
    required String memberId,
    required String role,
  }) async {
    final platform = Platform.isIOS ? 'ios' : 'android';
    await SheetApiService.instance.registerFcmToken(
      token: token,
      memberId: memberId,
      role: role,
      platform: platform,
      appVersion: AppVersionService.currentVersionTag,
    );
  }

  /// Shows a local heads-up notification when a newer store version is available.
  Future<void> showAppUpdateNotification({
    required String version,
    required String releaseNotes,
    required String storeUrl,
  }) async {
    if (!_firebaseReady || !_isSupportedPlatform) return;
    try {
      await _localNotifications.show(
        id: 90001,
        title: 'App Update Available (v$version)',
        body: releaseNotes.isNotEmpty
            ? releaseNotes
            : 'A new version of SLPS Vapi is available. Tap to update.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            _androidChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: jsonEncode(<String, dynamic>{
          'type': 'app_update',
          'route': 'app_update',
          'store_url': storeUrl,
        }),
      );
    } catch (_) {}
  }

  /// Deactivates this device's token when the user signs out.
  Future<void> unregisterCurrentToken() async {
    _lastMemberId = null;
    _lastRole = null;
    if (!_firebaseReady || !_isSupportedPlatform) return;
    try {
      if (Platform.isIOS) {
        // On iOS, APNs token is registered asynchronously after permission grant.
        String? apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        for (var i = 0; i < 12 && apnsToken == null; i++) {
          await Future.delayed(const Duration(milliseconds: 500));
          apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        }
        if (apnsToken == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await SheetApiService.instance.unregisterFcmToken(token: token.trim());
      }
    } catch (_) {}
  }

  /// Routes the user to the appropriate section when tapping a notification.
  void handleNotificationRoute(Map<String, dynamic> data) {
    final nav = rootNavigatorKey.currentState;
    if (nav == null) return;

    final route = (data['route'] ?? '').toString().trim().toLowerCase();
    final type = (data['type'] ?? '').toString().trim().toLowerCase();

    if (route == 'app_update' || type == 'app_update') {
      final storeUrl = data['store_url']?.toString();
      AppVersionService.instance.openStoreForUpdate(storeUrl);
      return;
    }

    final repo = Repository.instance;

    if (route == 'chief_admin_logs' || type == 'security_alert') {
      if (repo.isChiefAdmin) {
        nav.push(
          MaterialPageRoute(builder: (_) => const ChiefAdminLogsScreen()),
        );
      }
      return;
    }

    if (route == 'admin_members' || type == 'admin_new_registration') {
      if (repo.isUserAdmin || repo.isAdminSession) {
        nav.push(
          MaterialPageRoute(
            builder: (_) => const AdminDashboardScreen(initialTab: 1),
          ),
        );
      }
      return;
    }

    if (route == 'events' || type == 'event' || type == 'event_reminder') {
      nav.push(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Community Events')),
            body: const EventsCardListView(),
          ),
        ),
      );
      return;
    }

    int targetTab = 0;
    if (route == 'notices' || type == 'notice') {
      targetTab = 9;
    } else if (route == 'family' || type == 'family_added') {
      targetTab = 2;
    } else if (route == 'jobs' || type == 'job') {
      targetTab = 4;
    } else if (route == 'matrimonial' || type == 'matrimonial') {
      targetTab = 5;
    }

    final noticeId = data['notice_id']?.toString();
    nav.pushNamedAndRemoveUntil(
      '/dashboard',
      (r) => false,
      arguments: <String, dynamic>{
        'initialTab': targetTab,
        if (noticeId != null && noticeId.isNotEmpty)
          'highlightNoticeId': noticeId,
      },
    );
  }
}
