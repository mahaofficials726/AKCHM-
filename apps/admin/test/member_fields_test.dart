import 'package:dio/dio.dart';
import 'package:dmst_admin/features/approvals/approval_models.dart'
    as approvals;
import 'package:dmst_admin/features/registrations/member_detail_page.dart';
import 'package:dmst_admin/features/registrations/registration_models.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'registrations_test_support.dart';

/// A member as the server returns it with the 22 registration fields.
Map<String, dynamic> _member() => <String, dynamic>{
  'id': 'm1',
  'memberCode': 'MYSU-HUNS-0001-01',
  'memberNumber': 1,
  'serialNo': 41,
  'familyCode': 'MYSU-HUNS-0001',
  'isHead': true,
  'isAccountHolder': false,
  'fullName': 'Ramesh Gowda',
  'gender': 'Male',
  'genderId': 'g1',
  'dateOfBirth': '1974-03-12',
  'age': 52,
  'fatherOrGuardianName': 'Kempe Gowda',
  'maritalStatus': 'Married',
  'maritalStatusId': 'ms1',
  'dateOfMarriage': '1999-05-20',
  'education': 'Graduate',
  'educationId': 'e1',
  'occupation': 'Agriculturist',
  'occupationId': 'o1',
  'casteCategory': 'Channa Dasar',
  'casteCategoryId': 'c1',
  'gotra': null,
  'gotraId': null,
  'gotraBedagu': 'Kashyapa',
  'agricultureLand': true,
  'ownSite': false,
  'ownBuilding': null,
  'rdNumber': 'RD-778',
  'postalAddress': '12, Temple Road, Hunsur 571105',
  'remarks': 'Registered at the camp.',
  'mobile': '+919876543210',
  'email': null,
  'aadhaar': 'XXXX XXXX 7857',
  'lifecycle': 'ACTIVE',
  'contactVerification': 'VERIFIED',
  'identityVerification': 'NOT_REQUIRED',
  'onboardingStatus': 'NOT_STARTED',
  'nativeDistrictId': 'd2',
  'nativeTalukId': 't2',
  'nativeGramPanchayatId': null,
  'nativeVillageId': null,
  'nativePlace': <String, dynamic>{
    'district': 'Mandya',
    'taluk': 'Srirangapatna',
    'gramPanchayat': null,
    'village': 'Belagola',
  },
  'location': <String, dynamic>{
    'district': 'Mysuru',
    'taluk': 'Hunsur',
    'gramPanchayat': 'Bilikere',
    'village': 'Bilikere',
    'addressLine': '12, Temple Road',
    'pincode': '571105',
  },
  'createdAt': '2026-11-02T10:00:00.000Z',
  'registrationId': 'r1',
  'registrationStatus': 'APPROVED',
};

Map<String, dynamic> _field(
  String key,
  String label, {
  bool visible = true,
  bool required = false,
}) => <String, dynamic>{
  'key': key,
  'label': label,
  'section': 'personal',
  'visible': visible,
  'required': required,
  'helpText': null,
  'sortOrder': 10,
};

Map<String, dynamic> _config() => <String, dynamic>{
  'fields': <dynamic>[
    _field('districtId', 'District', required: true),
    _field('talukId', 'Taluk', required: true),
    _field('fullName', 'Full name', required: true),
    _field('genderId', 'Gender', required: true),
    _field('dateOfBirth', 'Date of birth', required: true),
    _field('maritalStatusId', 'Marital status'),
    _field('dateOfMarriage', 'Date of marriage'),
    _field('nativeDistrictId', 'Native district', required: true),
    _field('nativeTalukId', 'Native taluk', required: true),
    _field('gotraId', 'Gotra', visible: false),
    _field('landHoldingId', 'Land holding', visible: false),
    _field('propertyOwnershipId', 'Property ownership', visible: false),
    _field('gotraBedagu', 'Gotra / Bedagu'),
    _field('agricultureLand', 'Agriculture land', required: true),
    _field('ownSite', 'Own site'),
    _field('ownBuilding', 'Own building'),
    _field('rdNumber', 'RD No.'),
    _field('postalAddress', 'Postal address'),
    _field('remarks', 'Remarks'),
  ],
  'options': <String, dynamic>{
    'GENDER': <dynamic>[
      <String, dynamic>{'id': 'g1', 'code': 'MALE', 'label': 'Male'},
    ],
    'MARITAL_STATUS': <dynamic>[
      <String, dynamic>{'id': 'ms1', 'code': 'MARRIED', 'label': 'Married'},
      <String, dynamic>{'id': 'ms2', 'code': 'UNMARRIED', 'label': 'Unmarried'},
    ],
  },
  'workflow': <String, dynamic>{
    'maxMembersPerFamily': 20,
    'minimumAgeYears': 0,
  },
};

Finder _textField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (Widget w) => w is DmstTextField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Finder _dropdown(String label) => find.byWidgetPredicate(
  (Widget w) => w is DmstDropdown<String> && w.label == label,
);

Finder _dateField(String label) => find.byWidgetPredicate(
  (Widget w) => w is DmstDateField && w.label == label,
);

Future<void> _choose(WidgetTester tester, String label, String option) async {
  await tester.tap(_dropdown(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _pickToday(WidgetTester tester, String label) async {
  await tester.tap(_dateField(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  test('a member with the new keys parses; an older record still does', () {
    final MemberDto m = MemberDto.fromJson(_member());
    expect(m.serialNo, 41);
    expect(m.ageYears, 52);
    expect(m.nativePlace.district, 'Mandya');
    expect(m.nativePlace.village, 'Belagola');
    expect(m.nativeTalukId, 't2');
    expect(m.gotraText, 'Kashyapa');
    expect(m.dateOfMarriage, '1999-05-20');
    expect(m.agricultureLand, isTrue);
    expect(m.ownSite, isFalse);
    expect(m.ownBuilding, isNull);
    expect(m.rdNumber, 'RD-778');
    expect(m.postalAddress, startsWith('12, Temple Road'));
    expect(m.remarks, 'Registered at the camp.');

    final Map<String, dynamic> old = <String, dynamic>{
      'id': 'm2',
      'memberCode': 'DMST-MYS-HNS-0001-02',
      'fullName': 'Old Record',
      'gotra': 'Bharadwaja',
      'landHolding': 'Below 2 acres',
      'location': <String, dynamic>{'district': 'Mysuru', 'taluk': 'Hunsur'},
    };
    final MemberDto o = MemberDto.fromJson(old);
    expect(o.serialNo, isNull);
    expect(o.nativePlace.isEmpty, isTrue);
    expect(o.gotraText, 'Bharadwaja');
    expect(o.agricultureLand, isNull);

    final approvals.ReviewMember r = approvals.ReviewMember.fromJson(_member());
    expect(r.serialNo, 41);
    expect(r.nativeVillage, 'Belagola');
    expect(r.gotraText, 'Kashyapa');
    expect(r.agricultureLandText, 'Yes');
    expect(r.ownSiteText, 'No');
    expect(r.ownBuildingText, isNull);
    expect(r.rdNumber, 'RD-778');
    final approvals.ReviewMember ro = approvals.ReviewMember.fromJson(old);
    expect(ro.gotraText, 'Bharadwaja');
    expect(ro.agricultureLandText, 'Below 2 acres');

    const approvals.FieldChange c = approvals.FieldChange(
      field: 'ownSite',
      from: 'false',
      to: 'true',
    );
    expect(c.label, 'Own site');
    expect(c.fromText, 'No');
    expect(c.toText, 'Yes');
    expect(const approvals.FieldChange(field: 'rdNumber').label, 'RD No.');
  });

  testWidgets('member details show all 22 fields, grouped', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeBackend backend = FakeBackend(<String, FakeHandler>{
      'GET /admin/members/MYSU-HUNS-0001-01': (_) => _member(),
    });
    final TokenStore store = MemoryTokenStore(
      const AuthTokens(accessToken: 'acc', refreshToken: 'ref-ref-ref-ref-ref'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          tokenStoreProvider.overrideWithValue(store),
          apiClientProvider.overrideWith(
            (Ref ref) => ApiClient(
              baseUrl: 'http://api.test',
              tokenStore: store,
              dio: Dio()..httpClientAdapter = backend,
            ),
          ),
          currentAdminProvider.overrideWithValue(
            AdminUser(
              id: 'a1',
              name: 'Deepa Narayan',
              email: 'deepa@dmst.local',
              isSuperAdmin: false,
              role: 'Registration Officer',
              permissions: <String>{
                Perms.registrationsView,
                Perms.registrationsViewContact,
              },
            ),
          ),
        ],
        child: MaterialApp(
          theme: DmstTheme.light(),
          home: const Scaffold(
            body: MemberDetailPage(code: 'MYSU-HUNS-0001-01'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final String heading in <String>[
      'Identity',
      'Contact',
      'Native place',
      'Present place',
      'Education and work',
      'Family and marriage',
      'Property',
      'Other',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.text('Sl No'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    expect(find.text('Father / husband name'), findsOneWidget);
    expect(find.text('Kempe Gowda'), findsOneWidget);
    expect(find.text('Caste'), findsOneWidget);
    expect(find.text('Channa Dasar'), findsOneWidget);
    expect(find.text('Gotra / Bedagu'), findsOneWidget);
    expect(find.text('Kashyapa'), findsOneWidget);
    expect(find.textContaining('(52 years)'), findsOneWidget);
    // Native and present place are kept apart.
    expect(find.text('Mandya'), findsOneWidget);
    expect(find.text('Srirangapatna'), findsOneWidget);
    expect(find.text('Belagola'), findsOneWidget);
    expect(find.text('Mysuru'), findsOneWidget);
    expect(find.text('Hunsur'), findsOneWidget);
    expect(find.text('Qualification'), findsOneWidget);
    expect(find.text('Graduate'), findsOneWidget);
    expect(find.text('Job'), findsOneWidget);
    expect(find.text('Agriculturist'), findsOneWidget);
    expect(find.text('Date of marriage'), findsOneWidget);
    expect(find.text('Agriculture land'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    expect(find.text('RD No.'), findsOneWidget);
    expect(find.text('RD-778'), findsOneWidget);
    expect(find.text('Postal address'), findsOneWidget);
    expect(find.text('12, Temple Road, Hunsur 571105'), findsOneWidget);
    expect(find.text('Remarks'), findsOneWidget);
    expect(find.text('Registered at the camp.'), findsOneWidget);
  });

  testWidgets('the form asks the new fields and sends them', (
    WidgetTester tester,
  ) async {
    int posts = 0;
    final FakeBackend backend = FakeBackend(<String, FakeHandler>{
      ...locationHandlers(),
      'GET /public/locations/gram-panchayats': (_) => <String, dynamic>{
        'items': <dynamic>[],
      },
      'GET /public/registration-config': (_) => _config(),
      'POST /admin/registrations': (RequestOptions o) {
        posts++;
        if (posts == 1) {
          return FakeError(
            422,
            'VALIDATION_FAILED',
            'Please correct the highlighted fields.',
            <String, String>{'member.rdNumber': 'RD No. is too long.'},
          );
        }
        return <String, dynamic>{
          'registrationId': 'r9',
          'regNo': 'REG-2026-000036',
          'memberCode': 'MYSU-HUNS-0001-01',
          'familyCode': 'MYSU-HUNS-0001',
          'warnings': <dynamic>[],
        };
      },
    });
    await pumpAt(
      tester,
      backend: backend,
      location: '/registrations/new',
      permissions: const <String>[Perms.registrationsCreate],
      size: const Size(1280, 4200),
    );

    // Old dropdowns are hidden by the settings; the new inputs are asked.
    expect(_dropdown('Gotra'), findsNothing);
    expect(_dropdown('Land holding'), findsNothing);
    expect(_textField('Gotra / Bedagu'), findsOneWidget);
    expect(_textField('RD No.'), findsOneWidget);
    expect(_textField('Postal address'), findsOneWidget);
    expect(_textField('Remarks'), findsOneWidget);
    expect(_dropdown('Native district'), findsOneWidget);
    expect(_dropdown('Native taluk'), findsOneWidget);
    expect(_dateField('Date of marriage'), findsNothing);

    await tester.enterText(_textField('Full name'), 'Ramesh Gowda');
    await _choose(tester, 'Gender', 'Male');
    await _pickToday(tester, 'Date of birth');
    await _choose(tester, 'District', 'Mysuru');
    await _choose(tester, 'Taluk', 'Hunsur');
    await _choose(tester, 'Marital status', 'Married');
    expect(_dateField('Date of marriage'), findsOneWidget);

    await tester.tap(find.text('Same as present place'));
    await tester.pumpAndSettle();
    await tester.enterText(_textField('Gotra / Bedagu'), 'Kashyapa');
    await tester.enterText(_textField('RD No.'), 'RD-778');
    await tester.enterText(_textField('Postal address'), '12, Temple Road');
    await tester.enterText(_textField('Remarks'), 'Camp entry');
    await tester.tap(find.byType(DmstCheckbox).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(posts, 0);
    expect(find.text('Date of marriage is required.'), findsOneWidget);
    expect(find.text('Agriculture land is required.'), findsOneWidget);
    // Copied from the present place, so the native place is complete.
    expect(find.text('Native taluk is required.'), findsNothing);

    await _pickToday(tester, 'Date of marriage');
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate(
          (Widget w) =>
              w is DmstRadioGroup<bool> && w.label == 'Agriculture land',
        ),
        matching: find.text('Yes'),
      ),
    );
    await tester.pumpAndSettle();

    // A server message on a new field lands on its input.
    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('RD No. is too long.'), findsOneWidget);

    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(posts, 2);
    final Map<String, dynamic> body =
        backend.calls('POST /admin/registrations').last.data
            as Map<String, dynamic>;
    final Map<String, dynamic> member = body['member'] as Map<String, dynamic>;
    expect(member['nativeDistrictId'], 'd1');
    expect(member['nativeTalukId'], 't1');
    expect(member['nativeGramPanchayatId'], isNull);
    expect(member['nativeVillageId'], isNull);
    expect(member['maritalStatusId'], 'ms1');
    expect(
      RegExp(
        r'^\d{4}-\d{2}-\d{2}$',
      ).hasMatch(member['dateOfMarriage'] as String),
      isTrue,
    );
    expect(member['gotraBedagu'], 'Kashyapa');
    expect(member['agricultureLand'], isTrue);
    expect(member['ownSite'], isNull);
    expect(member['ownBuilding'], isNull);
    expect(member['rdNumber'], 'RD-778');
    expect(member['postalAddress'], '12, Temple Road');
    expect(member['remarks'], 'Camp entry');
    expect(member['gotraId'], isNull);
    expect(member['landHoldingId'], isNull);
  });
}
