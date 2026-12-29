import 'dart:convert';

import 'package:first_app/services/app_version_service.dart';
import 'package:first_app/services/sheet_api_service.dart';
import 'package:first_app/widgets/app_update_banner.dart';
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
}
