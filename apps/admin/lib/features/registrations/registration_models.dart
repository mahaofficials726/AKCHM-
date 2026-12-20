import 'package:dmst_core/dmst_core.dart';

String? _join(Iterable<String?> parts) {
  final List<String> out = <String>[
    for (final String? p in parts)
      if (p != null && p.trim().isNotEmpty) p.trim(),
  ];
  return out.isEmpty ? null : out.join(', ');
}

/// `true` / `false` (also `"true"` / `"false"`), or null when missing.
bool? jsonBoolOrNull(Map<String, dynamic> j, String key) {
  final Object? v = j[key];
  if (v is bool) return v;
  if (v == 'true') return true;
  if (v == 'false') return false;
  return null;
}

/// "Yes", "No", or null for an unanswered Y/N field.
String? yesNo(bool? v) => v == null ? null : (v ? 'Yes' : 'No');

/// Where a family lives. Every level except district and taluk may be null.
class RegLocation {
  /// Creates a location.
  const RegLocation({
    this.district,
    this.taluk,
    this.gramPanchayat,
    this.village,
    this.addressLine,
    this.pincode,
  });

  /// Parses `{district, taluk, gramPanchayat?, village?, addressLine?, pincode?}`.
  factory RegLocation.fromJson(Map<String, dynamic>? j) => j == null
      ? const RegLocation()
      : RegLocation(
          district: Json.stringOrNull(j, 'district'),
          taluk: Json.stringOrNull(j, 'taluk'),
          gramPanchayat: Json.stringOrNull(j, 'gramPanchayat'),
          village: Json.stringOrNull(j, 'village'),
          addressLine: Json.stringOrNull(j, 'addressLine'),
          pincode: Json.stringOrNull(j, 'pincode'),
        );

  /// District name.
  final String? district;

  /// Taluk name.
  final String? taluk;

  /// Gram panchayat name.
  final String? gramPanchayat;

  /// Village name.
  final String? village;

  /// House number, street or landmark.
  final String? addressLine;

  /// PIN code.
  final String? pincode;

  /// "Belagola, Srirangapatna, Mandya" (smallest place first).
  String? get short => _join(<String?>[village, taluk, district]);

  /// True when no level is recorded.
  bool get isEmpty =>
      district == null &&
      taluk == null &&
      gramPanchayat == null &&
      village == null &&
      addressLine == null &&
      pincode == null;
}

/// One row of `GET /admin/registrations`.
class RegistrationRow {
  /// Creates a row.
  const RegistrationRow({
    required this.id,
    required this.regNo,
    required this.memberName,
    required this.status,
    required this.location,
    this.familyCode,
    this.memberCode,
    this.isHead = false,
    this.mobile,
    this.submittedAt,
    this.updatedAt,
    this.type,
    this.channel,
    this.contactVerification,
    this.identityVerification,
    this.warningCount = 0,
  });

  /// Parses the API row.
  factory RegistrationRow.fromJson(Map<String, dynamic> j) => RegistrationRow(
    id: Json.string(j, 'id'),
    regNo: Json.string(j, 'regNo'),
    familyCode: Json.stringOrNull(j, 'familyCode'),
    memberCode: Json.stringOrNull(j, 'memberCode'),
    memberName: Json.string(j, 'memberName'),
    isHead: Json.boolean(j, 'isHead'),
    mobile: Json.stringOrNull(j, 'mobile'),
    location: RegLocation.fromJson(Json.map(j, 'location')),
    submittedAt: Json.date(j, 'submittedAt'),
    updatedAt: Json.date(j, 'updatedAt'),
    status: Json.string(j, 'status'),
    type: Json.stringOrNull(j, 'type'),
    channel: Json.stringOrNull(j, 'channel'),
    contactVerification: Json.stringOrNull(j, 'contactVerification'),
    identityVerification: Json.stringOrNull(j, 'identityVerification'),
    warningCount: Json.integer(j, 'warningCount'),
  );

  /// Registration record id (used in URLs).
  final String id;

  /// Registration ID, e.g. `REG-2026-000031`.
  final String regNo;

  /// Family ID.
  final String? familyCode;

  /// Member ID.
  final String? memberCode;

  /// Applicant name.
  final String memberName;

  /// True for the head of the family.
  final bool isHead;

  /// Mobile number (masked by the server without the contact permission).
  final String? mobile;

  /// Family location.
  final RegLocation location;

  /// When it was submitted.
  final DateTime? submittedAt;

  /// Last change.
  final DateTime? updatedAt;

  /// Review status.
  final String status;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String? type;

  /// `APP` or `ADMIN`.
  final String? channel;

  /// `UNVERIFIED` or `VERIFIED`.
  final String? contactVerification;

  /// Identity check state.
  final String? identityVerification;

  /// Number of reviewer warnings.
  final int warningCount;
}

/// Totals for the registrations view tabs (`GET /admin/registrations/counts`).
class RegistrationCounts {
  /// Creates the counts.
  const RegistrationCounts({
    this.all = 0,
    this.fresh = 0,
    this.incomplete = 0,
    this.families = 0,
    this.members = 0,
    this.drafts = 0,
  });

  /// Parses the API response.
  factory RegistrationCounts.fromJson(Map<String, dynamic> j) =>
      RegistrationCounts(
        all: Json.integer(j, 'all'),
        fresh: Json.integer(j, 'new'),
        incomplete: Json.integer(j, 'incomplete'),
        families: Json.integer(j, 'families'),
        members: Json.integer(j, 'members'),
        drafts: Json.integer(j, 'drafts'),
      );

  /// Every registration.
  final int all;

  /// Submitted in the last 7 days.
  final int fresh;

  /// Sent back, or waiting on mobile verification.
  final int incomplete;

  /// New-family registrations.
  final int families;

  /// Members added to a family.
  final int members;

  /// Unsubmitted drafts (global).
  final int drafts;

  /// Count for a `view` value.
  int? forView(String view) => switch (view) {
    'all' => all,
    'new' => fresh,
    'incomplete' => incomplete,
    'families' => families,
    'members' => members,
    _ => null,
  };
}

/// The member object the API returns everywhere a member appears.
class MemberDto {
  /// Creates a member.
  const MemberDto({
    required this.raw,
    required this.id,
    required this.memberCode,
    required this.fullName,
    required this.location,
    this.memberNumber,
    this.familyCode,
    this.isHead = false,
    this.isAccountHolder = false,
    this.dateOfBirth,
    this.fatherOrGuardianName,
    this.mobile,
    this.email,
    this.aadhaar,
    this.lifecycle,
    this.contactVerification,
    this.identityVerification,
    this.onboardingStatus,
    this.createdAt,
    this.registrationId,
    this.registrationStatus,
    this.regNo,
    this.serialNo,
    this.age,
    this.nativeDistrictId,
    this.nativeTalukId,
    this.nativeGramPanchayatId,
    this.nativeVillageId,
    this.nativePlace = const RegLocation(),
    this.gotraBedagu,
    this.dateOfMarriage,
    this.agricultureLand,
    this.ownSite,
    this.ownBuilding,
    this.rdNumber,
    this.postalAddress,
    this.remarks,
  });

  /// Parses a MemberDto (plus the optional registration link fields).
  /// Keys added for the 22-field member (`serialNo`, `nativePlace`, …) are
  /// optional, so an older server still parses.
  factory MemberDto.fromJson(Map<String, dynamic> j) => MemberDto(
    raw: j,
    id: Json.string(j, 'id'),
    memberCode: Json.string(j, 'memberCode'),
    memberNumber: Json.intOrNull(j, 'memberNumber'),
    familyCode: Json.stringOrNull(j, 'familyCode'),
    isHead: Json.boolean(j, 'isHead'),
    isAccountHolder: Json.boolean(j, 'isAccountHolder'),
    fullName: Json.string(j, 'fullName'),
    dateOfBirth: Json.stringOrNull(j, 'dateOfBirth'),
    fatherOrGuardianName: Json.stringOrNull(j, 'fatherOrGuardianName'),
    mobile: Json.stringOrNull(j, 'mobile'),
    email: Json.stringOrNull(j, 'email'),
    aadhaar: Json.stringOrNull(j, 'aadhaar'),
    lifecycle: Json.stringOrNull(j, 'lifecycle'),
    contactVerification: Json.stringOrNull(j, 'contactVerification'),
    identityVerification: Json.stringOrNull(j, 'identityVerification'),
    onboardingStatus: Json.stringOrNull(j, 'onboardingStatus'),
    location: RegLocation.fromJson(Json.map(j, 'location')),
    createdAt: Json.date(j, 'createdAt'),
    registrationId: Json.stringOrNull(j, 'registrationId'),
    registrationStatus: Json.stringOrNull(j, 'registrationStatus'),
    regNo: Json.stringOrNull(j, 'regNo'),
    serialNo: Json.intOrNull(j, 'serialNo'),
    age: Json.intOrNull(j, 'age'),
    nativeDistrictId: Json.stringOrNull(j, 'nativeDistrictId'),
    nativeTalukId: Json.stringOrNull(j, 'nativeTalukId'),
    nativeGramPanchayatId: Json.stringOrNull(j, 'nativeGramPanchayatId'),
    nativeVillageId: Json.stringOrNull(j, 'nativeVillageId'),
    nativePlace: RegLocation.fromJson(Json.map(j, 'nativePlace')),
    gotraBedagu: Json.stringOrNull(j, 'gotraBedagu'),
    dateOfMarriage: Json.stringOrNull(j, 'dateOfMarriage'),
    agricultureLand: jsonBoolOrNull(j, 'agricultureLand'),
    ownSite: jsonBoolOrNull(j, 'ownSite'),
    ownBuilding: jsonBoolOrNull(j, 'ownBuilding'),
    rdNumber: Json.stringOrNull(j, 'rdNumber'),
    postalAddress: Json.stringOrNull(j, 'postalAddress'),
    remarks: Json.stringOrNull(j, 'remarks'),
  );

  /// Serial number of the member (Sl No).
  final int? serialNo;

  /// Age in years as the server computed it; see [ageYears].
  final int? age;

  /// Native district id.
  final String? nativeDistrictId;

  /// Native taluk id.
  final String? nativeTalukId;

  /// Native gram panchayat id.
  final String? nativeGramPanchayatId;

  /// Native village id.
  final String? nativeVillageId;

  /// Native place names; [location] is the present place.
  final RegLocation nativePlace;

  /// Gotra / Bedagu, free text.
  final String? gotraBedagu;

  /// `YYYY-MM-DD`.
  final String? dateOfMarriage;

  /// Owns agricultural land.
  final bool? agricultureLand;

  /// Owns a site.
  final bool? ownSite;

  /// Owns a building.
  final bool? ownBuilding;

  /// RD number.
  final String? rdNumber;

  /// Postal address.
  final String? postalAddress;

  /// Remarks.
  final String? remarks;

  /// Age from the server, else from the date of birth.
  int? get ageYears => age ?? DmstFormat.age(dateOfBirth);

  /// Gotra / Bedagu; records from before the free-text field show the
  /// old dropdown choice.
  String? get gotraText => gotraBedagu ?? text('gotra');

  /// The object as received; dropdown fields are read from it by key
  /// (`gender` / `genderId`, `education` / `educationId`, …).
  final Map<String, dynamic> raw;

  /// Member record id.
  final String id;

  /// Member ID.
  final String memberCode;

  /// Position in the family.
  final int? memberNumber;

  /// Family ID.
  final String? familyCode;

  /// Head of the family.
  final bool isHead;

  /// Holds the member-app account of the family.
  final bool isAccountHolder;

  /// Name.
  final String fullName;

  /// `YYYY-MM-DD`.
  final String? dateOfBirth;

  /// Father or guardian.
  final String? fatherOrGuardianName;

  /// Mobile (may be masked).
  final String? mobile;

  /// Email (may be masked).
  final String? email;

  /// Masked Aadhaar, `XXXX XXXX 1234`.
  final String? aadhaar;

  /// `PENDING`, `ACTIVE`, `REJECTED`, `INACTIVE`.
  final String? lifecycle;

  /// Mobile verification state.
  final String? contactVerification;

  /// Identity verification state.
  final String? identityVerification;

  /// Onboarding state.
  final String? onboardingStatus;

  /// Family location.
  final RegLocation location;

  /// When the member record was created.
  final DateTime? createdAt;

  /// The member's registration (family and member detail responses).
  final String? registrationId;

  /// Status of that registration.
  final String? registrationStatus;

  /// Registration ID (family detail only).
  final String? regNo;

  /// Value of a string field by key: `text('gender')`, `text('genderId')`.
  String? text(String key) => Json.stringOrNull(raw, key);
}

/// A member line inside `registration.family.members`.
class FamilyMemberSummary {
  /// Creates the summary.
  const FamilyMemberSummary({
    required this.memberCode,
    required this.fullName,
    this.isHead = false,
    this.relationship,
    this.lifecycle,
    this.registrationId,
    this.registrationStatus,
  });

  /// Parses the API object.
  factory FamilyMemberSummary.fromJson(Map<String, dynamic> j) =>
      FamilyMemberSummary(
        memberCode: Json.string(j, 'memberCode'),
        fullName: Json.string(j, 'fullName'),
        isHead: Json.boolean(j, 'isHead'),
        relationship: Json.stringOrNull(j, 'relationship'),
        lifecycle: Json.stringOrNull(j, 'lifecycle'),
        registrationId: Json.stringOrNull(j, 'registrationId'),
        registrationStatus: Json.stringOrNull(j, 'registrationStatus'),
      );

  /// Member ID.
  final String memberCode;

  /// Name.
  final String fullName;

  /// Head of the family.
  final bool isHead;

  /// Relationship to the head.
  final String? relationship;

  /// Member lifecycle.
  final String? lifecycle;

  /// Registration record id.
  final String? registrationId;

  /// Registration status.
  final String? registrationStatus;
}

/// One change inside an `EDITED` / `RESUBMITTED` history entry.
class FieldChange {
  /// Creates a change.
  const FieldChange(this.field, this.from, this.to);

  /// Field key (`fullName`, `occupationId`, …).
  final String field;

  /// Previous value.
  final String? from;

  /// New value.
  final String? to;
}

/// One entry of the review history.
class HistoryEntry {
  /// Creates an entry.
  const HistoryEntry({
    required this.id,
    required this.action,
    this.by,
    this.at,
    this.reason,
    this.internal = false,
    this.fromStatus,
    this.toStatus,
    this.changes = const <FieldChange>[],
  });

  /// Parses the API object.
  factory HistoryEntry.fromJson(Map<String, dynamic> j) {
    final List<FieldChange> changes = <FieldChange>[];
    final Map<String, dynamic>? c = Json.map(j, 'changes');
    c?.forEach((String field, dynamic v) {
      if (v is Map) {
        changes.add(
          FieldChange(field, v['from']?.toString(), v['to']?.toString()),
        );
      }
    });
    return HistoryEntry(
      id: Json.string(j, 'id'),
      action: Json.string(j, 'action'),
      by: Json.stringOrNull(j, 'by') ?? Json.stringOrNull(j, 'actorLabel'),
      at: Json.date(j, 'at') ?? Json.date(j, 'createdAt'),
      reason: Json.stringOrNull(j, 'reason'),
      internal: Json.boolean(j, 'internal'),
      fromStatus: Json.stringOrNull(j, 'fromStatus'),
      toStatus: Json.stringOrNull(j, 'toStatus'),
      changes: changes,
    );
  }

  /// Entry id.
  final String id;

  /// `SUBMITTED`, `EDITED`, `APPROVED`, `NOTE`, …
  final String action;

  /// Who did it.
  final String? by;

  /// When.
  final DateTime? at;

  /// Reason or note text.
  final String? reason;

  /// Internal note (never shown to members).
  final bool internal;

  /// Status before.
  final String? fromStatus;

  /// Status after.
  final String? toStatus;

  /// Field changes.
  final List<FieldChange> changes;
}

/// A reviewer warning on a registration.
class RegWarning {
  /// Creates a warning.
  const RegWarning({
    required this.code,
    required this.message,
    this.refs = const <String>[],
  });

  /// Parses the API object.
  factory RegWarning.fromJson(Map<String, dynamic> j) => RegWarning(
    code: Json.string(j, 'code'),
    message: Json.string(j, 'message'),
    refs: Json.strings(j, 'refs'),
  );

  /// Warning code.
  final String code;

  /// Text for the reviewer.
  final String message;

  /// Member IDs the warning points at.
  final List<String> refs;
}

/// Full registration (`GET /admin/registrations/:id`).
class RegistrationDetail {
  /// Creates the detail.
  const RegistrationDetail({
    required this.id,
    required this.regNo,
    required this.status,
    required this.member,
    this.type,
    this.channel,
    this.submittedAt,
    this.updatedAt,
    this.decidedAt,
    this.correctionReason,
    this.rejectionReason,
    this.warnings = const <RegWarning>[],
    this.submittedByKind,
    this.submittedByName,
    this.submittedByMobile,
    this.familyCode,
    this.familyCreatedAt,
    this.familyMembers = const <FamilyMemberSummary>[],
    this.history = const <HistoryEntry>[],
    this.requireContactVerification = false,
    this.identityVerificationEnabled = false,
    this.canDecide = false,
  });

  /// Parses the API response.
  factory RegistrationDetail.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? by = Json.map(j, 'submittedBy');
    final Map<String, dynamic>? family = Json.map(j, 'family');
    final Map<String, dynamic>? wf = Json.map(j, 'workflow');
    return RegistrationDetail(
      id: Json.string(j, 'id'),
      regNo: Json.string(j, 'regNo'),
      status: Json.string(j, 'status'),
      type: Json.stringOrNull(j, 'type'),
      channel: Json.stringOrNull(j, 'channel'),
      submittedAt: Json.date(j, 'submittedAt'),
      updatedAt: Json.date(j, 'updatedAt'),
      decidedAt: Json.date(j, 'decidedAt'),
      correctionReason: Json.stringOrNull(j, 'correctionReason'),
      rejectionReason: Json.stringOrNull(j, 'rejectionReason'),
      warnings: Json.list(j, 'warnings', RegWarning.fromJson),
      submittedByKind: by == null ? null : Json.stringOrNull(by, 'kind'),
      submittedByName: by == null ? null : Json.stringOrNull(by, 'name'),
      submittedByMobile: by == null ? null : Json.stringOrNull(by, 'mobile'),
      member: MemberDto.fromJson(Json.map(j, 'member') ?? <String, dynamic>{}),
      familyCode: family == null
          ? null
          : Json.stringOrNull(family, 'familyCode'),
      familyCreatedAt: family == null ? null : Json.date(family, 'createdAt'),
      familyMembers: family == null
          ? const <FamilyMemberSummary>[]
          : Json.list(family, 'members', FamilyMemberSummary.fromJson),
      history: Json.list(j, 'history', HistoryEntry.fromJson),
      requireContactVerification:
          wf != null && Json.boolean(wf, 'requireContactVerification'),
      identityVerificationEnabled:
          wf != null && Json.boolean(wf, 'identityVerificationEnabled'),
      canDecide: Json.boolean(j, 'canDecide'),
    );
  }

  /// Registration record id.
  final String id;

  /// Registration ID.
  final String regNo;

  /// Review status.
  final String status;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String? type;

  /// `APP` or `ADMIN`.
  final String? channel;

  /// Submitted at.
  final DateTime? submittedAt;

  /// Last change.
  final DateTime? updatedAt;

  /// Approved or rejected at.
  final DateTime? decidedAt;

  /// Why it was sent back.
  final String? correctionReason;

  /// Why it was rejected.
  final String? rejectionReason;

  /// Reviewer warnings.
  final List<RegWarning> warnings;

  /// `MEMBER_ACCOUNT` or `ADMIN`.
  final String? submittedByKind;

  /// Name of the submitter.
  final String? submittedByName;

  /// Account mobile of the submitter (member accounts only).
  final String? submittedByMobile;

  /// The applicant.
  final MemberDto member;

  /// Family ID.
  final String? familyCode;

  /// When the family was created.
  final DateTime? familyCreatedAt;

  /// Everyone in the family.
  final List<FamilyMemberSummary> familyMembers;

  /// Review history, newest first.
  final List<HistoryEntry> history;

  /// Workflow: the mobile must be verified before review.
  final bool requireContactVerification;

  /// Workflow: identity verification is part of approval.
  final bool identityVerificationEnabled;

  /// False when the signed-in officer entered the record.
  final bool canDecide;
}

/// One row of `GET /admin/families`.
class FamilyRow {
  /// Creates a row.
  const FamilyRow({
    required this.familyCode,
    this.headName,
    this.headMobile,
    this.district,
    this.taluk,
    this.village,
    this.memberCount = 0,
    this.activeCount = 0,
    this.createdAt,
  });

  /// Parses the API row.
  factory FamilyRow.fromJson(Map<String, dynamic> j) => FamilyRow(
    familyCode: Json.string(j, 'familyCode'),
    headName: Json.stringOrNull(j, 'headName'),
    headMobile: Json.stringOrNull(j, 'headMobile'),
    district: Json.stringOrNull(j, 'district'),
    taluk: Json.stringOrNull(j, 'taluk'),
    village: Json.stringOrNull(j, 'village'),
    memberCount: Json.integer(j, 'memberCount'),
    activeCount: Json.integer(j, 'activeCount'),
    createdAt: Json.date(j, 'createdAt'),
  );

  /// Family ID.
  final String familyCode;

  /// Head of the family.
  final String? headName;

  /// Head's mobile (may be masked).
  final String? headMobile;

  /// District name.
  final String? district;

  /// Taluk name.
  final String? taluk;

  /// Village name.
  final String? village;

  /// Members, rejected ones excluded.
  final int memberCount;

  /// Approved members.
  final int activeCount;

  /// When the family was registered.
  final DateTime? createdAt;

  /// "Bilikere, Hunsur, Mysuru".
  String? get place => _join(<String?>[village, taluk, district]);
}

/// A member-app account linked to a family.
class FamilyAccount {
  /// Creates an account link.
  const FamilyAccount({required this.name, this.mobile, this.role});

  /// Parses the API object.
  factory FamilyAccount.fromJson(Map<String, dynamic> j) => FamilyAccount(
    name: Json.string(j, 'name'),
    mobile: Json.stringOrNull(j, 'mobile'),
    role: Json.stringOrNull(j, 'role'),
  );

  /// Account holder name.
  final String name;

  /// Account mobile.
  final String? mobile;

  /// `OWNER` or `MANAGER`.
  final String? role;
}

/// `GET /admin/families/:code`.
class FamilyDetail {
  /// Creates the detail.
  const FamilyDetail({
    required this.familyCode,
    required this.location,
    this.createdAt,
    this.accounts = const <FamilyAccount>[],
    this.members = const <MemberDto>[],
  });

  /// Parses the API response.
  factory FamilyDetail.fromJson(Map<String, dynamic> j) => FamilyDetail(
    familyCode: Json.string(j, 'familyCode'),
    location: RegLocation.fromJson(Json.map(j, 'location')),
    createdAt: Json.date(j, 'createdAt'),
    accounts: Json.list(j, 'accounts', FamilyAccount.fromJson),
    members: Json.list(j, 'members', MemberDto.fromJson),
  );

  /// Family ID.
  final String familyCode;

  /// Address.
  final RegLocation location;

  /// When the family was registered.
  final DateTime? createdAt;

  /// Linked member-app accounts.
  final List<FamilyAccount> accounts;

  /// Members by member number, rejected ones included.
  final List<MemberDto> members;

  /// The head of the family, when present.
  MemberDto? get head {
    for (final MemberDto m in members) {
      if (m.isHead) return m;
    }
    return null;
  }

  /// Number of members whose registration has [status].
  int countWithStatus(String status) =>
      members.where((MemberDto m) => m.registrationStatus == status).length;
}

/// One row of `GET /admin/drafts`.
class DraftRow {
  /// Creates a row.
  const DraftRow({
    required this.id,
    this.mode,
    this.familyCode,
    this.step,
    this.memberName,
    this.accountName,
    this.accountMobile,
    this.createdAt,
    this.updatedAt,
    this.stale = false,
  });

  /// Parses the API row.
  factory DraftRow.fromJson(Map<String, dynamic> j) => DraftRow(
    id: Json.string(j, 'id'),
    mode: Json.stringOrNull(j, 'mode'),
    familyCode: Json.stringOrNull(j, 'familyCode'),
    step: Json.intOrNull(j, 'step'),
    memberName: Json.stringOrNull(j, 'memberName'),
    accountName: Json.stringOrNull(j, 'accountName'),
    accountMobile: Json.stringOrNull(j, 'accountMobile'),
    createdAt: Json.date(j, 'createdAt'),
    updatedAt: Json.date(j, 'updatedAt'),
    stale: Json.boolean(j, 'stale'),
  );

  /// Draft id.
  final String id;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String? mode;

  /// Family the member would join.
  final String? familyCode;

  /// Wizard step reached in the app.
  final int? step;

  /// Applicant name typed so far.
  final String? memberName;

  /// Member-app account that owns the draft.
  final String? accountName;

  /// That account's mobile.
  final String? accountMobile;

  /// Started.
  final DateTime? createdAt;

  /// Last edited.
  final DateTime? updatedAt;

  /// Not touched for the configured number of days.
  final bool stale;
}

/// A registration form field, as configured under Master configuration.
class FieldSetting {
  /// Creates a setting.
  const FieldSetting({
    required this.key,
    required this.label,
    this.visible = true,
    this.required = false,
    this.helpText,
  });

  /// Parses a field of `/public/registration-config` (`key`) or
  /// `/admin/masters/fields` (`fieldKey`).
  factory FieldSetting.fromJson(Map<String, dynamic> j) {
    final bool locked = Json.boolean(j, 'locked');
    final bool visible = Json.boolean(j, 'visible', true) || locked;
    return FieldSetting(
      key: Json.stringOrNull(j, 'key') ?? Json.string(j, 'fieldKey'),
      label: Json.string(j, 'label'),
      visible: visible,
      required: locked || (visible && Json.boolean(j, 'required')),
      helpText: Json.stringOrNull(j, 'helpText'),
    );
  }

  /// Request body key (`fullName`, `genderId`, …).
  final String key;

  /// Label chosen by the organisation.
  final String label;

  /// Shown on the form.
  final bool visible;

  /// Must be filled.
  final bool required;

  /// Help text under the field.
  final String? helpText;
}

/// One choice of a dropdown list.
class OptionItem {
  /// Creates an option.
  const OptionItem({required this.id, required this.label, this.code});

  /// Parses `{id, code, label}`.
  factory OptionItem.fromJson(Map<String, dynamic> j) => OptionItem(
    id: Json.string(j, 'id'),
    label: Json.string(j, 'label'),
    code: Json.stringOrNull(j, 'code'),
  );

  /// Option id.
  final String id;

  /// Stable code (`MARRIED`), when the server sends one.
  final String? code;

  /// Text shown.
  final String label;
}

/// Everything the registration form needs to render itself
/// (`GET /public/registration-config`).
class RegistrationConfig {
  /// Creates the config.
  const RegistrationConfig({
    required this.fields,
    required this.options,
    this.maxMembersPerFamily,
    this.minimumAgeYears = 0,
  });

  /// Parses the API response.
  factory RegistrationConfig.fromJson(Map<String, dynamic> j) {
    final Map<String, FieldSetting> fields = <String, FieldSetting>{
      for (final FieldSetting f in Json.list(
        j,
        'fields',
        FieldSetting.fromJson,
      ))
        f.key: f,
    };
    final Map<String, List<OptionItem>> options = <String, List<OptionItem>>{};
    final Map<String, dynamic>? o = Json.map(j, 'options');
    if (o != null) {
      for (final String category in o.keys) {
        options[category] = Json.list(o, category, OptionItem.fromJson);
      }
    }
    final Map<String, dynamic>? wf = Json.map(j, 'workflow');
    return RegistrationConfig(
      fields: fields,
      options: options,
      maxMembersPerFamily: wf == null
          ? null
          : Json.intOrNull(wf, 'maxMembersPerFamily'),
      minimumAgeYears: wf == null ? 0 : Json.integer(wf, 'minimumAgeYears'),
    );
  }

  /// Field settings by key.
  final Map<String, FieldSetting> fields;

  /// Active options by category key (`GENDER`, `EDUCATION`, …).
  final Map<String, List<OptionItem>> options;

  /// Largest family the workflow allows.
  final int? maxMembersPerFamily;

  /// Youngest age the workflow allows.
  final int minimumAgeYears;

  /// Setting of [key]; an unknown key is visible and optional.
  FieldSetting field(String key, String fallbackLabel) =>
      fields[key] ?? FieldSetting(key: key, label: fallbackLabel);
}

/// Answer of `POST /admin/registrations`.
class CreatedRegistration {
  /// Creates the result.
  const CreatedRegistration({
    required this.registrationId,
    required this.regNo,
    this.memberCode,
    this.familyCode,
    this.warnings = const <RegWarning>[],
  });

  /// Parses the API response.
  factory CreatedRegistration.fromJson(Map<String, dynamic> j) =>
      CreatedRegistration(
        registrationId: Json.string(j, 'registrationId'),
        regNo: Json.string(j, 'regNo'),
        memberCode: Json.stringOrNull(j, 'memberCode'),
        familyCode: Json.stringOrNull(j, 'familyCode'),
        warnings: Json.list(j, 'warnings', RegWarning.fromJson),
      );

  /// Registration record id.
  final String registrationId;

  /// Registration ID.
  final String regNo;

  /// Member ID issued.
  final String? memberCode;

  /// Family ID issued or joined.
  final String? familyCode;

  /// Reviewer warnings raised by the duplicate checks.
  final List<RegWarning> warnings;
}

/// A dropdown field of a member.
class MemberOptionField {
  /// Creates the description.
  const MemberOptionField(this.idKey, this.labelKey, this.category, this.label);

  /// Request key (`genderId`).
  final String idKey;

  /// Key of the label in the MemberDto (`gender`).
  final String labelKey;

  /// Dropdown list key (`GENDER`).
  final String category;

  /// Default label, used when the field settings have none.
  final String label;
}

/// The dropdown fields of a member, in form order.
const List<MemberOptionField> memberOptionFields = <MemberOptionField>[
  MemberOptionField('genderId', 'gender', 'GENDER', 'Gender'),
  MemberOptionField(
    'relationshipId',
    'relationship',
    'RELATIONSHIP',
    'Relationship to head of family',
  ),
  MemberOptionField(
    'maritalStatusId',
    'maritalStatus',
    'MARITAL_STATUS',
    'Marital status',
  ),
  MemberOptionField('educationId', 'education', 'EDUCATION', 'Qualification'),
  MemberOptionField('occupationId', 'occupation', 'OCCUPATION', 'Job'),
  MemberOptionField(
    'casteCategoryId',
    'casteCategory',
    'CASTE_CATEGORY',
    'Caste',
  ),
  MemberOptionField('gotraId', 'gotra', 'GOTRA', 'Gotra'),
  MemberOptionField(
    'landHoldingId',
    'landHolding',
    'LAND_HOLDING',
    'Land holding',
  ),
  MemberOptionField(
    'propertyOwnershipId',
    'propertyOwnership',
    'PROPERTY_OWNERSHIP',
    'Property ownership',
  ),
];

/// Native place inputs, from district down to village.
const List<String> nativePlaceKeys = <String>[
  'nativeDistrictId',
  'nativeTalukId',
  'nativeGramPanchayatId',
  'nativeVillageId',
];

/// Yes/No member inputs.
const List<String> memberYesNoKeys = <String>[
  'agricultureLand',
  'ownSite',
  'ownBuilding',
];

/// Default labels of the member inputs that are not dropdowns, used when
/// the field settings have none and in the change history.
const Map<String, String> memberFieldLabels = <String, String>{
  'fullName': 'Full name',
  'dateOfBirth': 'Date of birth',
  'fatherOrGuardianName': 'Father / husband name',
  'mobile': 'Mobile number',
  'email': 'Email address',
  'aadhaar': 'Aadhaar number',
  'aadhaarLast4': 'Aadhaar number',
  'nativeDistrictId': 'Native district',
  'nativeTalukId': 'Native taluk',
  'nativeGramPanchayatId': 'Native gram panchayat',
  'nativeVillageId': 'Native village',
  'gotraBedagu': 'Gotra / Bedagu',
  'dateOfMarriage': 'Date of marriage',
  'agricultureLand': 'Agriculture land',
  'ownSite': 'Own site',
  'ownBuilding': 'Own building',
  'rdNumber': 'RD No.',
  'postalAddress': 'Postal address',
  'remarks': 'Remarks',
};

/// The option field with [idKey], or null.
MemberOptionField? memberOptionField(String idKey) {
  for (final MemberOptionField f in memberOptionFields) {
    if (f.idKey == idKey) return f;
  }
  return null;
}
