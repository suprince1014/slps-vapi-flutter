import 'package:first_app/models/dashboard_models.dart';
import 'package:first_app/services/repository.dart';
import 'package:first_app/widgets/ads_box.dart';
import 'package:first_app/widgets/ads_upload_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AdItem duration rules', () {
    test('image defaults to 3s and video defaults/caps at 10s', () {
      const imageAd = AdItem(
        id: '1',
        title: 'Image Ad',
        mediaType: AdMediaType.image,
      );
      const videoAd = AdItem(
        id: '2',
        title: 'Video Ad',
        mediaType: AdMediaType.video,
      );
      const longVideoAd = AdItem(
        id: '3',
        title: 'Long Video Ad',
        mediaType: AdMediaType.video,
        durationSeconds: 15,
      );

      expect(imageAd.effectiveDurationSeconds, 3);
      expect(videoAd.effectiveDurationSeconds, 10);
      expect(longVideoAd.effectiveDurationSeconds, 10);
    });
  });

  group('AdsBox widget', () {
    testWidgets('renders nothing when ads list is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AdsBox(ads: [])),
        ),
      );
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('auto-advances 3s for image ad, 10s for video ad, and loops right', (
      tester,
    ) async {
      const ads = [
        AdItem(
          id: 'ad-1',
          title: 'First Image Ad',
          subtitle: 'Should not be shown',
          sponsorName: 'Slot 1',
          ctaLabel: 'Ignore',
          mediaType: AdMediaType.image,
        ),
        AdItem(
          id: 'ad-2',
          title: 'Second Video Ad',
          mediaType: AdMediaType.video,
        ),
        AdItem(
          id: 'ad-3',
          title: 'Third Image Ad',
          mediaType: AdMediaType.image,
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: AdsBox(ads: ads),
            ),
          ),
        ),
      );

      expect(find.text('First Image Ad'), findsOneWidget);
      expect(find.text('1 / 3'), findsNothing);
      expect(find.byIcon(Icons.volume_off_rounded), findsNothing);
      expect(find.text('Should not be shown'), findsNothing);
      expect(find.text('Slot 1'), findsNothing);
      expect(find.text('Ignore'), findsNothing);

      // Advance 3 seconds for image ad -> transitions to video ad
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Second Video Ad'), findsOneWidget);

      // At 5 seconds, video ad should still be visible
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Second Video Ad'), findsOneWidget);

      // After remaining 5 seconds (total 10s), transitions to third ad
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Third Image Ad'), findsOneWidget);

      // After 3 seconds on third ad, continues right smoothly back to first ad
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('First Image Ad'), findsOneWidget);
    });
  });

  group('AdsUploadSection widget', () {
    testWidgets('renders inline upload studio with no on/off toggle switches and publishes ads', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() => Repository.instance.initialize());
      Repository.instance.setAds(const []);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: AdsUploadSection(),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Upload Advertisement'), findsOneWidget);
      expect(find.text('Upload & Publish Ad'), findsOneWidget);
      expect(find.text('Published Ads'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);

      // Enter URL & title and publish
      await tester.enterText(
        find.byType(TextField).at(0),
        'https://example.com/banner.jpg',
      );
      await tester.enterText(
        find.byType(TextField).at(1),
        'Live Community Banner',
      );
      await tester.ensureVisible(find.text('Upload & Publish Ad'));
      await tester.tap(find.text('Upload & Publish Ad'));
      await tester.pump();

      expect(Repository.instance.ads.length, 1);
      expect(Repository.instance.ads.first.title, 'Live Community Banner');
      expect(Repository.instance.ads.first.isActive, isTrue);
      expect(find.text('Live Community Banner'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
    });
  });
}
