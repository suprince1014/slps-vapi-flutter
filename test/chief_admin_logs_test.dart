import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:first_app/models/audit_log.dart';
import 'package:first_app/screens/admin/admin_dashboard_screen.dart';
import 'package:first_app/screens/admin/chief_admin_logs_screen.dart';
import 'package:first_app/screens/auth/login_screen.dart';
import 'package:first_app/services/repository.dart';
import 'package:first_app/services/sheet_api_service.dart';

void main() {
  setUp(() {
    SheetApiService.httpClientOverride = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
  });

  tearDown(() {
    SheetApiService.httpClientOverride = null;
    Repository.instance.logoutAdmin();
  });

  testWidgets(
      'Chief Admin Settings tab updates username/password and logs suspicious attempts',
      (WidgetTester tester) async {
    String? postedAction;
    String? postedNewUser;
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final act = (payload['action'] ?? '').toString();
        if (act == 'updateChiefAdminCredentials') {
          postedAction = act;
          postedNewUser = payload['new_username']?.toString();
          return http.Response(
            jsonEncode({
              'status': 'success',
              'username': postedNewUser ?? 'chief999',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    Repository.instance.authenticateAdmin(
      Repository.adminMasterUsername,
      Repository.adminMasterPassword,
    );

    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    // Side panel has Settings for Chief Admin
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Chief Admin Settings'), findsOneWidget);
    expect(find.text('Chief Admin Login Credentials'), findsOneWidget);

    // Wrong current password -> error & suspicious log recorded
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'wrong_current');
    await tester.enterText(fields.at(1), 'chief_slps');
    await tester.ensureVisible(find.text('Save Credentials'));
    await tester.tap(find.text('Save Credentials'));
    await tester.pumpAndSettle();

    expect(find.text('Current password is incorrect.'), findsOneWidget);
    expect(
      Repository.instance.auditLogs.any(
        (l) => l.action == 'CHIEF_ADMIN_CREDS_FAILED' && l.suspicious,
      ),
      isTrue,
    );

    // Valid current password -> updates username & password
    await tester.enterText(fields.at(0), Repository.adminMasterPassword);
    await tester.enterText(fields.at(1), 'chief_slps');
    await tester.enterText(fields.at(2), 'NewPass@2026');
    await tester.enterText(fields.at(3), 'NewPass@2026');
    await tester.ensureVisible(find.text('Save Credentials'));
    await tester.tap(find.text('Save Credentials'));
    await tester.pumpAndSettle();

    expect(postedAction, 'updateChiefAdminCredentials');
    expect(postedNewUser, 'chief_slps');
    expect(Repository.instance.chiefAdminUsername, 'chief_slps');
    expect(
      find.text('Chief Admin credentials updated successfully.'),
      findsOneWidget,
    );

    // Re-initialize from SharedPreferences and log in via LoginScreen with new username & password
    Repository.instance.logoutAdmin();
    await tester.runAsync(() => Repository.instance.initialize());
    expect(Repository.instance.chiefAdminUsername, 'chief_slps');

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'chief_slps');
    await tester.enterText(find.byType(TextField).at(1), 'NewPass@2026');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(Repository.instance.isChiefAdmin, isTrue);
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
  });

  testWidgets(
      'Full-screen logs system is responsive (desktop & mobile), shows suspicious in red, and filters activities',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    Repository.instance.authenticateAdmin(
      Repository.adminMasterUsername,
      Repository.adminMasterPassword,
    );

    // Record diverse normal + suspicious activities
    await tester.runAsync(() async {
      await Repository.instance.recordAuditLog(
        action: 'UPDATE_ROLE',
        actor: 'Chief Admin (SLPS-ADMIN-01)',
        details: 'Changed Bhavin Radadiya (SLPS-2026-1004) role: Member -> Committee Member',
        category: 'role',
        suspicious: false,
      );
      await Repository.instance.recordAuditLog(
        action: 'QR_SCAN_INVALID',
        actor: 'Suresh Patel (SLPS-2026-1002)',
        details: 'Scanned unrecognized QR "FAKE-QR-999" at event EVT-2026-001',
        category: 'security',
        suspicious: true,
      );
      final baseUser = Repository.demoMember;
      await Repository.instance.setLoggedInUser(baseUser);
      await Repository.instance.updateCurrentUser(
        baseUser.copyWith(occupation: 'Senior Architect'),
      );
    });

    // 1. Desktop layout
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: ChiefAdminLogsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Activity Logs'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
    expect(find.text('WHO'), findsOneWidget);
    expect(find.text('ACTIVITY'), findsOneWidget);
    expect(find.text('DETAILS'), findsOneWidget);

    // Suspicious item appears in red
    final suspiciousTitleFinder = find.text('[SUSPICIOUS] Invalid QR Scan');
    expect(suspiciousTitleFinder, findsOneWidget);
    final suspiciousText = tester.widget<Text>(suspiciousTitleFinder);
    expect(suspiciousText.style?.color, const Color(0xFFC62828));

    // Normal item appears in dark neutral text (not red)
    final roleTitleFinder = find.text('Role Changed');
    expect(roleTitleFinder, findsOneWidget);
    final roleText = tester.widget<Text>(roleTitleFinder);
    expect(roleText.style?.color, const Color(0xFF111827));

    // Filter to Suspicious only
    await tester.tap(find.textContaining('Suspicious'));
    await tester.pumpAndSettle();
    expect(find.text('[SUSPICIOUS] Invalid QR Scan'), findsOneWidget);
    expect(find.text('Role Changed'), findsNothing);

    // Filter back to All and check Mobile layout
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();

    expect(find.text('TIME'), findsNothing); // Switched to stacked mobile layout
    expect(find.text('[SUSPICIOUS] Invalid QR Scan'), findsOneWidget);
    expect(find.text('Profile Edited'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AuditLogEntry infers suspicious flags for security/failure events', () {
    final legacyFailed = AuditLogEntry.fromJson({
      'log_id': 'LOG-99',
      'action': 'CHIEF_ADMIN_ONLY',
      'performed_by': 'SLPS-2026-1001',
      'details': 'Attempted to promote SLPS-2026-1004 to admin',
      'timestamp': '14 Dec 2026, 10:00:00 PM',
    });
    expect(legacyFailed.suspicious, isTrue);

    final normalScan = AuditLogEntry.fromJson({
      'log_id': 'LOG-100',
      'action': 'QR_SCAN_ATTENDANCE',
      'performed_by': 'Suresh Patel',
      'details': 'Checked in Bhavin Radadiya (SLPS-2026-1004)',
      'timestamp': '14 Dec 2026, 10:05:00 PM',
    });
    expect(normalScan.suspicious, isFalse);
  });
}
