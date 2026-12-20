import 'package:dmst_core/dmst_core.dart';

/// One entry of the report catalogue (`GET /admin/reports`).
class ReportInfo {
  /// Creates the entry.
  const ReportInfo({
    required this.type,
    required this.title,
    required this.group,
  });

  /// Parses the API object.
  factory ReportInfo.fromJson(Map<String, dynamic> j) => ReportInfo(
    type: Json.string(j, 'type'),
    title: Json.string(j, 'title'),
    group: Json.string(j, 'group', 'Other'),
  );

  /// Report key used in the URL, e.g. `members`.
  final String type;

  /// Report title.
  final String title;

  /// Catalogue group: Members, Location, Demographics, Workflow.
  final String group;

  /// What the report shows, in plain language.
  String get description => reportDescription(type);
}

/// Plain-language description of a report type.
String reportDescription(String type) => switch (type) {
  'members' =>
    'Every approved member with family, education, occupation and location.',
  'families' =>
    'Every family with at least one approved member, its head and its size.',
  'district' => 'Approved members and families counted for each district.',
  'taluk' => 'Approved members and families counted for each taluk.',
  'gram-panchayat' =>
    'Approved members and families counted for each gram panchayat.',
  'village' => 'Approved members and families counted for each village.',
  'gender' => 'Approved members counted by gender.',
  'occupation' => 'Approved members counted by occupation.',
  'education' => 'Approved members counted by education.',
  'registrations' =>
    'Every registration received, with its current status, newest first.',
  'approvals' => 'Approved registrations, with who approved them and when.',
  'rejections' => 'Rejected registrations, with who rejected them and why.',
  'onboarding' =>
    'How far each approved member has got through the onboarding steps.',
  _ => 'Open the report to see its figures.',
};

/// Reports that count members per group: the API returns every group at
/// once and ignores search and paging.
const Set<String> groupedReportTypes = <String>{
  'district',
  'taluk',
  'gram-panchayat',
  'village',
  'gender',
  'occupation',
  'education',
};

/// What the date range filters, per report type.
String reportDateMeaning(String type) => switch (type) {
  'families' => 'Family created',
  'registrations' => 'Submitted',
  'approvals' || 'rejections' => 'Decided',
  'onboarding' => 'Last updated',
  _ => 'Member added',
};

/// A label and a value: a headline number or one chart point.
class ReportFigure {
  /// Creates the figure.
  const ReportFigure(this.label, this.value);

  /// Parses `{label, value}`; the value is a number or a string.
  factory ReportFigure.fromJson(Map<String, dynamic> j) =>
      ReportFigure(reportLabel(Json.string(j, 'label')), j['value']);

  /// Label in sentence case.
  final String label;

  /// Number or text.
  final Object? value;

  /// The value as a number, or 0.
  num get number => value is num ? value! as num : 0;

  /// The value as text; numbers get thousands separators.
  String get text => switch (value) {
    final num n => DmstFormat.number(n),
    null => '—',
    final Object o => '$o',
  };
}

/// Sentence-case label: `APPROVED` and `in progress` both read properly.
String reportLabel(String raw) {
  if (raw.isEmpty) return raw;
  if (RegExp(r'^[A-Z0-9_]+$').hasMatch(raw) && raw.length > 3) {
    return enumLabel(raw);
  }
  return raw[0].toUpperCase() + raw.substring(1);
}

/// One table column of a report.
class ReportColumn {
  /// Creates the column.
  const ReportColumn({
    required this.key,
    required this.label,
    this.numeric = false,
  });

  /// Parses `{key, label, numeric?}`.
  factory ReportColumn.fromJson(Map<String, dynamic> j) => ReportColumn(
    key: Json.string(j, 'key'),
    label: Json.string(j, 'label'),
    numeric: Json.boolean(j, 'numeric'),
  );

  /// Key into each row.
  final String key;

  /// Header label.
  final String label;

  /// True for counts and amounts (right-aligned).
  final bool numeric;

  /// True for Member ID and Family ID columns.
  bool get isId => key == 'memberCode' || key == 'familyCode';

  /// True for status columns.
  bool get isStatus => key == 'status';

  /// True for date columns (the API sends `YYYY-MM-DD`).
  bool get isDate =>
      key.endsWith('At') ||
      key == 'dateOfBirth' ||
      key == 'dateOfMarriage' ||
      key.endsWith('Date');

  /// True for the contact column.
  bool get isContact => key == 'mobile' || key == 'email';
}

/// A report as `GET /admin/reports/:type` returns it.
class ReportData {
  /// Creates the report.
  const ReportData({
    required this.type,
    required this.title,
    required this.summary,
    required this.columns,
    required this.rows,
    required this.total,
    required this.page,
    required this.pageSize,
    this.chartKind,
    this.chart = const <ReportFigure>[],
  });

  /// Parses the API object.
  factory ReportData.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? chart = Json.map(j, 'chart');
    final List<Map<String, dynamic>> rows = Json.list(
      j,
      'rows',
      (Map<String, dynamic> r) => r,
    );
    return ReportData(
      type: Json.string(j, 'type'),
      title: Json.string(j, 'title', 'Report'),
      summary: Json.list(j, 'summary', ReportFigure.fromJson),
      chartKind: chart == null ? null : Json.stringOrNull(chart, 'kind'),
      chart: chart == null
          ? const <ReportFigure>[]
          : Json.list(chart, 'series', ReportFigure.fromJson),
      columns: Json.list(j, 'columns', ReportColumn.fromJson),
      rows: rows,
      total: Json.integer(j, 'total', rows.length),
      page: Json.integer(j, 'page', 1),
      pageSize: Json.integer(j, 'pageSize', rows.isEmpty ? 25 : rows.length),
    );
  }

  /// Report key.
  final String type;

  /// Report title.
  final String title;

  /// Headline numbers.
  final List<ReportFigure> summary;

  /// `bar`, `pie` or `line`; null without a chart.
  final String? chartKind;

  /// Chart points.
  final List<ReportFigure> chart;

  /// Table columns in order.
  final List<ReportColumn> columns;

  /// Rows keyed by column key (extra keys are ignored).
  final List<Map<String, dynamic>> rows;

  /// Rows matching the filters.
  final int total;

  /// 1-based page.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// True when the report has a contact column.
  bool get hasContact => columns.any((ReportColumn c) => c.isContact);
}
