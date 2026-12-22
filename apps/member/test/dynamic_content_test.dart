import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_member/app/config.dart';
import 'package:dmst_member/features/home/announcement_carousel.dart';
import 'package:dmst_member/features/home/home_shell.dart';
import 'package:dmst_member/features/registration/registration_models.dart';
import 'package:dmst_member/features/registration/registration_wizard_page.dart';
import 'package:dmst_member/shared/api.dart';
import 'package:dmst_member/shared/language.dart';
import 'package:dmst_member/shared/notices.dart';
import 'package:dmst_member/shared/widgets/form_widgets.dart';
import 'package:dmst_member/shared/validators.dart';
import 'package:dmst_member/shared/widgets/brand_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeBackend backend, {
  Widget home = const HomeShell(),
  int tab = 0,
  Size size = const Size(390, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'language': 'en',
    'dmst.member.accessToken': 'access-token',
    'dmst.member.refreshToken': 'refresh-token-123456789',
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final Dio dio = Dio()..httpClientAdapter = backend;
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
        locale: const Locale('en'),
        supportedLocales: const <Locale>[Locale('kn'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home is HomeShell ? HomeShell(initialTab: tab) : home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('home page', () {
    testWidgets('About text comes from the admin content', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend()
        ..on(
          'GET',
          '/public/home',
          (_) => (
            200,
            <String, Object?>{
              'content': <String, Object?>{
                'slides': <Object>[],
                'aboutPreview': 'About text written by the admin.',
                'aboutImageUrl': '/api/v1/files/public/about.jpg',
                'vision': <String, Object?>{'title': null, 'body': null},
                'mission': <String, Object?>{'title': null, 'body': null},
              },
              'announcements': <Object>[],
            },
          ),
        );
      await _pump(tester, backend);
      expect(find.text('About text written by the admin.'), findsOneWidget);
      // The admin's About image is requested from the host the app talks to.
      final Iterable<String> urls = tester
          .widgetList<Image>(find.byType(Image))
          .map((Image i) => i.image)
          .whereType<NetworkImage>()
          .map((NetworkImage i) => i.url);
      expect(
        urls.toList(),
        contains('${AppConfig.apiBaseUrl}/api/v1/files/public/about.jpg'),
      );
      expect(find.text('No announcements yet.'), findsOneWidget);
      // The complete logo sits in a circle in the header.
      expect(find.byType(BrandLogo), findsOneWidget);
    });

    testWidgets('an announcement with three images shows all of them', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend()
        ..on(
          'GET',
          '/public/home',
          (_) => (
            200,
            <String, Object?>{
              'content': null,
              'announcements': <Object>[
                <String, Object?>{
                  'id': 'a1',
                  'title': 'Health camp',
                  'body': 'Free check-up this Sunday.',
                  'imageUrl': '/api/v1/files/public/1.jpg',
                  'imageUrls': <String>[
                    '/api/v1/files/public/1.jpg',
                    '/api/v1/files/public/2.jpg',
                    '/api/v1/files/public/3.jpg',
                  ],
                  'pinned': false,
                  'publishedAt': '2026-12-20T10:00:00Z',
                  'eventDate': '2026-12-31',
                  'location': 'Bengaluru',
                },
              ],
            },
          ),
        );
      await _pump(tester, backend);
      // A banner card: title, event date and place, text, View Details,
      // and a badge saying how many images there are.
      expect(find.byType(AnnouncementBanner), findsOneWidget);
      expect(find.text('31 Dec 2026'), findsOneWidget);
      expect(find.text('Bengaluru'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AnnouncementBanner),
          matching: find.text('View Details'),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.text('Health camp'));
      await tester.pumpAndSettle();
      // The detail has a swipeable gallery with one page per image.
      final PageView gallery = tester.widget<PageView>(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(PageView),
        ),
      );
      expect(gallery.childrenDelegate.estimatedChildCount, 3);
      expect(tester.takeException(), isNull);
    });
  });

  group('services', () {
    testWidgets('shows the services the admin published', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend()
        ..on(
          'GET',
          '/public/services',
          (_) => (
            200,
            <String, Object?>{
              'items': <Object>[
                <String, Object?>{
                  'slug': 'scholarship',
                  'title': 'Scholarship Scheme',
                  'shortDescription': 'Fee support for students.',
                  'icon': 'school',
                  'imageUrl': null,
                  'category': <String, Object?>{'name': 'Education'},
                },
              ],
            },
          ),
        )
        ..on(
          'GET',
          '/public/services/scholarship',
          (_) => (
            200,
            <String, Object?>{
              'description': 'Full description from the admin.',
              'benefits': <String>['Tuition fee support'],
              'eligibility': <String>[],
              'documents': <String>[],
              'contact': <String, Object?>{},
              'faqs': <Object>[],
            },
          ),
        );
      await _pump(tester, backend, tab: 1, size: const Size(390, 900));
      expect(find.text('Scholarship Scheme'), findsOneWidget);
      expect(find.text('Fee support for students.'), findsOneWidget);
      expect(find.text('EDUCATION'), findsOneWidget);

      await tester.tap(find.text('Scholarship Scheme'));
      await tester.pumpAndSettle();
      expect(find.text('Full description from the admin.'), findsOneWidget);
      expect(find.text('Tuition fee support'), findsOneWidget);
    });

    testWidgets('says so when nothing is published', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend()
        ..on(
          'GET',
          '/public/services',
          (_) => (200, <String, Object?>{'items': <Object>[]}),
        );
      await _pump(tester, backend, tab: 1, size: const Size(390, 900));
      expect(find.text('No services yet'), findsOneWidget);
    });

    testWidgets('offers Retry when the server fails, then loads', (
      WidgetTester tester,
    ) async {
      bool fail = true;
      final FakeBackend backend = FakeBackend()
        ..on(
          'GET',
          '/public/services',
          (_) => fail
              ? (
                  500,
                  <String, Object?>{
                    'error': <String, String>{
                      'code': 'SERVER',
                      'message': 'Server error',
                    },
                  },
                )
              : (
                  200,
                  <String, Object?>{
                    'items': <Object>[
                      <String, Object?>{
                        'slug': 's',
                        'title': 'Health Camp',
                        'shortDescription': 'Free check-ups.',
                      },
                    ],
                  },
                ),
        );
      await _pump(tester, backend, tab: 1, size: const Size(390, 900));
      expect(find.text('Could not load'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Health Camp'), findsOneWidget);
    });
  });

  group('profile', () {
    testWidgets(
      'shows only mobile and Not Registered, then only name and mobile',
      (WidgetTester tester) async {
        await _pump(tester, FakeBackend(), tab: 3, size: const Size(390, 900));
        // Before the profile is saved: mobile number and "Not Registered".
        expect(find.text('+91 9845012301'), findsOneWidget);
        expect(find.text('Not Registered'), findsOneWidget);
        expect(find.text('Asha Nair'), findsNothing);
        expect(find.textContaining('Registration Status'), findsNothing);
        expect(find.textContaining('Address:'), findsNothing);

        await tester.tap(find.text('Complete Profile'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey<String>('profileDisplayName')),
            matching: find.byType(EditableText),
          ),
          'Asha N Rao',
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        // After saving: the updated name and the mobile number, nothing else.
        expect(find.text('Asha N Rao'), findsOneWidget);
        expect(find.text('+91 9845012301'), findsOneWidget);
        expect(find.text('Not Registered'), findsNothing);
        expect(find.textContaining('Registration Status'), findsNothing);
        expect(find.textContaining('Display Name:'), findsNothing);
        expect(find.text('Edit Profile'), findsOneWidget);
      },
    );
  });

  group('registration', () {
    testWidgets('the Caste dropdown lists the options from the server', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        FakeBackend(),
        size: const Size(390, 900),
        // A draft saved on the Community Details step.
        home: const RegistrationWizardPage(
          draft: Draft(
            id: 'd1',
            mode: 'NEW_FAMILY',
            step: 2,
            data: <String, dynamic>{},
          ),
        ),
      );
      expect(find.text('Step 3 of 8 : Community Details'), findsOneWidget);
      final Finder caste = find.byKey(
        const ValueKey<String>('field-casteCategoryId'),
      );
      expect(caste, findsOneWidget);

      await tester.tap(caste);
      await tester.pumpAndSettle();
      for (final String option in const <String>[
        'Channa Dasar',
        'Holeya Dasar',
        'Mala Dasari',
        'Holeya Dasari',
      ]) {
        expect(find.text(option), findsOneWidget);
      }
      await tester.tap(find.text('Mala Dasari'));
      await tester.pumpAndSettle();
      // The choice is shown in the field.
      expect(
        find.descendant(of: caste, matching: find.text('Mala Dasari')),
        findsOneWidget,
      );
    });

    test('a differently named caste list still fills the dropdown', () {
      final RegistrationConfig config = RegistrationConfig.fromJson(
        <String, dynamic>{
          'fields': <Object>[],
          'options': <String, Object?>{
            'CASTE_CATEGORY': <Object>[
              <String, String>{'id': '1', 'code': 'A', 'label': 'Channa Dasar'},
            ],
          },
        },
      );
      expect(config.list('CASTE').single.label, 'Channa Dasar');
      expect(config.list('GENDER'), isEmpty);
    });
  });

  group('aadhaar', () {
    testWidgets('Aadhaar is required before leaving the Contact step', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        FakeBackend(),
        size: const Size(390, 900),
        home: const RegistrationWizardPage(
          draft: Draft(
            id: 'd1',
            mode: 'NEW_FAMILY',
            step: 1,
            data: <String, dynamic>{},
          ),
        ),
      );
      expect(find.text('Step 2 of 8 : Contact Information'), findsOneWidget);
      final Finder aadhaar = find.descendant(
        of: find.byKey(const ValueKey<String>('field-aadhaar')),
        matching: find.byType(EditableText),
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey<String>('field-postalAddress')),
          matching: find.byType(EditableText),
        ),
        '12, 1st Main, Attibele',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey<String>('field-pincode')),
          matching: find.byType(EditableText),
        ),
        '562107',
      );
      await tester.tap(find.byKey(const ValueKey<String>('next')));
      await tester.pumpAndSettle();
      expect(find.text('Enter the Aadhaar number'), findsOneWidget);
      expect(find.text('Step 2 of 8 : Contact Information'), findsOneWidget);

      final String valid = <String>[
        for (int d = 0; d < 10; d++) '23412341234$d',
      ].firstWhere(Validators.verhoeffValid);
      await tester.enterText(aadhaar, valid);
      await tester.tap(find.byKey(const ValueKey<String>('next')));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 8 : Community Details'), findsOneWidget);
    });
  });

  group('dropdown', () {
    testWidgets(
      'opens anchored under the field, same width, and closes on choice or outside tap',
      (WidgetTester tester) async {
        await _pump(
          tester,
          FakeBackend(),
          size: const Size(390, 900),
          home: const RegistrationWizardPage(
            draft: Draft(
              id: 'd1',
              mode: 'NEW_FAMILY',
              step: 2,
              data: <String, dynamic>{},
            ),
          ),
        );
        final Finder field = find.descendant(
          of: find.byKey(const ValueKey<String>('field-casteCategoryId')),
          matching: find.byType(InputDecorator),
        );
        final Rect box = tester.getRect(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        final Rect first = tester.getRect(find.text('Channa Dasar'));
        expect(first.top, greaterThan(box.bottom)); // below the field
        final Rect panel = tester.getRect(
          find
              .ancestor(
                of: find.text('Channa Dasar'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(panel.left, closeTo(box.left, 1));
        expect(panel.width, closeTo(box.width, 1));

        // Tapping outside closes it without choosing.
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('Holeya Dasari'), findsNothing);

        // Choosing closes it and shows the choice.
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Holeya Dasari'));
        await tester.pumpAndSettle();
        expect(find.text('Mala Dasari'), findsNothing);
        expect(
          find.descendant(of: field, matching: find.text('Holeya Dasari')),
          findsOneWidget,
        );
      },
    );

    testWidgets('opens upward when there is no room below', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PickerField<String>(
                  label: 'Topic',
                  value: null,
                  load: () async => <String>['One', 'Two', 'Three'],
                  itemLabel: (String s) => s,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final Finder field = find.byType(InputDecorator);
      final Rect box = tester.getRect(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Three')).bottom, lessThan(box.top));
    });
  });

  group('notifications', () {
    testWidgets('show at the top for 2 seconds; a new one replaces the old', (
      WidgetTester tester,
    ) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext c) {
                ctx = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      showMessage(ctx, 'First');
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.text('First')).top, lessThan(120));
      await tester.pump(const Duration(milliseconds: 1500));
      showMessage(ctx, 'Second');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      // 1.8 s after "Second" appeared it is still there; by 2.5 s it is gone.
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('Second'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
    });
  });
}
