import 'dart:convert';

import 'package:first_app/services/app_version_service.dart';
import 'package:first_app/services/sheet_api_service.dart';
import 'package:first_app/widgets/app_update_banner.dart';
import 'package:first_app/widgets/app_update_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    SheetApiService.httpClientOverride = null;
    AppVersionService.instance.resetForTesting();
  });

  group('AppVersionService version comparison', () {
    test('detects outdated versions and skips when already up to date', () {
      expect(
        AppVersionService.isOutdatedVersion(
          latestVersion: '1.0.1',
          latestBuild: 2,
          currentVer: '1.0.0',
          currentBld: 1,
        ),
        isTrue,
      );

      expect(
        AppVersionService.isOutdatedVersion(
          latestVersion: '1.0.0',
          latestBuild: 2,
          currentVer: '1.0.0',
          currentBld: 1,
        ),
        isTrue,
      );

      expect(
        AppVersionService.isOutdatedVersion(
          latestVersion: '1.0.1',
          latestBuild: 2,
          currentVer: '1.0.1',
          currentBld: 2,
        ),
        isFalse,
      );

      expect(
        AppVersionService.isOutdatedVersion(
          latestVersion: '1.0.1',
          latestBuild: 2,
          currentVer: '1.1.0',
          currentBld: 3,
        ),
        isFalse,
      );
    });
  });

  group('AppUpdateBanner widget', () {
    testWidgets('shows update banner when outdated and hides when up to date', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      AppVersionService.instance.resetForTesting();
      AppVersionService.instance.debugCurrentVersionOverride = '1.0.0';
      AppVersionService.instance.debugCurrentBuildOverride = 1;

      SheetApiService.httpClientOverride = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'latest_version': '1.0.1',
              'latest_build': 2,
              'play_store_url': 'https://play.google.com/store/apps/details?id=com.slpsvapi.app',
              'app_store_url': 'https://apps.apple.com',
              'release_notes': 'Faster loading and new features.',
              'force_update': false,
            },
          }),
          200,
        );
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AppUpdateBanner()),
        ),
      );
      expect(find.textContaining('New Update Available'), findsNothing);

      await tester.runAsync(() => AppVersionService.instance.checkForUpdate(force: true));
      await tester.pump();

      expect(find.text('New Update Available (v1.0.1)'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);

      // Now simulate user is already on 1.0.1+2 -> banner disappears
      AppVersionService.instance.debugCurrentVersionOverride = '1.0.1';
      AppVersionService.instance.debugCurrentBuildOverride = 2;
      await tester.runAsync(() => AppVersionService.instance.checkForUpdate(force: true));
      await tester.pump();

      expect(find.textContaining('New Update Available'), findsNothing);
    });
  });

  group('AppUpdateGate force-update popup', () {
    testWidgets(
      'blocks app with force-update popup, launches store on Update, closes app on Cancel, and hides when up to date',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        AppVersionService.instance.resetForTesting();
        AppVersionService.instance.debugCurrentVersionOverride = '1.0.8';
        AppVersionService.instance.debugCurrentBuildOverride = 8;

        String? launchedUrl;
        bool exitedApp = false;
        AppVersionService.instance.debugLaunchStoreOverride = (url) async {
          launchedUrl = url;
          return true;
        };
        AppVersionService.instance.debugExitAppOverride = () {
          exitedApp = true;
        };

        SheetApiService.httpClientOverride = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'latest_version': '1.0.9',
                'latest_build': 9,
                'play_store_url':
                    'https://play.google.com/store/apps/details?id=com.slpsvapi.app',
                'app_store_url': 'https://apps.apple.com/app/id123456',
                'release_notes': 'Critical security & UI improvements.',
                'force_update': true,
              },
            }),
            200,
          );
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: AppUpdateGate(
              child: Scaffold(body: Center(child: Text('Home Content'))),
            ),
          ),
        );

        expect(find.text('Update Available'), findsNothing);

        await tester.runAsync(
          () => AppVersionService.instance.checkForUpdate(force: true),
        );
        await tester.pumpAndSettle();

        // Force-update popup is visible with version comparison & release notes
        expect(find.text('Update Available'), findsOneWidget);
        expect(find.text('REQUIRED UPDATE'), findsOneWidget);
        expect(find.text('v1.0.8'), findsOneWidget);
        expect(find.text('v1.0.9'), findsOneWidget);
        expect(
          find.text('Critical security & UI improvements.'),
          findsOneWidget,
        );

        // Tapping Update redirects to store
        await tester.tap(find.text('Update'));
        await tester.pumpAndSettle();
        expect(
          launchedUrl,
          'https://play.google.com/store/apps/details?id=com.slpsvapi.app',
        );

        // Tapping Cancel closes the app
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        expect(exitedApp, isTrue);

        // When user updates to 1.0.9+9, popup disappears
        AppVersionService.instance.debugCurrentVersionOverride = '1.0.9';
        AppVersionService.instance.debugCurrentBuildOverride = 9;
        await tester.runAsync(
          () => AppVersionService.instance.checkForUpdate(force: true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update Available'), findsNothing);
      },
    );

    testWidgets(
      'triggers automatically from Google Play Store check without admin backend update',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        AppVersionService.instance.resetForTesting();
        AppVersionService.instance.debugCurrentVersionOverride = '1.0.8';
        AppVersionService.instance.debugCurrentBuildOverride = 8;

        // Backend still reports 1.0.8+8 (admin has NOT published anything)
        SheetApiService.httpClientOverride = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'latest_version': '1.0.8',
                'latest_build': 8,
                'force_update': false,
              },
            }),
            200,
          );
        });

        // Play Store reports build 9 is available
        AppVersionService.instance.debugPlayStoreCheckOverride = () async =>
            const AppUpdateInfo(
              latestVersion: '1.0.8',
              latestBuild: 9,
              playStoreUrl: AppUpdateInfo.defaultPlayStoreUrl,
              appStoreUrl: '',
              releaseNotes: 'A new version (Build 9) is available on Google Play.',
              forceUpdate: true,
            );

        await tester.pumpWidget(
          const MaterialApp(
            home: AppUpdateGate(
              child: Scaffold(body: Center(child: Text('Home Content'))),
            ),
          ),
        );

        await tester.runAsync(
          () => AppVersionService.instance.checkForUpdate(force: true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update Available'), findsOneWidget);
        expect(find.text('v1.0.8 (8)'), findsOneWidget);
        expect(find.text('Build 9'), findsOneWidget);
      },
    );

    testWidgets(
      'triggers automatically from Apple App Store lookup without admin backend update',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        AppVersionService.instance.resetForTesting();
        AppVersionService.instance.debugCurrentVersionOverride = '1.0.8';
        AppVersionService.instance.debugCurrentBuildOverride = 8;
        AppVersionService.instance.debugForceIosPlatformForTesting = true;
        final mockClient = MockClient((request) async {
          if (request.url.host == 'itunes.apple.com') {
            return http.Response(
              jsonEncode({
                'resultCount': 1,
                'results': [
                  {
                    'version': '1.0.9',
                    'trackViewUrl': 'https://apps.apple.com/app/id999999',
                    'releaseNotes': 'App Store release 1.0.9',
                  },
                ],
              }),
              200,
            );
          }
          // Backend still reports 1.0.8+8 (admin has NOT published anything)
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'latest_version': '1.0.8',
                'latest_build': 8,
                'force_update': false,
              },
            }),
            200,
          );
        });
        AppVersionService.instance.debugHttpClientOverride = mockClient;
        SheetApiService.httpClientOverride = mockClient;

        await tester.pumpWidget(
          const MaterialApp(
            home: AppUpdateGate(
              child: Scaffold(body: Center(child: Text('Home Content'))),
            ),
          ),
        );

        await tester.runAsync(
          () => AppVersionService.instance.checkForUpdate(force: true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update Available'), findsOneWidget);
        expect(find.text('v1.0.9'), findsOneWidget);
        expect(find.text('App Store release 1.0.9'), findsOneWidget);
      },
    );

    testWidgets(
      'does not block app when force_update is false or when Play Store confirms up to date',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        AppVersionService.instance.resetForTesting();
        AppVersionService.instance.debugCurrentVersionOverride = '1.2.0';
        AppVersionService.instance.debugCurrentBuildOverride = 9;
        AppVersionService.instance.debugPlayStoreConfirmedUpToDateOverride =
            true;

        SheetApiService.httpClientOverride = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'latest_version': '1.2.1',
                'latest_build': 10,
                'play_store_url':
                    'https://play.google.com/store/apps/details?id=com.slpsvapi.app',
                'release_notes': 'Optional update.',
                'force_update': false,
              },
            }),
            200,
          );
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: AppUpdateGate(
              child: Scaffold(body: Center(child: Text('Home Content'))),
            ),
          ),
        );

        await tester.runAsync(
          () => AppVersionService.instance.checkForUpdate(force: true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update Available'), findsNothing);
        expect(find.text('Home Content'), findsOneWidget);
        expect(AppVersionService.instance.isUpdateAvailable, isFalse);
      },
    );
  });
}
