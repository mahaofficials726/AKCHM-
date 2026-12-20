import 'package:dmst_admin/features/masters/registration_fields_page.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'masters_roles_test_support.dart';

Map<String, dynamic> _field(
  String key,
  String label,
  String section,
  int order, {
  bool visible = true,
  bool required = false,
  bool locked = false,
  String? helpText,
}) => <String, dynamic>{
  'fieldKey': key,
  'label': label,
  'section': section,
  'visible': visible,
  'required': required,
  'locked': locked,
  'helpText': helpText,
  'sortOrder': order,
};

/// Backend holding the field settings the way the real one does.
FakeBackend _backend({int? failSaveWith}) {
  final List<Map<String, dynamic>> fields = <Map<String, dynamic>>[
    _field(
      'mobile',
      'Mobile number',
      'contact',
      130,
      helpText: 'A family may share one number.',
    ),
    _field('email', 'Email address', 'contact', 140, helpText: 'Optional.'),
    _field(
      'districtId',
      'District',
      'location',
      10,
      required: true,
      locked: true,
    ),
    _field('pincode', 'PIN code', 'location', 60),
  ];
  return FakeBackend((FakeCall call) {
    if (call.path != '/admin/masters/fields') return null;
    if (call.method == 'PUT') {
      if (failSaveWith != null) {
        return (
          failSaveWith,
          <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'FORBIDDEN',
              'message': 'You do not have permission to do this.',
            },
          },
        );
      }
      final List<dynamic> items =
          (call.body! as Map<String, dynamic>)['items'] as List<dynamic>;
      for (final dynamic raw in items) {
        final Map<String, dynamic> it = raw as Map<String, dynamic>;
        final Map<String, dynamic> cur = fields.firstWhere(
          (Map<String, dynamic> f) => f['fieldKey'] == it['fieldKey'],
        );
        cur['label'] = it['label'];
        cur['helpText'] = it['helpText'];
        cur['visible'] = it['visible'];
        cur['required'] = it['visible'] == true && it['required'] == true;
      }
    }
    return <String, dynamic>{'items': fields};
  });
}

Finder _visible(String key) => find.byKey(ValueKey<String>('visible-$key'));
Finder _required(String key) => find.byKey(ValueKey<String>('required-$key'));

DmstSwitch _switch(WidgetTester tester, Finder f) =>
    tester.widget<DmstSwitch>(f);

DmstButton _button(WidgetTester tester, String label) =>
    tester.widget<DmstButton>(find.widgetWithText(DmstButton, label));

const List<String> _editor = <String>[Perms.mastersView, Perms.mastersFields];

void main() {
  testWidgets('groups fields by form section and locks the mandatory ones', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      const RegistrationFieldsPage(),
      backend: _backend(),
      admin: testAdmin(_editor),
    );

    // Sections follow the form, not the API's alphabetical order.
    final double address = tester
        .getTopLeft(find.text('Present place (family address)'))
        .dy;
    final double contact = tester.getTopLeft(find.text('Contact')).dy;
    expect(address, lessThan(contact));

    expect(find.text('Always asked'), findsOneWidget);
    expect(_switch(tester, _visible('districtId')).onChanged, isNull);
    expect(_switch(tester, _required('districtId')).onChanged, isNull);
    expect(_switch(tester, _visible('mobile')).onChanged, isNotNull);

    expect(find.text('No unsaved changes'), findsOneWidget);
    expect(_button(tester, 'Save changes').onPressed, isNull);
    expect(_button(tester, 'Discard changes').onPressed, isNull);
  });

  testWidgets('tracks edits, discards them, and saves only what changed', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = _backend();
    await pumpPage(
      tester,
      const RegistrationFieldsPage(),
      backend: backend,
      admin: testAdmin(_editor),
    );

    // Make mobile required, then hide email.
    await tester.tap(_required('mobile'));
    await tester.pumpAndSettle();
    expect(find.text('1 unsaved change'), findsOneWidget);
    expect(find.text('Not saved'), findsOneWidget);

    await tester.tap(_visible('email'));
    await tester.pumpAndSettle();
    expect(find.text('2 unsaved changes'), findsOneWidget);
    // A hidden field cannot be required.
    expect(_switch(tester, _required('email')).onChanged, isNull);

    // Toggling back to the saved value is not a change.
    await tester.tap(_visible('email'));
    await tester.pumpAndSettle();
    expect(find.text('1 unsaved change'), findsOneWidget);

    await tester.tap(find.widgetWithText(DmstButton, 'Discard changes'));
    await tester.pumpAndSettle();
    expect(find.text('No unsaved changes'), findsOneWidget);
    expect(_switch(tester, _required('mobile')).value, isFalse);
    expect(backend.callsTo('PUT', '/admin/masters/fields'), isEmpty);

    // Edit again and save.
    await tester.tap(_required('mobile'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(DmstButton, 'Save changes'));
    await tester.pumpAndSettle();

    final List<FakeCall> saves = backend.callsTo(
      'PUT',
      '/admin/masters/fields',
    );
    expect(saves, hasLength(1));
    expect(saves.single.body, <String, dynamic>{
      'items': <dynamic>[
        <String, dynamic>{
          'fieldKey': 'mobile',
          'label': 'Mobile number',
          'visible': true,
          'required': true,
          // Always sent: leaving it out would clear the stored text.
          'helpText': 'A family may share one number.',
        },
      ],
    });
    expect(find.text('Changes saved'), findsOneWidget);
    expect(find.text('No unsaved changes'), findsOneWidget);
    expect(_switch(tester, _required('mobile')).value, isTrue);
    expect(find.text('Not saved'), findsNothing);
  });

  testWidgets('wording edits join the pending changes', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = _backend();
    await pumpPage(
      tester,
      const RegistrationFieldsPage(),
      backend: backend,
      admin: testAdmin(_editor),
    );

    await tester.tap(find.byKey(const ValueKey<String>('wording-pincode')));
    await tester.pumpAndSettle();
    expect(find.text('Edit wording'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Postal code');
    await tester.enterText(find.byType(TextField).at(1), 'Six digits.');
    await tester.tap(find.widgetWithText(DmstButton, 'Update wording'));
    await tester.pumpAndSettle();

    expect(find.text('Postal code'), findsOneWidget);
    expect(find.text('1 unsaved change'), findsOneWidget);
    expect(backend.callsTo('PUT', '/admin/masters/fields'), isEmpty);

    await tester.tap(find.widgetWithText(DmstButton, 'Save changes'));
    await tester.pumpAndSettle();
    final Map<String, dynamic> row =
        ((backend.callsTo('PUT', '/admin/masters/fields').single.body!
                        as Map<String, dynamic>)['items']
                    as List<dynamic>)
                .single
            as Map<String, dynamic>;
    expect(row['fieldKey'], 'pincode');
    expect(row['label'], 'Postal code');
    expect(row['helpText'], 'Six digits.');
  });

  testWidgets('a failed save keeps the edits and says why', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      const RegistrationFieldsPage(),
      backend: _backend(failSaveWith: 403),
      admin: testAdmin(_editor),
    );
    await tester.tap(_required('mobile'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(DmstButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('You do not have permission to do this.'), findsOneWidget);
    expect(find.text('1 unsaved change'), findsOneWidget);
    expect(_switch(tester, _required('mobile')).value, isTrue);
  });

  testWidgets('without masters.fields the screen is read-only', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      const RegistrationFieldsPage(),
      backend: _backend(),
      admin: testAdmin(const <String>[Perms.mastersView]),
    );
    expect(find.textContaining('Your role can view'), findsOneWidget);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Discard changes'), findsNothing);
    expect(_switch(tester, _visible('mobile')).onChanged, isNull);
    expect(find.byKey(const ValueKey<String>('wording-mobile')), findsNothing);
  });
}
