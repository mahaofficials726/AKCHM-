import 'package:dmst_core/dmst_core.dart';

/// One choice of a dropdown list (gender, caste, job, ...).
class Option {
  /// Creates an option.
  const Option({required this.id, required this.code, required this.label});

  /// Parses `{id, code, label}`.
  factory Option.fromJson(Map<String, dynamic> j) => Option(
    id: Json.string(j, 'id'),
    code: Json.string(j, 'code'),
    label: Json.string(j, 'label'),
  );

  /// Server id; this is what is submitted.
  final String id;

  /// Stable code, e.g. `MARRIED`.
  final String code;

  /// Text shown to the member.
  final String label;
}

/// How the admin configured one registration field.
class FieldRule {
  /// Creates a rule.
  const FieldRule({
    required this.label,
    this.visible = true,
    this.required = false,
    this.helpText,
  });

  /// Parses one entry of `fields`.
  factory FieldRule.fromJson(Map<String, dynamic> j) => FieldRule(
    label: Json.string(j, 'label'),
    visible: Json.boolean(j, 'visible', true),
    required: Json.boolean(j, 'required'),
    helpText: Json.stringOrNull(j, 'helpText'),
  );

  /// Label from the admin field settings.
  final String label;

  /// Whether the field is asked at all.
  final bool visible;

  /// Whether the field must be filled.
  final bool required;

  /// Hint under the field.
  final String? helpText;
}

/// Everything the registration wizard needs (`/public/registration-config`).
class RegistrationConfig {
  /// Creates the config.
  const RegistrationConfig({
    required this.fields,
    required this.options,
    this.registrationOpen = true,
    this.minimumAgeYears = 0,
  });

  /// Parses the response.
  factory RegistrationConfig.fromJson(Map<String, dynamic> j) {
    final Map<String, FieldRule> fields = <String, FieldRule>{
      for (final Map<String, dynamic> f in Json.list(
        j,
        'fields',
        (Map<String, dynamic> e) => e,
      ))
        Json.string(f, 'key'): FieldRule.fromJson(f),
    };
    final Map<String, dynamic> opts =
        Json.map(j, 'options') ?? const <String, dynamic>{};
    final Map<String, List<Option>> options = <String, List<Option>>{
      for (final MapEntry<String, dynamic> e in opts.entries)
        e.key: Json.list(<String, dynamic>{'v': e.value}, 'v', Option.fromJson),
    };
    final Map<String, dynamic> wf =
        Json.map(j, 'workflow') ?? const <String, dynamic>{};
    return RegistrationConfig(
      fields: fields,
      options: options,
      registrationOpen: Json.boolean(wf, 'registrationOpen', true),
      minimumAgeYears: Json.integer(wf, 'minimumAgeYears'),
    );
  }

  /// Field rules by field key.
  final Map<String, FieldRule> fields;

  /// Dropdown options by list key (`GENDER`, `CASTE`, ...).
  final Map<String, List<Option>> options;

  /// Whether members may register through the app.
  final bool registrationOpen;

  /// Youngest age accepted.
  final int minimumAgeYears;

  /// Whether [key] is shown. Unknown keys are shown.
  bool visible(String key) => fields[key]?.visible ?? true;

  /// Whether [key] must be filled; [fallback] when the server has no rule.
  bool required(String key, {bool fallback = false}) =>
      fields[key]?.required ?? fallback;

  /// Options of list [category].
  ///
  /// The key is matched exactly first, then loosely (`caste`, `Caste`,
  /// `CASTE_CATEGORY` all answer `CASTE`), so a differently named list on the
  /// server still fills its dropdown.
  List<Option> list(String category) {
    final List<Option>? exact = options[category];
    if (exact != null) return exact;
    String norm(String s) =>
        s.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    final String wanted = norm(category);
    for (final MapEntry<String, List<Option>> e in options.entries) {
      final String key = norm(e.key);
      if (key == wanted || key.startsWith(wanted) || wanted.startsWith(key)) {
        return e.value;
      }
    }
    return const <Option>[];
  }
}

/// A district, taluk, gram panchayat or village.
class Place {
  /// Creates a place.
  const Place({required this.id, required this.name, this.pincode});

  /// Parses `{id, name, pincode?}`.
  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: Json.string(j, 'id'),
    name: Json.string(j, 'name'),
    pincode: Json.stringOrNull(j, 'pincode'),
  );

  /// Server id.
  final String id;

  /// Name.
  final String name;

  /// PIN code (villages only).
  final String? pincode;
}

/// Registration status as the member sees it.
enum RegStatus {
  /// Saved on the server, not submitted.
  draft('Draft'),

  /// Waiting for review.
  submitted('Submitted'),

  /// Checked by an officer, waiting for approval.
  verified('Under review'),

  /// Sent back to the member to fix.
  correction('Correction needed'),

  /// Approved.
  approved('Approved'),

  /// Rejected.
  rejected('Rejected');

  const RegStatus(this.label);

  /// Chip text.
  final String label;

  /// Maps the backend status.
  static RegStatus parse(String s) => switch (s) {
    'SUBMITTED' => RegStatus.submitted,
    'VERIFIED' => RegStatus.verified,
    'CORRECTION_REQUESTED' => RegStatus.correction,
    'APPROVED' => RegStatus.approved,
    'REJECTED' => RegStatus.rejected,
    _ => RegStatus.submitted,
  };
}

/// One row of "My Registrations": a submitted registration or a draft.
class RegistrationSummary {
  /// Creates a row.
  const RegistrationSummary({
    required this.id,
    required this.status,
    required this.title,
    required this.memberName,
    this.regNo,
    this.memberCode,
    this.date,
    this.reason,
    this.draft,
  });

  /// Parses an item of `/me/registrations`.
  factory RegistrationSummary.fromJson(Map<String, dynamic> j) {
    final RegStatus status = RegStatus.parse(Json.string(j, 'status'));
    return RegistrationSummary(
      id: Json.string(j, 'id'),
      status: status,
      regNo: Json.stringOrNull(j, 'regNo'),
      title: 'Person Registration',
      memberName: Json.string(j, 'memberName'),
      memberCode: Json.stringOrNull(j, 'memberCode'),
      date: Json.date(j, 'submittedAt'),
      reason:
          Json.stringOrNull(j, 'correctionReason') ??
          Json.stringOrNull(j, 'rejectionReason'),
    );
  }

  /// Wraps a saved draft.
  factory RegistrationSummary.fromDraft(Draft d) => RegistrationSummary(
    id: d.id,
    status: RegStatus.draft,
    title: 'Person Registration',
    memberName: '${d.data['fullName'] ?? ''}'.trim().isEmpty
        ? 'Unnamed'
        : '${d.data['fullName']}',
    date: d.updatedAt,
    draft: d,
  );

  /// Registration or draft id.
  final String id;

  /// Status.
  final RegStatus status;

  /// `REG-2026-000045`; null for drafts.
  final String? regNo;

  /// Card title.
  final String title;

  /// Person being registered.
  final String memberName;

  /// Member ID, once issued.
  final String? memberCode;

  /// Submitted (or, for drafts, last saved) time.
  final DateTime? date;

  /// Why it was sent back or rejected.
  final String? reason;

  /// The draft, when this row is one.
  final Draft? draft;
}

/// A registration saved part-way.
class Draft {
  /// Creates a draft.
  const Draft({
    required this.id,
    required this.mode,
    required this.step,
    required this.data,
    this.familyCode,
    this.updatedAt,
  });

  /// Parses a draft row.
  factory Draft.fromJson(Map<String, dynamic> j) => Draft(
    id: Json.string(j, 'id'),
    mode: Json.string(j, 'mode', 'NEW_FAMILY'),
    familyCode: Json.stringOrNull(j, 'familyCode'),
    step: Json.integer(j, 'step'),
    data: Json.map(j, 'data') ?? <String, dynamic>{},
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Draft id.
  final String id;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String mode;

  /// Family ID for an existing family.
  final String? familyCode;

  /// Step the member was on.
  final int step;

  /// Saved form values.
  final Map<String, dynamic> data;

  /// Last saved.
  final DateTime? updatedAt;
}

/// What the server returns after a successful submission.
class SubmitResult {
  /// Creates the result.
  const SubmitResult({
    required this.registrationId,
    required this.regNo,
    required this.memberCode,
    required this.familyCode,
  });

  /// Parses the response.
  factory SubmitResult.fromJson(Map<String, dynamic> j) => SubmitResult(
    registrationId: Json.string(j, 'registrationId'),
    regNo: Json.string(j, 'regNo'),
    memberCode: Json.string(j, 'memberCode'),
    familyCode: Json.string(j, 'familyCode'),
  );

  /// Registration id.
  final String registrationId;

  /// Application number.
  final String regNo;

  /// New member ID.
  final String memberCode;

  /// Family ID.
  final String familyCode;
}

/// Masked preview of a family found by Family ID.
class FamilyPreview {
  /// Creates the preview.
  const FamilyPreview({
    required this.familyCode,
    required this.place,
    this.headName,
    this.memberCount = 0,
  });

  /// Parses the lookup response.
  factory FamilyPreview.fromJson(Map<String, dynamic> j) => FamilyPreview(
    familyCode: Json.string(j, 'familyCode'),
    place: <String?>[
      Json.stringOrNull(j, 'village'),
      Json.stringOrNull(j, 'taluk'),
      Json.stringOrNull(j, 'district'),
    ].whereType<String>().join(', '),
    headName: Json.stringOrNull(j, 'headName'),
    memberCount: Json.integer(j, 'memberCount'),
  );

  /// Family ID.
  final String familyCode;

  /// Village, taluk, district.
  final String place;

  /// Head of family, masked.
  final String? headName;

  /// Members so far.
  final int memberCount;
}
