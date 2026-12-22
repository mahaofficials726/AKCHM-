import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_member/app/app.dart';
import 'package:dmst_member/features/auth/auth_repository.dart';
import 'package:dmst_member/features/auth/create_account_page.dart';
import 'package:dmst_member/features/auth/forgot_password_page.dart';
import 'package:dmst_member/features/auth/reset_password_page.dart';
import 'package:dmst_member/features/auth/sign_in_page.dart';
import 'package:dmst_member/features/auth/verify_mobile_page.dart';
import 'package:dmst_member/features/home/home_shell.dart';
import 'package:dmst_member/features/language/language_page.dart';
import 'package:dmst_member/features/registration/registration_success_page.dart';
import 'package:dmst_member/features/registration/registration_wizard_page.dart';
import 'package:dmst_member/features/splash/splash_page.dart';
import 'package:dmst_member/shared/api.dart';
import 'package:dmst_member/shared/language.dart';
import 'package:dmst_member/shared/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

final Finder _submit = find.byKey(const ValueKey<String>('submit'));
final Finder _next = find.byKey(const ValueKey<String>('next'));

Finder _key(String name) => find.byKey(ValueKey<String>(name));

Finder _field(String name) =>
    find.descendant(of: _key(name), matching: find.byType(EditableText));

const Map<String, Object> _signedIn = <String, Object>{
  'language': 'en',
  'dmst.member.accessToken': 'access-token',
  'dmst.member.refreshToken': 'refresh-token-123456789',
};

Future<SharedPreferences> _pumpApp(
  WidgetTester tester, {
  Map<String, Object> saved = const <String, Object>{},
  Size size = const Size(360, 800),
  FakeBackend? backend,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(saved);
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
      child: const DmstMemberApp(),
    ),
  );
  return prefs;
}

Future<void> _finishSplash(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 2500));
  await tester.pumpAndSettle();
}

Future<void> _pumpSignIn(
  WidgetTester tester, {
  Size size = const Size(360, 800),
  FakeBackend? backend,
}) async {
  await _pumpApp(
    tester,
    saved: <String, Object>{'language': 'en'},
    size: size,
    backend: backend,
  );
  await _finishSplash(tester);
  expect(find.byType(SignInPage), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens picker [key] and chooses [item].
Future<void> _pick(WidgetTester tester, String key, String item) async {
  await _tap(tester, _key(key));
  // The list opens as a dropdown anchored under the field.
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

/// Opens date field [key] and accepts the date the picker opens on.
Future<void> _pickDate(WidgetTester tester, String key) async {
  await _tap(tester, _key(key));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(_field(key));
  await tester.enterText(_field(key), text);
  await tester.pump();
}

void main() {
  group('profile', () {
    testWidgets('brand banner shows the exact Kannada organization name', (
      WidgetTester tester,
    ) async {
      await _pumpApp(tester, saved: _signedIn, size: const Size(320, 568));
      await _finishSplash(tester);
      expect(find.text('ಅಖಿಲ ಕರ್ನಾಟಕ ಚೆನ್ನದಾಸರ'), findsOneWidget);
      expect(
        find.text('(ಪ್ರ.ಜಾ.) ಮಹಾಸಭಾ (ರಿ.) ರಾಜ್ಯ ಘಟಕ ಬೆಂಗಳೂರು'),
        findsOneWidget,
      );
      expect(find.text('(ಚೆನ್ನದಾಸರ್, ಹೊಲೆಯದಾಸರ್, ಮಾಲಾದಾಸರಿ,'), findsOneWidget);
      expect(find.text('ಹೊಲೆಯದಾಸರಿ ಸಮುದಾಯಗಳ ಸಂಘಟನೆ)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('mobile formatting never duplicates the country code', () {
      expect(formatMobile('9845012301'), '+91 9845012301');
      expect(formatMobile('+91 9845012301'), '+91 9845012301');
      expect(formatMobile('919845012301'), '+91 9845012301');
    });

    testWidgets('profile completion keeps the authenticated mobile unchanged', (
      WidgetTester tester,
    ) async {
      final Map<String, Object?> me = <String, Object?>{
        'account': <String, Object?>{
          ...FakeBackend.account,
          'profileAddress': 'Old address',
        },
        'self': null,
        'registrationStatus': 'NOT_REGISTERED',
        'families': <Object>[],
      };
      final FakeBackend backend = FakeBackend()
        ..on('GET', '/me', (_) => (200, me))
        ..on('PATCH', '/me', (Call c) {
          final Map<String, dynamic> body = c.body! as Map<String, dynamic>;
          expect(body.containsKey('mobile'), isFalse);
          final Map<String, Object?> account =
              me['account']! as Map<String, Object?>;
          me['account'] = <String, Object?>{
            ...account,
            'displayName': body['displayName'],
            'profileAddress': body['address'],
            'email': body['email'],
          };
          return (200, me);
        });

      await _pumpApp(tester, saved: _signedIn, backend: backend);
      await _finishSplash(tester);
      await _tap(tester, find.text('Profile').last);
      // This account already saved an address, so the header shows the name
      // and the mobile number, with no registration status.
      expect(find.text('+91 9845012301'), findsOneWidget);
      expect(find.text('Not Registered'), findsNothing);
      expect(find.textContaining('Registration Status'), findsNothing);

      await _tap(tester, find.text('Edit Profile'));
      expect(find.text('9845012301'), findsNothing);
      expect(find.text('+91 9845012301'), findsOneWidget);
      await _enter(tester, 'profileDisplayName', 'Asha Updated');
      await _enter(tester, 'profileAddress', 'New address');
      await _tap(tester, find.text('Save Changes'));

      expect(find.text('Asha Updated'), findsOneWidget);
      // After saving: only the updated name and the mobile number.
      expect(find.text('+91 9845012301'), findsOneWidget);
      expect(find.text('Not Registered'), findsNothing);
      final Map<String, dynamic> sent =
          backend.callsTo('PATCH', '/me').single.body! as Map<String, dynamic>;
      expect(sent, containsPair('displayName', 'Asha Updated'));
      expect(sent, containsPair('address', 'New address'));
      expect(sent.containsKey('mobile'), isFalse);
    });

    testWidgets('profile settings are translated in Kannada', (
      WidgetTester tester,
    ) async {
      await _pumpApp(
        tester,
        saved: <String, Object>{..._signedIn, 'language': 'kn'},
      );
      await _finishSplash(tester);
      await _tap(tester, find.text('ಪ್ರೊಫೈಲ್').last);
      expect(find.text('ನೋಂದಾಯಿಸಲಾಗಿಲ್ಲ'), findsOneWidget);
      expect(find.text('+91 9845012301'), findsOneWidget);

      await _tap(tester, find.text('ಪ್ರೊಫೈಲ್ ಪೂರ್ಣಗೊಳಿಸಿ'));
      expect(find.text('ಪ್ರದರ್ಶನ ಹೆಸರು'), findsOneWidget);
      expect(find.text('ವಿಳಾಸ'), findsOneWidget);
      expect(find.text('ಬದಲಾವಣೆಗಳನ್ನು ಉಳಿಸಿ'), findsOneWidget);
      await _tap(tester, find.byTooltip('ಹಿಂದೆ'));
      await tester.pumpAndSettle();

      await _tap(tester, find.text('ಪಾಸ್‌ವರ್ಡ್ ಬದಲಾಯಿಸಿ'));
      expect(find.text('ಪ್ರಸ್ತುತ ಪಾಸ್‌ವರ್ಡ್'), findsOneWidget);
      expect(find.text('ಕನಿಷ್ಠ 8 ಅಕ್ಷರಗಳು'), findsOneWidget);
      await _tap(tester, find.byTooltip('ಹಿಂದೆ'));
      await tester.pumpAndSettle();

      await _tap(tester, find.text('ಅಧಿಸೂಚನೆ ಸೆಟ್ಟಿಂಗ್‌ಗಳು'));
      expect(find.text('ಅಪ್ಲಿಕೇಶನ್ ಅಧಿಸೂಚನೆಗಳು'), findsOneWidget);
      await _tap(tester, find.byTooltip('ಹಿಂದೆ'));
      await tester.pumpAndSettle();

      await _tap(tester, find.text('ಸಹಾಯ ಮತ್ತು ಬೆಂಬಲ'));
      expect(find.text('ಸಹಾಯ ಮಾಡಲು ನಾವು ಇದ್ದೇವೆ'), findsOneWidget);
      await _tap(tester, find.byTooltip('ಹಿಂದೆ'));
      await tester.pumpAndSettle();

      // The Profile menu lists the pages the office published.
      await _tap(tester, find.text('ನಿಯಮಗಳು ಮತ್ತು ಷರತ್ತುಗಳು'));
      expect(find.text('ನಿಯಮಗಳು ಮತ್ತು ಷರತ್ತುಗಳು'), findsWidgets);
      expect(find.textContaining('Be accurate.'), findsOneWidget);
      await _tap(tester, find.byTooltip('ಹಿಂದೆ'));
      await tester.pumpAndSettle();

      await _tap(tester, find.text('ಗೌಪ್ಯತಾ ನೀತಿ'));
      expect(find.text('ಗೌಪ್ಯತಾ ನೀತಿ'), findsWidgets);
      expect(find.textContaining('We keep your details safe.'), findsOneWidget);
    });
  });

  group('splash and language', () {
    testWidgets('splash shows the artwork, then the language screen', (
      WidgetTester tester,
    ) async {
      await _pumpApp(tester);
      expect(find.byType(SplashPage), findsOneWidget);
      expect(
        tester.widget<Image>(find.byType(Image)).image,
        SplashPage.artwork,
      );

      await _finishSplash(tester);
      expect(find.byType(LanguagePage), findsOneWidget);
    });

    testWidgets('Kannada is preselected; Continue saves it and opens sign-in', (
      WidgetTester tester,
    ) async {
      final SharedPreferences prefs = await _pumpApp(tester);
      await _finishSplash(tester);

      await _tap(tester, find.text('Continue'));

      expect(prefs.getString('language'), 'kn');
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('a saved language skips the language screen', (
      WidgetTester tester,
    ) async {
      await _pumpApp(tester, saved: <String, Object>{'language': 'kn'});
      await _finishSplash(tester);
      expect(find.byType(LanguagePage), findsNothing);
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('a stored session opens the home screen', (
      WidgetTester tester,
    ) async {
      await _pumpApp(tester, saved: _signedIn);
      await _finishSplash(tester);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.text('Namaskara, Asha Nair'), findsOneWidget);
    });
  });

  group('sign in', () {
    testWidgets('empty form shows every error', (WidgetTester tester) async {
      await _pumpSignIn(tester);
      await _tap(tester, _submit);

      expect(
        find.text('Enter your mobile number or Member ID'),
        findsOneWidget,
      );
      expect(find.text('Enter your password'), findsOneWidget);
      expect(
        find.text(
          'Accept the Terms & Conditions and Privacy Policy to sign in',
        ),
        findsOneWidget,
      );
    });

    testWidgets('wrong password shows the server message', (
      WidgetTester tester,
    ) async {
      await _pumpSignIn(tester);
      await tester.enterText(_field('userId'), '9845012301');
      await tester.enterText(_field('password'), 'wrong');
      await _tap(tester, _key('agree'));
      await _tap(tester, _submit);

      expect(
        find.text('The mobile number or password is incorrect.'),
        findsOneWidget,
      );
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('correct password signs in and stores the session', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend();
      await _pumpSignIn(tester, backend: backend);
      await tester.enterText(_field('userId'), 'BENG-ANEK-0001-01');
      await tester.enterText(_field('password'), 'Member@2026');
      await _tap(tester, _key('agree'));
      await _tap(tester, _submit);

      expect(find.byType(HomeShell), findsOneWidget);
      expect(
        (backend.callsTo('POST', '/member/auth/login').single.body!
            as Map<dynamic, dynamic>)['identifier'],
        'BENG-ANEK-0001-01',
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('dmst.member.accessToken'), 'access-token');
    });

    testWidgets('the eye shows and hides the password', (
      WidgetTester tester,
    ) async {
      await _pumpSignIn(tester);
      bool hidden() =>
          tester.widget<EditableText>(_field('password')).obscureText;
      expect(hidden(), isTrue);
      await _tap(tester, find.byTooltip('Show password'));
      expect(hidden(), isFalse);
    });
  });

  group('create account', () {
    testWidgets('rejects bad values', (WidgetTester tester) async {
      await _pumpSignIn(tester);
      await _tap(tester, find.text('Create an Account'));

      await tester.enterText(_field('name'), 'A');
      await tester.enterText(_field('mobile'), '12345');
      await tester.enterText(_field('email'), 'not-an-email');
      await tester.enterText(_field('password'), 'weak');
      await tester.enterText(_field('confirm'), 'different');
      await _tap(tester, _submit);

      expect(find.text('Enter at least 2 characters'), findsOneWidget);
      expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(
        find.text('Password does not meet the rules below'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('creates the account, verifies the mobile and signs in', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend();
      await _pumpSignIn(tester, backend: backend);
      await _tap(tester, find.text('Create an Account'));

      await tester.enterText(_field('name'), 'Asha Nair');
      await tester.enterText(_field('mobile'), '9876543210');
      await tester.enterText(_field('email'), 'asha@example.com');
      await tester.enterText(_field('password'), 'Member2026');
      await tester.enterText(_field('confirm'), 'Member2026');
      await _tap(tester, _submit);

      expect(find.byType(VerifyMobilePage), findsOneWidget);
      final Map<dynamic, dynamic> body =
          backend.callsTo('POST', '/member/auth/register').single.body!
              as Map<dynamic, dynamic>;
      expect(body['displayName'], 'Asha Nair');
      expect(body['mobile'], '9876543210');

      await tester.enterText(_field('otp'), '246810');
      await _tap(tester, _submit);
      expect(find.byType(HomeShell), findsOneWidget);
    });
  });

  group('forgot and reset password', () {
    testWidgets('an invalid mobile number stays on the screen', (
      WidgetTester tester,
    ) async {
      await _pumpSignIn(tester);
      await _tap(tester, find.text('Forgot Password?'));
      expect(find.byType(ForgotPasswordPage), findsOneWidget);

      await _tap(tester, _submit);
      expect(find.text('Enter your mobile number'), findsOneWidget);
      await tester.enterText(_field('mobile'), '1234567890');
      await _tap(tester, _submit);
      expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
      expect(find.byType(ResetPasswordPage), findsNothing);
    });

    testWidgets('OTP and new password reset it and return to sign-in', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend();
      await _pumpSignIn(tester, backend: backend);
      await _tap(tester, find.text('Forgot Password?'));
      await tester.enterText(_field('mobile'), '9876543210');
      await _tap(tester, _submit);
      expect(find.byType(ResetPasswordPage), findsOneWidget);

      await _tap(tester, _submit);
      expect(find.text('Enter the 6-digit OTP'), findsOneWidget);

      await tester.enterText(_field('otp'), '13ab5790');
      await tester.pump();
      expect(
        tester.widget<EditableText>(_field('otp')).controller.text,
        '135790',
      );
      await tester.enterText(_field('password'), 'Member2026');
      await tester.enterText(_field('confirm'), 'Member2026');
      await _tap(tester, _submit);

      expect(find.byType(SignInPage), findsOneWidget);
      expect(
        find.text('Password updated. Sign in with your new password.'),
        findsOneWidget,
      );
      final Map<dynamic, dynamic> body =
          backend.callsTo('POST', '/member/auth/reset-password').single.body!
              as Map<dynamic, dynamic>;
      expect(body, <String, String>{
        'mobile': '9876543210',
        'code': '135790',
        'newPassword': 'Member2026',
      });
    });
  });

  group('registration', () {
    testWidgets('all 8 steps submit every field to the server', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend();
      await _pumpApp(tester, saved: _signedIn, backend: backend);
      await _finishSplash(tester);
      await _tap(tester, find.text('Start Registration'));
      expect(find.byType(RegistrationWizardPage), findsOneWidget);
      expect(find.text('Step 1 of 8 : Personal & Identity'), findsOneWidget);

      // 1 Personal & Identity — name and mobile are prefilled from the account.
      expect(
        tester.widget<EditableText>(_field('field-fullName')).controller.text,
        'Asha Nair',
      );
      await _tap(tester, _next);
      expect(find.text("Enter the name"), findsOneWidget); // father / husband
      await _enter(tester, 'field-fatherOrGuardianName', 'Ravi Kumar');
      await _tap(tester, find.text('Female'));
      await _pickDate(tester, 'field-dateOfBirth');
      await _tap(tester, _next);

      // 2 Contact
      expect(find.text('Step 2 of 8 : Contact Information'), findsOneWidget);
      // A 12-digit number whose check digit is wrong.
      final String badAadhaar = <String>[
        for (int d = 0; d < 10; d++) '23412341234$d',
      ].firstWhere((String n) => !Validators.verhoeffValid(n));
      await _enter(tester, 'field-aadhaar', badAadhaar);
      await _tap(tester, _next);
      expect(find.text('This is not a valid Aadhaar number'), findsOneWidget);
      await _enter(
        tester,
        'field-aadhaar',
        <String>[
          for (int d = 0; d < 10; d++) '23412341234$d',
        ].firstWhere(Validators.verhoeffValid),
      );
      await _enter(tester, 'field-postalAddress', '12, 1st Main, Attibele');
      await _enter(tester, 'field-pincode', '562107');
      await _tap(tester, _next);

      // 3 Community
      expect(find.text('Step 3 of 8 : Community Details'), findsOneWidget);
      await _pick(tester, 'field-casteCategoryId', 'Channa Dasar');
      await _enter(tester, 'field-gotraBedagu', 'Kashyapa');
      await _enter(tester, 'field-rdNumber', 'RD0012345');
      await _tap(tester, _next);

      // 4 Native place
      await _tap(tester, _next);
      expect(find.text('Select native district'), findsOneWidget);
      await _pick(tester, 'field-nativeDistrictId', 'Bengaluru Urban');
      await _pick(tester, 'field-nativeTalukId', 'Anekal');
      await _pick(tester, 'field-nativeGramPanchayatId', 'Attibele');
      await _enter(tester, 'field-nativeVillageId', 'Attibele');
      await _tap(tester, _next);

      // 5 Present residence: same as native
      expect(
        find.text('Step 5 of 8 : Present Residence & Family'),
        findsOneWidget,
      );
      await _tap(tester, _key('sameAsNative'));
      await _tap(tester, _next);

      // 6 Education & job
      await _pick(tester, 'field-educationId', 'Graduate');
      await _pick(tester, 'field-occupationId', 'Government');
      await _tap(tester, _next);

      // 7 Marriage & property
      await _tap(tester, find.text('Married'));
      await _pickDate(tester, 'field-dateOfMarriage');
      await _tap(
        tester,
        find.descendant(
          of: _key('field-agricultureLand'),
          matching: find.text('Yes'),
        ),
      );
      await _tap(
        tester,
        find.descendant(of: _key('field-ownSite'), matching: find.text('No')),
      );
      await _tap(
        tester,
        find.descendant(
          of: _key('field-ownBuilding'),
          matching: find.text('Yes'),
        ),
      );
      await _enter(tester, 'field-remarks', 'Test remarks');
      await _tap(tester, _next);

      // 8 Review
      expect(find.text('Step 8 of 8 : Review & Submit'), findsOneWidget);
      expect(find.textContaining('Bengaluru Urban'), findsWidgets);
      await _tap(tester, find.text('Submit Registration'));
      expect(find.text('Please confirm the declaration'), findsOneWidget);
      await _tap(tester, _key('declaration'));
      await _tap(tester, find.text('Submit Registration'));

      expect(find.byType(RegistrationSuccessPage), findsOneWidget);
      expect(find.text('BENG-ANEK-0001-01'), findsOneWidget);

      final Map<String, dynamic> body =
          backend.callsTo('POST', '/registrations').single.body!
              as Map<String, dynamic>;
      expect(body['mode'], 'NEW_FAMILY');
      expect(body['declaration'], true);
      expect(body['family'], <String, Object?>{
        'districtId': 'd-beng',
        'talukId': 't-anek',
        'gramPanchayatId': 'gp-1',
        'villageName': 'Attibele',
        'addressLine': '12, 1st Main, Attibele',
        'pincode': '562107',
      });
      final Map<String, dynamic> m = body['member'] as Map<String, dynamic>;
      expect(m, containsPair('isSelf', true));
      expect(m, containsPair('fullName', 'Asha Nair'));
      expect(m, containsPair('fatherOrGuardianName', 'Ravi Kumar'));
      expect(m, containsPair('genderId', 'g-FEMALE'));
      expect(m, containsPair('dateOfBirth', '1990-01-01'));
      expect(m, containsPair('mobile', '9845012301'));
      expect(m, containsPair('email', 'asha@example.com'));
      expect(m, containsPair('aadhaar', null));
      expect(m, containsPair('casteCategoryId', 'c-CHANNA_DASAR'));
      expect(m, containsPair('gotraBedagu', 'Kashyapa'));
      expect(m, containsPair('rdNumber', 'RD0012345'));
      expect(m, containsPair('nativeDistrictId', 'd-beng'));
      expect(m, containsPair('nativeTalukId', 't-anek'));
      expect(m, containsPair('nativeGramPanchayatId', 'gp-1'));
      expect(m, containsPair('nativeVillageName', 'Attibele'));
      expect(m, containsPair('educationId', 'e-GRADUATE'));
      expect(m, containsPair('occupationId', 'o-GOVT'));
      expect(m, containsPair('maritalStatusId', 'm-MARRIED'));
      expect(m, containsPair('dateOfMarriage', '1990-01-01'));
      expect(m, containsPair('agricultureLand', true));
      expect(m, containsPair('ownSite', false));
      expect(m, containsPair('ownBuilding', true));
      expect(m, containsPair('postalAddress', '12, 1st Main, Attibele'));
      expect(m, containsPair('remarks', 'Test remarks'));
      expect(m, containsPair('relationshipId', null));
    });

    testWidgets(
      'a saved draft resumes, and a server error opens the step to fix',
      (WidgetTester tester) async {
        final FakeBackend backend = FakeBackend()
          ..on(
            'GET',
            '/me/drafts',
            (_) => (
              200,
              <String, Object>{
                'items': <Object>[
                  <String, Object?>{
                    'id': 'draft9',
                    'mode': 'NEW_FAMILY',
                    'familyCode': null,
                    'step': 7,
                    'updatedAt': '2026-12-14T10:00:00Z',
                    'data': <String, Object?>{
                      'isSelf': true,
                      'fullName': 'Asha Nair',
                      'fatherOrGuardianName': 'Ravi Kumar',
                      'genderId': 'g-FEMALE',
                      'dateOfBirth': '1990-05-02',
                      'mobile': '9845012301',
                      'casteCategoryId': 'c-MALA_DASARI',
                      'native': <String, Object?>{
                        'district': <String, String>{
                          'id': 'd-beng',
                          'name': 'Bengaluru Urban',
                        },
                        'taluk': <String, String>{
                          'id': 't-anek',
                          'name': 'Anekal',
                        },
                      },
                      'present': <String, Object?>{
                        'district': <String, String>{
                          'id': 'd-beng',
                          'name': 'Bengaluru Urban',
                        },
                        'taluk': <String, String>{
                          'id': 't-anek',
                          'name': 'Anekal',
                        },
                      },
                      'maritalStatusId': 'm-UNMARRIED',
                    },
                  },
                ],
              },
            ),
          )
          ..on(
            'POST',
            '/registrations',
            (_) => (
              422,
              <String, Object>{
                'error': <String, Object>{
                  'code': 'VALIDATION_FAILED',
                  'message': 'Please correct the highlighted fields.',
                  'details': <String, Object>{
                    'fields': <String, String>{
                      'member.nativeTalukId':
                          'Select an approved taluk in this district.',
                    },
                  },
                },
              },
            ),
          );
        await _pumpApp(tester, saved: _signedIn, backend: backend);
        await _finishSplash(tester);

        await _tap(tester, find.text('Registrations'));
        expect(find.text('Draft (1)'), findsOneWidget);
        expect(
          find.textContaining('Last saved on 14 Dec 2026'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Member Registration · Asha Nair'));

        expect(find.text('Step 8 of 8 : Review & Submit'), findsOneWidget);
        await _tap(tester, _key('declaration'));
        await _tap(tester, find.text('Submit Registration'));

        expect(find.text('Step 4 of 8 : Native Place'), findsOneWidget);
        expect(
          find.text('Select an approved taluk in this district.'),
          findsOneWidget,
        );
        final Map<String, dynamic> body =
            backend.callsTo('POST', '/registrations').single.body!
                as Map<String, dynamic>;
        expect(body['draftId'], 'draft9');
        expect(
          (body['member'] as Map<String, dynamic>)['dateOfMarriage'],
          isNull,
        );
      },
    );

    testWidgets('Save Draft stores the form without the Aadhaar number', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend();
      await _pumpApp(tester, saved: _signedIn, backend: backend);
      await _finishSplash(tester);
      await _tap(tester, find.text('Start Registration'));
      await _enter(tester, 'field-fatherOrGuardianName', 'Ravi Kumar');
      await _tap(tester, _key('saveDraft'));

      final Map<String, dynamic> body =
          backend.callsTo('POST', '/me/drafts').single.body!
              as Map<String, dynamic>;
      expect(body['mode'], 'NEW_FAMILY');
      expect(body['step'], 0);
      expect(
        (body['data'] as Map<String, dynamic>)['fatherOrGuardianName'],
        'Ravi Kumar',
      );
      expect(
        (body['data'] as Map<String, dynamic>).containsKey('aadhaar'),
        isFalse,
      );
      expect(find.text('Draft saved.'), findsOneWidget);
    });
  });

  testWidgets('screens fit a small phone', (WidgetTester tester) async {
    await _pumpSignIn(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await _tap(tester, find.text('Create an Account'));
    expect(find.byType(CreateAccountPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-in tabs fit a small phone', (WidgetTester tester) async {
    await _pumpApp(tester, saved: _signedIn, size: const Size(320, 568));
    await _finishSplash(tester);
    for (final String tab in <String>[
      'Services',
      'Registrations',
      'Profile',
      'Home',
    ]) {
      await _tap(tester, find.text(tab).last);
      expect(tester.takeException(), isNull, reason: tab);
    }
    await _tap(tester, find.text('Start Registration'));
    expect(tester.takeException(), isNull);
  });
}
