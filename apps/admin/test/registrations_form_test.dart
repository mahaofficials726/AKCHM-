import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'registrations_test_support.dart';

Map<String, dynamic> _field(
  String key,
  String label, {
  bool visible = true,
  bool required = false,
  String section = 'personal',
}) => <String, dynamic>{
  'key': key,
  'label': label,
  'section': section,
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
    _field('relationshipId', 'Relationship to head of family', required: true),
    _field('mobile', 'Mobile number'),
    // Renamed and made compulsory by the organisation.
    _field('email', 'Email ID', required: true),
    _field('educationId', 'Education'),
    // Switched off by the organisation.
    _field('gotraId', 'Gotra', visible: false),
    _field('aadhaar', 'Aadhaar number', visible: false),
  ],
  'options': <String, dynamic>{
    'GENDER': <dynamic>[
      <String, dynamic>{'id': 'g1', 'code': 'MALE', 'label': 'Male'},
      <String, dynamic>{'id': 'g2', 'code': 'FEMALE', 'label': 'Female'},
    ],
    'RELATIONSHIP': <dynamic>[
      <String, dynamic>{'id': 'rel1', 'code': 'DAUGHTER', 'label': 'Daughter'},
    ],
    'EDUCATION': <dynamic>[
      <String, dynamic>{'id': 'e1', 'code': 'GRAD', 'label': 'Graduate'},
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

Future<void> _choose(WidgetTester tester, String label, String option) async {
  await tester.tap(_dropdown(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('new registration: field settings, validation, server errors, '
      'submit', (WidgetTester tester) async {
    int posts = 0;
    final FakeBackend backend = FakeBackend(<String, FakeHandler>{
      ...locationHandlers(),
      'GET /public/registration-config': (_) => _config(),
      'POST /admin/registrations': (RequestOptions o) {
        posts++;
        if (posts == 1) {
          // Schema errors arrive prefixed, business rules bare.
          return FakeError(
            422,
            'VALIDATION_FAILED',
            'Please correct the highlighted fields.',
            <String, String>{
              'member.fullName': 'Use letters only.',
              'relationshipId': 'Choose how they are related.',
            },
          );
        }
        return <String, dynamic>{
          'registrationId': 'r9',
          'regNo': 'REG-2026-000036',
          'memberCode': 'DMST-MYS-HNS-0001-06',
          'familyCode': 'DMST-MYS-HNS-0001',
          'memberNumber': 6,
          'warnings': <dynamic>[
            <String, dynamic>{
              'code': 'MOBILE_IN_OTHER_FAMILY',
              'refs': <String>['DMST-MYS-HNS-0002-01'],
              'message':
                  'This mobile number is also recorded in another family.',
            },
          ],
        };
      },
    });
    await pumpAt(
      tester,
      backend: backend,
      location: '/registrations/new?family=DMST-MYS-HNS-0001',
      permissions: const <String>[
        Perms.registrationsView,
        Perms.registrationsCreate,
      ],
      size: const Size(1280, 4200),
    );

    // The form follows the organisation's field settings.
    expect(find.text('New registration'), findsOneWidget);
    expect(_textField('Full name'), findsOneWidget);
    expect(_textField('Email ID'), findsOneWidget);
    expect(_dropdown('Education'), findsOneWidget);
    expect(_dropdown('Gotra'), findsNothing);
    expect(_textField('Aadhaar number'), findsNothing);
    // ?family= starts in "add to an existing family": no address fields.
    expect(_dropdown('District'), findsNothing);
    expect(find.text('DMST-MYS-HNS-0001'), findsOneWidget);
    expect(_dropdown('Relationship to head of family'), findsOneWidget);

    // Client validation stops an incomplete form before the server.
    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the full name (at least 2 characters).'),
      findsOneWidget,
    );
    expect(find.text('Select the gender.'), findsOneWidget);
    expect(find.text('Select the date of birth.'), findsOneWidget);
    expect(find.text('Email ID is required.'), findsOneWidget);
    expect(find.text('Confirm the declaration to continue.'), findsOneWidget);
    expect(posts, 0);

    await tester.enterText(_textField('Full name'), 'Meghana Rao');
    await tester.enterText(_textField('Email ID'), 'meghana@example.com');
    await _choose(tester, 'Gender', 'Female');
    await _choose(tester, 'Relationship to head of family', 'Daughter');
    await tester.tap(
      find.byWidgetPredicate(
        (Widget w) => w is DmstDateField && w.label == 'Date of birth',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DmstCheckbox).last);
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the full name (at least 2 characters).'),
      findsNothing,
    );

    // Server messages land on their inputs, matched on the last segment.
    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('Use letters only.'), findsOneWidget);
    expect(find.text('Choose how they are related.'), findsOneWidget);
    expect(find.text('Registration submitted'), findsNothing);

    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(posts, 2);
    final Map<String, dynamic> body =
        backend.calls('POST /admin/registrations').last.data
            as Map<String, dynamic>;
    expect(body['mode'], 'EXISTING_FAMILY');
    expect(body['familyCode'], 'DMST-MYS-HNS-0001');
    expect(body['declaration'], true);
    expect(body.containsKey('family'), isFalse);
    final Map<String, dynamic> member = body['member'] as Map<String, dynamic>;
    expect(member['fullName'], 'Meghana Rao');
    expect(member['genderId'], 'g2');
    expect(member['relationshipId'], 'rel1');
    expect(member['email'], 'meghana@example.com');
    expect(member['mobile'], isNull);
    expect(member['gotraId'], isNull);
    expect(
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(member['dateOfBirth'] as String),
      isTrue,
    );

    // The result names the IDs issued and offers the next member.
    expect(find.text('Registration submitted'), findsWidgets);
    expect(find.text('REG-2026-000036'), findsOneWidget);
    expect(find.text('DMST-MYS-HNS-0001-06'), findsOneWidget);
    expect(
      find.textContaining('also recorded in another family'),
      findsOneWidget,
    );
    await tester.tap(find.text('Add another member to this family'));
    await tester.pumpAndSettle();
    expect(_textField('Full name'), findsOneWidget);
    expect(find.text('DMST-MYS-HNS-0001'), findsOneWidget);
  });

  testWidgets('new family: address is asked, the head has no relationship, '
      'cancel asks before discarding', (WidgetTester tester) async {
    final FakeBackend backend = FakeBackend(<String, FakeHandler>{
      ...locationHandlers(),
      'GET /public/registration-config': (_) => _config(),
    });
    await pumpAt(
      tester,
      backend: backend,
      location: '/registrations/new',
      permissions: const <String>[Perms.registrationsCreate],
      size: const Size(1024, 4200),
    );
    expect(_dropdown('District'), findsOneWidget);
    expect(_dropdown('Taluk'), findsOneWidget);
    expect(_dropdown('Relationship to head of family'), findsNothing);

    await tester.tap(find.text('Submit registration'));
    await tester.pumpAndSettle();
    expect(find.text('Select a district.'), findsOneWidget);
    expect(find.text('Select a taluk.'), findsOneWidget);
    expect(backend.calls('POST /admin/registrations'), isEmpty);

    await tester.enterText(_textField('Full name'), 'Ramesh Gowda');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard this registration?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Gowda'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard registration'));
    await tester.pumpAndSettle();
    // Back on the registrations list.
    expect(find.text('All registrations'), findsOneWidget);
    expect(find.text('Submit registration'), findsNothing);
  });

  testWidgets('the form says why when the field settings cannot be loaded', (
    WidgetTester tester,
  ) async {
    await pumpAt(
      tester,
      backend: FakeBackend(<String, FakeHandler>{
        'GET /public/registration-config': (_) =>
            FakeError(500, 'INTERNAL', 'The server could not answer.'),
      }),
      location: '/registrations/new',
      permissions: const <String>[Perms.registrationsCreate],
    );
    expect(find.text('The server could not answer.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
