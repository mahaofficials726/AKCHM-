import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmst_admin/features/cms/cms_models.dart';
import 'package:dmst_admin/features/cms/cms_widgets.dart';
import 'package:dmst_admin/features/cms/document_edit_page.dart';
import 'package:dmst_admin/features/cms/document_schema.dart';
import 'package:dmst_admin/features/cms/page_edit_page.dart';
import 'package:dmst_admin/features/cms/policy_acknowledgements_page.dart';
import 'package:dmst_admin/shared/shared.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake CMS backend holding one page and the branding document, shaped like
/// the real responses in docs/03-ADMIN-API.md.
class _Cms implements HttpClientAdapter {
  _Cms({this.pageStatus = 'PUBLISHED', this.brandingUnpublished = false});

  String pageStatus;
  bool brandingUnpublished;
  final List<String> log = <String>[];
  final Map<String, Object?> bodies = <String, Object?>{};

  String title = 'About us';
  String draftBody = '## Who we are\n\nA member organisation.';
  String? publishedBody = '## Who we are\n\nA member organisation.';
  String? publishedTitle = 'About us';
  int stamp = 0;
  int brandingVersion = 4;

  Map<String, dynamic> branding = <String, dynamic>{
    'appName': 'DMST',
    'organizationName': 'DMST Community Trust',
    'tagline': 'One community. One register.',
    'logoId': null,
    'logoLightId': null,
    'logoDarkId': null,
    'splashImageId': null,
    'faviconId': null,
    'primaryColor': '#101B3A',
    'secondaryColor': '#2864F0',
    'accentColor': null,
  };

  Map<String, dynamic> get _page => <String, dynamic>{
    'id': 'p1',
    'slug': 'about-us',
    'title': title,
    'summary': 'Who we are.',
    'draftBody': draftBody,
    'publishedBody': publishedBody,
    'publishedTitle': publishedTitle,
    'status': pageStatus,
    'publishedAt': publishedBody == null ? null : '2026-12-12T03:52:45.093Z',
    'updatedAt': '2026-12-12T03:52:45.0${10 + stamp}Z',
    'createdAt': '2026-12-12T03:52:43.951Z',
  };

  ResponseBody _json(Object data, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final String path = o.uri.path.replaceFirst('/api/v1/admin', '');
    final String call = '${o.method} $path';
    log.add(call);
    bodies[call] = o.data;
    switch (call) {
      case 'GET /cms/pages/p1':
        return _json(_page);
      case 'PUT /cms/pages/p1':
        final Map<String, dynamic> b = o.data as Map<String, dynamic>;
        if (b['slug'] == 'taken') {
          return _json(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'CONFLICT',
              'message': 'A record with these details already exists.',
              'details': <String, dynamic>{
                'target': <String>['slug'],
              },
            },
          }, 409);
        }
        title = b['title'] as String;
        draftBody = b['body'] as String;
        stamp++;
        return _json(_page);
      case 'POST /cms/pages/p1/publish':
        pageStatus = 'PUBLISHED';
        publishedBody = draftBody;
        publishedTitle = title;
        stamp++;
        return _json(_page);
      case 'POST /cms/pages/p1/unpublish':
        pageStatus = 'DRAFT';
        stamp++;
        return _json(_page);
      case 'GET /cms/documents/branding':
        return _json(<String, dynamic>{
          'key': 'branding',
          'draft': branding,
          'preview': branding,
          'published': branding,
          'publishedVersion': brandingVersion,
          'publishedAt': '2026-12-12T03:52:42.851Z',
          'updatedAt': '2026-12-12T03:52:42.8${10 + stamp}Z',
          'hasUnpublishedChanges': brandingUnpublished,
        });
      case 'PUT /cms/documents/branding':
        branding = Map<String, dynamic>.from(o.data as Map);
        brandingUnpublished = true;
        stamp++;
        return _json(<String, dynamic>{
          'key': 'branding',
          'draft': branding,
          'preview': branding,
        });
      case 'POST /cms/documents/branding/publish':
        brandingUnpublished = false;
        brandingVersion++;
        return _json(<String, dynamic>{
          'key': 'branding',
          'publishedVersion': brandingVersion,
        });
      case 'GET /cms/documents/branding/revisions':
        return _json(<String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'r4',
              'version': 4,
              'publishedAt': '2026-12-12T03:52:42.851Z',
              'publishedBy': 'Super Admin',
              'data': branding,
            },
          ],
        });
      case 'POST /cms/documents/branding/revisions/4/restore':
        brandingUnpublished = false;
        stamp++;
        return _json(<String, dynamic>{'ok': true});
    }
    if (o.uri.path.endsWith('/public/bootstrap')) {
      return _json(<String, dynamic>{'branding': null});
    }
    return _json(<String, dynamic>{
      'error': <String, dynamic>{
        'code': 'NOT_FOUND',
        'message': 'Record not found.',
      },
    }, 404);
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  _Cms backend,
  List<String> permissions, {
  Size size = const Size(1440, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final TokenStore store = MemoryTokenStore(
    const AuthTokens(accessToken: 'acc', refreshToken: 'ref-ref-ref-ref-ref'),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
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
            name: 'Meena Rao',
            email: 'meena@dmst.local',
            isSuperAdmin: false,
            role: 'Editor',
            permissions: permissions.toSet(),
          ),
        ),
      ],
      child: MaterialApp(
        theme: DmstTheme.light(),
        home: Scaffold(body: page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.widgetWithText(DmstButton, label);

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<DmstButton>(_button(label)).onPressed != null;

DmstButtonVariant _variant(WidgetTester tester, String label) =>
    tester.widget<DmstButton>(_button(label)).variant;

Finder _labelled(String label) => find.byWidgetPredicate(
  (Widget w) => w is DmstTextField && w.label == label,
);

Finder _field(String label) =>
    find.descendant(of: _labelled(label), matching: find.byType(TextField));

void main() {
  group('page editor: draft and publish gating', () {
    testWidgets('view only: read-only, no save, publish or unpublish', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const PageEditPage(id: 'p1'), cms, <String>[
        Perms.cmsView,
      ]);
      expect(find.text('About us'), findsWidgets);
      expect(find.textContaining('You can view this page'), findsOneWidget);
      expect(_button('Save draft'), findsNothing);
      expect(_button('Publish'), findsNothing);
      expect(_button('Unpublish'), findsNothing);
    });

    testWidgets('editor without publish: saves the draft, cannot publish', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const PageEditPage(id: 'p1'), cms, <String>[
        Perms.cmsView,
        Perms.cmsEdit,
      ]);
      expect(_button('Publish'), findsNothing);
      expect(_button('Unpublish'), findsNothing);
      // Nothing to save until something changes.
      expect(_enabled(tester, 'Save draft'), isFalse);

      await tester.enterText(_field('Title'), 'About the Trust');
      await tester.pump();
      expect(_enabled(tester, 'Save draft'), isTrue);
      expect(_variant(tester, 'Save draft'), DmstButtonVariant.primary);

      await tester.tap(_button('Save draft'));
      await tester.pumpAndSettle();
      expect(cms.log, contains('PUT /cms/pages/p1'));
      expect(cms.bodies['PUT /cms/pages/p1'], <String, dynamic>{
        'title': 'About the Trust',
        'slug': 'about-us',
        'summary': 'Who we are.',
        'body': '## Who we are\n\nA member organisation.',
      });
      expect(find.text('Draft saved'), findsOneWidget);
      // Published text is untouched: the page now has unpublished changes.
      expect(find.text('Unpublished changes'), findsOneWidget);
      expect(find.text('What members see now'), findsOneWidget);
      expect(cms.log.where((String l) => l.contains('publish')), isEmpty);
    });

    testWidgets('publisher: publish appears only when it changes something', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const PageEditPage(id: 'p1'), cms, <String>[
        Perms.cmsView,
        Perms.cmsEdit,
        Perms.cmsPublish,
      ]);
      // Published and identical to the draft: nothing to publish.
      expect(_button('Publish'), findsNothing);
      expect(_button('Unpublish'), findsOneWidget);

      await tester.enterText(_field('Title'), 'About the Trust');
      await tester.pump();
      expect(_button('Publish'), findsOneWidget);
      // One primary button: saving comes first while there are edits.
      expect(_variant(tester, 'Save draft'), DmstButtonVariant.primary);
      expect(_variant(tester, 'Publish'), DmstButtonVariant.secondary);

      await tester.tap(_button('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Publish "About the Trust"?'), findsOneWidget);
      expect(cms.log, isNot(contains('POST /cms/pages/p1/publish')));
      await tester.tap(_button('Publish').last);
      await tester.pumpAndSettle();
      // The draft is saved first, then published.
      expect(
        cms.log.indexOf('PUT /cms/pages/p1'),
        lessThan(cms.log.indexOf('POST /cms/pages/p1/publish')),
      );
      expect(find.text('Page published'), findsOneWidget);
      expect(cms.publishedTitle, 'About the Trust');
      expect(find.text('Unpublished changes'), findsNothing);
    });

    testWidgets('a draft page offers publish as the primary action', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms(pageStatus: 'DRAFT');
      await _pump(tester, const PageEditPage(id: 'p1'), cms, <String>[
        Perms.cmsView,
        Perms.cmsEdit,
        Perms.cmsPublish,
      ]);
      expect(find.text('Draft'), findsOneWidget);
      expect(_button('Unpublish'), findsNothing);
      expect(_variant(tester, 'Publish'), DmstButtonVariant.primary);
      expect(_variant(tester, 'Save draft'), DmstButtonVariant.secondary);
    });

    testWidgets('validates before saving and names a taken address', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const PageEditPage(id: 'p1'), cms, <String>[
        Perms.cmsView,
        Perms.cmsEdit,
      ]);
      await tester.enterText(_field('Page address'), 'Bad Slug');
      await tester.pump();
      await tester.tap(_button('Save draft'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use lowercase letters'), findsOneWidget);
      expect(cms.log, isNot(contains('PUT /cms/pages/p1')));

      await tester.enterText(_field('Page address'), 'taken');
      await tester.pump();
      await tester.tap(_button('Save draft'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Another page already uses this address. Choose a different one.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('works at 1024 px wide', (WidgetTester tester) async {
      await _pump(tester, const PageEditPage(id: 'p1'), _Cms(), <String>[
        Perms.cmsView,
        Perms.cmsEdit,
        Perms.cmsPublish,
      ], size: const Size(1024 - 76, 900));
      expect(tester.takeException(), isNull);
      expect(_button('Save draft'), findsOneWidget);
    });
  });

  group('document editor form', () {
    const List<String> all = <String>[
      Perms.cmsView,
      Perms.cmsEdit,
      Perms.cmsPublish,
      Perms.cmsBranding,
    ];

    testWidgets('renders typed fields for the branding document', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const DocumentEditPage(docKey: 'branding'), cms, all);
      expect(find.text('Branding'), findsWidgets);
      // Text, colour and image fields from the document's structure.
      expect(_labelled('App name'), findsOneWidget);
      expect(find.byType(CmsColorField), findsNWidgets(3));
      expect(find.byType(CmsImageField), findsNWidgets(5));
      expect(find.text('Primary colour'), findsOneWidget);
      // Contrast rule of the design tokens: white labels on navy.
      expect(
        find.textContaining('Labels on this colour are white'),
        findsWidgets,
      );
      expect(find.text('Version 4'), findsOneWidget);
      expect(find.text('Same as published'), findsOneWidget);
      expect(_enabled(tester, 'Save draft'), isFalse);
      expect(_enabled(tester, 'Publish'), isFalse);
    });

    testWidgets('saves the whole document as the draft, then publishes', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const DocumentEditPage(docKey: 'branding'), cms, all);
      await tester.enterText(_field('App name'), 'DMST Connect');
      await tester.pump();
      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(find.text('DMST Connect'), findsWidgets); // live preview
      await tester.tap(_button('Save draft'));
      await tester.pumpAndSettle();
      final Map<String, dynamic> sent =
          cms.bodies['PUT /cms/documents/branding']! as Map<String, dynamic>;
      expect(sent['appName'], 'DMST Connect');
      expect(sent['primaryColor'], '#101B3A');
      expect(sent.containsKey('accentColor'), isTrue);
      expect(sent['accentColor'], isNull);
      expect(find.text('Draft saved'), findsOneWidget);
      expect(find.text('Unpublished changes'), findsOneWidget);

      // Saved draft, nothing unsaved: publish is now the primary action.
      expect(_variant(tester, 'Publish'), DmstButtonVariant.primary);
      await tester.tap(_button('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Publish branding?'), findsOneWidget);
      await tester.tap(_button('Publish').last);
      await tester.pumpAndSettle();
      expect(cms.log, contains('POST /cms/documents/branding/publish'));
      expect(find.text('Branding published'), findsOneWidget);
      expect(find.text('Version 5'), findsWidgets);
    });

    testWidgets('an invalid colour is reported and nothing is sent', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms();
      await _pump(tester, const DocumentEditPage(docKey: 'branding'), cms, all);
      final Finder primary = find.descendant(
        of: find.byType(CmsColorField).first,
        matching: find.byType(TextField),
      );
      await tester.enterText(primary, 'red');
      await tester.pump();
      await tester.tap(_button('Save draft'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Some fields need correcting'),
        findsOneWidget,
      );
      expect(cms.log, isNot(contains('PUT /cms/documents/branding')));

      await tester.enterText(primary, '#FFFFFF');
      await tester.pump();
      // White fill: the theme switches the label to navy.
      expect(
        find.textContaining('Labels on this colour are navy'),
        findsWidgets,
      );
      expect(find.textContaining('Some fields need correcting'), findsNothing);
    });

    testWidgets('discard draft restores the published version', (
      WidgetTester tester,
    ) async {
      final _Cms cms = _Cms(brandingUnpublished: true);
      await _pump(tester, const DocumentEditPage(docKey: 'branding'), cms, all);
      expect(find.text('Unpublished changes'), findsOneWidget);
      await tester.tap(_button('Discard draft'));
      await tester.pumpAndSettle();
      expect(find.text('Discard draft?'), findsOneWidget);
      await tester.tap(_button('Discard draft').last);
      await tester.pumpAndSettle();
      expect(
        cms.log,
        contains('POST /cms/documents/branding/revisions/4/restore'),
      );
      expect(find.text('Same as published'), findsOneWidget);
    });

    testWidgets('branding without the branding permission is read-only', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const DocumentEditPage(docKey: 'branding'),
        _Cms(brandingUnpublished: true),
        <String>[Perms.cmsView, Perms.cmsEdit, Perms.cmsPublish],
      );
      expect(find.textContaining('You can view branding'), findsOneWidget);
      expect(find.textContaining('"Change branding"'), findsOneWidget);
      expect(_button('Save draft'), findsNothing);
      expect(_button('Publish'), findsNothing);
      expect(_button('Discard draft'), findsNothing);
    });

    testWidgets('edit without publish: can save, cannot publish', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        const DocumentEditPage(docKey: 'branding'),
        _Cms(brandingUnpublished: true),
        <String>[Perms.cmsView, Perms.cmsEdit, Perms.cmsBranding],
      );
      expect(_button('Save draft'), findsOneWidget);
      expect(_button('Publish'), findsNothing);
    });

    testWidgets('an unknown document key explains itself', (
      WidgetTester tester,
    ) async {
      await _pump(tester, const DocumentEditPage(docKey: 'nope'), _Cms(), all);
      expect(find.text('This content does not exist'), findsOneWidget);
    });
  });

  group('models and schema', () {
    test('announcement state is derived from status and end date', () {
      Announcement a(String status, String? expiresAt) =>
          Announcement.fromJson(<String, dynamic>{
            'id': 'x',
            'title': 't',
            'body': 'b',
            'pinned': false,
            'status': status,
            'expiresAt': expiresAt,
          });
      final DateTime now = DateTime.utc(2026, 12, 12);
      expect(a('DRAFT', null).stateAt(now), 'DRAFT');
      expect(a('PUBLISHED', null).stateAt(now), 'PUBLISHED');
      expect(
        a('PUBLISHED', '2027-01-06T03:48:15.059Z').stateAt(now),
        'PUBLISHED',
      );
      expect(
        a('PUBLISHED', '2026-12-01T00:00:00.000Z').stateAt(now),
        'EXPIRED',
      );
      expect(a('DRAFT', '2026-12-01T00:00:00.000Z').stateAt(now), 'DRAFT');
      expect(
        a('ARCHIVED', '2026-12-01T00:00:00.000Z').stateAt(now),
        'ARCHIVED',
      );
    });

    test('policy parses list rows and detail, and states the consequence', () {
      final Policy row = Policy.fromJson(<String, dynamic>{
        'id': 'p',
        'slug': 'terms-and-conditions',
        'title': 'Terms & Conditions',
        'status': 'PUBLISHED',
        'requiresAcknowledgement': true,
        'reacknowledgeOnNewVersion': true,
        'showInFooter': true,
        'sortOrder': 10,
        'currentVersion': <String, dynamic>{
          'id': 'v1',
          'version': 1,
          'publishedAt': '2026-12-12T03:42:37.351Z',
          'effectiveDate': '2026-12-12T03:42:37.351Z',
        },
        'hasDraft': false,
        'versionCount': 1,
        'acknowledgements': 3,
      });
      expect(row.currentVersionNumber, 1);
      expect(row.acknowledgements, 3);
      expect(row.publishConsequence, contains('must accept the new version'));

      final Policy detail = Policy.fromJson(<String, dynamic>{
        'id': 'p',
        'slug': 'code-of-conduct',
        'title': 'Code of Conduct',
        'status': 'PUBLISHED',
        'requiresAcknowledgement': false,
        'reacknowledgeOnNewVersion': false,
        'showInFooter': false,
        'sortOrder': 40,
        'currentVersionId': 'v1',
        'versions': <dynamic>[
          <String, dynamic>{
            'id': 'v2',
            'version': 2,
            'title': 'Code of Conduct',
            'content': 'x',
            'status': 'DRAFT',
          },
          <String, dynamic>{
            'id': 'v1',
            'version': 1,
            'title': 'Code of Conduct',
            'content': 'y',
            'status': 'PUBLISHED',
            'acknowledgements': 2,
          },
        ],
      });
      expect(detail.draft?.version, 2);
      expect(detail.current?.version, 1);
      expect(detail.hasDraft, isTrue);
      expect(detail.acknowledgements, 2);
      expect(detail.publishConsequence, contains('not asked to accept'));
    });

    test('document validation follows the server rules', () {
      final DocSchema org = cmsDocSchemas['organization']!;
      final Map<String, String> errors = docValidate(org, <String, dynamic>{
        'name': 'D',
        'email': 'x',
        'address': <String, dynamic>{'postalCode': '12'},
        'social': <dynamic>[
          <String, dynamic>{'platform': 'facebook', 'url': 'nope'},
        ],
      });
      expect(
        errors.keys,
        containsAll(<String>[
          'name',
          'email',
          'address.postalCode',
          'social.0.url',
        ]),
      );
      expect(
        docValidate(org, <String, dynamic>{
          'name': 'DMST Community Trust',
          'email': '',
          'address': <String, dynamic>{'postalCode': '570009'},
          'social': <dynamic>[],
        }),
        isEmpty,
      );
    });

    test('every document key of the API has a schema', () {
      expect(cmsDocSchemas.keys, <String>[
        'organization',
        'branding',
        'home',
        'footer',
      ]);
    });

    test('helpers', () {
      expect(cmsSlugify('  Membership Rules & FAQs '), 'membership-rules-faqs');
      expect(
        cmsCanonicalJson(<String, dynamic>{
          'b': 1,
          'a': <int>[1, 2],
        }),
        cmsCanonicalJson(<String, dynamic>{
          'a': <int>[1, 2],
          'b': 1,
        }),
      );
      final Map<String, dynamic> doc = <String, dynamic>{};
      docSet(doc, 'hero.cta.label', 'Start');
      expect(docGet(doc, 'hero.cta.label'), 'Start');
      expect(CmsContrast(DmstColors.navy).onName, 'white');
      expect(CmsContrast(const Color(0xFFFFFFFF)).onName, 'navy');
      expect(cmsHex(DmstColors.royal), '#2864F0');
      expect(
        policyAcknowledgementsCsv(<PolicyAcknowledgement>[
          PolicyAcknowledgement.fromJson(<String, dynamic>{
            'id': 'a',
            'accountName': 'Shetty, Prakash',
            'mobileLast4': '2305',
            'version': 1,
            'acknowledgedAt': '2026-12-12T03:48:17.961Z',
            'ip': '127.0.0.1',
          }),
        ]),
        'Member account,Mobile ending,Version,Accepted on,IP address\r\n'
        '"Shetty, Prakash",2305,1,"12 Dec 2026, 9:18 AM",127.0.0.1\r\n',
      );
    });
  });
}
