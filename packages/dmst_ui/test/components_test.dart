import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('pure helpers', () {
    expect(DmstDateField.format(DateTime(2026, 12, 12)), '12 Dec 2026');
    expect(DmstAvatar.initialsOf('Lakshmi Devi'), 'LD');
    expect(DmstAvatar.initialsOf('  ravi '), 'R');
    expect(DmstAvatar.initialsOf(''), '?');
    expect(
      DmstMarkdown.stripHtml(
        'Hello <b>there</b> <script>alert(1)</script><!-- x --> '
        '<https://example.org> 2 < 3',
      ),
      'Hello there  <https://example.org> 2 < 3',
    );
  });

  testWidgets('toast shows the message', (tester) async {
    await tester.pumpWidget(
      host(
        Builder(
          builder: (BuildContext context) => DmstButton(
            label: 'Publish',
            onPressed: () => showDmstToast(
              context,
              'Page published',
              kind: DmstToastKind.success,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Publish'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Page published'), findsOneWidget);
  });

  testWidgets('ID badge copies the ID', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      host(const DmstIdBadge(id: 'F-00231', label: 'Family ID')),
    );
    await tester.tap(find.byTooltip('Copy Family ID'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(copied, 'F-00231');
    expect(find.text('Family ID copied'), findsOneWidget);
  });

  testWidgets('tabs, segmented, radio, checkbox and switch are controlled',
      (tester) async {
    int tab = 0;
    String seg = 'all';
    String? radio;
    bool check = false;
    bool toggle = false;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DmstTabs(
                tabs: const <DmstTab>[
                  DmstTab('Details'),
                  DmstTab('Members', count: 4),
                ],
                index: tab,
                onChanged: (int i) => setState(() => tab = i),
              ),
              DmstSegmented<String>(
                segments: const <DmstOption<String>>[
                  DmstOption<String>(value: 'all', label: 'All'),
                  DmstOption<String>(value: 'mine', label: 'Assigned to me'),
                ],
                value: seg,
                onChanged: (String v) => setState(() => seg = v),
              ),
              DmstRadioGroup<String>(
                label: 'Gender',
                options: const <DmstOption<String>>[
                  DmstOption<String>(value: 'f', label: 'Female'),
                  DmstOption<String>(value: 'm', label: 'Male'),
                ],
                value: radio,
                onChanged: (String v) => setState(() => radio = v),
              ),
              DmstCheckbox(
                value: check,
                label: 'Head of family',
                onChanged: (bool v) => setState(() => check = v),
              ),
              DmstSwitch(
                value: toggle,
                label: 'Email alerts',
                onChanged: (bool v) => setState(() => toggle = v),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Members'));
    await tester.tap(find.text('Assigned to me'));
    await tester.tap(find.text('Male'));
    await tester.tap(find.text('Head of family'));
    await tester.tap(find.text('Email alerts'));
    await tester.pumpAndSettle();
    expect(tab, 1);
    expect(seg, 'mine');
    expect(radio, 'm');
    expect(check, isTrue);
    expect(toggle, isTrue);
  });

  testWidgets('date field opens the picker and reports the date',
      (tester) async {
    DateTime? value = DateTime(2026, 12, 12);
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              DmstDateField(
            label: 'Date of birth',
            value: value,
            clearable: true,
            onChanged: (DateTime? d) => setState(() => value = d),
          ),
        ),
      ),
    );
    expect(find.text('12 Dec 2026'), findsOneWidget);
    await tester.tap(find.text('12 Dec 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(value, DateTime(2026, 12, 15));
    await tester.tap(find.byTooltip('Clear date'));
    await tester.pumpAndSettle();
    expect(value, isNull);
    expect(find.text('Select date'), findsOneWidget);
  });

  testWidgets('menu button reports the chosen item', (tester) async {
    String? chosen;
    await tester.pumpWidget(
      host(
        DmstMenuButton<String>(
          tooltip: 'Row actions',
          items: const <DmstMenuItem<String>>[
            DmstMenuItem<String>(value: 'open', label: 'Open registration'),
            DmstMenuItem<String>(
              value: 'reject',
              label: 'Reject registration',
              destructive: true,
              dividerBefore: true,
            ),
          ],
          onSelected: (String v) => chosen = v,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Row actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject registration'));
    await tester.pumpAndSettle();
    expect(chosen, 'reject');
  });

  testWidgets('file upload field delegates picking to the app',
      (tester) async {
    int picks = 0;
    int removes = 0;
    Widget field({String? name, double? progress, String? error}) => host(
          DmstFileUploadField(
            label: 'Address proof',
            helperText: 'PDF or JPG, up to 5 MB.',
            fileName: name,
            progress: progress,
            errorText: error,
            onPick: () => picks++,
            onRemove: () => removes++,
          ),
        );
    await tester.pumpWidget(field());
    expect(find.text('No file chosen'), findsOneWidget);
    await tester.tap(find.text('Choose file'));
    expect(picks, 1);

    await tester.pumpWidget(field(name: 'aadhaar.pdf', progress: 0.42));
    expect(find.text('aadhaar.pdf'), findsOneWidget);
    expect(find.text('Uploading 42%'), findsOneWidget);
    await tester.tap(find.text('Replace'));
    expect(picks, 1, reason: 'picking is blocked while uploading');

    await tester.pumpWidget(
      field(name: 'aadhaar.pdf', error: 'The file is larger than 5 MB.'),
    );
    expect(find.text('The file is larger than 5 MB.'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove file'));
    expect(removes, 1);
  });

  testWidgets('search field debounces and clears', (tester) async {
    final List<String> queries = <String>[];
    await tester.pumpWidget(
      host(DmstSearchField(hint: 'Search by name', onChanged: queries.add)),
    );
    await tester.enterText(find.byType(TextField), 'lak');
    await tester.pump(const Duration(milliseconds: 100));
    expect(queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 300));
    expect(queries, <String>['lak']);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(queries, <String>['lak', '']);
  });

  testWidgets('form grid lays fields out in responsive columns',
      (tester) async {
    Widget grid() => host(
          const DmstFormSection(
            title: 'Address',
            columns: 3,
            children: <Widget>[
              DmstTextField(label: 'Door number'),
              DmstTextField(label: 'Street'),
              DmstTextField(label: 'Village'),
              DmstFormSpan.full(child: DmstTextArea(label: 'Landmark')),
            ],
          ),
          scroll: true,
        );
    setViewSize(tester, const Size(1200, 800));
    await tester.pumpWidget(grid());
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(top('Door number'), top('Village'));
    expect(top('Landmark'), greaterThan(top('Village')));
    expect(
      tester.getSize(find.byType(DmstTextArea)).width,
      greaterThan(1000),
    );

    setViewSize(tester, const Size(400, 800));
    await tester.pumpWidget(grid());
    expect(top('Street'), greaterThan(top('Door number')));
    expect(tester.takeException(), isNull);
  });

  for (final bool dark in <bool>[false, true]) {
    for (final Size size in const <Size>[Size(1280, 900), Size(360, 760)]) {
      testWidgets(
          'all static components build (${dark ? 'dark' : 'light'}, '
          '${size.width.toInt()} px)', (tester) async {
        setViewSize(tester, size);
        await tester.pumpWidget(
          host(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                DmstPageHeader(
                  title: 'Registration R-00412',
                  subtitle: 'Submitted on 12 Dec 2026, 4:30 PM',
                  breadcrumbs: <DmstBreadcrumb>[
                    DmstBreadcrumb('Registrations', onTap: () {}),
                    const DmstBreadcrumb('R-00412'),
                  ],
                  titleTrailing: const DmstStatusChip('SUBMITTED'),
                  onBack: () {},
                  actions: <Widget>[
                    DmstButton.secondary(
                      label: 'Request correction',
                      size: DmstButtonSize.md,
                      onPressed: () {},
                    ),
                    DmstButton(
                      label: 'Approve registration',
                      size: DmstButtonSize.md,
                      onPressed: () {},
                    ),
                  ],
                ),
                DmstFilterBar(
                  search: const DmstSearchField(),
                  filters: <Widget>[
                    DmstDropdown<String>(
                      dense: true,
                      hint: 'Status',
                      items: const <DmstOption<String>>[
                        DmstOption<String>(value: 'a', label: 'Approved'),
                      ],
                      value: null,
                      onChanged: (String? _) {},
                    ),
                    DmstDateField(
                      dense: true,
                      hint: 'From date',
                      value: null,
                      onChanged: (DateTime? _) {},
                    ),
                  ],
                  actions: <Widget>[
                    DmstButton.text(label: 'Clear filters', onPressed: () {}),
                  ],
                ),
                DmstStatCard(
                  label: 'Awaiting approval',
                  value: '128',
                  icon: LucideIcons.users,
                  delta: '+12',
                  deltaTone: DmstTone.warning,
                  subText: 'since yesterday',
                  onTap: () {},
                ),
                DmstCard(
                  title: 'Family',
                  subtitle: 'Head of family and members',
                  action: DmstButton.text(label: 'Edit family', onPressed: () {}),
                  child: const DmstDescriptionList(
                    items: <DmstKeyValue>[
                      DmstKeyValue(label: 'Head of family', value: 'Lakshmi Devi'),
                      DmstKeyValue(label: 'Mobile number', value: null),
                      DmstKeyValue(
                        label: 'Family ID',
                        child: DmstIdBadge(id: 'F-00231'),
                      ),
                      DmstKeyValue(
                        label: 'Email',
                        value: 'l@example.org',
                        copyable: true,
                      ),
                    ],
                  ),
                ),
                const DmstDescriptionList(
                  inline: true,
                  items: <DmstKeyValue>[
                    DmstKeyValue(label: 'District', value: 'Chennai'),
                  ],
                ),
                const DmstSectionHeader(
                  overline: 'Step 2',
                  title: 'Members',
                  subtitle: 'Everyone living in the household',
                ),
                DmstSectionHeader(title: 'Recent activity', onAction: () {}),
                DmstBanner(
                  tone: DmstTone.warning,
                  title: 'Correction requested',
                  message: 'The address proof is unreadable.',
                  actionLabel: 'Open correction',
                  onAction: () {},
                  onDismiss: () {},
                ),
                const DmstStepper(
                  steps: <DmstStep>[
                    DmstStep('Family'),
                    DmstStep('Members', error: true),
                    DmstStep('Documents'),
                    DmstStep('Review'),
                  ],
                  current: 2,
                ),
                DmstSettingsGroup(
                  title: 'Account',
                  footer: 'Signed in as officer@example.org',
                  children: <Widget>[
                    DmstListTile(
                      leading: const DmstAvatar(name: 'Lakshmi Devi'),
                      title: 'Lakshmi Devi',
                      subtitle: 'Approval officer',
                      onTap: () {},
                    ),
                    DmstListTile(
                      icon: LucideIcons.bell,
                      title: 'Notifications',
                      value: 'On',
                      trailing: const DmstBadge(120),
                    ),
                    DmstListTile(
                      icon: LucideIcons.logOut,
                      title: 'Sign out',
                      destructive: true,
                      onTap: () {},
                    ),
                  ],
                ),
                const DmstEmptyState(
                  title: 'No drafts yet',
                  message: 'Registrations started but not submitted appear here.',
                ),
                DmstErrorState(
                  message: 'The members could not be loaded.',
                  onRetry: () {},
                ),
                const DmstMarkdown(
                  '# About\n\nA **bold** [link](https://example.org).\n\n'
                  '- one\n- two\n\n> quote\n\n`code`',
                ),
                const DmstNetworkImage(url: null, height: 80),
                DmstPagination(
                  page: 1,
                  pageSize: 20,
                  total: 0,
                  onPageChanged: (int _) {},
                  onPageSizeChanged: (int _) {},
                ),
                const DmstBadge.dot(),
                const DmstBadge(3, soft: true, tone: DmstTone.info),
              ],
            ),
            dark: dark,
            scroll: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('loading skeleton variants build', (tester) async {
    await tester.pumpWidget(
      host(
        const Column(
          children: <Widget>[
            DmstLoading(rows: 2),
            DmstLoading(variant: DmstLoadingVariant.lines),
            DmstLoading(variant: DmstLoadingVariant.cards, rows: 1),
            SizedBox(height: 40, child: DmstSpinner()),
          ],
        ),
        scroll: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Loading'), findsWidgets);
  });
}
