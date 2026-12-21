import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_member/features/home/home_shell.dart';
import 'package:dmst_member/shared/api.dart';
import 'package:dmst_member/shared/language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

FakeBackend _homeBackend() => FakeBackend()
  ..on(
    'GET',
    '/public/bootstrap',
    (_) => (
      200,
      <String, Object?>{
        'branding': <String, Object?>{'bannerLogoUrl': null, 'logoUrl': null},
      },
    ),
  )
  ..on(
    'GET',
    '/public/home',
    (_) => (
      200,
      <String, Object?>{
        'content': <String, Object?>{
          'slides': <Map<String, Object?>>[
            <String, Object?>{
              'title': 'Unity · Welfare · Progress',
              'body': 'Slide one body text.',
            },
            <String, Object?>{
              'title': 'Together for a stronger community',
              'body': 'Slide two body text.',
            },
          ],
          'aboutPreview': 'Existing approved about description.',
          'vision': <String, Object?>{
            'title': 'Our Vision',
            'body': 'Existing approved vision description.',
          },
          'mission': <String, Object?>{
            'title': 'Our Mission',
            'body': 'Existing approved mission description.',
          },
        },
        'announcements': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'a1',
            'title': 'Community Meet 2026',
            'body': 'Annual community gathering details for all members.',
            'pinned': true,
            'publishedAt': '2026-12-14T10:00:00Z',
            'imageUrl': null,
          },
          <String, Object?>{
            'id': 'a2',
            'title': 'Scholarship Applications Open',
            'body': 'Eligible students may submit applications before January.',
            'pinned': false,
            'publishedAt': '2026-12-10T10:00:00Z',
            'imageUrl': null,
          },
        ],
      },
    ),
  )
  ..on(
    'GET',
    '/public/announcements',
    (_) => (
      200,
      <String, Object?>{
        'items': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'a1',
            'title': 'Community Meet 2026',
            'body': 'Annual community gathering details for all members.',
            'pinned': true,
            'publishedAt': '2026-12-14T10:00:00Z',
          },
        ],
      },
    ),
  );

Future<void> _pumpHome(
  WidgetTester tester, {
  Size size = const Size(390, 2200),
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'language': locale.languageCode,
    'dmst.member.accessToken': 'access-token',
    'dmst.member.refreshToken': 'refresh-token-123456789',
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final Dio dio = Dio()..httpClientAdapter = _homeBackend();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWith(
          (Ref ref) => ApiClient(
            baseUrl: 'http://test',
            tokenStore: SharedPrefsTokenStore(namespace: 'dmst.member'),
            refreshPath: '/member/auth/refresh',
            dio: dio,
          ),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const <Locale>[Locale('kn'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomeShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('homepage preserves exact vertical section order', (
    WidgetTester tester,
  ) async {
    await _pumpHome(tester, size: const Size(390, 2400));

    final double headerTop = tester.getTopLeft(find.byType(BrandBanner)).dy;
    final double sliderTop = tester
        .getTopLeft(find.text('Unity · Welfare · Progress'))
        .dy;
    final double aboutHeadingTop = tester.getTopLeft(find.text('About Us')).dy;
    final double aboutBodyTop = tester
        .getTopLeft(find.text('Existing approved about description.'))
        .dy;
    final double announcementsTop = tester
        .getTopLeft(find.text('Announcements'))
        .dy;
    final double visionTop = tester.getTopLeft(find.text('Our Vision')).dy;
    final double missionTop = tester.getTopLeft(find.text('Our Mission')).dy;
    final double bottomNavTop = tester
        .getTopLeft(find.byType(NavigationBar))
        .dy;

    expect(headerTop, lessThan(sliderTop));
    expect(sliderTop, lessThan(aboutHeadingTop));
    expect(aboutHeadingTop, lessThan(aboutBodyTop));
    expect(aboutBodyTop, lessThan(announcementsTop));
    expect(announcementsTop, lessThan(visionTop));
    expect(visionTop, lessThan(missionTop));
    expect(missionTop, lessThan(bottomNavTop));

    // Vision and Mission must be separate vertical cards, never side-by-side.
    final Rect visionRect = tester.getRect(find.text('Our Vision'));
    final Rect missionRect = tester.getRect(find.text('Our Mission'));
    expect(missionRect.top, greaterThan(visionRect.bottom));

    // Announcements elements visible
    expect(find.text('View All'), findsOneWidget);
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Community Meet 2026'), findsOneWidget);
    expect(find.text('14 Dec 2026'), findsOneWidget);
    // One banner card is on screen at a time; each has its own button.
    expect(find.textContaining('View Details'), findsWidgets);
  });

  testWidgets('homepage announcement detail and View All work', (
    WidgetTester tester,
  ) async {
    await _pumpHome(tester, size: const Size(390, 2400));

    await tester.tap(find.text('Community Meet 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Close'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('View All'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
  });

  testWidgets('homepage renders cleanly in Kannada', (
    WidgetTester tester,
  ) async {
    await _pumpHome(
      tester,
      size: const Size(390, 2400),
      locale: const Locale('kn'),
    );
    expect(find.text('ನಮ್ಮ ಬಗ್ಗೆ'), findsOneWidget);
    expect(find.text('ಪ್ರಕಟಣೆಗಳು'), findsOneWidget);
    expect(find.text('ಎಲ್ಲಾ ನೋಡಿ'), findsOneWidget);
    expect(find.text('ನಮ್ಮ ದೃಷ್ಟಿಕೋನ'), findsOneWidget);
    expect(find.text('ನಮ್ಮ ಧ್ಯೇಯ'), findsOneWidget);
  });

  for (final Size sz in const <Size>[
    Size(360, 800),
    Size(375, 812),
    Size(390, 844),
    Size(412, 915),
    Size(430, 932),
    Size(768, 1024),
    Size(1280, 900),
  ]) {
    testWidgets('no overflow at ${sz.width.toInt()}x${sz.height.toInt()}', (
      WidgetTester tester,
    ) async {
      await _pumpHome(tester, size: sz);
      expect(tester.takeException(), isNull);
    });
  }
}
