import 'package:dmst_core/dmst_core.dart';

/// The four levels of a family address, top to bottom.
enum LocationLevel {
  /// District.
  district('district', 'districts', 'districts'),

  /// Taluk, inside a district.
  taluk('taluk', 'taluks', 'taluks'),

  /// Gram panchayat, inside a taluk.
  gramPanchayat('gram panchayat', 'gram panchayats', 'gram-panchayats'),

  /// Village, inside a gram panchayat.
  village('village', 'villages', 'villages');

  const LocationLevel(this.singular, this.plural, this.pathSegment);

  /// Lower-case name: "gram panchayat".
  final String singular;

  /// Lower-case plural: "gram panchayats".
  final String plural;

  /// Path segment under `/admin/masters/`.
  final String pathSegment;

  /// "Gram panchayat".
  String get title => '${singular[0].toUpperCase()}${singular.substring(1)}';

  /// "Gram panchayats".
  String get pluralTitle => '${plural[0].toUpperCase()}${plural.substring(1)}';

  /// The level above, null for districts.
  LocationLevel? get parent => index == 0 ? null : values[index - 1];

  /// The level below, null for villages.
  LocationLevel? get child =>
      index == values.length - 1 ? null : values[index + 1];

  /// Query and body key naming the parent record (`districtId`, …).
  String? get parentKey => switch (this) {
    LocationLevel.district => null,
    LocationLevel.taluk => 'districtId',
    LocationLevel.gramPanchayat => 'talukId',
    LocationLevel.village => 'gramPanchayatId',
  };

  /// Districts and taluks carry a code that becomes part of Family IDs.
  bool get codeRequired =>
      this == LocationLevel.district || this == LocationLevel.taluk;
}

/// One row of a `GET /admin/masters/<level>` list.
class LocationRow {
  /// Creates a row.
  const LocationRow({
    required this.level,
    required this.id,
    required this.name,
    required this.isActive,
    required this.sortOrder,
    required this.families,
    this.code,
    this.pincode,
    this.parentId,
    this.parentName,
    this.ancestors = const <String>[],
    this.children,
  });

  /// Parses the API row of [level].
  factory LocationRow.fromJson(LocationLevel level, Map<String, dynamic> j) {
    final (
      String? parentName,
      List<String> ancestors,
      int? children,
    ) = switch (level) {
      LocationLevel.district => (
        null,
        const <String>[],
        Json.integer(j, 'taluks'),
      ),
      LocationLevel.taluk => (
        Json.stringOrNull(j, 'district'),
        const <String>[],
        Json.integer(j, 'gramPanchayats'),
      ),
      LocationLevel.gramPanchayat => (
        Json.stringOrNull(j, 'taluk'),
        <String>[?Json.stringOrNull(j, 'district')],
        Json.integer(j, 'villages'),
      ),
      LocationLevel.village => (
        Json.stringOrNull(j, 'gramPanchayat'),
        <String>[?Json.stringOrNull(j, 'taluk')],
        null,
      ),
    };
    return LocationRow(
      level: level,
      id: Json.string(j, 'id'),
      name: Json.string(j, 'name'),
      code: Json.stringOrNull(j, 'code'),
      pincode: Json.stringOrNull(j, 'pincode'),
      isActive: Json.boolean(j, 'isActive', true),
      sortOrder: Json.integer(j, 'sortOrder'),
      families: Json.integer(j, 'families'),
      parentId: level.parentKey == null
          ? null
          : Json.stringOrNull(j, level.parentKey!),
      parentName: parentName,
      ancestors: ancestors,
      children: children,
    );
  }

  /// Which list the row belongs to.
  final LocationLevel level;

  /// Record id.
  final String id;

  /// Place name.
  final String name;

  /// Short code (districts and taluks: part of Family IDs).
  final String? code;

  /// PIN code (villages only).
  final String? pincode;

  /// Archived places are not offered in new registrations.
  final bool isActive;

  /// Position in lists.
  final int sortOrder;

  /// Families registered at this place.
  final int families;

  /// Id of the record one level up.
  final String? parentId;

  /// Name of the record one level up.
  final String? parentName;

  /// Names further up, nearest first (the API gives one more level).
  final List<String> ancestors;

  /// Number of records one level down; null for villages.
  final int? children;

  /// "Hunsur, Mysuru": the parent chain in words.
  String get within => <String>[?parentName, ...ancestors].join(', ');
}

/// A problem on one line of an import file.
class ImportLineError {
  /// Creates the error.
  const ImportLineError(this.line, this.message);

  /// 1-based line number in the file (the header is line 1).
  final int line;

  /// What is wrong.
  final String message;
}

/// Answer of `POST /admin/masters/locations/import`.
class LocationImportResult {
  /// Creates the result.
  const LocationImportResult({
    required this.dryRun,
    required this.rows,
    required this.errors,
    required this.districts,
    required this.taluks,
    required this.gramPanchayats,
    required this.villages,
  });

  /// Parses the API answer.
  factory LocationImportResult.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> stats =
        Json.map(j, 'stats') ?? const <String, dynamic>{};
    return LocationImportResult(
      dryRun: Json.boolean(j, 'dryRun', true),
      rows: Json.integer(j, 'rows'),
      errors: Json.list<ImportLineError>(
        j,
        'errors',
        (Map<String, dynamic> e) =>
            ImportLineError(Json.integer(e, 'line'), Json.string(e, 'message')),
      ),
      districts: Json.integer(stats, 'districts'),
      taluks: Json.integer(stats, 'taluks'),
      gramPanchayats: Json.integer(stats, 'gramPanchayats'),
      villages: Json.integer(stats, 'villages'),
    );
  }

  /// True when nothing was written (a check, or a file with problems).
  final bool dryRun;

  /// Data rows read from the file.
  final int rows;

  /// Problems, by line.
  final List<ImportLineError> errors;

  /// Districts added.
  final int districts;

  /// Taluks added.
  final int taluks;

  /// Gram panchayats added.
  final int gramPanchayats;

  /// Villages added.
  final int villages;

  /// Records added in total.
  int get added => districts + taluks + gramPanchayats + villages;
}

/// A dropdown list (`GET /admin/masters/categories`).
class MasterCategory {
  /// Creates a list.
  const MasterCategory({
    required this.key,
    required this.label,
    required this.isSystem,
    this.description,
    this.optionCount = 0,
  });

  /// Parses the API row.
  factory MasterCategory.fromJson(Map<String, dynamic> j) => MasterCategory(
    key: Json.string(j, 'key'),
    label: Json.string(j, 'label'),
    description: Json.stringOrNull(j, 'description'),
    isSystem: Json.boolean(j, 'isSystem'),
    optionCount: Json.integer(j, 'optionCount'),
  );

  /// Stable key, e.g. `GENDER`.
  final String key;

  /// Name shown to officers.
  final String label;

  /// What the list is for.
  final String? description;

  /// System lists feed a registration form field.
  final bool isSystem;

  /// Number of options.
  final int optionCount;
}

/// One option of a dropdown list.
class MasterOption {
  /// Creates an option.
  const MasterOption({
    required this.id,
    required this.code,
    required this.label,
    required this.isActive,
    required this.sortOrder,
    required this.usedBy,
  });

  /// Parses the API row.
  factory MasterOption.fromJson(Map<String, dynamic> j) => MasterOption(
    id: Json.string(j, 'id'),
    code: Json.string(j, 'code'),
    label: Json.string(j, 'label'),
    isActive: Json.boolean(j, 'isActive', true),
    sortOrder: Json.integer(j, 'sortOrder'),
    usedBy: Json.integer(j, 'usedBy'),
  );

  /// Record id.
  final String id;

  /// Fixed code; cannot change after creation.
  final String code;

  /// Text members and officers see.
  final String label;

  /// Inactive options are not offered in new registrations.
  final bool isActive;

  /// Position in the list.
  final int sortOrder;

  /// Member records using the option.
  final int usedBy;
}

/// A dropdown list with its options.
class CategoryOptions {
  /// Creates the pair.
  const CategoryOptions({required this.category, required this.options});

  /// Parses `{category, items}`.
  factory CategoryOptions.fromJson(Map<String, dynamic> j) => CategoryOptions(
    category: MasterCategory.fromJson(
      Json.map(j, 'category') ?? const <String, dynamic>{},
    ),
    options: Json.list<MasterOption>(j, 'items', MasterOption.fromJson),
  );

  /// The list.
  final MasterCategory category;

  /// Its options, in display order.
  final List<MasterOption> options;
}

/// Where the family number restarts.
enum IdScope {
  /// One sequence for everyone.
  global('GLOBAL', 'One sequence for the whole organisation'),

  /// A sequence per district.
  district('DISTRICT', 'Restart in each district'),

  /// A sequence per taluk.
  taluk('TALUK', 'Restart in each taluk');

  const IdScope(this.code, this.label);

  /// API value.
  final String code;

  /// Wording for officers.
  final String label;

  /// Parses the API value; unknown values fall back to [global].
  static IdScope parse(String code) => values.firstWhere(
    (IdScope s) => s.code == code,
    orElse: () => IdScope.global,
  );
}

/// The editable part of an identification format.
class IdFormatDraft {
  /// Creates a draft.
  const IdFormatDraft({
    required this.orgPrefix,
    required this.familyTemplate,
    required this.memberTemplate,
    required this.scope,
    required this.familySeqWidth,
    required this.memberSeqWidth,
  });

  /// Organisation prefix that replaces `{ORG}`.
  final String orgPrefix;

  /// Family ID pattern.
  final String familyTemplate;

  /// Member ID pattern.
  final String memberTemplate;

  /// Where the family number restarts.
  final IdScope scope;

  /// Digits in the family number.
  final int familySeqWidth;

  /// Digits in the member number.
  final int memberSeqWidth;

  /// Request body for preview and save.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'orgPrefix': orgPrefix,
    'familyTemplate': familyTemplate,
    'memberTemplate': memberTemplate,
    'familyScope': scope.code,
    'familySeqWidth': familySeqWidth,
    'memberSeqWidth': memberSeqWidth,
  };

  /// Copy with changes.
  IdFormatDraft copyWith({
    String? orgPrefix,
    String? familyTemplate,
    String? memberTemplate,
    IdScope? scope,
    int? familySeqWidth,
    int? memberSeqWidth,
  }) => IdFormatDraft(
    orgPrefix: orgPrefix ?? this.orgPrefix,
    familyTemplate: familyTemplate ?? this.familyTemplate,
    memberTemplate: memberTemplate ?? this.memberTemplate,
    scope: scope ?? this.scope,
    familySeqWidth: familySeqWidth ?? this.familySeqWidth,
    memberSeqWidth: memberSeqWidth ?? this.memberSeqWidth,
  );

  /// True when every setting equals [other]'s.
  bool sameAs(IdFormatDraft other) =>
      orgPrefix == other.orgPrefix &&
      familyTemplate == other.familyTemplate &&
      memberTemplate == other.memberTemplate &&
      scope == other.scope &&
      familySeqWidth == other.familySeqWidth &&
      memberSeqWidth == other.memberSeqWidth;
}

/// One saved version of the identification format.
class IdFormatVersion {
  /// Creates a version.
  const IdFormatVersion({
    required this.version,
    required this.format,
    required this.isActive,
    this.createdAt,
    this.familiesIssued = 0,
  });

  /// Parses the API row.
  factory IdFormatVersion.fromJson(Map<String, dynamic> j) => IdFormatVersion(
    version: Json.integer(j, 'version'),
    format: IdFormatDraft(
      orgPrefix: Json.string(j, 'orgPrefix'),
      familyTemplate: Json.string(j, 'familyTemplate'),
      memberTemplate: Json.string(j, 'memberTemplate'),
      scope: IdScope.parse(Json.string(j, 'familyScope')),
      familySeqWidth: Json.integer(j, 'familySeqWidth', 4),
      memberSeqWidth: Json.integer(j, 'memberSeqWidth', 2),
    ),
    isActive: Json.boolean(j, 'isActive'),
    createdAt: Json.date(j, 'createdAt'),
    familiesIssued: Json.integer(j, 'familiesIssued'),
  );

  /// Version number, 1 upward.
  final int version;

  /// The settings.
  final IdFormatDraft format;

  /// True for the version new IDs use.
  final bool isActive;

  /// When it was saved.
  final DateTime? createdAt;

  /// Families that received an ID from this version.
  final int familiesIssued;
}

/// Answer of `GET /admin/masters/id-config`.
class IdFormatState {
  /// Creates the state.
  const IdFormatState({
    required this.history,
    this.active,
    this.exampleFamily,
    this.exampleMember,
  });

  /// Parses the API answer.
  factory IdFormatState.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? active = Json.map(j, 'active');
    final Map<String, dynamic>? example = Json.map(j, 'example');
    return IdFormatState(
      active: active == null ? null : IdFormatVersion.fromJson(active),
      history: Json.list<IdFormatVersion>(
        j,
        'history',
        IdFormatVersion.fromJson,
      ),
      exampleFamily: example == null
          ? null
          : Json.stringOrNull(example, 'family'),
      exampleMember: example == null
          ? null
          : Json.stringOrNull(example, 'member'),
    );
  }

  /// The version in use; null before the first format is saved.
  final IdFormatVersion? active;

  /// Every version, newest first.
  final List<IdFormatVersion> history;

  /// Example Family ID of the active version.
  final String? exampleFamily;

  /// Example Member ID of the active version.
  final String? exampleMember;
}

/// Answer of `POST /admin/masters/id-config/preview`.
class IdPreview {
  /// Creates a preview.
  const IdPreview({
    required this.family,
    required this.member,
    required this.secondFamily,
  });

  /// Parses the API answer.
  factory IdPreview.fromJson(Map<String, dynamic> j) => IdPreview(
    family: Json.string(j, 'family'),
    member: Json.string(j, 'member'),
    secondFamily: Json.string(j, 'secondFamily'),
  );

  /// First Family ID.
  final String family;

  /// First Member ID of that family.
  final String member;

  /// Second Family ID in the same taluk.
  final String secondFamily;
}

/// One registration form field setting.
class FieldSetting {
  /// Creates a setting.
  const FieldSetting({
    required this.fieldKey,
    required this.label,
    required this.section,
    required this.visible,
    required this.required,
    required this.locked,
    required this.sortOrder,
    this.helpText,
  });

  /// Parses the API row.
  factory FieldSetting.fromJson(Map<String, dynamic> j) => FieldSetting(
    fieldKey: Json.string(j, 'fieldKey'),
    label: Json.string(j, 'label'),
    section: Json.string(j, 'section'),
    visible: Json.boolean(j, 'visible', true),
    required: Json.boolean(j, 'required'),
    locked: Json.boolean(j, 'locked'),
    helpText: Json.stringOrNull(j, 'helpText'),
    sortOrder: Json.integer(j, 'sortOrder'),
  );

  /// Stable field key, e.g. `mobile`.
  final String fieldKey;

  /// Label shown on the registration form.
  final String label;

  /// Form section key: location, personal, contact, identity, other.
  final String section;

  /// Whether the form shows the field.
  final bool visible;

  /// Whether the field must be filled.
  final bool required;

  /// Locked fields are always shown and required.
  final bool locked;

  /// Hint under the field.
  final String? helpText;

  /// Position in the form.
  final int sortOrder;

  /// Copy with changes. A hidden field is never required.
  FieldSetting copyWith({
    String? label,
    bool? visible,
    bool? required,
    String? Function()? helpText,
  }) {
    final bool nextVisible = locked || (visible ?? this.visible);
    return FieldSetting(
      fieldKey: fieldKey,
      label: label ?? this.label,
      section: section,
      visible: nextVisible,
      required: locked || (nextVisible && (required ?? this.required)),
      locked: locked,
      helpText: helpText == null ? this.helpText : helpText(),
      sortOrder: sortOrder,
    );
  }

  /// True when anything an administrator can edit differs from [other].
  bool differsFrom(FieldSetting other) =>
      label != other.label ||
      visible != other.visible ||
      required != other.required ||
      (helpText ?? '') != (other.helpText ?? '');

  /// Row of the `PUT /admin/masters/fields` body. `helpText` is always sent
  /// because leaving it out clears the stored text.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'fieldKey': fieldKey,
    'label': label,
    'visible': visible,
    'required': required,
    'helpText': (helpText == null || helpText!.trim().isEmpty)
        ? null
        : helpText!.trim(),
  };
}

/// Workflow and verification settings (`/admin/masters/workflow`).
class WorkflowSettings {
  /// Creates the settings.
  const WorkflowSettings({
    required this.otpEnabled,
    required this.requireContactVerification,
    required this.identityVerificationEnabled,
    required this.allowMemberSelfRegistration,
    required this.maxMembersPerFamily,
    required this.sharedMobileWarnThreshold,
    required this.draftRetentionDays,
    required this.incompleteAfterDays,
    required this.minimumAgeYears,
  });

  /// Parses the API object.
  factory WorkflowSettings.fromJson(Map<String, dynamic> j) => WorkflowSettings(
    otpEnabled: Json.boolean(j, 'otpEnabled', true),
    requireContactVerification: Json.boolean(
      j,
      'requireContactVerification',
      true,
    ),
    identityVerificationEnabled: Json.boolean(j, 'identityVerificationEnabled'),
    allowMemberSelfRegistration: Json.boolean(
      j,
      'allowMemberSelfRegistration',
      true,
    ),
    maxMembersPerFamily: Json.integer(j, 'maxMembersPerFamily', 20),
    sharedMobileWarnThreshold: Json.integer(j, 'sharedMobileWarnThreshold', 6),
    draftRetentionDays: Json.integer(j, 'draftRetentionDays', 90),
    incompleteAfterDays: Json.integer(j, 'incompleteAfterDays', 7),
    minimumAgeYears: Json.integer(j, 'minimumAgeYears'),
  );

  /// New member accounts confirm their mobile number with a code.
  final bool otpEnabled;

  /// Verify and approve need a verified mobile number.
  final bool requireContactVerification;

  /// Approve needs a verified identity.
  final bool identityVerificationEnabled;

  /// Members may register from the app.
  final bool allowMemberSelfRegistration;

  /// Largest family size (1–100).
  final int maxMembersPerFamily;

  /// Members on one mobile number before a warning (2–50).
  final int sharedMobileWarnThreshold;

  /// Days an unsubmitted draft is kept (1–365).
  final int draftRetentionDays;

  /// Days before a draft is flagged as stale (1–90).
  final int incompleteAfterDays;

  /// Youngest age that can be registered (0–100).
  final int minimumAgeYears;

  /// The whole object, as `PUT` requires.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'otpEnabled': otpEnabled,
    'requireContactVerification': requireContactVerification,
    'identityVerificationEnabled': identityVerificationEnabled,
    'allowMemberSelfRegistration': allowMemberSelfRegistration,
    'maxMembersPerFamily': maxMembersPerFamily,
    'sharedMobileWarnThreshold': sharedMobileWarnThreshold,
    'draftRetentionDays': draftRetentionDays,
    'incompleteAfterDays': incompleteAfterDays,
    'minimumAgeYears': minimumAgeYears,
  };
}
