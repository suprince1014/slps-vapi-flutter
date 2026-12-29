import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:first_app/models/dashboard_models.dart';
import 'package:first_app/screens/admin/admin_dashboard_screen.dart';
import 'package:first_app/screens/admin/chief_admin_logs_screen.dart';
import 'package:first_app/services/repository.dart';
import 'package:first_app/services/sheet_api_service.dart';
import 'package:first_app/widgets/ads_upload_section.dart';

void main() {
  tearDown(() {
    SheetApiService.httpClientOverride = null;
    Repository.instance.logoutAdmin();
  });

  test('syncAuditLogsFromSheets only notifies listeners when logs change', () async {
    final sampleLogs = [
      {
        'id': 'LOG-1',
        'action': 'CHIEF_ADMIN_LOGIN',
        'actor': 'Chief Admin (SLPS-ADMIN-01)',
        'details': 'Signed in',
        'timestamp': '16 Dec 2026, 06:00 PM',
        'iso_timestamp': '2026-12-16T12:30:00.000Z',
        'category': 'auth',
        'suspicious': false,
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        if (payload['action'] == 'getAuditLogs') {
          return http.Response(
            jsonEncode({'status': 'success', 'data': sampleLogs}),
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
    await Repository.instance.initialize();
    await Repository.instance.syncWithGoogleSheets();
    Repository.instance.authenticateAdmin(
      Repository.adminMasterUsername,
      Repository.adminMasterPassword,
    );
    await Future<void>.delayed(Duration.zero);

    var notifications = 0;
    void listener() => notifications++;
    Repository.instance.addListener(listener);
    addTearDown(() => Repository.instance.removeListener(listener));

    final firstChanged = await Repository.instance.syncAuditLogsFromSheets();
    expect(firstChanged, isTrue);
    expect(notifications, 1);

    // Repeating with identical remote payload must not notify listeners.
    final secondChanged = await Repository.instance.syncAuditLogsFromSheets();
    expect(secondChanged, isFalse);
    expect(notifications, 1);
  });

  test('syncWithGoogleSheetsIfStale skips redundant syncs within minInterval', () async {
    var getMembersCalls = 0;
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.url.queryParameters['action'] == 'getMembers') {
        getMembersCalls++;
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await Repository.instance.initialize();

    getMembersCalls = 0;
    await Repository.instance.syncWithGoogleSheets();
    expect(getMembersCalls, 1);

    // Coalesced background call within minInterval should not hit the network.
    await Repository.instance.syncWithGoogleSheetsIfStale(
      minInterval: const Duration(seconds: 20),
    );
    expect(getMembersCalls, 1);

    // Explicit syncWithGoogleSheets() still forces an immediate fetch.
    await Repository.instance.syncWithGoogleSheets();
    expect(getMembersCalls, 2);
  });

  test('familyCountForHead matches familyMembersStrictlyForHead length', () async {
    SheetApiService.httpClientOverride = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await Repository.instance.initialize();

    await Repository.instance.addFamilyMember(
      FamilyMember(
        id: 'S1001A',
        headMemberId: 'SLPS-2026-1001',
        headMemberName: 'Test Head',
        name: 'Asha Patel',
        relation: 'Spouse',
        dob: '1995-05-10',
      ),
    );

    expect(
      Repository.instance.familyCountForHead('SLPS-2026-1001'),
      Repository.instance.familyMembersStrictlyForHead('SLPS-2026-1001').length,
    );
  });

  testWidgets('AdminDashboardScreen lazily mounts only the active tab', (tester) async {
    SheetApiService.httpClientOverride = MockClient((request) async {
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

    // On Overview tab (0), hidden tabs like ChiefAdminSettingsTab & AdsUploadSection are not mounted.
    expect(find.byType(ChiefAdminSettingsTab), findsNothing);
    expect(find.byType(AdsUploadSection), findsNothing);

    // Switching to Settings mounts ChiefAdminSettingsTab.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(ChiefAdminSettingsTab), findsOneWidget);
    expect(find.byType(AdsUploadSection), findsNothing);

    // Switching to Manage Ads mounts AdsUploadSection and unmounts ChiefAdminSettingsTab.
    await tester.tap(find.text('Manage Ads'));
    await tester.pumpAndSettle();
    expect(find.byType(AdsUploadSection), findsOneWidget);
    expect(find.byType(ChiefAdminSettingsTab), findsNothing);
  });
}
