import 'package:flutter/foundation.dart';

import 'registration_models.dart';

/// Whether the person joins a new family or one that already has a Family ID.
enum FamilyMode {
  /// Starts a new family; this person becomes its head.
  newFamily('NEW_FAMILY'),

  /// Joins an existing family by Family ID.
  existingFamily('EXISTING_FAMILY');

  const FamilyMode(this.code);

  /// Server value.
  final String code;

  /// Parses the server value.
  static FamilyMode parse(String? s) =>
      s == 'EXISTING_FAMILY' ? existingFamily : newFamily;
}

/// A chosen place: id for the server, name for the screen.
@immutable
class PlaceRef {
  /// Creates a reference.
  const PlaceRef(this.id, this.name);

  /// From a loaded place.
  factory PlaceRef.of(Place p) => PlaceRef(p.id, p.name);

  /// Reads `{id, name}`.
  static PlaceRef? fromJson(Object? j) {
    if (j is! Map || j['id'] == null) return null;
    return PlaceRef('${j['id']}', '${j['name'] ?? ''}');
  }

  /// Server id.
  final String id;

  /// Display name.
  final String name;

  /// `{id, name}`.
  Map<String, String> toJson() => <String, String>{'id': id, 'name': name};

  @override
  bool operator ==(Object other) => other is PlaceRef && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// District → taluk → gram panchayat → village.
class PlaceChain {
  /// District.
  PlaceRef? district;

  /// Taluk.
  PlaceRef? taluk;

  /// Gram panchayat.
  PlaceRef? gramPanchayat;

  /// Village name, typed by the person (not picked from a list).
  String villageName = '';

  /// Copies [other].
  void copyFrom(PlaceChain other) {
    district = other.district;
    taluk = other.taluk;
    gramPanchayat = other.gramPanchayat;
    villageName = other.villageName;
  }

  /// Whether nothing is chosen.
  bool get isEmpty => district == null;

  /// "Village, GP, Taluk, District".
  String describe() => <String?>[
    villageName.trim(),
    gramPanchayat?.name,
    taluk?.name,
    district?.name,
  ].whereType<String>().where((String s) => s.isNotEmpty).join(', ');

  /// For drafts.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'district': district?.toJson(),
    'taluk': taluk?.toJson(),
    'gramPanchayat': gramPanchayat?.toJson(),
    'villageName': villageName,
  };

  /// From a draft.
  void readJson(Object? j) {
    if (j is! Map) return;
    district = PlaceRef.fromJson(j['district']);
    taluk = PlaceRef.fromJson(j['taluk']);
    gramPanchayat = PlaceRef.fromJson(j['gramPanchayat']);
    // Drafts saved before the village was typed kept a picked {id, name}.
    villageName =
        '${j['villageName'] ?? PlaceRef.fromJson(j['village'])?.name ?? ''}';
  }
}

/// Everything the member enters in the registration wizard.
///
/// Field names follow the server's so drafts, submission and server errors
/// all use one vocabulary.
class RegistrationForm extends ChangeNotifier {
  /// This registration is for the account holder.
  bool isSelf = true;

  /// New or existing family.
  FamilyMode mode = FamilyMode.newFamily;

  /// Family ID when joining an existing family.
  String familyCode = '';

  /// Found family (not saved; looked up again when needed).
  FamilyPreview? family;

  /// 2. Name.
  String fullName = '';

  /// 3. Father / husband name.
  String fatherOrGuardianName = '';

  /// 6. Gender option id.
  String? genderId;

  /// 11. Date of birth.
  DateTime? dateOfBirth;

  /// 4. Phone.
  String mobile = '';

  /// Email.
  String email = '';

  /// 5. Aadhaar (never saved in drafts).
  String aadhaar = '';

  /// 21. Postal address.
  String postalAddress = '';

  /// PIN code of the present address.
  String pincode = '';

  /// 7. Caste option id.
  String? casteCategoryId;

  /// 12. Gotra / Bedagu.
  String gotraBedagu = '';

  /// 20. RD No.
  String rdNumber = '';

  /// 8. Native place.
  final PlaceChain native = PlaceChain();

  /// 9. Present residential place (the family's location).
  final PlaceChain present = PlaceChain();

  /// Relationship to the head, when joining an existing family.
  String? relationshipId;

  /// 13. Qualification option id.
  String? educationId;

  /// 14. Job option id.
  String? occupationId;

  /// Future aspiration for school-going members; stored in Member.extra.
  String futureAspiration = '';

  /// 15. Marital status option id.
  String? maritalStatusId;

  /// 16. Date of marriage.
  DateTime? dateOfMarriage;

  /// 17. Agriculture land.
  bool? agricultureLand;

  /// 18. Own site.
  bool? ownSite;

  /// 19. Own building.
  bool? ownBuilding;

  /// 22. Remarks.
  String remarks = '';

  /// Draft id once saved.
  String? draftId;

  /// Step to resume at.
  int step = 0;

  /// Tells listeners something changed.
  void changed() => notifyListeners();

  /// Age in whole years today, or null.
  int? get age {
    final DateTime? d = dateOfBirth;
    if (d == null) return null;
    final DateTime now = DateTime.now();
    int a = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) a--;
    return a;
  }

  static String? _date(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDate(Object? s) =>
      s is String && s.isNotEmpty ? DateTime.tryParse(s) : null;

  static String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

  /// Whether the chosen marital status is "Married".
  bool isMarried(List<Option> maritalOptions) {
    final String? id = maritalStatusId;
    if (id == null) return false;
    return maritalOptions.any((Option o) => o.id == id && o.code == 'MARRIED');
  }

  /// The `member` object the server expects.
  Map<String, dynamic> memberJson({required bool married}) => <String, dynamic>{
    'isSelf': isSelf,
    'fullName': fullName.trim(),
    'fatherOrGuardianName': _blank(fatherOrGuardianName),
    'genderId': genderId,
    'dateOfBirth': _date(dateOfBirth),
    'mobile': _blank(mobile),
    'email': _blank(email),
    'aadhaar': _blank(aadhaar.replaceAll(RegExp(r'[\s-]'), '')),
    'casteCategoryId': casteCategoryId,
    'gotraBedagu': _blank(gotraBedagu),
    'rdNumber': _blank(rdNumber),
    'nativeDistrictId': native.district?.id,
    'nativeTalukId': native.taluk?.id,
    'nativeGramPanchayatId': native.gramPanchayat?.id,
    'nativeVillageName': _blank(native.villageName),
    'relationshipId': mode == FamilyMode.existingFamily ? relationshipId : null,
    'educationId': educationId,
    'occupationId': occupationId,
    'extra': <String, String>{
      if (futureAspiration.trim().isNotEmpty)
        'futureAspiration': futureAspiration.trim(),
    },
    'maritalStatusId': maritalStatusId,
    'dateOfMarriage': married ? _date(dateOfMarriage) : null,
    'agricultureLand': agricultureLand,
    'ownSite': ownSite,
    'ownBuilding': ownBuilding,
    'postalAddress': _blank(postalAddress),
    'remarks': _blank(remarks),
  };

  /// Body of `POST /registrations`.
  Map<String, dynamic> submitBody({required bool married}) => <String, dynamic>{
    'mode': mode.code,
    if (mode == FamilyMode.newFamily)
      'family': <String, dynamic>{
        'districtId': present.district?.id,
        'talukId': present.taluk?.id,
        'gramPanchayatId': present.gramPanchayat?.id,
        'villageName': _blank(present.villageName),
        'addressLine': _blank(postalAddress),
        'pincode': _blank(pincode),
      }
    else
      'familyCode': familyCode.trim().toUpperCase(),
    'member': memberJson(married: married),
    'declaration': true,
    'draftId': ?draftId,
  };

  /// Draft payload (no Aadhaar: the number is never stored part-way).
  Map<String, dynamic> draftJson() => <String, dynamic>{
    'isSelf': isSelf,
    'fullName': fullName,
    'fatherOrGuardianName': fatherOrGuardianName,
    'genderId': genderId,
    'dateOfBirth': _date(dateOfBirth),
    'mobile': mobile,
    'email': email,
    'postalAddress': postalAddress,
    'pincode': pincode,
    'casteCategoryId': casteCategoryId,
    'gotraBedagu': gotraBedagu,
    'rdNumber': rdNumber,
    'native': native.toJson(),
    'present': present.toJson(),
    'relationshipId': relationshipId,
    'educationId': educationId,
    'occupationId': occupationId,
    'futureAspiration': futureAspiration,
    'maritalStatusId': maritalStatusId,
    'dateOfMarriage': _date(dateOfMarriage),
    'agricultureLand': agricultureLand,
    'ownSite': ownSite,
    'ownBuilding': ownBuilding,
    'remarks': remarks,
  };

  /// Restores a saved draft.
  void loadDraft(Draft d) {
    final Map<String, dynamic> j = d.data;
    String s(String k) => '${j[k] ?? ''}';
    String? o(String k) => j[k] == null || '${j[k]}'.isEmpty ? null : '${j[k]}';
    bool? b(String k) => j[k] is bool ? j[k] as bool : null;
    draftId = d.id;
    step = d.step;
    mode = FamilyMode.parse(d.mode);
    familyCode = d.familyCode ?? '';
    isSelf = j['isSelf'] is bool ? j['isSelf'] as bool : true;
    fullName = s('fullName');
    fatherOrGuardianName = s('fatherOrGuardianName');
    genderId = o('genderId');
    dateOfBirth = _parseDate(j['dateOfBirth']);
    mobile = s('mobile');
    email = s('email');
    postalAddress = s('postalAddress');
    pincode = s('pincode');
    casteCategoryId = o('casteCategoryId');
    gotraBedagu = s('gotraBedagu');
    rdNumber = s('rdNumber');
    native.readJson(j['native']);
    present.readJson(j['present']);
    relationshipId = o('relationshipId');
    educationId = o('educationId');
    occupationId = o('occupationId');
    futureAspiration = s('futureAspiration');
    maritalStatusId = o('maritalStatusId');
    dateOfMarriage = _parseDate(j['dateOfMarriage']);
    agricultureLand = b('agricultureLand');
    ownSite = b('ownSite');
    ownBuilding = b('ownBuilding');
    remarks = s('remarks');
  }

  /// Prefills from a registration the officer sent back for correction
  /// (`member` of `/me/registrations/:id`).
  void loadMember(Map<String, dynamic> m) {
    String s(String k) => '${m[k] ?? ''}';
    String? o(String k) => m[k] == null || '${m[k]}'.isEmpty ? null : '${m[k]}';
    bool? b(String k) => m[k] is bool ? m[k] as bool : null;
    PlaceRef? ref(String idKey, Object? name) =>
        o(idKey) == null ? null : PlaceRef(o(idKey)!, '${name ?? ''}');
    isSelf = m['isAccountHolder'] == true;
    fullName = s('fullName');
    fatherOrGuardianName = s('fatherOrGuardianName');
    genderId = o('genderId');
    dateOfBirth = _parseDate(m['dateOfBirth']);
    mobile = s('mobile');
    email = s('email');
    postalAddress = s('postalAddress');
    casteCategoryId = o('casteCategoryId');
    gotraBedagu = s('gotraBedagu');
    rdNumber = s('rdNumber');
    final Map<dynamic, dynamic> np = m['nativePlace'] is Map
        ? m['nativePlace'] as Map<dynamic, dynamic>
        : const <dynamic, dynamic>{};
    native
      ..district = ref('nativeDistrictId', np['district'])
      ..taluk = ref('nativeTalukId', np['taluk'])
      ..gramPanchayat = ref('nativeGramPanchayatId', np['gramPanchayat'])
      ..villageName = np['village'] is Map
          ? '${(np['village'] as Map<dynamic, dynamic>)['name'] ?? ''}'
          : '${np['village'] ?? ''}';
    relationshipId = o('relationshipId');
    educationId = o('educationId');
    occupationId = o('occupationId');
    final Map<dynamic, dynamic> extra = m['extra'] is Map
        ? m['extra'] as Map<dynamic, dynamic>
        : const <dynamic, dynamic>{};
    futureAspiration = '${extra['futureAspiration'] ?? ''}';
    maritalStatusId = o('maritalStatusId');
    dateOfMarriage = _parseDate(m['dateOfMarriage']);
    agricultureLand = b('agricultureLand');
    ownSite = b('ownSite');
    ownBuilding = b('ownBuilding');
    remarks = s('remarks');
    mode = m['isHead'] == true
        ? FamilyMode.newFamily
        : FamilyMode.existingFamily;
    familyCode = s('familyCode');
  }
}
