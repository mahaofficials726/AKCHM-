import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_member/features/registration/my_registrations_tab.dart';
import 'package:dmst_member/features/registration/registration_detail_page.dart';
import 'package:dmst_member/features/registration/registration_models.dart';
import 'package:dmst_member/features/registration/registration_success_page.dart';
import 'package:dmst_member/features/registration/registration_wizard_page.dart';
import 'package:dmst_member/shared/api.dart';
import 'package:dmst_member/shared/language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

Future<void> _pumpKn(
  WidgetTester tester,
  Widget child, {
  FakeBackend? backend,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'language': 'kn',
    'dmst.member.accessToken': 'access-token',
    'dmst.member.refreshToken': 'refresh-token-123456789',
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final Dio dio = Dio()..httpClientAdapter = backend ?? FakeBackend();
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
        locale: const Locale('kn'),
        supportedLocales: const <Locale>[Locale('kn'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('registration wizard review step renders Kannada labels', (
    WidgetTester tester,
  ) async {
    final Draft draft = Draft(
      id: 'd1',
      mode: 'NEW_FAMILY',
      step: 7,
      data: <String, dynamic>{
        'isSelf': true,
        'fullName': 'Asha Nair',
        'fatherOrGuardianName': 'Ravi Kumar',
        'genderId': 'g-FEMALE',
        'dateOfBirth': '1990-05-02',
        'mobile': '9845012301',
        'casteCategoryId': 'c-MALA_DASARI',
        'native': <String, dynamic>{
          'district': <String, String>{
            'id': 'd-beng',
            'name': 'Bengaluru Urban',
          },
          'taluk': <String, String>{'id': 't-anek', 'name': 'Anekal'},
        },
        'present': <String, dynamic>{
          'district': <String, String>{
            'id': 'd-beng',
            'name': 'Bengaluru Urban',
          },
          'taluk': <String, String>{'id': 't-anek', 'name': 'Anekal'},
        },
        'maritalStatusId': 'm-UNMARRIED',
      },
    );
    await _pumpKn(tester, RegistrationWizardPage(draft: draft));

    expect(find.text('ವೈಯಕ್ತಿಕ ನೋಂದಣಿ'), findsOneWidget);
    expect(
      find.text('ಹಂತ 8 ರಲ್ಲಿ 8 : ಪರಿಶೀಲಿಸಿ ಮತ್ತು ಸಲ್ಲಿಸಿ'),
      findsOneWidget,
    );
    expect(
      find.text('ಸಲ್ಲಿಸುವ ಮೊದಲು ದಯವಿಟ್ಟು ನಿಮ್ಮ ಮಾಹಿತಿಯನ್ನು ಪರಿಶೀಲಿಸಿ.'),
      findsOneWidget,
    );
    expect(find.text('ನೋಂದಣಿ ಸಲ್ಲಿಸಿ'), findsOneWidget);
    expect(find.text('ಕರಡು ಉಳಿಸಿ'), findsOneWidget);
    expect(find.textContaining('ಮಹಿಳೆ'), findsOneWidget);
    expect(find.textContaining('ಅವಿವಾಹಿತ'), findsOneWidget);
    expect(find.textContaining('ಮಾಲಾದಾಸರಿ'), findsOneWidget);
  });

  testWidgets('registration wizard steps render Kannada labels', (
    WidgetTester tester,
  ) async {
    final Draft draft = Draft(
      id: 'd1',
      mode: 'NEW_FAMILY',
      step: 0,
      data: <String, dynamic>{},
    );
    await _pumpKn(tester, RegistrationWizardPage(draft: draft));
    expect(find.text('ಹಂತ 1 ರಲ್ಲಿ 8 : ವೈಯಕ್ತಿಕ ಮತ್ತು ಗುರುತು'), findsOneWidget);
    expect(find.text('ಈ ನೋಂದಣಿ ಯಾರಿಗಾಗಿ'), findsOneWidget);
    expect(find.text('ನನಗಾಗಿ'), findsOneWidget);
    expect(find.text('ನನ್ನ ಕುಟುಂಬದ ವ್ಯಕ್ತಿಗಾಗಿ'), findsOneWidget);
    expect(find.text('ಪುರುಷ'), findsOneWidget);
    expect(find.text('ಮಹಿಳೆ'), findsOneWidget);
    expect(find.text('ಮುಂದುವರಿಸಿ'), findsOneWidget);
  });

  testWidgets(
    'registration wizard loads caste choices from backend CASTE options',
    (WidgetTester tester) async {
      final Draft draft = Draft(
        id: 'd1',
        mode: 'NEW_FAMILY',
        step: 2,
        data: <String, dynamic>{},
      );
      await _pumpKn(tester, RegistrationWizardPage(draft: draft));
      await tester.tap(
        find.byKey(const ValueKey<String>('field-casteCategoryId')),
      );
      await tester.pumpAndSettle();
      expect(find.text('ಚೆನ್ನದಾಸರ್'), findsOneWidget);
      expect(find.text('ಹೊಲೆಯ ದಾಸರ್'), findsOneWidget);
      expect(find.text('ಮಾಲಾದಾಸರಿ'), findsOneWidget);
      expect(find.text('ಹೊಲೆಯದಾಸರಿ'), findsOneWidget);
    },
  );

  testWidgets('registration success page renders Kannada labels', (
    WidgetTester tester,
  ) async {
    await _pumpKn(
      tester,
      const RegistrationSuccessPage(
        result: SubmitResult(
          registrationId: 'r1',
          regNo: 'REG-2026-000045',
          memberCode: 'BENG-ANEK-0001-01',
          familyCode: 'BENG-ANEK-0001',
        ),
        name: 'Asha Nair',
      ),
    );
    expect(find.text('ನೋಂದಣಿ ಸಲ್ಲಿಸಲಾಗಿದೆ'), findsOneWidget);
    expect(find.text('ಅರ್ಜಿ ಸಂಖ್ಯೆ'), findsOneWidget);
    expect(find.text('ವೈಯಕ್ತಿಕ ಐಡಿ'), findsOneWidget);
    expect(find.text('ಕುಟುಂಬ ಐಡಿ'), findsOneWidget);
    expect(find.text('ಮುಗಿದಿದೆ'), findsOneWidget);
  });

  testWidgets('my registrations tab renders Kannada labels', (
    WidgetTester tester,
  ) async {
    await _pumpKn(tester, const MyRegistrationsTab());
    expect(find.text('ನನ್ನ ನೋಂದಣಿಗಳು'), findsOneWidget);
    expect(find.text('ನಿಮ್ಮ ಅರ್ಜಿಗಳ ಸ್ಥಿತಿಯನ್ನು ಪರಿಶೀಲಿಸಿ'), findsOneWidget);
    expect(find.text('ಹೊಸ ನೋಂದಣಿ'), findsOneWidget);
    expect(find.text('ನೋಂದಣಿ ಪ್ರಾರಂಭಿಸಿ'), findsOneWidget);
  });

  testWidgets('registration detail page renders Kannada labels', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on(
        'GET',
        '/me/registrations/reg1',
        (_) => (
          200,
          <String, Object?>{
            'id': 'reg1',
            'regNo': 'REG-2026-000045',
            'status': 'CORRECTION_REQUESTED',
            'correctionReason': 'Fix photo',
            'member': <String, Object?>{
              'serialNo': 1,
              'memberCode': 'BENG-ANEK-0001-01',
              'familyCode': 'BENG-ANEK-0001',
              'fullName': 'Asha Nair',
              'gender': 'Female',
              'casteCategory': 'Mala Dasari',
              'education': 'Graduate',
              'occupation': 'Government',
              'maritalStatus': 'Unmarried',
              'agricultureLand': true,
              'ownSite': false,
            },
            'timeline': <Object>[
              <String, Object?>{
                'action': 'SUBMITTED',
                'at': '2026-12-14T10:00:00Z',
              },
            ],
          },
        ),
      );
    await _pumpKn(
      tester,
      const RegistrationDetailPage(id: 'reg1'),
      backend: backend,
    );
    expect(find.text('ನೋಂದಣಿ'), findsOneWidget);
    expect(find.text('ತಿದ್ದುಪಡಿ ಅಗತ್ಯವಿದೆ'), findsOneWidget);
    expect(find.text('ತಿದ್ದುಪಡಿ ಮಾಡಿ ಮತ್ತೆ ಸಲ್ಲಿಸಿ'), findsOneWidget);
    expect(find.text('ಗುರುತು'), findsOneWidget);
    expect(find.text('ಮಹಿಳೆ'), findsOneWidget);
    expect(find.text('ಮಾಲಾದಾಸರಿ'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ಮದುವೆ ಮತ್ತು ಆಸ್ತಿ'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('ಹೌದು'), findsOneWidget);
    expect(find.text('ಇಲ್ಲ'), findsOneWidget);
  });
}
