import 'dart:math' as math;

import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

void main() => runApp(const GalleryApp());

/// Component gallery for eyeballing every dmst_ui component in light and
/// dark.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.networkImages = true});

  /// Loads demo images from the network (off in widget tests).
  final bool networkImages;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  // Open the gallery with `?theme=dark` to start in dark mode.
  ThemeMode _mode = Uri.base.queryParameters['theme'] == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DMST UI gallery',
    debugShowCheckedModeBanner: false,
    theme: DmstTheme.light(),
    darkTheme: DmstTheme.dark(),
    themeMode: _mode,
    home: GalleryPage(
      mode: _mode,
      onModeChanged: (ThemeMode m) => setState(() => _mode = m),
      networkImages: widget.networkImages,
    ),
  );
}

class _Row {
  const _Row(this.id, this.name, this.district, this.status, this.members);
  final String id;
  final String name;
  final String district;
  final String status;
  final int members;
}

const List<String> _names = <String>[
  'Lakshmi Devi', 'Ravi Kumar', 'Anitha Rao', 'Suresh Babu', 'Meena Iyer', //
  'Karthik Raja', 'Divya Nair', 'Prakash Reddy', 'Kavitha Menon',
];
const List<String> _districts = <String>['Chennai', 'Coimbatore', 'Madurai'];
const List<String> _statuses = <String>[
  'SUBMITTED',
  'CORRECTION_REQUESTED',
  'VERIFIED',
  'APPROVED',
  'REJECTED',
];

final List<_Row> _allRows = <_Row>[
  for (int i = 0; i < 57; i++)
    _Row(
      'R-${(412 + i).toString().padLeft(5, '0')}',
      _names[i % _names.length],
      _districts[i % _districts.length],
      _statuses[i % _statuses.length],
      1 + (i * 7) % 6,
    ),
];

class GalleryPage extends StatefulWidget {
  const GalleryPage({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.networkImages,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onModeChanged;
  final bool networkImages;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  String? _district;
  int? _officer;
  int? _asyncOfficer;
  DateTime? _date;
  bool _agree = false;
  bool _alerts = true;
  String _gender = 'f';
  String _scope = 'all';
  int _tab = 0;
  int _step = 1;
  String? _fileName;
  double? _progress;
  bool _bannerVisible = true;

  // Table state: the gallery plays the server.
  DmstSort? _sort = const DmstSort('name');
  int _page = 1;
  int _pageSize = 10;
  Set<Object> _selected = <Object>{};
  String _tableMode = 'data';
  String _query = '';

  static const List<DmstOption<int>> _officers = <DmstOption<int>>[
    DmstOption<int>(value: 1, label: 'Lakshmi Devi', subtitle: 'Chennai'),
    DmstOption<int>(value: 2, label: 'Ravi Kumar', subtitle: 'Coimbatore'),
    DmstOption<int>(value: 3, label: 'Anitha Rao', subtitle: 'Madurai'),
    DmstOption<int>(value: 4, label: 'Suresh Babu', subtitle: 'Chennai'),
  ];

  Future<List<DmstOption<int>>> _loadOfficers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final String q = query.toLowerCase();
    return _officers
        .where((DmstOption<int> o) => o.label.toLowerCase().contains(q))
        .toList();
  }

  List<_Row> get _filtered {
    final String q = _query.toLowerCase();
    final List<_Row> rows = _allRows
        .where(
          (_Row r) =>
              q.isEmpty ||
              r.name.toLowerCase().contains(q) ||
              r.id.toLowerCase().contains(q),
        )
        .toList();
    final DmstSort? s = _sort;
    if (s != null) {
      int cmp(_Row a, _Row b) => switch (s.key) {
        'members' => a.members.compareTo(b.members),
        'district' => a.district.compareTo(b.district),
        _ => a.name.compareTo(b.name),
      };
      rows.sort((_Row a, _Row b) => s.ascending ? cmp(a, b) : cmp(b, a));
    }
    return rows;
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: DmstSpacing.xxxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DmstSectionHeader(title: title),
        const SizedBox(height: DmstSpacing.md),
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: DmstSpacing.md),
          children[i],
        ],
      ],
    ),
  );

  Widget _wrap(List<Widget> children) => Wrap(
    spacing: DmstSpacing.sm,
    runSpacing: DmstSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );

  @override
  Widget build(BuildContext context) {
    final List<_Row> filtered = _filtered;
    final int start = (_page - 1) * _pageSize;
    final List<_Row> pageRows = _tableMode == 'data'
        ? filtered.sublist(
            math.min(start, filtered.length),
            math.min(start + _pageSize, filtered.length),
          )
        : const <_Row>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('DMST UI gallery'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: DmstSpacing.md),
            child: Center(
              child: DmstSegmented<ThemeMode>(
                segments: const <DmstOption<ThemeMode>>[
                  DmstOption<ThemeMode>(
                    value: ThemeMode.light,
                    label: 'Light',
                    icon: LucideIcons.sun,
                  ),
                  DmstOption<ThemeMode>(
                    value: ThemeMode.dark,
                    label: 'Dark',
                    icon: LucideIcons.moon,
                  ),
                ],
                value: widget.mode,
                onChanged: widget.onModeChanged,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(context.pagePadding),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _section('Page header', <Widget>[
                  DmstPageHeader(
                    breadcrumbs: <DmstBreadcrumb>[
                      DmstBreadcrumb('Registrations', onTap: () {}),
                      const DmstBreadcrumb('R-00412'),
                    ],
                    title: 'Registration R-00412',
                    subtitle: 'Submitted on 12 Dec 2026, 4:30 PM',
                    titleTrailing: const DmstStatusChip('SUBMITTED'),
                    onBack: () {},
                    actions: <Widget>[
                      DmstMenuButton<String>(
                        label: 'More',
                        items: const <DmstMenuItem<String>>[
                          DmstMenuItem<String>(
                            value: 'export',
                            label: 'Export to Excel',
                            icon: LucideIcons.download,
                          ),
                          DmstMenuItem<String>(
                            value: 'reject',
                            label: 'Reject registration',
                            icon: LucideIcons.circleX,
                            destructive: true,
                            dividerBefore: true,
                          ),
                        ],
                        onSelected: (String v) =>
                            showDmstToast(context, 'Chose "$v"'),
                      ),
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
                ]),
                _section('Buttons', <Widget>[
                  _wrap(<Widget>[
                    DmstButton(label: 'Save changes', onPressed: () {}),
                    DmstButton.secondary(label: 'Cancel', onPressed: () {}),
                    DmstButton.tonal(
                      label: 'Add member',
                      icon: LucideIcons.plus,
                      onPressed: () {},
                    ),
                    DmstButton.text(label: 'Clear filters', onPressed: () {}),
                    DmstButton.danger(
                      label: 'Reject registration',
                      onPressed: () {},
                    ),
                    DmstButton(
                      label: 'Remove member',
                      variant: DmstButtonVariant.dangerOutline,
                      onPressed: () {},
                    ),
                    DmstButton(
                      label: 'Saving',
                      loading: true,
                      onPressed: () {},
                    ),
                    const DmstButton(label: 'Disabled', onPressed: null),
                  ]),
                  _wrap(<Widget>[
                    DmstButton(
                      label: 'Medium',
                      size: DmstButtonSize.md,
                      onPressed: () {},
                    ),
                    DmstButton(
                      label: 'Small',
                      size: DmstButtonSize.sm,
                      onPressed: () {},
                    ),
                    DmstLink('Forgot password?', onTap: () {}),
                    DmstIconButton(
                      icon: LucideIcons.pencil,
                      tooltip: 'Edit member',
                      onPressed: () {},
                    ),
                    DmstIconButton(
                      icon: LucideIcons.trash2,
                      tooltip: 'Remove member',
                      bordered: true,
                      onPressed: () {},
                    ),
                    DmstMenuButton<String>(
                      tooltip: 'Row actions',
                      items: const <DmstMenuItem<String>>[
                        DmstMenuItem<String>(
                          value: 'open',
                          label: 'Open registration',
                        ),
                        DmstMenuItem<String>(
                          value: 'reject',
                          label: 'Reject registration',
                          destructive: true,
                          dividerBefore: true,
                        ),
                      ],
                      onSelected: (String v) =>
                          showDmstToast(context, 'Chose "$v"'),
                    ),
                    const DmstBadge(7),
                    const DmstBadge(128, tone: DmstTone.info, soft: true),
                    const DmstBadge.dot(tone: DmstTone.success),
                  ]),
                ]),
                _section('Form controls', <Widget>[
                  DmstFormSection(
                    title: 'Head of family',
                    description: 'As printed on the identity document.',
                    columns: 3,
                    children: <Widget>[
                      const DmstTextField(
                        label: 'Full name',
                        hint: 'Enter full name',
                        required: true,
                      ),
                      const DmstPhoneField(required: true),
                      const DmstTextField(
                        label: 'Password',
                        password: true,
                        initialValue: 'secret',
                      ),
                      DmstDropdown<String>(
                        label: 'District',
                        hint: 'Select district',
                        items: <DmstOption<String>>[
                          for (final String d in _districts)
                            DmstOption<String>(value: d, label: d),
                        ],
                        value: _district,
                        clearable: true,
                        onChanged: (String? v) => setState(() => _district = v),
                      ),
                      DmstSearchSelect<int>(
                        label: 'Verified by',
                        hint: 'Select officer',
                        searchHint: 'Search officers',
                        options: _officers,
                        value: _officer,
                        clearable: true,
                        onChanged: (int? v) => setState(() => _officer = v),
                      ),
                      DmstSearchSelect<int>(
                        label: 'Approved by (server search)',
                        hint: 'Select officer',
                        loader: _loadOfficers,
                        value: _asyncOfficer,
                        onChanged: (int? v) =>
                            setState(() => _asyncOfficer = v),
                      ),
                      DmstDateField(
                        label: 'Date of birth',
                        value: _date,
                        lastDate: DateTime.now(),
                        clearable: true,
                        onChanged: (DateTime? d) => setState(() => _date = d),
                      ),
                      const DmstTextField(
                        label: 'Email',
                        optional: true,
                        errorText:
                            'Enter an email address like name@example.org.',
                        initialValue: 'lakshmi@',
                      ),
                      const DmstTextField(
                        label: 'Family ID',
                        initialValue: 'F-00231',
                        readOnly: true,
                        helperText: 'Assigned when the family is approved.',
                      ),
                      const DmstFormSpan.full(
                        child: DmstTextArea(
                          label: 'Notes for the approver',
                          hint: 'Anything the approving officer should know',
                          maxLength: 300,
                          optional: true,
                        ),
                      ),
                      DmstFormSpan(
                        child: DmstFileUploadField(
                          label: 'Address proof',
                          helperText: 'PDF or JPG, up to 5 MB.',
                          fileName: _fileName,
                          fileInfo: _fileName == null ? null : 'PDF, 1.2 MB',
                          progress: _progress,
                          onPick: () async {
                            setState(() {
                              _fileName = 'address-proof.pdf';
                              _progress = 0.1;
                            });
                            for (int i = 2; i <= 10; i++) {
                              await Future<void>.delayed(
                                const Duration(milliseconds: 150),
                              );
                              if (!mounted) return;
                              setState(() => _progress = i / 10);
                            }
                            setState(() => _progress = null);
                          },
                          onRemove: () => setState(() => _fileName = null),
                          onView: () {},
                        ),
                      ),
                      const DmstFileUploadField(
                        label: 'Photo',
                        fileName: 'photo.png',
                        errorText:
                            'The file is larger than 5 MB. Choose a smaller file.',
                        onPick: null,
                      ),
                    ],
                  ),
                  DmstFormGrid(
                    columns: 2,
                    children: <Widget>[
                      DmstRadioGroup<String>(
                        label: 'Gender',
                        direction: Axis.horizontal,
                        options: const <DmstOption<String>>[
                          DmstOption<String>(value: 'f', label: 'Female'),
                          DmstOption<String>(value: 'm', label: 'Male'),
                          DmstOption<String>(
                            value: 'o',
                            label: 'Other',
                            enabled: false,
                          ),
                        ],
                        value: _gender,
                        onChanged: (String v) => setState(() => _gender = v),
                      ),
                      DmstSegmented<String>(
                        label: 'Queue',
                        segments: const <DmstOption<String>>[
                          DmstOption<String>(value: 'all', label: 'All'),
                          DmstOption<String>(
                            value: 'mine',
                            label: 'Assigned to me',
                          ),
                          DmstOption<String>(value: 'late', label: 'Overdue'),
                        ],
                        value: _scope,
                        onChanged: (String v) => setState(() => _scope = v),
                      ),
                      DmstCheckbox(
                        value: _agree,
                        richLabel: <DmstTextSpan>[
                          const DmstTextSpan('I agree to the '),
                          DmstTextSpan.link(
                            'Terms of membership',
                            onTap: () => showDmstToast(context, 'Terms opened'),
                          ),
                          const DmstTextSpan('.'),
                        ],
                        subtitle: 'Required to submit the registration.',
                        errorText: _agree
                            ? null
                            : 'Accept the terms to continue.',
                        onChanged: (bool v) => setState(() => _agree = v),
                      ),
                      DmstSwitch(
                        value: _alerts,
                        label: 'Email alerts',
                        subtitle:
                            'Send an email when a registration is assigned.',
                        onChanged: (bool v) => setState(() => _alerts = v),
                      ),
                      const DmstCheckbox(
                        value: true,
                        label: 'Disabled checkbox',
                        onChanged: null,
                      ),
                      const DmstSwitch(
                        value: false,
                        label: 'Disabled switch',
                        onChanged: null,
                      ),
                    ],
                  ),
                ]),
                _section('Data table', <Widget>[
                  DmstSegmented<String>(
                    segments: const <DmstOption<String>>[
                      DmstOption<String>(value: 'data', label: 'Rows'),
                      DmstOption<String>(value: 'loading', label: 'Loading'),
                      DmstOption<String>(value: 'empty', label: 'Empty'),
                      DmstOption<String>(value: 'error', label: 'Error'),
                    ],
                    value: _tableMode,
                    onChanged: (String v) => setState(() => _tableMode = v),
                  ),
                  SizedBox(
                    height: 560,
                    child: DmstDataTable<_Row>(
                      toolbar: DmstFilterBar(
                        search: DmstSearchField(
                          hint: 'Search by name or registration ID',
                          onChanged: (String q) => setState(() {
                            _query = q;
                            _page = 1;
                          }),
                        ),
                        filters: <Widget>[
                          DmstDropdown<String>(
                            dense: true,
                            hint: 'All districts',
                            clearable: true,
                            items: <DmstOption<String>>[
                              for (final String d in _districts)
                                DmstOption<String>(value: d, label: d),
                            ],
                            value: _district,
                            onChanged: (String? v) =>
                                setState(() => _district = v),
                          ),
                          DmstDateField(
                            dense: true,
                            hint: 'Submitted from',
                            clearable: true,
                            value: _date,
                            onChanged: (DateTime? d) =>
                                setState(() => _date = d),
                          ),
                        ],
                        actions: <Widget>[
                          DmstButton.secondary(
                            label: 'Export to Excel',
                            icon: LucideIcons.download,
                            size: DmstButtonSize.md,
                            onPressed: () {},
                          ),
                        ],
                      ),
                      columns: <DmstColumn<_Row>>[
                        DmstColumn<_Row>(
                          label: 'Registration',
                          width: 150,
                          cell: (BuildContext context, _Row r) =>
                              DmstIdBadge(id: r.id),
                        ),
                        DmstColumn<_Row>(
                          label: 'Head of family',
                          sortKey: 'name',
                          flex: 2,
                          minWidth: 200,
                          cell: (BuildContext context, _Row r) => Row(
                            children: <Widget>[
                              DmstAvatar(name: r.name, size: 28),
                              const SizedBox(width: DmstSpacing.xs),
                              Flexible(child: Text(r.name)),
                            ],
                          ),
                        ),
                        DmstColumn<_Row>.text(
                          label: 'District',
                          sortKey: 'district',
                          text: (_Row r) => r.district,
                        ),
                        DmstColumn<_Row>(
                          label: 'Status',
                          minWidth: 190,
                          cell: (BuildContext context, _Row r) =>
                              DmstStatusChip(r.status),
                        ),
                        DmstColumn<_Row>.text(
                          label: 'Members',
                          sortKey: 'members',
                          numeric: true,
                          width: 120,
                          text: (_Row r) => '${r.members}',
                        ),
                        DmstColumn<_Row>(
                          label: '',
                          width: 64,
                          cell: (BuildContext context, _Row r) =>
                              DmstMenuButton<String>(
                                tooltip: 'Actions for ${r.id}',
                                items: const <DmstMenuItem<String>>[
                                  DmstMenuItem<String>(
                                    value: 'open',
                                    label: 'Open registration',
                                  ),
                                  DmstMenuItem<String>(
                                    value: 'reject',
                                    label: 'Reject registration',
                                    destructive: true,
                                  ),
                                ],
                                onSelected: (String v) =>
                                    showDmstToast(context, '$v ${r.id}'),
                              ),
                        ),
                      ],
                      rows: pageRows,
                      rowId: (_Row r) => r.id,
                      sort: _sort,
                      onSortChanged: (DmstSort s) => setState(() {
                        _sort = s;
                        _page = 1;
                      }),
                      onRowTap: (_Row r) =>
                          showDmstToast(context, 'Opened ${r.id}'),
                      selectable: true,
                      selectedIds: _selected,
                      onSelectionChanged: (Set<Object> s) =>
                          setState(() => _selected = s),
                      loading: _tableMode == 'loading',
                      errorMessage: _tableMode == 'error'
                          ? 'The registrations could not be loaded. '
                                'Check your connection.'
                          : null,
                      onRetry: () => setState(() => _tableMode = 'data'),
                      emptyTitle: 'No registrations match these filters',
                      emptyMessage: 'Change the search or clear the filters.',
                      page: _page,
                      pageSize: _pageSize,
                      total: _tableMode == 'data' ? filtered.length : 0,
                      onPageChanged: (int p) => setState(() => _page = p),
                      onPageSizeChanged: (int n) => setState(() {
                        _pageSize = n;
                        _page = 1;
                      }),
                    ),
                  ),
                  DmstPagination(
                    page: 3,
                    pageSize: 20,
                    total: 134,
                    onPageChanged: (int _) {},
                    onPageSizeChanged: (int _) {},
                  ),
                ]),
                _section('Tabs and stepper', <Widget>[
                  DmstTabs(
                    tabs: const <DmstTab>[
                      DmstTab('Details', icon: LucideIcons.fileText),
                      DmstTab('Members', count: 4),
                      DmstTab('Documents', count: 0),
                      DmstTab('History'),
                    ],
                    index: _tab,
                    onChanged: (int i) => setState(() => _tab = i),
                  ),
                  DmstStepper(
                    steps: const <DmstStep>[
                      DmstStep('Family details'),
                      DmstStep('Members'),
                      DmstStep('Documents', error: true),
                      DmstStep('Review and submit'),
                    ],
                    current: _step,
                    onStepTap: (int i) => setState(() => _step = i),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 300,
                      child: DmstStepper(
                        steps: const <DmstStep>[
                          DmstStep('Family details'),
                          DmstStep('Members'),
                          DmstStep('Documents'),
                          DmstStep('Review and submit'),
                        ],
                        current: _step,
                      ),
                    ),
                  ),
                ]),
                _section('Cards and status', <Widget>[
                  DmstFormGrid(
                    columns: 3,
                    children: <Widget>[
                      DmstStatCard(
                        label: 'Pending verification',
                        value: '42',
                        icon: LucideIcons.users,
                        tone: DmstTone.warning,
                        delta: '+6',
                        deltaTone: DmstTone.warning,
                        subText: 'since yesterday',
                        onTap: () =>
                            showDmstToast(context, 'Opened the pending list'),
                      ),
                      DmstStatCard(
                        label: 'Awaiting approval',
                        value: '128',
                        icon: LucideIcons.circleCheck,
                        subText: 'Oldest waiting 3 days',
                        onTap: () {},
                      ),
                      const DmstStatCard(
                        label: 'Corrections due',
                        value: '0',
                        icon: LucideIcons.triangleAlert,
                        tone: DmstTone.danger,
                        loading: true,
                      ),
                    ],
                  ),
                  DmstCard(
                    title: 'Family',
                    subtitle: 'Head of family and contact details',
                    action: DmstButton.text(
                      label: 'Edit family',
                      size: DmstButtonSize.sm,
                      onPressed: () {},
                    ),
                    child: const DmstDescriptionList(
                      columns: 3,
                      items: <DmstKeyValue>[
                        DmstKeyValue(
                          label: 'Head of family',
                          value: 'Lakshmi Devi',
                        ),
                        DmstKeyValue(
                          label: 'Mobile number',
                          value: '+91 98765 43210',
                          copyable: true,
                        ),
                        DmstKeyValue(label: 'Email', value: null),
                        DmstKeyValue(
                          label: 'Family ID',
                          child: DmstIdBadge(id: 'F-00231', label: 'Family ID'),
                        ),
                        DmstKeyValue(
                          label: 'Status',
                          child: DmstStatusChip('CORRECTION_REQUESTED'),
                        ),
                        DmstKeyValue(
                          label: 'Submitted',
                          value: '12 Dec 2026, 4:30 PM',
                        ),
                      ],
                    ),
                  ),
                  const DmstCard(
                    child: DmstDescriptionList(
                      inline: true,
                      items: <DmstKeyValue>[
                        DmstKeyValue(label: 'District', value: 'Chennai'),
                        DmstKeyValue(label: 'Taluk', value: 'Mylapore'),
                        DmstKeyValue(
                          label: 'Member ID',
                          child: DmstIdBadge(
                            id: 'M-000418',
                            label: 'Member ID',
                          ),
                        ),
                      ],
                    ),
                  ),
                  _wrap(const <Widget>[
                    DmstStatusChip('DRAFT'),
                    DmstStatusChip('SUBMITTED'),
                    DmstStatusChip('CORRECTION_REQUESTED'),
                    DmstStatusChip('VERIFIED'),
                    DmstStatusChip('APPROVED'),
                    DmstStatusChip('REJECTED'),
                    DmstStatusChip('IN_PROGRESS'),
                    DmstStatusChip.tone(
                      label: 'Identity checked',
                      tone: DmstTone.success,
                      icon: LucideIcons.check,
                    ),
                  ]),
                ]),
                _section('Feedback', <Widget>[
                  if (_bannerVisible)
                    DmstBanner(
                      tone: DmstTone.warning,
                      title: 'Correction requested',
                      message:
                          'The address proof is unreadable. Ask the family to '
                          'upload a clearer copy.',
                      actionLabel: 'Open correction',
                      onAction: () {},
                      onDismiss: () => setState(() => _bannerVisible = false),
                    ),
                  const DmstBanner(
                    message: 'Registrations close on 31 Dec 2026.',
                  ),
                  const DmstBanner(
                    tone: DmstTone.success,
                    message: 'Identity verified against the uploaded document.',
                  ),
                  const DmstBanner(
                    tone: DmstTone.danger,
                    message:
                        'This mobile number is already registered to family '
                        'F-00231. Open that family or use a different number.',
                  ),
                  _wrap(<Widget>[
                    for (final DmstTone tone in DmstTone.values)
                      DmstButton.secondary(
                        label: 'Show ${tone.name} toast',
                        size: DmstButtonSize.md,
                        onPressed: () => showDmstToast(
                          context,
                          'Page published',
                          kind: tone,
                          actionLabel: tone == DmstTone.info ? 'Undo' : null,
                          onAction: tone == DmstTone.info ? () {} : null,
                        ),
                      ),
                  ]),
                  _wrap(<Widget>[
                    DmstButton.secondary(
                      label: 'Publish page',
                      size: DmstButtonSize.md,
                      onPressed: () async {
                        final DmstConfirmResult r = await confirmDmst(
                          context,
                          title: 'Publish this page?',
                          message: 'Members see the new content at once.',
                          confirmLabel: 'Publish page',
                        );
                        if (r.confirmed && context.mounted) {
                          showDmstToast(
                            context,
                            'Page published',
                            kind: DmstToastKind.success,
                          );
                        }
                      },
                    ),
                    DmstButton(
                      label: 'Reject registration',
                      variant: DmstButtonVariant.dangerOutline,
                      size: DmstButtonSize.md,
                      onPressed: () async {
                        final DmstConfirmResult r = await confirmDmst(
                          context,
                          title:
                              'Reject registration R-00412 for Lakshmi Devi?',
                          message: 'The family is told the reason.',
                          confirmLabel: 'Reject registration',
                          destructive: true,
                          requireReason: true,
                          reasonMinLength: 5,
                          reasonHint: 'Why is this registration rejected?',
                        );
                        if (r.confirmed && context.mounted) {
                          showDmstToast(
                            context,
                            'Registration rejected: ${r.reason}',
                          );
                        }
                      },
                    ),
                    DmstButton.secondary(
                      label: 'Open custom dialog',
                      size: DmstButtonSize.md,
                      onPressed: () => showDmstDialog<void>(
                        context: context,
                        builder: (BuildContext context) => DmstDialog(
                          title: 'Onboarding checklist',
                          icon: LucideIcons.info,
                          showClose: true,
                          content: const DmstLoading(
                            variant: DmstLoadingVariant.lines,
                          ),
                          actions: <Widget>[
                            DmstButton(
                              label: 'Close checklist',
                              size: DmstButtonSize.md,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ]),
                ]),
                _section('Empty, error and loading', <Widget>[
                  DmstCard(
                    child: DmstEmptyState(
                      title: 'No drafts yet',
                      message:
                          'Registrations started but not submitted appear here.',
                      actionLabel: 'Start registration',
                      actionIcon: LucideIcons.plus,
                      onAction: () {},
                    ),
                  ),
                  DmstCard(
                    child: DmstErrorState(
                      title: 'Registrations not loaded',
                      message:
                          'The server did not respond. Check your connection.',
                      onRetry: () {},
                    ),
                  ),
                  const DmstCard(child: DmstLoading(rows: 3)),
                  const DmstCard(
                    child: DmstLoading(variant: DmstLoadingVariant.lines),
                  ),
                  const DmstLoading(variant: DmstLoadingVariant.cards, rows: 2),
                  const SizedBox(height: 48, child: DmstSpinner()),
                ]),
                _section('Lists and settings', <Widget>[
                  DmstSettingsGroup(
                    title: 'Account',
                    footer: 'Signed in as officer@example.org',
                    children: <Widget>[
                      DmstListTile(
                        leading: DmstAvatar(
                          name: 'Lakshmi Devi',
                          imageUrl: widget.networkImages
                              ? 'https://picsum.photos/seed/dmst/96'
                              : null,
                        ),
                        title: 'Lakshmi Devi',
                        subtitle: 'Approval officer, Chennai',
                        onTap: () {},
                      ),
                      DmstListTile(
                        icon: LucideIcons.bell,
                        title: 'Notifications',
                        value: 'On',
                        onTap: () {},
                      ),
                      DmstListTile(
                        icon: LucideIcons.lock,
                        title: 'Two-step sign-in',
                        trailing: DmstSwitch(
                          value: _alerts,
                          semanticLabel: 'Two-step sign-in',
                          onChanged: (bool v) => setState(() => _alerts = v),
                        ),
                      ),
                      DmstListTile(
                        icon: LucideIcons.logOut,
                        title: 'Sign out',
                        destructive: true,
                        onTap: () {},
                      ),
                    ],
                  ),
                  _wrap(const <Widget>[
                    DmstAvatar(name: 'Ravi Kumar', size: 28),
                    DmstAvatar(name: 'Anitha Rao'),
                    DmstAvatar(name: 'Suresh', size: 56),
                  ]),
                ]),
                _section('Content', <Widget>[
                  DmstCard(
                    child: DmstMarkdown(
                      '## Membership rules\n\n'
                      'Every family has **one head of family**. Read the '
                      '[full rules](https://example.org/rules).\n\n'
                      '1. Register the family\n2. Add members\n'
                      '3. Upload documents\n\n'
                      '> Approval usually takes three working days.\n\n'
                      '<script>alert("stripped")</script>',
                      onTapLink: (Uri uri) =>
                          showDmstToast(context, 'Opened $uri'),
                    ),
                  ),
                  _wrap(<Widget>[
                    DmstNetworkImage(
                      url: widget.networkImages
                          ? 'https://picsum.photos/seed/sapphire/320/200'
                          : null,
                      width: 160,
                      height: 100,
                      semanticLabel: 'Community hall',
                    ),
                    const DmstNetworkImage(url: null, width: 160, height: 100),
                  ]),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
