import 'package:dmst_core/dmst_core.dart';

/// The queues `GET /admin/approvals` defines, in working order.
enum ApprovalQueue {
  /// Submitted, mobile verified (when required): ready for review.
  pending('pending', 'Ready for review'),

  /// Submitted or verified, but the mobile number is not verified yet.
  contact('contact', 'Mobile not verified'),

  /// Sent back to the family for correction.
  correction('correction', 'Corrections'),

  /// Verified, waiting for the final decision.
  verified('verified', 'Awaiting approval'),

  /// Approved registrations.
  approved('approved', 'Approved'),

  /// Rejected registrations.
  rejected('rejected', 'Rejected');

  const ApprovalQueue(this.key, this.label);

  /// Value of the `queue` query parameter.
  final String key;

  /// Tab label.
  final String label;

  /// Queue for a `?queue=` value; unknown or missing values open the first.
  static ApprovalQueue parse(String? value) {
    if (value == 'review') return ApprovalQueue.pending;
    for (final ApprovalQueue q in ApprovalQueue.values) {
      if (q.key == value) return q;
    }
    return ApprovalQueue.pending;
  }

  /// What the empty queue says.
  String get emptyTitle => switch (this) {
    ApprovalQueue.pending => 'No registrations are waiting for review',
    ApprovalQueue.contact => 'Every mobile number is verified',
    ApprovalQueue.correction => 'No corrections are outstanding',
    ApprovalQueue.verified => 'No registrations are awaiting approval',
    ApprovalQueue.approved => 'No registrations have been approved yet',
    ApprovalQueue.rejected => 'No registrations have been rejected',
  };

  /// What appears in the queue.
  String get emptyMessage => switch (this) {
    ApprovalQueue.pending =>
      'Submitted registrations with a verified mobile number appear here.',
    ApprovalQueue.contact =>
      'Registrations whose mobile number still has to be verified appear here.',
    ApprovalQueue.correction =>
      'Registrations sent back to the family appear here until they are resubmitted.',
    ApprovalQueue.verified =>
      'Registrations an officer has verified appear here for the final decision.',
    ApprovalQueue.approved => 'Approved registrations appear here.',
    ApprovalQueue.rejected => 'Rejected registrations appear here.',
  };

  /// True for queues of work that is still open.
  bool get isOpen =>
      this != ApprovalQueue.approved && this != ApprovalQueue.rejected;
}

/// `GET /admin/approvals/counts`.
class ApprovalCounts {
  /// Creates the counts.
  const ApprovalCounts(this._counts);

  /// Parses the API object `{pending, contact, …}`.
  factory ApprovalCounts.fromJson(Map<String, dynamic> j) =>
      ApprovalCounts(<String, int>{
        for (final ApprovalQueue q in ApprovalQueue.values)
          q.key: Json.integer(j, q.key),
      });

  final Map<String, int> _counts;

  /// Registrations in [queue].
  int of(ApprovalQueue queue) => _counts[queue.key] ?? 0;
}

/// One row of an approval queue (same shape as `GET /admin/registrations`).
class ApprovalRow {
  /// Creates a row.
  const ApprovalRow({
    required this.id,
    required this.regNo,
    required this.memberName,
    required this.status,
    required this.type,
    required this.channel,
    required this.contactVerification,
    required this.identityVerification,
    this.familyCode,
    this.memberCode,
    this.isHead = false,
    this.mobile,
    this.district,
    this.taluk,
    this.village,
    this.submittedAt,
    this.updatedAt,
    this.warningCount = 0,
  });

  /// Parses the API row.
  factory ApprovalRow.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> loc =
        Json.map(j, 'location') ?? const <String, dynamic>{};
    return ApprovalRow(
      id: Json.string(j, 'id'),
      regNo: Json.string(j, 'regNo'),
      familyCode: Json.stringOrNull(j, 'familyCode'),
      memberCode: Json.stringOrNull(j, 'memberCode'),
      memberName: Json.string(j, 'memberName'),
      isHead: Json.boolean(j, 'isHead'),
      mobile: Json.stringOrNull(j, 'mobile'),
      district: Json.stringOrNull(loc, 'district'),
      taluk: Json.stringOrNull(loc, 'taluk'),
      village: Json.stringOrNull(loc, 'village'),
      submittedAt: Json.date(j, 'submittedAt'),
      updatedAt: Json.date(j, 'updatedAt'),
      status: Json.string(j, 'status'),
      type: Json.string(j, 'type'),
      channel: Json.string(j, 'channel'),
      contactVerification: Json.string(j, 'contactVerification'),
      identityVerification: Json.string(j, 'identityVerification'),
      warningCount: Json.integer(j, 'warningCount'),
    );
  }

  /// Registration id (opaque).
  final String id;

  /// Registration ID shown to people, e.g. `REG-2026-000031`.
  final String regNo;

  /// Family ID.
  final String? familyCode;

  /// Member ID.
  final String? memberCode;

  /// Applicant name.
  final String memberName;

  /// True when the applicant is the head of the family.
  final bool isHead;

  /// Mobile number (masked without `registrations.viewContact`).
  final String? mobile;

  /// District name.
  final String? district;

  /// Taluk name.
  final String? taluk;

  /// Village name.
  final String? village;

  /// When it was submitted.
  final DateTime? submittedAt;

  /// When it last changed.
  final DateTime? updatedAt;

  /// Registration status.
  final String status;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String type;

  /// `APP` or `ADMIN`.
  final String channel;

  /// `UNVERIFIED` or `VERIFIED`.
  final String contactVerification;

  /// `NOT_REQUIRED`, `PENDING`, `VERIFIED` or `FAILED`.
  final String identityVerification;

  /// Number of reviewer warnings.
  final int warningCount;

  /// "Taluk, District".
  String get place => <String?>[taluk, district].whereType<String>().join(', ');
}

/// How long something has waited since [since]: "3 days", "5 hr", "12 min".
String waitingFor(DateTime? since, {DateTime? now}) {
  if (since == null) return '—';
  final Duration d = (now ?? DateTime.now()).toUtc().difference(since.toUtc());
  if (d.isNegative || d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} hr';
  if (d.inDays == 1) return '1 day';
  return '${d.inDays} days';
}

/// A reviewer warning on a registration.
class ReviewWarning {
  /// Creates a warning.
  const ReviewWarning({
    required this.code,
    required this.message,
    this.refs = const <String>[],
  });

  /// Parses the API object.
  factory ReviewWarning.fromJson(Map<String, dynamic> j) => ReviewWarning(
    code: Json.string(j, 'code'),
    message: Json.string(j, 'message'),
    refs: Json.strings(j, 'refs'),
  );

  /// `POSSIBLE_DUPLICATE`, `MOBILE_IN_OTHER_FAMILY`, …
  final String code;

  /// Sentence written for the reviewer.
  final String message;

  /// Member IDs the warning refers to.
  final List<String> refs;

  /// Short title for the warning.
  String get title => switch (code) {
    'POSSIBLE_DUPLICATE' => 'Possible duplicate',
    'MOBILE_IN_OTHER_FAMILY' => 'Mobile number used in another family',
    'SHARED_MOBILE_HIGH_USE' => 'Mobile number shared by many members',
    'FAMILY_LINK_UNVERIFIED' => 'Submitted by an account outside the family',
    _ => enumLabel(code),
  };
}

/// The member a registration is for (the API's member object).
class ReviewMember {
  /// Creates the member.
  const ReviewMember({
    required this.id,
    required this.fullName,
    required this.contactVerification,
    required this.identityVerification,
    this.memberCode,
    this.familyCode,
    this.isHead = false,
    this.gender,
    this.dateOfBirth,
    this.relationship,
    this.fatherOrGuardianName,
    this.maritalStatus,
    this.education,
    this.occupation,
    this.casteCategory,
    this.gotra,
    this.landHolding,
    this.propertyOwnership,
    this.mobile,
    this.email,
    this.aadhaar,
    this.lifecycle,
    this.district,
    this.taluk,
    this.gramPanchayat,
    this.village,
    this.addressLine,
    this.pincode,
    this.serialNo,
    this.age,
    this.nativeDistrict,
    this.nativeTaluk,
    this.nativeGramPanchayat,
    this.nativeVillage,
    this.gotraBedagu,
    this.dateOfMarriage,
    this.agricultureLand,
    this.ownSite,
    this.ownBuilding,
    this.rdNumber,
    this.postalAddress,
    this.remarks,
  });

  /// Parses the API object. The keys of the 22-field member (`serialNo`,
  /// `nativePlace`, …) are optional, so an older server still parses.
  factory ReviewMember.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> loc =
        Json.map(j, 'location') ?? const <String, dynamic>{};
    final Map<String, dynamic> native =
        Json.map(j, 'nativePlace') ?? const <String, dynamic>{};
    bool? flag(String key) {
      final Object? v = j[key];
      if (v is bool) return v;
      if (v == 'true') return true;
      if (v == 'false') return false;
      return null;
    }

    return ReviewMember(
      serialNo: Json.intOrNull(j, 'serialNo'),
      age: Json.intOrNull(j, 'age'),
      nativeDistrict: Json.stringOrNull(native, 'district'),
      nativeTaluk: Json.stringOrNull(native, 'taluk'),
      nativeGramPanchayat: Json.stringOrNull(native, 'gramPanchayat'),
      nativeVillage: Json.stringOrNull(native, 'village'),
      gotraBedagu: Json.stringOrNull(j, 'gotraBedagu'),
      dateOfMarriage: Json.stringOrNull(j, 'dateOfMarriage'),
      agricultureLand: flag('agricultureLand'),
      ownSite: flag('ownSite'),
      ownBuilding: flag('ownBuilding'),
      rdNumber: Json.stringOrNull(j, 'rdNumber'),
      postalAddress: Json.stringOrNull(j, 'postalAddress'),
      remarks: Json.stringOrNull(j, 'remarks'),
      id: Json.string(j, 'id'),
      memberCode: Json.stringOrNull(j, 'memberCode'),
      familyCode: Json.stringOrNull(j, 'familyCode'),
      isHead: Json.boolean(j, 'isHead'),
      fullName: Json.string(j, 'fullName'),
      gender: Json.stringOrNull(j, 'gender'),
      dateOfBirth: Json.stringOrNull(j, 'dateOfBirth'),
      relationship: Json.stringOrNull(j, 'relationship'),
      fatherOrGuardianName: Json.stringOrNull(j, 'fatherOrGuardianName'),
      maritalStatus: Json.stringOrNull(j, 'maritalStatus'),
      education: Json.stringOrNull(j, 'education'),
      occupation: Json.stringOrNull(j, 'occupation'),
      casteCategory: Json.stringOrNull(j, 'casteCategory'),
      gotra: Json.stringOrNull(j, 'gotra'),
      landHolding: Json.stringOrNull(j, 'landHolding'),
      propertyOwnership: Json.stringOrNull(j, 'propertyOwnership'),
      mobile: Json.stringOrNull(j, 'mobile'),
      email: Json.stringOrNull(j, 'email'),
      aadhaar: Json.stringOrNull(j, 'aadhaar'),
      lifecycle: Json.stringOrNull(j, 'lifecycle'),
      contactVerification: Json.string(j, 'contactVerification', 'UNVERIFIED'),
      identityVerification: Json.string(
        j,
        'identityVerification',
        'NOT_REQUIRED',
      ),
      district: Json.stringOrNull(loc, 'district'),
      taluk: Json.stringOrNull(loc, 'taluk'),
      gramPanchayat: Json.stringOrNull(loc, 'gramPanchayat'),
      village: Json.stringOrNull(loc, 'village'),
      addressLine: Json.stringOrNull(loc, 'addressLine'),
      pincode: Json.stringOrNull(loc, 'pincode'),
    );
  }

  /// Member id (opaque).
  final String id;

  /// Member ID.
  final String? memberCode;

  /// Family ID.
  final String? familyCode;

  /// True for the head of the family.
  final bool isHead;

  /// Full name.
  final String fullName;

  /// Gender label.
  final String? gender;

  /// Date of birth, `YYYY-MM-DD`.
  final String? dateOfBirth;

  /// Relationship to the head of the family.
  final String? relationship;

  /// Father's or guardian's name.
  final String? fatherOrGuardianName;

  /// Marital status label.
  final String? maritalStatus;

  /// Education label.
  final String? education;

  /// Occupation label.
  final String? occupation;

  /// Caste category label.
  final String? casteCategory;

  /// Gotra label.
  final String? gotra;

  /// Land holding label.
  final String? landHolding;

  /// Property ownership label.
  final String? propertyOwnership;

  /// Mobile number (masked without `registrations.viewContact`).
  final String? mobile;

  /// Email (masked without `registrations.viewContact`).
  final String? email;

  /// Masked Aadhaar, `XXXX XXXX 7857`.
  final String? aadhaar;

  /// `PENDING`, `ACTIVE`, `REJECTED` or `INACTIVE`.
  final String? lifecycle;

  /// `UNVERIFIED` or `VERIFIED`.
  final String contactVerification;

  /// `NOT_REQUIRED`, `PENDING`, `VERIFIED` or `FAILED`.
  final String identityVerification;

  /// District name.
  final String? district;

  /// Taluk name.
  final String? taluk;

  /// Gram panchayat name.
  final String? gramPanchayat;

  /// Village name.
  final String? village;

  /// Address line.
  final String? addressLine;

  /// PIN code.
  final String? pincode;

  /// Serial number (Sl No).
  final int? serialNo;

  /// Age in years from the server.
  final int? age;

  /// Native district name.
  final String? nativeDistrict;

  /// Native taluk name.
  final String? nativeTaluk;

  /// Native gram panchayat name.
  final String? nativeGramPanchayat;

  /// Native village name.
  final String? nativeVillage;

  /// Gotra / Bedagu, free text.
  final String? gotraBedagu;

  /// Date of marriage, `YYYY-MM-DD`.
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

  /// Gotra / Bedagu, or the old dropdown choice on earlier records.
  String? get gotraText => gotraBedagu ?? gotra;

  /// Agriculture land as Yes/No, or the old land holding answer.
  String? get agricultureLandText => _yesNo(agricultureLand) ?? landHolding;

  /// Own site as Yes/No.
  String? get ownSiteText => _yesNo(ownSite);

  /// Own building as Yes/No.
  String? get ownBuildingText => _yesNo(ownBuilding);

  /// The old property ownership answer, for records without the Y/N
  /// questions.
  String? get oldPropertyOwnership =>
      ownSite == null && ownBuilding == null ? propertyOwnership : null;

  static String? _yesNo(bool? v) => v == null ? null : (v ? 'Yes' : 'No');

  /// True once the mobile number is confirmed by a code.
  bool get contactVerified => contactVerification == 'VERIFIED';

  /// True once an officer recorded the identity as verified.
  bool get identityVerified => identityVerification == 'VERIFIED';

  /// "12 Dec 1980 (46 years)".
  String get dateOfBirthLabel {
    final int? years = age ?? DmstFormat.age(dateOfBirth);
    if (dateOfBirth == null) return years == null ? '—' : '$years years';
    final String d = DmstFormat.date(dateOfBirth);
    return years == null ? d : '$d ($years years)';
  }
}

/// A member of the applicant's family, as listed in the registration detail.
class FamilyMemberRef {
  /// Creates the reference.
  const FamilyMemberRef({
    required this.fullName,
    this.memberCode,
    this.isHead = false,
    this.relationship,
    this.lifecycle,
    this.registrationId,
    this.registrationStatus,
  });

  /// Parses the API object.
  factory FamilyMemberRef.fromJson(Map<String, dynamic> j) => FamilyMemberRef(
    memberCode: Json.stringOrNull(j, 'memberCode'),
    fullName: Json.string(j, 'fullName'),
    isHead: Json.boolean(j, 'isHead'),
    relationship: Json.stringOrNull(j, 'relationship'),
    lifecycle: Json.stringOrNull(j, 'lifecycle'),
    registrationId: Json.stringOrNull(j, 'registrationId'),
    registrationStatus: Json.stringOrNull(j, 'registrationStatus'),
  );

  /// Member ID.
  final String? memberCode;

  /// Full name.
  final String fullName;

  /// True for the head of the family.
  final bool isHead;

  /// Relationship to the head.
  final String? relationship;

  /// Member lifecycle.
  final String? lifecycle;

  /// Id of the member's registration.
  final String? registrationId;

  /// Status of the member's registration.
  final String? registrationStatus;
}

/// One change inside an `EDITED` or `RESUBMITTED` history entry.
class FieldChange {
  /// Creates the change.
  const FieldChange({required this.field, this.from, this.to});

  /// Field key, e.g. `fullName`.
  final String field;

  /// Earlier value.
  final String? from;

  /// New value.
  final String? to;

  /// Field name in words. Dropdown changes carry option ids (`genderId`),
  /// so the label drops the suffix.
  String get label {
    final String? known = _labels[field];
    if (known != null) return known;
    final String f = field.endsWith('Id') && field.length > 2
        ? field.substring(0, field.length - 2)
        : field;
    return switch (f) {
      'aadhaarLast4' => 'Aadhaar',
      _ => enumLabel(f),
    };
  }

  static const Map<String, String> _labels = <String, String>{
    'fatherOrGuardianName': 'Father / husband name',
    'casteCategoryId': 'Caste',
    'educationId': 'Qualification',
    'occupationId': 'Job',
    'maritalStatusId': 'Marital status',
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

  /// True when the values are option ids, which mean nothing to an officer.
  bool get opaque => field.endsWith('Id');

  /// [from] in words.
  String? get fromText => _text(from);

  /// [to] in words.
  String? get toText => _text(to);

  String? _text(String? v) {
    if (v == null) return null;
    if (field == 'agricultureLand' ||
        field == 'ownSite' ||
        field == 'ownBuilding') {
      return switch (v) {
        'true' => 'Yes',
        'false' => 'No',
        _ => v,
      };
    }
    if (field == 'dateOfMarriage' || field == 'dateOfBirth') {
      return DmstFormat.date(v);
    }
    return v;
  }
}

/// One review action in the history of a registration.
class HistoryEntry {
  /// Creates an entry.
  const HistoryEntry({
    required this.id,
    required this.action,
    required this.by,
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
    final Object? raw = j['changes'];
    if (raw is Map) {
      raw.forEach((dynamic k, dynamic v) {
        String? text(Object? x) => (x == null || '$x'.isEmpty) ? null : '$x';
        changes.add(
          v is Map
              ? FieldChange(
                  field: '$k',
                  from: text(v['from']),
                  to: text(v['to']),
                )
              : FieldChange(field: '$k', to: text(v)),
        );
      });
    }
    return HistoryEntry(
      id: Json.string(j, 'id'),
      action: Json.string(j, 'action'),
      by: Json.string(j, 'by', 'System'),
      at: Json.date(j, 'at'),
      reason: Json.stringOrNull(j, 'reason'),
      internal: Json.boolean(j, 'internal'),
      fromStatus: Json.stringOrNull(j, 'fromStatus'),
      toStatus: Json.stringOrNull(j, 'toStatus'),
      changes: changes,
    );
  }

  /// Entry id.
  final String id;

  /// `SUBMITTED`, `VERIFIED`, `NOTE`, …
  final String action;

  /// Who did it.
  final String by;

  /// When.
  final DateTime? at;

  /// Reason or note text.
  final String? reason;

  /// True for internal notes, never shown to members.
  final bool internal;

  /// Status before.
  final String? fromStatus;

  /// Status after.
  final String? toStatus;

  /// Field changes on an edit or a resubmission.
  final List<FieldChange> changes;

  /// True for an internal note.
  bool get isNote => action == 'NOTE';

  /// What happened, in words.
  String get title => switch (action) {
    'SUBMITTED' => 'Submitted',
    'RESUBMITTED' => 'Resubmitted after correction',
    'EDITED' => 'Details edited',
    'CONTACT_VERIFIED' => 'Mobile number verified',
    'IDENTITY_UPDATED' => 'Identity verification recorded',
    'VERIFIED' => 'Verified',
    'APPROVED' => 'Approved',
    'REJECTED' => 'Rejected',
    'CORRECTION_REQUESTED' => 'Correction requested',
    'NOTE' => 'Internal note',
    _ => enumLabel(action),
  };
}

/// Registration detail, as `GET /admin/approvals/:id` returns it.
class ReviewRecord {
  /// Creates the record.
  const ReviewRecord({
    required this.id,
    required this.regNo,
    required this.status,
    required this.type,
    required this.channel,
    required this.member,
    this.submittedAt,
    this.updatedAt,
    this.decidedAt,
    this.correctionReason,
    this.rejectionReason,
    this.warnings = const <ReviewWarning>[],
    this.submittedByKind,
    this.submittedByName,
    this.submittedByMobile,
    this.familyCode,
    this.familyCreatedAt,
    this.familyMembers = const <FamilyMemberRef>[],
    this.history = const <HistoryEntry>[],
    this.requireContactVerification = false,
    this.identityVerificationEnabled = false,
    this.canDecide = true,
  });

  /// Parses the API object.
  factory ReviewRecord.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> by =
        Json.map(j, 'submittedBy') ?? const <String, dynamic>{};
    final Map<String, dynamic> family =
        Json.map(j, 'family') ?? const <String, dynamic>{};
    final Map<String, dynamic> workflow =
        Json.map(j, 'workflow') ?? const <String, dynamic>{};
    return ReviewRecord(
      id: Json.string(j, 'id'),
      regNo: Json.string(j, 'regNo'),
      status: Json.string(j, 'status'),
      type: Json.string(j, 'type'),
      channel: Json.string(j, 'channel'),
      submittedAt: Json.date(j, 'submittedAt'),
      updatedAt: Json.date(j, 'updatedAt'),
      decidedAt: Json.date(j, 'decidedAt'),
      correctionReason: Json.stringOrNull(j, 'correctionReason'),
      rejectionReason: Json.stringOrNull(j, 'rejectionReason'),
      warnings: Json.list(j, 'warnings', ReviewWarning.fromJson),
      submittedByKind: Json.stringOrNull(by, 'kind'),
      submittedByName: Json.stringOrNull(by, 'name'),
      submittedByMobile: Json.stringOrNull(by, 'mobile'),
      member: ReviewMember.fromJson(
        Json.map(j, 'member') ?? const <String, dynamic>{},
      ),
      familyCode: Json.stringOrNull(family, 'familyCode'),
      familyCreatedAt: Json.date(family, 'createdAt'),
      familyMembers: Json.list(family, 'members', FamilyMemberRef.fromJson),
      history: Json.list(j, 'history', HistoryEntry.fromJson),
      requireContactVerification: Json.boolean(
        workflow,
        'requireContactVerification',
      ),
      identityVerificationEnabled: Json.boolean(
        workflow,
        'identityVerificationEnabled',
      ),
      canDecide: Json.boolean(j, 'canDecide', true),
    );
  }

  /// Registration id (opaque).
  final String id;

  /// Registration ID shown to people.
  final String regNo;

  /// `SUBMITTED`, `VERIFIED`, `CORRECTION_REQUESTED`, `APPROVED`, `REJECTED`.
  final String status;

  /// `NEW_FAMILY` or `EXISTING_FAMILY`.
  final String type;

  /// `APP` (member account) or `ADMIN` (officer-entered).
  final String channel;

  /// When it was submitted.
  final DateTime? submittedAt;

  /// When it last changed.
  final DateTime? updatedAt;

  /// When it was approved or rejected.
  final DateTime? decidedAt;

  /// Why it was sent back, while `CORRECTION_REQUESTED`.
  final String? correctionReason;

  /// Why it was rejected.
  final String? rejectionReason;

  /// Reviewer warnings (possible duplicates and similar).
  final List<ReviewWarning> warnings;

  /// `MEMBER_ACCOUNT` or `ADMIN`.
  final String? submittedByKind;

  /// Name of who submitted it.
  final String? submittedByName;

  /// Mobile of the submitting member account.
  final String? submittedByMobile;

  /// The applicant.
  final ReviewMember member;

  /// Family ID.
  final String? familyCode;

  /// When the family was created.
  final DateTime? familyCreatedAt;

  /// Members of the family, the applicant included.
  final List<FamilyMemberRef> familyMembers;

  /// Review history, newest first.
  final List<HistoryEntry> history;

  /// Workflow: verify and approve need a verified mobile number.
  final bool requireContactVerification;

  /// Workflow: approve needs the identity recorded as verified.
  final bool identityVerificationEnabled;

  /// False when the signed-in officer entered this registration.
  final bool canDecide;

  /// True when it came from the member app.
  bool get fromApp => channel == 'APP';

  /// True once approved or rejected.
  bool get isFinal => status == 'APPROVED' || status == 'REJECTED';

  /// "REG-2026-000031 for Meghana Rao".
  String get named => '$regNo for ${member.fullName}';

  /// Internal notes, newest first.
  List<HistoryEntry> get notes =>
      history.where((HistoryEntry h) => h.isNote).toList(growable: false);

  /// The queue this registration sits in now.
  ApprovalQueue get queue {
    switch (status) {
      case 'APPROVED':
        return ApprovalQueue.approved;
      case 'REJECTED':
        return ApprovalQueue.rejected;
      case 'CORRECTION_REQUESTED':
        return ApprovalQueue.correction;
    }
    if (requireContactVerification && !member.contactVerified) {
      return ApprovalQueue.contact;
    }
    return status == 'VERIFIED'
        ? ApprovalQueue.verified
        : ApprovalQueue.pending;
  }
}
