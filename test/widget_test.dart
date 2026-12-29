import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:first_app/main.dart';
import 'package:first_app/models/member.dart';
import 'package:first_app/screens/admin/admin_dashboard_screen.dart';
import 'package:first_app/screens/admin/admin_management_views.dart';
import 'package:first_app/screens/attendance/event_attendance_screen.dart';
import 'package:first_app/screens/attendance/events_card_list_view.dart';
import 'package:first_app/screens/auth/login_screen.dart';
import 'package:first_app/screens/auth/pending_verification_screen.dart';
import 'package:first_app/screens/auth/register_screen.dart';
import 'package:first_app/screens/dashboard/dashboard_screen.dart';
import 'package:first_app/screens/dashboard/settings_view.dart';
import 'package:first_app/services/repository.dart';
import 'package:first_app/services/sheet_api_service.dart';
import 'package:first_app/widgets/family_qr_widgets.dart';
import 'package:first_app/widgets/glass_toast.dart';
import 'package:first_app/widgets/processing_overlay.dart';
import 'package:first_app/widgets/trustee_photo_avatar.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('SLPS App loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const SlpsApp());
    expect(find.byType(SlpsApp), findsOneWidget);
    for (int i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets(
      'LoginScreen defaults to Password mode with Forget password and Password/OTP toggle',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('Member Login'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Password'), findsAtLeastNWidgets(1));
    expect(find.text('Forget password ?'), findsOneWidget);
    expect(find.text('OTP'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Register here'), findsOneWidget);

    // Tap Forget password ? -> shows OTP / Administration message
    await tester.tap(find.text('Forget password ?'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Suprince Kakadiya : +91 9408191506'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Tap OTP toggle -> switches to OTP mode with Get Code & 6-Digit OTP
    await tester.tap(find.text('OTP'));
    await tester.pump();
    expect(find.text('Get Code'), findsOneWidget);
    expect(find.text('6-Digit OTP Code'), findsOneWidget);

    // Validates 10-digit phone and Get Code requirement
    await tester.enterText(find.byType(TextField).first, '9408191506');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Please tap "Get Code" to receive your 6-digit OTP.'),
        findsOneWidget);
  });

  testWidgets(
      'SettingsView displays Change Password entries, admin note, and validates mismatch',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsView(onOpenTermsPolicy: () {}),
        ),
      ),
    );
    expect(find.text('Current Password'), findsOneWidget);
    expect(find.text('New Password'), findsOneWidget);
    expect(find.text('Re-enter New Password'), findsOneWidget);
    expect(
      find.textContaining('Suprince Kakadiya (+91 9408191506)'),
      findsOneWidget,
    );
    expect(find.text('Administrative Contact'), findsOneWidget);
    expect(find.text('slpsvapi2268@gmail.com'), findsOneWidget);
    expect(find.text('6356555500'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'SLPS2026-NEW');
    await tester.enterText(fields.at(1), 'NewPass123');
    await tester.enterText(fields.at(2), 'Different123');
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Change Password'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change Password'));
    await tester.pump();
    expect(
      find.text('New password and re-entered password do not match.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'PendingVerificationScreen shows SLPS App Administration contact',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PendingVerificationScreen(phone10: '9408191506'),
      ),
    );
    expect(find.text('SLPS App Administration'), findsOneWidget);
    expect(find.text('+91 9408191506'), findsOneWidget);
    expect(find.text('kakadiyasuprince@gmail.com'), findsOneWidget);
  });

  testWidgets(
      'RegisterScreen has no verification code UI and submits directly to PendingVerificationScreen',
      (WidgetTester tester) async {
    final seenActions = <String>[];
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final action = body['action']?.toString() ?? '';
        seenActions.add(action);
        if (action == 'registerMember') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'member': {
                'id': 'SLPS-2026-1502',
                'first_name': body['first_name'],
                'last_name': body['last_name'],
                'phone': body['phone'],
                'status': 'pending',
                'verified': false,
                'phone_verified': false,
              },
            }),
            200,
          );
        }
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());

    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    expect(find.text('Member Registration'), findsOneWidget);
    expect(find.text('Get Code'), findsNothing);
    expect(find.text('Enter 6-Digit OTP *'), findsNothing);
    expect(find.text('6-digit verification code'), findsNothing);
    expect(find.text('Roghel'), findsNothing);
    expect(find.text('Vapi'), findsNothing);
    expect(find.text('2000-01-01'), findsNothing);
    expect(find.text('B+'), findsNothing);
    expect(find.text('Single'), findsNothing);

    final fields = find.byType(TextField);
    expect(
      tester.widget<TextField>(fields.at(5)).keyboardType,
      TextInputType.number,
    );
    await tester.enterText(fields.at(0), 'ramesh');
    await tester.enterText(fields.at(1), 'vijay');
    await tester.enterText(fields.at(2), 'patel');
    await tester.enterText(fields.at(3), '9876543210');
    await tester.enterText(fields.at(5), '11012006');
    expect(tester.widget<TextField>(fields.at(5)).controller?.text, '11-01-2006');

    final registerBtn = find.widgetWithText(ElevatedButton, 'Register');
    await tester.ensureVisible(registerBtn);
    await tester.tap(registerBtn);
    await tester.pumpAndSettle();

    expect(seenActions, ['registerMember']);
    expect(find.byType(PendingVerificationScreen), findsOneWidget);
    final registered = Repository.instance.allMembers
        .firstWhere((m) => m.id == 'SLPS-2026-1502');
    expect(registered.firstName, 'Ramesh');
    expect(registered.middleName, 'Vijay');
    expect(registered.lastName, 'Patel');
    expect(registered.dateOfBirth, '2006-01-11');
    expect(registered.bloodGroup, isEmpty);
    expect(registered.maritalStatus, isEmpty);
  });

  test('Member.fromJson parses verified and status fields accurately', () {
    final activeLegacy = Member.fromJson({
      'id': 'SLPS-2026-1001',
      'first_name': 'Suprince',
      'last_name': 'Kakadiya',
      'phone': '+91 9408191506',
      'status': 'active',
    });
    expect(activeLegacy.verified, isTrue);

    final pendingNew = Member.fromJson({
      'id': 'SLPS-2026-1501',
      'first_name': 'Test',
      'last_name': 'User',
      'phone': '+91 9876543210',
      'status': 'pending',
      'verified': false,
      'phone_verified': true,
    });
    expect(pendingNew.verified, isFalse);
    expect(pendingNew.phoneVerified, isTrue);
  });

  testWidgets(
      'Repository starts with empty defaults and notice bell auto-reads on tap',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());

    expect(Repository.instance.familyMembers, isEmpty);
    expect(Repository.instance.businesses, isEmpty);
    expect(Repository.instance.jobs, isEmpty);
    expect(Repository.instance.matrimonialProfiles, isEmpty);
    expect(Repository.instance.committee, isEmpty);

    final initialUnread = Repository.instance.unreadNotificationCount;
    expect(initialUnread, greaterThan(0));

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    // Pending badge is shown on the bell before tapping
    expect(find.text('$initialUnread'), findsOneWidget);
    expect(find.byTooltip('Announcements & Alerts'), findsOneWidget);

    // Tapping the bell opens alerts, removes Mark read button, and marks all read
    await tester.tap(find.byTooltip('Announcements & Alerts'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Community Alerts'), findsOneWidget);
    expect(find.text('Mark read'), findsNothing);
    expect(Repository.instance.unreadNotificationCount, 0);

    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('$initialUnread'), findsNothing);

    // Re-initializing keeps previously read notifications marked as read
    await tester.runAsync(() => Repository.instance.initialize());
    expect(Repository.instance.unreadNotificationCount, 0);
  });

  testWidgets(
      'Family head can create family profile card, tap to view info & QR, and scanner checks in family QR',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(
      () => Repository.instance.setLoggedInUser(Repository.demoMember),
    );

    // Open directly on Family tab (index 2)
    await tester.pumpWidget(
      const MaterialApp(home: DashboardScreen(initialTabIndex: 2)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Family Profiles (0)'), findsOneWidget);
    expect(find.text('Create Profile'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);

    // Create a family member profile
    await tester.tap(find.text('Create Profile'));
    await tester.pump(const Duration(milliseconds: 300));

    // Blood Group & Marital Status default empty and Date of Birth spans full dialog width
    expect(find.text('B+'), findsNothing);
    expect(find.text('Married'), findsNothing);
    final dobFinder = find.widgetWithText(TextField, 'Date of Birth');
    expect(dobFinder, findsOneWidget);
    expect(tester.getSize(dobFinder).width, greaterThan(220));
    expect(
      tester.widget<TextField>(dobFinder).keyboardType,
      TextInputType.number,
    );

    await tester.enterText(find.byType(TextField).first, 'Aarav S. Kakadiya');
    await tester.enterText(dobFinder, '15082010');
    expect(tester.widget<TextField>(dobFinder).controller?.text, '15-08-2010');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Member'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Family Profiles (1)'), findsOneWidget);
    expect(find.text('Aarav S. Kakadiya'), findsOneWidget);
    expect(find.text('Tap card for Info & QR'), findsOneWidget);

    // Tap the family member profile card -> opens info + QR modal
    await tester.tap(find.text('Aarav S. Kakadiya'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('FAMILY MEMBER QR PASS'), findsOneWidget);
    expect(find.text('PERSON DETAILS'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Close'));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify QR payload decodes cleanly and works in Event Attendance Scanner
    final createdMember = Repository.instance.familyMembers.first;
    expect(createdMember.dob, '2010-08-15');
    expect(createdMember.bloodGroup, isEmpty);
    expect(createdMember.maritalStatus, isEmpty);
    final qrPayload = createdMember.buildQrPayload(
      headId: Repository.demoMember.id,
      headName: Repository.demoMember.fullName,
      headNativePlace: Repository.demoMember.nativePlace,
    );

    final decoded = Repository.instance.resolveQrIdentity(qrPayload);
    expect(decoded, isNotNull);
    expect(decoded!.isFamilyMember, isTrue);
    expect(decoded.fullName, 'Aarav S. Kakadiya');
    expect(decoded.headId, Repository.demoMember.id);

    final activeEventId = Repository.instance.events.first.id;
    final checkInRes = await tester.runAsync(
      () => Repository.instance.markEventAttendance(
        eventId: activeEventId,
        qrData: qrPayload,
        markedByName: Repository.demoMember.fullName,
        markedByRole: Repository.demoMember.role,
      ),
    );
    expect(checkInRes!['success'], isTrue);
    expect(checkInRes['isFamilyMember'], isTrue);

    // Duplicate scan of the same family member is rejected cleanly
    final duplicateRes = await tester.runAsync(
      () => Repository.instance.markEventAttendance(
        eventId: activeEventId,
        qrData: qrPayload,
        markedByName: Repository.demoMember.fullName,
        markedByRole: Repository.demoMember.role,
      ),
    );
    expect(duplicateRes!['success'], isFalse);
    expect(duplicateRes['alreadyMarked'], isTrue);
  });

  testWidgets(
      'Admin delete member calls deleteMember API, handles errors, and persists deletion',
      (WidgetTester tester) async {
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 94081 91506',
        'email': 'kakadiyasuprince@gmail.com',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1099',
        'first_name': 'Ramesh',
        'last_name': 'Patel',
        'phone': '+91 98251 55555',
        'email': 'ramesh@example.com',
        'role': 'member',
        'verified': true,
      },
    ];

    bool shouldFailDelete = true;
    String? lastDeleteAction;
    String? lastDeletedId;

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        lastDeleteAction = body['action']?.toString();
        lastDeletedId = body['member_id']?.toString();
        if (shouldFailDelete) {
          return http.Response(
            jsonEncode({
              'status': 'error',
              'message': 'Unknown action: deleteMember',
            }),
            200,
          );
        }
        remoteMembers.removeWhere((m) => m['id'] == body['member_id']);
        return http.Response(
          jsonEncode({
            'status': 'success',
            'message': 'Member deleted from database.',
            'member_id': body['member_id'],
          }),
          200,
        );
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());
    expect(Repository.instance.allMembers.length, 2);

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Saurashtra Leuva Patel Samaj Vapi'), findsOneWidget);
    expect(find.text('ADMINISTRATIVE'), findsOneWidget);
    expect(find.text('CHIEF ADMIN'), findsNothing);

    // Switch to Directory tab
    await tester.tap(find.text('Directory'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ramesh Patel'), findsOneWidget);

    // Tap delete icon for Ramesh Patel (sorted alphabetically first)
    await tester.tap(find.byTooltip('Delete Record').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Remove Member Record?'), findsOneWidget);

    // Attempt delete while backend returns error -> stays in dialog with error and member remains
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Record'));
    await tester.pumpAndSettle();

    expect(lastDeleteAction, 'deleteMember');
    expect(lastDeletedId, 'SLPS-2026-1099');
    expect(find.text('Unknown action: deleteMember'), findsOneWidget);
    expect(Repository.instance.allMembers.length, 2);

    // Now allow backend delete to succeed and retry
    shouldFailDelete = false;
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Record'));
    await tester.pumpAndSettle();

    expect(find.text('Remove Member Record?'), findsNothing);
    expect(find.text('Deleted Ramesh Patel from database.'), findsOneWidget);
    expect(Repository.instance.allMembers.length, 1);

    // Re-sync and re-initialize -> deleted member does NOT reappear
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());
    await tester.runAsync(() => Repository.instance.initialize());
    expect(
      Repository.instance.allMembers.any((m) => m.id == 'SLPS-2026-1099'),
      isFalse,
    );
  });

  testWidgets(
      'Admin Add Member FAB is icon-only and Enter confirms while staying on cleared form focused on First Name',
      (WidgetTester tester) async {
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'registerMember') {
          return http.Response(
            jsonEncode({'status': 'success', 'member': body}),
            200,
          );
        }
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    final initialCount = Repository.instance.allMembers.length;

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    // FAB displays only the add-person icon (no "Add Member" text label inside FAB)
    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    expect(
      find.descendant(of: fabFinder, matching: find.byIcon(Icons.person_add_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fabFinder, matching: find.text('Add Member')),
      findsNothing,
    );

    // Open Add Member modal via icon-only FAB
    await tester.tap(fabFinder);
    await tester.pumpAndSettle();
    expect(find.text('Register New Member'), findsOneWidget);

    // First Name field is already focused when the form opens
    final firstNameField = find.widgetWithText(TextField, 'Enter First Name *');
    final middleNameField = find.widgetWithText(TextField, 'Enter Middle Name');
    final lastNameField =
        find.widgetWithText(TextField, 'Enter Last Name / Surname *');
    expect(
      tester.widget<TextField>(firstNameField).focusNode?.hasFocus,
      isTrue,
    );

    // Fill lowercase First Name, Middle Name & Last Name and press Enter
    await tester.enterText(firstNameField, 'mahesh');
    await tester.enterText(middleNameField, 'vijaybhai');
    await tester.enterText(lastNameField, 'gajera');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Form stays open, minimalist glassmorphism toast appears in middle-bottom, fields clear, cursor returns to First Name
    expect(find.text('Register New Member'), findsOneWidget);
    expect(find.text('Added Mahesh Vijaybhai Gajera'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsAtLeastNWidgets(1));
    await tester.pumpAndSettle();
    expect(Repository.instance.allMembers.length, initialCount + 1);
    expect(
      Repository.instance.allMembers.any((m) =>
          m.firstName == 'Mahesh' &&
          m.middleName == 'Vijaybhai' &&
          m.lastName == 'Gajera'),
      isTrue,
    );
    expect(tester.widget<TextField>(firstNameField).controller?.text, isEmpty);
    expect(tester.widget<TextField>(lastNameField).controller?.text, isEmpty);
    expect(
      tester.widget<TextField>(firstNameField).focusNode?.hasFocus,
      isTrue,
    );

    // Can immediately enter a second member without closing or tapping First Name
    await tester.enterText(firstNameField, 'Kishor');
    await tester.enterText(lastNameField, 'Patel');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Register New Member'), findsOneWidget);
    expect(find.text('Added Kishor Patel'), findsOneWidget);
    expect(Repository.instance.allMembers.length, initialCount + 2);
    expect(
      Repository.instance.allMembers
          .any((m) => m.firstName == 'Kishor' && m.lastName == 'Patel'),
      isTrue,
    );

    // Toast auto-dismisses after timer and closing the modal cleans up cleanly
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Register New Member'), findsNothing);
  });

  testWidgets(
      'AdminDashboardScreen moves navigation tabs into side panel on wide and mobile layouts',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());

    // Wide layout (>= 800px): persistent left side panel, no horizontal ChoiceChip bar
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('ADMIN NOTICE'), findsNothing);
    expect(find.text('ADMIN SECTIONS'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Directory'), findsOneWidget);
    expect(find.text('Events & Scanner'), findsAtLeastNWidgets(1));
    expect(find.text('Approvals'), findsOneWidget);
    expect(find.text('Notice Board'), findsOneWidget);
    expect(find.text('Ecosystem'), findsOneWidget);

    await tester.tap(find.text('Approvals'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Admin • Approvals'), findsOneWidget);

    // Narrow mobile layout (< 800px): side panel lives inside Drawer opened by menu icon
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(home: AdminDashboardScreen(key: UniqueKey())),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('ADMIN NOTICE'), findsNothing);
    expect(find.text('ADMIN SECTIONS'), findsNothing);
    await tester.tap(find.byTooltip('Open Admin Side Panel'));
    await tester.pumpAndSettle();

    expect(find.text('ADMIN SECTIONS'), findsOneWidget);
    await tester.tap(find.text('Notice Board'));
    await tester.pumpAndSettle();
    expect(find.text('Admin • Notice Board'), findsOneWidget);
  });

  testWidgets(
      'Admin Approve & Verify button shows inline CircularProgressIndicator while processing',
      (WidgetTester tester) async {
    final verifyCompleter = Completer<http.Response>();
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1901',
        'first_name': 'Nilesh',
        'last_name': 'Vaghasiya',
        'phone': '+91 98765 00001',
        'email': 'nilesh@example.com',
        'role': 'member',
        'verified': false,
        'status': 'pending',
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'updateVerification') {
          return verifyCompleter.future;
        }
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Approvals'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Approve & Verify'), findsOneWidget);

    await tester.tap(find.text('Approve & Verify'));
    await tester.pump();

    // Small circular spinner appears directly on the button while waiting
    expect(find.text('Verifying...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    verifyCompleter.complete(
      http.Response(
        jsonEncode({'status': 'success', 'message': 'Verified'}),
        200,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verifying...'), findsNothing);
    expect(find.text('Approvals Queue Clear'), findsOneWidget);
    expect(find.byType(GlassToastPill), findsOneWidget);
    expect(find.text('Nilesh Vaghasiya verified and approved!'), findsOneWidget);
  });

  testWidgets(
      'Admin Directory reset password button shows inline spinner, calls resetMemberPassword, and shows glass alert',
      (WidgetTester tester) async {
    final resetCompleter = Completer<http.Response>();
    String? lastResetAction;
    String? lastResetMemberId;
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 94081 91506',
        'email': 'kakadiyasuprince@gmail.com',
        'role': 'admin',
        'verified': true,
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        lastResetAction = body['action']?.toString();
        lastResetMemberId = body['member_id']?.toString();
        if (lastResetAction == 'resetMemberPassword') {
          return resetCompleter.future;
        }
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Directory'));
    await tester.pump(const Duration(milliseconds: 300));

    final resetBtn = find.byTooltip('Reset Password to SLPS2026-NEW').first;
    expect(resetBtn, findsOneWidget);
    await tester.tap(resetBtn);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(lastResetAction, 'resetMemberPassword');
    expect(lastResetMemberId, 'SLPS-2026-1001');

    resetCompleter.complete(
      http.Response(
        jsonEncode({
          'status': 'success',
          'message': 'Password reset to default (SLPS2026-NEW).',
        }),
        200,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(GlassToastPill), findsOneWidget);
    expect(
      find.text('Password reset to SLPS2026-NEW for Suprince Kakadiya'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Admin Directory adds family member to remote database and syncs across devices to Member Portal',
      (WidgetTester tester) async {
    final remoteFamily = <Map<String, dynamic>>[];
    final remoteMembers = [Repository.demoMember.toJson()];
    String? lastUpsertHeadId;

    SheetApiService.httpClientOverride = MockClient((request) async {
      final action = request.url.queryParameters['action'] ?? '';
      if (request.method == 'GET' && action == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'GET' && action == 'getFamilyMembers') {
        final headFilter =
            (request.url.queryParameters['head_member_id'] ?? '')
                .trim()
                .toUpperCase();
        final filtered = headFilter.isEmpty
            ? remoteFamily
            : remoteFamily
                .where(
                  (f) =>
                      (f['head_member_id'] ?? '')
                          .toString()
                          .trim()
                          .toUpperCase() ==
                      headFilter,
                )
                .toList();
        return http.Response(
          jsonEncode({'status': 'success', 'data': filtered}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final postAction = body['action']?.toString() ?? '';
        if (postAction == 'upsertFamilyMember') {
          lastUpsertHeadId = body['head_member_id']?.toString();
          remoteFamily.removeWhere((f) => f['id'] == body['id']);
          remoteFamily.add(Map<String, dynamic>.from(body));
          return http.Response(
            jsonEncode({
              'status': 'success',
              'message': 'Family member saved to database.',
              'family_member': body,
            }),
            200,
          );
        }
        if (postAction == 'deleteFamilyMember') {
          remoteFamily.removeWhere((f) => f['id'] == body['id']);
          return http.Response(
            jsonEncode({
              'status': 'success',
              'message': 'Family member deleted from database.',
            }),
            200,
          );
        }
      }
      return http.Response(jsonEncode({'status': 'error'}), 400);
    });

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() async {
      SheetApiService.httpClientOverride = null;
      await tester.binding.setSurfaceSize(null);
    });

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());
    final headMember = Repository.instance.allMembers.first;

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Directory'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Family'), findsWidgets);
    await tester.tap(find.text('Family').first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('FAMILY DATABASE'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(TextField, 'Full Name *'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name *'),
      'Aarav Kakadiya',
    );
    await tester.ensureVisible(find.widgetWithText(TextField, 'Date of Birth'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.widgetWithText(TextField, 'Date of Birth'),
      '15-08-2010',
    );
    await tester.pump(const Duration(milliseconds: 200));
    final saveFamilyBtn = find.widgetWithText(
      ElevatedButton,
      'Confirm & Save Family Member',
    );
    await tester.ensureVisible(saveFamilyBtn);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -120),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(saveFamilyBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(lastUpsertHeadId, equals(headMember.id));
    expect(remoteFamily.length, equals(1));
    expect(remoteFamily.first['name'], equals('Aarav Kakadiya'));
    expect(remoteFamily.first['dob'], equals('2010-08-15'));
    expect(find.byType(GlassToastPill), findsOneWidget);
    expect(find.text('Added Aarav Kakadiya to family'), findsOneWidget);

    // Dismiss sheet & timer cleanly
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Family (1)'), findsOneWidget);

    // Simulate opening the same member ID on another device (fresh local storage)
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      final targetMember = Repository.instance.allMembers.firstWhere(
        (m) => m.id == headMember.id,
      );
      await Repository.instance.setLoggedInUser(targetMember);
    });

    expect(
      Repository.instance
          .familyMembersStrictlyForHead(headMember.id)
          .map((f) => f.name),
      contains('Aarav Kakadiya'),
    );

    await tester.pumpWidget(
      const MaterialApp(home: DashboardScreen(initialTabIndex: 2)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Aarav Kakadiya'), findsOneWidget);
  });

  testWidgets(
      'Committee Member and Trustee roles appear in Committee card section and Trustee tag appears in Trustees section',
      (WidgetTester tester) async {
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-2001',
        'first_name': 'Suresh',
        'last_name': 'Patel',
        'phone': '+91 98251 11223',
        'email': 'suresh@example.com',
        'role': 'committee',
        'occupation': 'Business Owner',
        'native_place': 'Amreli',
        'city': 'Vapi',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-2002',
        'first_name': 'Om',
        'last_name': 'Shah',
        'phone': '+91 98250 99887',
        'email': 'om@example.com',
        'role': 'trustee',
        'occupation': 'Industrialist',
        'native_place': 'Rajkot',
        'city': 'Vapi',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-2003',
        'first_name': 'Kiran',
        'last_name': 'Savani',
        'phone': '+91 97240 55443',
        'email': 'kiran@example.com',
        'role': 'member',
        'membership_type': 'Honorary Trustee',
        'occupation': 'Doctor',
        'native_place': 'Bhavnagar',
        'city': 'Vapi',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-2004',
        'first_name': 'Bhavin',
        'last_name': 'Radadiya',
        'phone': '+91 97240 11111',
        'email': 'bhavin@example.com',
        'role': 'member',
        'verified': true,
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'updateRole') {
          return http.Response(
            jsonEncode({'status': 'success', 'message': 'Role updated'}),
            200,
          );
        }
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    await tester.runAsync(() => Repository.instance.syncWithGoogleSheets());
    await tester.runAsync(
      () => Repository.instance.setLoggedInUser(Repository.demoMember),
    );

    // Committee list includes Committee Member + Trustee role + Honorary Trustee tag (3 total)
    expect(Repository.instance.committee.length, 3);
    expect(
      Repository.instance.committee.map((c) => c.name),
      containsAll(['Suresh Patel', 'Om Shah', 'Kiran Savani']),
    );
    expect(
      Repository.instance.committee.any((c) => c.name == 'Bhavin Radadiya'),
      isFalse,
    );

    // Trustees list includes 42 seeded trustees + Om Shah + Kiran Savani (44 total), NOT Suresh Patel
    expect(Repository.instance.trustees.length, 44);
    expect(
      Repository.instance.trustees.map((t) => t.name),
      containsAll(['Om Shah', 'Kiran Savani']),
    );
    expect(
      Repository.instance.trustees.any((t) => t.name == 'Suresh Patel'),
      isFalse,
    );

    // Verify Committee tab renders both Committee Member and Trustee cards cleanly
    await tester.pumpWidget(
      const MaterialApp(home: DashboardScreen(initialTabIndex: 7)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Suresh Patel'), findsOneWidget);
    expect(find.text('Om Shah'), findsOneWidget);
    expect(find.text('Kiran Savani'), findsOneWidget);
    expect(find.text('Bhavin Radadiya'), findsNothing);
    expect(find.text('COMMITTEE MEMBER'), findsOneWidget);
    expect(find.text('TRUSTEE'), findsNWidgets(2));

    // Verify Trustees tab renders Om Shah & Kiran Savani safely (even short name "Om Shah")
    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(key: UniqueKey(), initialTabIndex: 8)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Kiran Savani'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kiran Savani'), findsOneWidget);
    expect(find.text('Om Shah'), findsOneWidget);
    expect(find.text('Suresh Patel'), findsNothing);

    // Admin promotes Bhavin Radadiya to Committee Member -> appears in Committee;
    // then promotes him to Trustee -> appears in both Committee & Trustees
    await tester.runAsync(
      () => Repository.instance
          .adminChangeMemberRole('SLPS-2026-2004', 'Committee Member'),
    );
    expect(
      Repository.instance.committee.any((c) => c.name == 'Bhavin Radadiya'),
      isTrue,
    );
    expect(
      Repository.instance.trustees.any((t) => t.name == 'Bhavin Radadiya'),
      isFalse,
    );

    await tester.runAsync(
      () => Repository.instance
          .adminChangeMemberRole('SLPS-2026-2004', 'Trustee'),
    );
    expect(
      Repository.instance.committee.any((c) => c.name == 'Bhavin Radadiya'),
      isTrue,
    );
    expect(
      Repository.instance.trustees.any((t) => t.name == 'Bhavin Radadiya'),
      isTrue,
    );

    // Demote back to Member -> removed from both Committee and Trustees
    await tester.runAsync(
      () => Repository.instance
          .adminChangeMemberRole('SLPS-2026-2004', 'Member'),
    );
    expect(
      Repository.instance.committee.any((c) => c.name == 'Bhavin Radadiya'),
      isFalse,
    );
    expect(
      Repository.instance.trustees.any((t) => t.name == 'Bhavin Radadiya'),
      isFalse,
    );
  });

  test(
      'SheetApiService uses CORS-safe text/plain POST header and follows 302 redirects',
      () async {
    String? seenContentType;
    String? seenMethod;

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        seenMethod = request.method;
        seenContentType = request.headers['content-type'];
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['action'], 'loginWithPassword');
        expect(body['phone'], '9408191506');
        return http.Response(
          '',
          302,
          headers: {
            'location': 'https://script.googleusercontent.com/macros/echo?ok=1',
          },
        );
      }
      if (request.method == 'GET' &&
          request.url.host == 'script.googleusercontent.com') {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'member': {'id': 'SLPS-2026-1001', 'first_name': 'Suprince'},
          }),
          200,
        );
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    final res = await SheetApiService.instance.loginWithPassword(
      phone10: '9408191506',
      password: 'SLPS2026-NEW',
    );
    expect(seenMethod, 'POST');
    expect(seenContentType, startsWith('text/plain'));
    expect(res['status'], 'success');
  });

  testWidgets(
      'Live role promotion updates Member Dashboard without re-login and opens Approvals directly',
      (WidgetTester tester) async {
    String currentRemoteRole = 'member';
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 9408191506',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1004',
        'first_name': 'Bhavin',
        'last_name': 'Radadiya',
        'phone': '+91 97240 55443',
        'role': 'member',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1999',
        'first_name': 'Pending',
        'last_name': 'User',
        'phone': '+91 98000 00001',
        'role': 'member',
        'verified': false,
        'status': 'pending',
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      final action = request.url.queryParameters['action'] ?? '';
      if (request.method == 'GET' && action == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'getMember') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'member': {
                'id': 'SLPS-2026-1004',
                'first_name': 'Bhavin',
                'last_name': 'Radadiya',
                'phone': '+91 97240 55443',
                'role': currentRemoteRole,
                'verified': true,
              },
            }),
            200,
          );
        }
      }
      return http.Response(jsonEncode({'status': 'error'}), 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.syncWithGoogleSheets();
      final bhavin = Repository.instance.allMembers
          .firstWhere((m) => m.id == 'SLPS-2026-1004');
      await Repository.instance.setLoggedInUser(bhavin);
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    // Initially a regular Member: no Member Approvals card or ADMIN badge
    expect(find.text('Member Approvals'), findsNothing);
    expect(find.text('MEMBER'), findsOneWidget);

    // Chief Admin promotes Bhavin to Admin on another device
    currentRemoteRole = 'admin';
    remoteMembers[1]['role'] = 'admin';

    final res = await tester.runAsync(
      () => Repository.instance.refreshCurrentUserLive(),
    );
    expect(res!.roleChanged, isTrue);
    expect(res.newRole, 'Admin');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Dashboard updates live WITHOUT re-login and stays inside Admin's own Management dashboard (no Chief Admin access)!
    expect(Repository.instance.isUserAdmin, isTrue);
    expect(Repository.instance.isChiefAdmin, isFalse);
    expect(find.text('ADMIN'), findsAtLeastNWidgets(1));
    expect(find.text('MANAGEMENT'), findsOneWidget);
    expect(find.text('Member Approvals'), findsOneWidget);
    expect(find.text('Approve Members (1)'), findsOneWidget);
    expect(find.text('Executive Admin Panel'), findsNothing);
    expect(find.text('Chief Panel'), findsNothing);

    // Tapping Approve Members opens the Approvals Management page inside DashboardScreen (NOT AdminDashboardScreen)
    await tester.ensureVisible(find.text('Approve Members (1)'));
    await tester.tap(find.text('Approve Members (1)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AdminDashboardScreen), findsNothing);
    expect(find.byType(AdminApprovalsView), findsOneWidget);
    expect(find.text('Pending User'), findsOneWidget);
    expect(find.text('Approve & Verify'), findsOneWidget);
  });

  testWidgets(
      '9408191506 (SLPS-2026-1001) is Admin (not Chief Admin); only 6356555500 Chief Admin can assign Admin role',
      (WidgetTester tester) async {
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 9408191506',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1004',
        'first_name': 'Bhavin',
        'last_name': 'Radadiya',
        'phone': '+91 97240 55443',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1005',
        'first_name': 'Kiran',
        'last_name': 'Patel',
        'phone': '+91 98251 22222',
        'role': 'member',
        'verified': true,
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      final action = request.url.queryParameters['action'] ?? '';
      if (request.method == 'GET' && action == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': remoteMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'updateRole') {
          return http.Response(
            jsonEncode({'status': 'success', 'message': 'Role updated'}),
            200,
          );
        }
      }
      return http.Response(jsonEncode({'status': 'error'}), 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.syncWithGoogleSheets();
      final admin1001 = Repository.instance.allMembers
          .firstWhere((m) => m.id == 'SLPS-2026-1001');
      await Repository.instance.setLoggedInUser(admin1001);
    });

    // 9408191506 (SLPS-2026-1001) is regular Admin, NOT Chief Admin
    expect(Repository.instance.isUserAdmin, isTrue);
    expect(Repository.instance.isChiefAdmin, isFalse);
    expect(
      Repository.instance.assignableRoles,
      equals(['Member', 'Committee Member', 'Trustee']),
    );

    final failGiveAdmin = await tester.runAsync(
      () => Repository.instance.adminChangeMemberRole('SLPS-2026-1005', 'Admin'),
    );
    expect(failGiveAdmin!['success'], isFalse);

    final failModifyAdmin = await tester.runAsync(
      () => Repository.instance.adminChangeMemberRole('SLPS-2026-1004', 'Member'),
    );
    expect(failModifyAdmin!['success'], isFalse);

    final okCommittee = await tester.runAsync(
      () => Repository.instance
          .adminChangeMemberRole('SLPS-2026-1005', 'Committee Member'),
    );
    expect(okCommittee!['success'], isTrue);

    // Check Admin Dashboard Management views inside DashboardScreen
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    // Drawer has MANAGEMENT category with 4 pages and NO Executive Admin Panel
    await tester.tap(find.byTooltip('All Features Menu'));
    await tester.pumpAndSettle();
    final drawerScrollable = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.descendant(of: find.byType(Drawer), matching: find.text('Manage Notices')),
      200,
      scrollable: drawerScrollable,
    );
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('MANAGEMENT')), findsOneWidget);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Manage Members')), findsOneWidget);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Manage Events')), findsOneWidget);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Approvals')), findsOneWidget);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('Manage Notices')), findsOneWidget);
    expect(find.text('Executive Admin Panel'), findsNothing);

    // Open Manage Members page -> verify box cards, locked Admin badge, and Delete warning dialog
    final manageMembersTile = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Manage Members'),
    );
    await tester.ensureVisible(manageMembersTile);
    await tester.tap(manageMembersTile);
    await tester.pumpAndSettle();
    expect(find.byType(AdminManageMembersView), findsOneWidget);
    expect(find.text('Bhavin Radadiya'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete Member').first);
    await tester.pumpAndSettle();
    expect(find.text('Confirm Member Deletion?'), findsOneWidget);
    expect(find.text('Yes, Delete Member'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Only Chief Admin via 6356555500 / adminslps@2268 can assign Admin role
    final authed = Repository.instance.authenticateAdmin('6356555500', 'adminslps@2268');
    expect(authed, isTrue);
    expect(Repository.instance.isChiefAdmin, isTrue);
    expect(
      Repository.instance.assignableRoles,
      equals(['Member', 'Committee Member', 'Trustee', 'Admin']),
    );
    final chiefPromote = await tester.runAsync(
      () => Repository.instance.adminChangeMemberRole('SLPS-2026-1005', 'Admin'),
    );
    expect(chiefPromote!['success'], isTrue);
  });

  testWidgets(
      'Admin can edit Notice Board notices, edit/delete Events, and manage Ecosystem CRUD',
      (WidgetTester tester) async {
    final seenPostActions = <String>[];
    SheetApiService.httpClientOverride = MockClient((request) async {
      final action = request.url.queryParameters['action'] ?? '';
      if (request.method == 'GET') {
        if (action == 'getMembers') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': [Repository.demoMember.toJson()],
            }),
            200,
          );
        }
        if (action == 'getFamilyMembers') {
          return http.Response(
            jsonEncode({'status': 'success', 'data': []}),
            200,
          );
        }
        return http.Response(jsonEncode({'status': 'error'}), 404);
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        seenPostActions.add(body['action']?.toString() ?? '');
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      return http.Response('Not Found', 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.setLoggedInUser(Repository.demoMember);
    });

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // 1. Notice Board Edit
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen(initialTab: 4)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('Edit Notice'), findsWidgets);
    await tester.tap(find.byTooltip('Edit Notice').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Announcement'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'Updated Annual Blood Camp Notice',
    );
    await tester.tap(find.text('Save Notice Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Updated Annual Blood Camp Notice'), findsOneWidget);

    // 2. Ecosystem CRUD (Add Business)
    await tester.tap(find.text('Ecosystem'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('COMMUNITY ECOSYSTEM MANAGEMENT'), findsOneWidget);

    await tester.tap(find.text('Add Business'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Business Name *'),
      'Patel Precision Works',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Proprietor Name *'),
      'Suprince Kakadiya',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Business').last);
    await tester.pumpAndSettle();
    expect(find.text('Patel Precision Works'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // 3. Events Edit & Delete in EventsCardListView
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EventsCardListView(isAdminMode: true)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Edit Event'), findsWidgets);
    expect(find.byTooltip('Delete Event'), findsWidgets);

    await tester.tap(find.byTooltip('Edit Event').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Community Event'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'Sneha Milan Grand Finale',
    );
    await tester.tap(find.text('Save Event Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Sneha Milan Grand Finale'), findsOneWidget);
    expect(
      seenPostActions,
      containsAll(['updateNotice', 'upsertBusiness', 'updateEvent']),
    );
  });

  testWidgets(
      'Live role changes for Committee Member, Trustee, and Member update UI, access, and scanner live without re-login',
      (WidgetTester tester) async {
    String currentRemoteRole = 'member';
    final remoteMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 9408191506',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1004',
        'first_name': 'Bhavin',
        'last_name': 'Radadiya',
        'phone': '+91 97240 55443',
        'role': 'member',
        'verified': true,
      },
    ];

    SheetApiService.httpClientOverride = MockClient((request) async {
      final action = request.url.queryParameters['action'] ?? '';
      if (request.method == 'GET') {
        if (action == 'getMembers') {
          return http.Response(
            jsonEncode({'status': 'success', 'data': remoteMembers}),
            200,
          );
        }
        if (action == 'getFamilyMembers') {
          return http.Response(
            jsonEncode({'status': 'success', 'data': []}),
            200,
          );
        }
        return http.Response(jsonEncode({'status': 'error'}), 404);
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'getMember') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'member': {
                'id': 'SLPS-2026-1004',
                'first_name': 'Bhavin',
                'last_name': 'Radadiya',
                'phone': '+91 97240 55443',
                'role': currentRemoteRole,
                'verified': true,
              },
            }),
            200,
          );
        }
      }
      return http.Response(jsonEncode({'status': 'error'}), 404);
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.syncWithGoogleSheets();
      final bhavin = Repository.instance.allMembers
          .firstWhere((m) => m.id == 'SLPS-2026-1004');
      await Repository.instance.setLoggedInUser(bhavin);
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('MEMBER'), findsOneWidget);
    expect(find.text('Event Attendance Scanner'), findsNothing);

    // 1. Member -> Committee Member (live, no re-login)
    currentRemoteRole = 'committee';
    remoteMembers[1]['role'] = 'committee';
    await tester.runAsync(() => Repository.instance.refreshCurrentUserLive());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('COMMITTEE MEMBER'), findsOneWidget);
    expect(find.text('Event Attendance Scanner'), findsOneWidget);
    expect(
      Repository.instance.committee.any((c) => c.memberId == 'SLPS-2026-1004'),
      isTrue,
    );

    // Open Event Scanner as Committee Member -> Committee Member Portal (no Create Event)
    await tester.tap(find.text('Open Scanner'));
    await tester.pumpAndSettle();
    expect(find.text('Committee Member Portal'), findsOneWidget);
    expect(find.text('Create Event'), findsNothing);

    // 2. While inside Scanner, Committee Member -> Admin -> upgrades live to Administrator Portal
    currentRemoteRole = 'admin';
    remoteMembers[1]['role'] = 'admin';
    await tester.runAsync(() => Repository.instance.refreshCurrentUserLive());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Administrator Portal'), findsOneWidget);
    expect(find.text('Create Event'), findsOneWidget);

    // 3. While inside Scanner, Admin -> Trustee -> auto-pops scanner & switches card to TRUSTEE
    currentRemoteRole = 'trustee';
    remoteMembers[1]['role'] = 'trustee';
    await tester.runAsync(() => Repository.instance.refreshCurrentUserLive());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Event Attendance & Scanner'), findsNothing);
    expect(find.text('TRUSTEE'), findsOneWidget);
    expect(find.text('Event Attendance Scanner'), findsNothing);
    expect(
      Repository.instance.trustees.any((t) => t.memberId == 'SLPS-2026-1004'),
      isTrue,
    );

    // 4. Trustee -> Member -> reverts to MEMBER & removes from Trustees/Committee live
    currentRemoteRole = 'member';
    remoteMembers[1]['role'] = 'member';
    await tester.runAsync(() => Repository.instance.refreshCurrentUserLive());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('MEMBER'), findsOneWidget);
    expect(
      Repository.instance.trustees.any((t) => t.memberId == 'SLPS-2026-1004'),
      isFalse,
    );
    expect(
      Repository.instance.committee.any((c) => c.memberId == 'SLPS-2026-1004'),
      isFalse,
    );

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Chief Admin can create a Trustee with gallery photo and remove Trustees cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const tinyPngDataUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

    final List<Map<String, dynamic>> postedActions = [];
    final List<Map<String, dynamic>> mockMembers = [
      {
        'id': 'SLPS-2026-1003',
        'first_name': 'Om',
        'last_name': 'Shah',
        'phone': '+91 98765 00003',
        'email': 'om@example.com',
        'role': 'trustee',
        'verified': true,
        'status': 'verified',
      },
    ];
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        postedActions.add(payload);
        if (payload['action'] == 'updateMember' &&
            payload['member_id'] == 'SLPS-2026-1003') {
          mockMembers[0]['role'] = payload['role'] ?? 'member';
        }
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': mockMembers}),
          200,
        );
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    const mediaChannel = MethodChannel('slps.vapi/media');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(mediaChannel, (call) async {
      if (call.method == 'pickImageBase64') {
        return tinyPngDataUri;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(mediaChannel, null);
    });

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.syncWithGoogleSheets();
      Repository.instance.authenticateAdmin(
        Repository.adminMasterUsername,
        Repository.adminMasterPassword,
      );
    });
    addTearDown(() => Repository.instance.logoutAdmin());

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Trustees'), findsOneWidget);
    await tester.tap(find.text('Trustees'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Admin • Trustees'), findsOneWidget);
    // 42 seeded trustees + 1 dynamic member-role Trustee (Om Shah) = 43
    expect(find.text('Board of Trustees (43)'), findsOneWidget);
    expect(find.text('Nanubhai Bambhroliya'), findsOneWidget);
    expect(find.text('President'), findsOneWidget);
    expect(find.text('Gopalbhai Kachhadiya'), findsOneWidget);
    expect(find.text('Vice President'), findsOneWidget);

    // Open Add Trustee form and pick a photo
    await tester.tap(find.text('Add Trustee').first);
    await tester.pumpAndSettle();

    expect(find.text('Add New Trustee'), findsOneWidget);
    expect(find.text('Pick Photo'), findsOneWidget);
    expect(find.text('Appointed Year *'), findsNothing);
    expect(find.text('Phone Number'), findsNothing);
    expect(find.text('Email Address'), findsNothing);
    expect(find.text('Location / Address'), findsNothing);
    expect(find.text('Bio / Community Contributions'), findsNothing);
    // Designation defaults to "Trustee"
    final designationField = tester.widget<TextFormField>(
      find.ancestor(
        of: find.text('Designation'),
        matching: find.byType(TextFormField),
      ),
    );
    expect(designationField.controller?.text, 'Trustee');

    await tester.tap(find.text('Pick Photo'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full Name *'),
      'Dr. Maheshbhai Patel',
    );

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Add Trustee'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Repository.instance.trustees.any(
        (t) =>
            t.name == 'Dr. Maheshbhai Patel' &&
            t.designation == 'Trustee' &&
            t.photo == tinyPngDataUri,
      ),
      isTrue,
    );
    expect(
      postedActions.any(
        (p) =>
            p['action'] == 'upsertTrustee' &&
            p['name'] == 'Dr. Maheshbhai Patel' &&
            p['designation'] == 'Trustee' &&
            p['photo'] == tinyPngDataUri,
      ),
      isTrue,
    );
    expect(find.text('Board of Trustees (44)'), findsOneWidget);
    expect(find.textContaining('Since', findRichText: true), findsNothing);
    expect(find.textContaining('SINCE', findRichText: true), findsNothing);
    expect(find.byType(TrusteePhotoAvatar), findsWidgets);
    expect(find.byType(Image), findsWidgets);

    // Verify User Dashboard Trustees tab renders a GridView card layout with only Image, Name & Designation (no Since)
    await tester.runAsync(() => Repository.instance.setLoggedInUser(Repository.demoMember));
    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(key: UniqueKey(), initialTabIndex: 8)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(GridView), findsOneWidget);
    expect(find.text('Dr. Maheshbhai Patel'), findsOneWidget);
    expect(find.text('Trustee'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Since', findRichText: true), findsNothing);

    // Return to Chief Admin Trustees tab to remove both added & dynamic Trustees
    await tester.pumpWidget(MaterialApp(home: AdminDashboardScreen(key: UniqueKey())));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Trustees'));
    await tester.pump(const Duration(milliseconds: 300));

    // Remove the newly added Trustee (appears first in list)
    await tester.tap(find.byTooltip('Remove Trustee').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove Trustee?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(
      Repository.instance.trustees
          .any((t) => t.name == 'Dr. Maheshbhai Patel'),
      isFalse,
    );
    expect(
      postedActions.any((p) => p['action'] == 'deleteTrustee'),
      isTrue,
    );
    expect(find.text('Board of Trustees (43)'), findsOneWidget);

    // Filter by name and remove dynamic Member-role Trustee (Om Shah)
    final trusteeSearch = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText ==
              'Search trustees by name or designation...',
    );
    await tester.enterText(trusteeSearch, 'Om Shah');
    await tester.pumpAndSettle();

    expect(find.byTooltip('Remove Trustee'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Trustee'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Remove'));
    await tester.pumpAndSettle();

    await tester.enterText(trusteeSearch, '');
    await tester.pumpAndSettle();

    expect(
      Repository.instance.trustees.any((t) => t.name == 'Om Shah'),
      isFalse,
    );
    expect(find.text('Board of Trustees (42)'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Regular Admin can manage Trustees, Job Portal, and Matrimonial profiles inside Management section',
      (WidgetTester tester) async {
    final List<Map<String, dynamic>> postedActions = [];
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        postedActions.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.setLoggedInUser(Repository.demoMember);
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify MANAGEMENT grid includes Trustees, Job Portal & Matrimonial (never Chief Admin)
    expect(Repository.instance.isUserAdmin, isTrue);
    expect(Repository.instance.isChiefAdmin, isFalse);
    expect(find.text('Manage Trustees'), findsOneWidget);
    expect(find.text('Manage Job Portal'), findsOneWidget);
    expect(find.text('Manage Matrimonial'), findsOneWidget);
    expect(find.byType(AdminDashboardScreen), findsNothing);

    // 1. Open Manage Trustees -> add & remove a Trustee
    await tester.ensureVisible(find.text('Manage Trustees'));
    await tester.tap(find.text('Manage Trustees'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AdminManageTrusteesView), findsOneWidget);
    await tester.tap(find.text('Add Trustee'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full Name *'),
      'Admin Added Trustee',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Add Trustee'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Repository.instance.trustees
          .any((t) => t.name == 'Admin Added Trustee'),
      isTrue,
    );
    expect(
      postedActions.any(
        (p) =>
            p['action'] == 'upsertTrustee' &&
            p['admin_id'] == 'SLPS-2026-1001' &&
            p['name'] == 'Admin Added Trustee',
      ),
      isTrue,
    );

    await tester.tap(find.byTooltip('Remove Trustee').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(
      Repository.instance.trustees
          .any((t) => t.name == 'Admin Added Trustee'),
      isFalse,
    );

    // 2. Switch to Overview -> Open Manage Job Portal -> add & delete a Job profile
    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(key: UniqueKey(), initialTabIndex: 18)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AdminManageJobsView), findsOneWidget);

    await tester.tap(find.text('Add Job'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Candidate Name *'),
      'Harshil Patel',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Position / Role *'),
      'Flutter Developer',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Job Profile'));
    await tester.pumpAndSettle();

    expect(
      Repository.instance.jobs.any((j) => j.name == 'Harshil Patel'),
      isTrue,
    );
    expect(postedActions.any((p) => p['action'] == 'upsertJob'), isTrue);

    await tester.tap(find.byTooltip('Delete Job Profile').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(
      Repository.instance.jobs.any((j) => j.name == 'Harshil Patel'),
      isFalse,
    );

    // 3. Open Manage Matrimonial -> add & delete a Matrimonial biodata
    await tester.pumpWidget(
      MaterialApp(home: DashboardScreen(key: UniqueKey(), initialTabIndex: 19)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AdminManageMatrimonialView), findsOneWidget);

    await tester.tap(find.text('Add Biodata'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Candidate Name *'),
      'Priya Desai',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Qualification *'),
      'M.Sc. IT',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Occupation *'),
      'Data Analyst',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Native Village *'),
      'Vapi',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Add Biodata'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Repository.instance.matrimonialProfiles
          .any((m) => m.name == 'Priya Desai'),
      isTrue,
    );
    expect(
      postedActions.any((p) => p['action'] == 'upsertMatrimonial'),
      isTrue,
    );

    await tester.tap(find.byTooltip('Delete Biodata').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(
      Repository.instance.matrimonialProfiles
          .any((m) => m.name == 'Priya Desai'),
      isFalse,
    );

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Chief Admin logs in via LoginScreen (6356555500 / adminslps@2268), Gateway button is removed, and OTP is blocked',
      (WidgetTester tester) async {
    final List<String> otpNetworkCalls = [];
    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'POST') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        final act = (payload['action'] ?? '').toString();
        if (act == 'sendOtp' || act == 'verifyOtp' || act == 'loginWithPassword') {
          otpNetworkCalls.add(act);
        }
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() => Repository.instance.initialize());
    addTearDown(() => Repository.instance.logoutAdmin());

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // Chief Administration button is completely removed
    expect(find.text('Executive Admin Gateway'), findsNothing);
    expect(find.byIcon(Icons.shield_outlined), findsNothing);

    // 1. Entering 6356555500 and tapping OTP must block OTP without network calls
    await tester.enterText(find.byType(TextField).at(0), '6356555500');
    await tester.tap(find.text('OTP'));
    await tester.pump();
    expect(
      find.text('OTP login is disabled for Chief Admin (6356555500). Please use Password login.'),
      findsOneWidget,
    );
    expect(otpNetworkCalls, isEmpty);

    // 2. Switching to OTP with empty phone, then entering 6356555500 and tapping Get Code / Login must also block OTP
    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.tap(find.text('OTP'));
    await tester.pump();
    expect(find.text('Get Code'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '6356555500');
    await tester.tap(find.text('Get Code'));
    await tester.pump();
    expect(
      find.text('OTP login is disabled for Chief Admin (6356555500). Please sign in using Password.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(
      find.text('OTP login is disabled for Chief Admin (6356555500). Only Password access is allowed.'),
      findsOneWidget,
    );
    expect(otpNetworkCalls, isEmpty);

    // 3. Switch to Password mode -> wrong password fails cleanly
    await tester.tap(find.text('Password').first);
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), 'wrongpass');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(
      find.text('Incorrect Chief Admin password. OTP login is disabled for this number.'),
      findsOneWidget,
    );
    expect(Repository.instance.isChiefAdmin, isFalse);

    // 4. Correct password (adminslps@2268) navigates directly to Chief Admin Panel
    await tester.enterText(find.byType(TextField).at(1), 'adminslps@2268');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(Repository.instance.isChiefAdmin, isTrue);
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(otpNetworkCalls, isEmpty);

    // 5. Logout from Chief Admin Panel clears session and returns to LoginScreen
    await tester.tap(find.byTooltip('Exit Admin Portal'));
    await tester.pumpAndSettle();
    expect(Repository.instance.isChiefAdmin, isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
      'Events button hides count until opened and Event card Open Scanner button opens EventAttendanceScreen cleanly',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      Repository.instance.authenticateAdmin('6356555500', 'adminslps@2268');
    });
    addTearDown(() => Repository.instance.logoutAdmin());

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    final eventCount = Repository.instance.events.length;
    expect(eventCount, greaterThan(0));

    // Side panel "Events & Scanner" tile has NO event count badge before/on button
    final eventsTileRow = find.ancestor(
      of: find.text('Events & Scanner'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: eventsTileRow.first, matching: find.text('$eventCount')),
      findsNothing,
    );

    // Count IS shown in header once Events & Scanner section is opened
    await tester.tap(find.text('Events & Scanner').first);
    await tester.pumpAndSettle();
    expect(
      find.text('ATTENDANCE SCANNER EVENTS ($eventCount)'),
      findsOneWidget,
    );

    // Every event card displays an Open Scanner ElevatedButton that opens EventAttendanceScreen
    final cardOpenScannerBtn = find.widgetWithText(ElevatedButton, 'Open Scanner');
    expect(cardOpenScannerBtn, findsWidgets);
    await tester.tap(cardOpenScannerBtn.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(EventAttendanceScreen), findsOneWidget);
  });

  testWidgets(
      'ProcessingOverlay displays a small circular progress indicator while an async action runs',
      (WidgetTester tester) async {
    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ProcessingOverlay(
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: ElevatedButton(
            onPressed: () => ProcessingController.run(() => completer.future),
            child: const Text('Run Slow Task'),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('slps_processing_circle')), findsNothing);

    await tester.tap(find.text('Run Slow Task'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const ValueKey('slps_processing_circle')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('slps_processing_circle')), findsNothing);
    expect(ProcessingController.activeCount.value, 0);
  });

  testWidgets(
      'Attendance scanner resolves last 4 digits of member IDs (1001, 1002, 1003)',
      (WidgetTester tester) async {
    final mockMembers = <Map<String, dynamic>>[
      {
        'id': 'SLPS-2026-1001',
        'first_name': 'Suprince',
        'last_name': 'Kakadiya',
        'phone': '+91 9408191506',
        'role': 'admin',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1002',
        'first_name': 'Abhay',
        'last_name': 'Kachhadiya',
        'phone': '+91 9909931577',
        'role': 'committee',
        'verified': true,
      },
      {
        'id': 'SLPS-2026-1003',
        'first_name': 'Om',
        'last_name': 'Shah',
        'phone': '+91 9876500003',
        'role': 'trustee',
        'verified': true,
      },
    ];
    final List<String> checkedInIds = [];

    SheetApiService.httpClientOverride = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.queryParameters['action'] == 'getMembers') {
        return http.Response(
          jsonEncode({'status': 'success', 'data': mockMembers}),
          200,
        );
      }
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['action'] == 'markAttendance') {
          checkedInIds.add((body['qr_code'] ?? '').toString());
        }
        return http.Response(jsonEncode({'status': 'success'}), 200);
      }
      return http.Response(
        jsonEncode({'status': 'success', 'data': <dynamic>[]}),
        200,
      );
    });
    addTearDown(() => SheetApiService.httpClientOverride = null);

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.syncWithGoogleSheets();
      await Repository.instance.setLoggedInUser(Repository.demoMember);
    });

    final eventId = Repository.instance.events[1].id;

    // Last 4 digits "1001", "1002", "1003" resolve and mark attendance cleanly
    for (final entry in const [
      ['1001', 'SLPS-2026-1001', 'Suprince Kakadiya'],
      ['1002', 'SLPS-2026-1002', 'Abhay Kachhadiya'],
      ['1003', 'SLPS-2026-1003', 'Om Shah'],
    ]) {
      final res = await tester.runAsync(
        () => Repository.instance.markEventAttendance(
          eventId: eventId,
          qrData: entry[0],
          markedByName: 'Suprince Kakadiya',
          markedByRole: 'Admin',
        ),
      );
      expect(res!['success'], isTrue);
      expect((res['identity'] as DecodedQrIdentity).id, entry[1]);
      expect((res['identity'] as DecodedQrIdentity).fullName, entry[2]);
    }

    expect(
      checkedInIds,
      containsAll(['SLPS-2026-1001', 'SLPS-2026-1002', 'SLPS-2026-1003']),
    );

    // Duplicate check-in with "1002" is rejected accurately
    final dup = await tester.runAsync(
      () => Repository.instance.markEventAttendance(
        eventId: eventId,
        qrData: '1002',
        markedByName: 'Suprince Kakadiya',
        markedByRole: 'Admin',
      ),
    );
    expect(dup!['success'], isFalse);
    expect(dup['alreadyMarked'], isTrue);
  });

  testWidgets(
      'Digital ID and Family QR pass dialogs render Share QR to WhatsApp button and share PNG bytes',
      (WidgetTester tester) async {
    Map<dynamic, dynamic>? sharedArgs;
    const mediaChannel = MethodChannel('slps.vapi/media');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(mediaChannel, (call) async {
      if (call.method == 'shareImageToWhatsApp') {
        sharedArgs = call.arguments as Map<dynamic, dynamic>;
        return true;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(mediaChannel, null);
    });

    SharedPreferences.setMockInitialValues({'slps_permissions_prompted': true});
    await tester.runAsync(() async {
      await Repository.instance.initialize();
      await Repository.instance.setLoggedInUser(Repository.demoMember);
    });

    // 1. Digital ID tab shows Share QR to WhatsApp button and invokes share channel
    await tester.pumpWidget(
      const MaterialApp(home: DashboardScreen(initialTabIndex: 10)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final shareBtn = find.widgetWithText(ElevatedButton, 'Share QR to WhatsApp');
    expect(shareBtn, findsOneWidget);
    await tester.ensureVisible(shareBtn);
    await tester.tap(shareBtn);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(sharedArgs, isNotNull);
    final pngBytes = sharedArgs!['bytes'] as Uint8List;
    expect(pngBytes.length, greaterThan(100));
    expect(pngBytes.sublist(0, 4), equals([137, 80, 78, 71]));
    expect(sharedArgs!['text'].toString(), contains(Repository.demoMember.fullName));
    expect(sharedArgs!['text'].toString(), contains(Repository.demoMember.id));

    // 2. ProfileQrPassDialog also shows Share QR to WhatsApp button
    sharedArgs = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileQrPassDialog(
            identity: DecodedQrIdentity.member(Repository.demoMember),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final dialogShareBtn = find.widgetWithText(ElevatedButton, 'Share QR to WhatsApp');
    expect(dialogShareBtn, findsOneWidget);
    await tester.ensureVisible(dialogShareBtn);
    await tester.tap(dialogShareBtn);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(sharedArgs, isNotNull);
    expect((sharedArgs!['bytes'] as Uint8List).length, greaterThan(100));
  });
}
