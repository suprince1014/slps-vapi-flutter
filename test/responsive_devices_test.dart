import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:first_app/models/dashboard_models.dart';
import 'package:first_app/screens/admin/admin_dashboard_screen.dart';
import 'package:first_app/screens/admin/chief_admin_logs_screen.dart';
import 'package:first_app/screens/attendance/event_attendance_screen.dart';
import 'package:first_app/screens/attendance/events_card_list_view.dart';
import 'package:first_app/screens/auth/login_screen.dart';
import 'package:first_app/screens/auth/pending_verification_screen.dart';
import 'package:first_app/screens/auth/register_screen.dart';
import 'package:first_app/screens/dashboard/dashboard_screen.dart';
import 'package:first_app/screens/dashboard/settings_view.dart';
import 'package:first_app/screens/dashboard/terms_policy_view.dart';
import 'package:first_app/screens/splash/splash_screen.dart';
import 'package:first_app/services/repository.dart';
import 'package:first_app/services/sheet_api_service.dart';

class _DeviceProfile {
  final String name;
  final Size size;
  final EdgeInsets padding;
  final double textScale;

  const _DeviceProfile({
    required this.name,
    required this.size,
    this.padding = EdgeInsets.zero,
    this.textScale = 1.0,
  });
}

/// Covers the full viewport, cutout, and safe-area spectrum for:
/// - Samsung Galaxy S8–S26 (+, Ultra, FE, Edge, Active, Lite, Tactical, UW)
/// - iPhone X–18 Pro Max (SE 2nd/3rd, mini, Air, Plus, Duo unfolded)
const List<_DeviceProfile> _kDeviceProfiles = [
  _DeviceProfile(
    name: 'Compact / Display Zoom (320x568)',
    size: Size(320, 568),
    padding: EdgeInsets.only(top: 20),
  ),
  _DeviceProfile(
    name: 'Galaxy S8 Active (360x640)',
    size: Size(360, 640),
    padding: EdgeInsets.only(top: 24),
  ),
  _DeviceProfile(
    name: 'Galaxy S8–S26 Portrait (360x780, punch-hole + nav bar)',
    size: Size(360, 780),
    padding: EdgeInsets.only(top: 32, bottom: 24),
  ),
  _DeviceProfile(
    name: 'iPhone SE 2nd/3rd gen (375x667)',
    size: Size(375, 667),
    padding: EdgeInsets.only(top: 20),
  ),
  _DeviceProfile(
    name: 'iPhone X / 11 Pro / 12-13 mini (375x812)',
    size: Size(375, 812),
    padding: EdgeInsets.only(top: 50, bottom: 34),
  ),
  _DeviceProfile(
    name: 'iPhone 12–18 / Pro Dynamic Island (390x844)',
    size: Size(390, 844),
    padding: EdgeInsets.only(top: 59, bottom: 34),
  ),
  _DeviceProfile(
    name: 'Galaxy S20–S26+ / Ultra / FE / Edge (412x915)',
    size: Size(412, 915),
    padding: EdgeInsets.only(top: 36, bottom: 24),
  ),
  _DeviceProfile(
    name: 'iPhone Plus / Pro Max / Air (440x956)',
    size: Size(440, 956),
    padding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  _DeviceProfile(
    name: 'iPhone Duo Unfolded (740x820)',
    size: Size(740, 820),
    padding: EdgeInsets.only(top: 44, bottom: 28),
  ),
  _DeviceProfile(
    name: 'Dynamic Island Landscape (852x393)',
    size: Size(852, 393),
    padding: EdgeInsets.only(left: 59, right: 59, bottom: 21),
  ),
  _DeviceProfile(
    name: 'Galaxy S8–S26 Accessibility 1.3x Text (360x780)',
    size: Size(360, 780),
    padding: EdgeInsets.only(top: 32, bottom: 24),
    textScale: 1.3,
  ),
];

/// Runs [pumpFn] while capturing any Flutter layout/overflow/rendering errors.
Future<void> _pumpCleanly(
  WidgetTester tester,
  _DeviceProfile profile,
  Widget home,
) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final oldOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    // Ignore google_fonts offline font-load notices in headless test sandbox.
    if (msg.contains('google_fonts') || msg.contains('unable to load font')) {
      return;
    }
    capturedErrors.add(details);
  };

  try {
    await tester.binding.setSurfaceSize(profile.size);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: profile.size,
          padding: profile.padding,
          viewPadding: profile.padding,
          textScaler: TextScaler.linear(profile.textScale),
        ),
        child: MaterialApp(home: home),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      capturedErrors,
      isEmpty,
      reason:
          'Layout errors on ${profile.name} for ${home.runtimeType}: '
          '${capturedErrors.map((e) => e.exceptionAsString()).join('\n')}',
    );
  } finally {
    FlutterError.onError = oldOnError;
  }
}

void main() {
  setUp(() async {
    SheetApiService.httpClientOverride = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await Repository.instance.initialize();
  });

  tearDown(() {
    SheetApiService.httpClientOverride = null;
    Repository.instance.logoutAdmin();
  });

  testWidgets('Auth & Onboarding screens render cleanly on all device profiles',
      (WidgetTester tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final profile in _kDeviceProfiles) {
      // 1. LoginScreen + Forgot Password dialog + Password/OTP toggle
      await _pumpCleanly(tester, profile, const LoginScreen());
      expect(find.text('Login'), findsOneWidget);
      await tester.ensureVisible(find.text('Forget password ?'));
      await tester.tap(find.text('Forget password ?'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Forgot Password?'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.ensureVisible(find.text('OTP'));
      await tester.tap(find.text('OTP'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Get Code'), findsOneWidget);

      // 2. RegisterScreen
      await _pumpCleanly(tester, profile, const RegisterScreen());
      expect(find.text('Member Registration'), findsOneWidget);
      final submitBtn = find.widgetWithText(ElevatedButton, 'Register');
      await tester.ensureVisible(submitBtn);
      expect(tester.getRect(submitBtn).width, greaterThan(100));

      // 3. PendingVerificationScreen
      await _pumpCleanly(
        tester,
        profile,
        PendingVerificationScreen(
          pendingMember: Repository.demoMember,
          phone10: '9408191506',
        ),
      );
      expect(find.text('Check Verification Status'), findsOneWidget);
      await tester.ensureVisible(find.text('Check Verification Status'));
      await tester.ensureVisible(find.text('← Back to Member Login'));
    }

    // 4. SplashScreen across smallest, shortest landscape, and notched profiles
    for (final profile in [
      _kDeviceProfiles[0],
      _kDeviceProfiles[1],
      _kDeviceProfiles[9],
      _kDeviceProfiles[10],
    ]) {
      await _pumpCleanly(tester, profile, const SplashScreen());
      for (int i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }
  });

  testWidgets(
      'Member Dashboard tabs, Settings, Terms, Digital ID & Attendance render cleanly across critical device profiles',
      (WidgetTester tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(
      () => Repository.instance.setLoggedInUser(Repository.demoMember),
    );

    final criticalProfiles = [
      _kDeviceProfiles[0], // 320x568 compact
      _kDeviceProfiles[1], // 360x640 S8 Active
      _kDeviceProfiles[2], // 360x780 Galaxy S8-S26 portrait
      _kDeviceProfiles[4], // 375x812 iPhone X / mini
      _kDeviceProfiles[7], // 440x956 iPhone Pro Max / Air
      _kDeviceProfiles[8], // 740x820 iPhone Duo unfolded
      _kDeviceProfiles[9], // 852x393 Landscape cutout
      _kDeviceProfiles[10], // 1.3x text scale
    ];

    final sampleEvent = EventItem(
      id: 'EVT-TEST-1',
      title: 'Annual General Meeting & Community Lunch 2026',
      description: 'Annual community assembly.',
      date: '20-12-2026',
      startTime: '10:00 AM',
      venue: 'SLPS Vapi Bhavan Hall',
      attendees: [],
    );
    await tester.runAsync(
      () => Repository.instance.adminCreateEvent(sampleEvent),
    );

    for (final profile in criticalProfiles) {
      // Overview (0), Profile (1), Family (2), Directory (6), Notices (8), Digital ID (9)
      for (final tabIndex in [0, 1, 2, 6, 8, 9]) {
        await _pumpCleanly(
          tester,
          profile,
          DashboardScreen(initialTabIndex: tabIndex),
        );
      }

      // Settings & Terms Policy views
      await _pumpCleanly(
        tester,
        profile,
        Scaffold(body: SettingsView(onOpenTermsPolicy: () {})),
      );
      await _pumpCleanly(
        tester,
        profile,
        const Scaffold(body: TermsPolicyView()),
      );

      // Events list + Event attendance screen
      await _pumpCleanly(
        tester,
        profile,
        const Scaffold(body: EventsCardListView(isAdminMode: true)),
      );
      await _pumpCleanly(
        tester,
        profile,
        EventAttendanceScreen(eventId: sampleEvent.id),
      );
    }
  });

  testWidgets(
      'Admin Dashboard, Approvals, Modules & Activity Logs render cleanly across phone, foldable, and landscape viewports',
      (WidgetTester tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Repository.instance.authenticateAdmin(
      Repository.adminMasterUsername,
      Repository.adminMasterPassword,
    );

    final adminProfiles = [
      _kDeviceProfiles[0], // 320x568 compact
      _kDeviceProfiles[2], // 360x780 Galaxy S8-S26
      _kDeviceProfiles[5], // 390x844 iPhone 12-18 Pro
      _kDeviceProfiles[8], // 740x820 iPhone Duo unfolded
      _kDeviceProfiles[9], // 852x393 Landscape (also tests side rail >= 800!)
      _kDeviceProfiles[10], // 1.3x text scale
    ];

    for (final profile in adminProfiles) {
      for (final tabIdx in [0, 1, 3, 4, 5, 6]) {
        await _pumpCleanly(
          tester,
          profile,
          AdminDashboardScreen(initialTab: tabIdx),
        );
      }
      await _pumpCleanly(tester, profile, const ChiefAdminLogsScreen());
    }
  });
}
