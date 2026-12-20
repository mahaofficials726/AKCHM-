import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'unload_guard.dart';

/// Unsaved form contents, kept in memory when the officer leaves a form
/// without saving so it can be restored on return. Keyed by `new` or the
/// registration id. Cleared on save, discard and sign-out (page reload).
class RegistrationDraftStore {
  final Map<String, Map<String, Object?>> _drafts =
      <String, Map<String, Object?>>{};

  /// The stashed contents for [key], or null.
  Map<String, Object?>? peek(String key) => _drafts[key];

  /// Stashes [snapshot] for [key].
  void put(String key, Map<String, Object?> snapshot) =>
      _drafts[key] = snapshot;

  /// Forgets the stash of [key].
  void remove(String key) => _drafts.remove(key);
}

/// The in-memory store of unsaved registration forms.
final Provider<RegistrationDraftStore> registrationDraftStoreProvider =
    Provider<RegistrationDraftStore>((Ref ref) {
      // A different administrator must never see someone else's stash.
      ref.watch(currentAdminProvider.select((AdminUser? a) => a?.id));
      return RegistrationDraftStore();
    });

const List<String> _textKeys = <String>[
  'fullName',
  'fatherOrGuardianName',
  'mobile',
  'email',
  'aadhaar',
  'addressLine',
  'pincode',
  'reason',
  'gotraBedagu',
  'rdNumber',
  'postalAddress',
  'remarks',
];
const List<String> _locationKeys = <String>[
  'districtId',
  'talukId',
  'gramPanchayatId',
  'villageId',
];

/// Present place key → native place key.
const Map<String, String> _nativeOf = <String, String>{
  'districtId': 'nativeDistrictId',
  'talukId': 'nativeTalukId',
  'gramPanchayatId': 'nativeGramPanchayatId',
  'villageId': 'nativeVillageId',
};

/// Member text inputs added with the 22-field member: blank is sent as
/// null.
const List<String> _memberExtraTextKeys = <String>[
  'gotraBedagu',
  'rdNumber',
  'postalAddress',
  'remarks',
];

/// The registration form, driven by the organisation's field settings.
///
/// * Create ([existing] null): new family or add to an existing family,
///   `POST /admin/registrations`; reports the result through [onCreated].
/// * Edit ([existing] set): member details only plus a reason,
///   `PATCH /admin/registrations/:id`; reports through [onSaved].
class RegistrationForm extends ConsumerStatefulWidget {
  /// Creates the form.
  const RegistrationForm({
    super.key,
    required this.config,
    required this.onCancel,
    this.existing,
    this.initialFamilyCode,
    this.onCreated,
    this.onSaved,
  });

  /// Field settings and dropdown options.
  final RegistrationConfig config;

  /// The registration being edited; null to create one.
  final RegistrationDetail? existing;

  /// Create only: start in "add to an existing family" for this Family ID.
  final String? initialFamilyCode;

  /// Called after the officer confirmed leaving the form.
  final VoidCallback onCancel;

  /// Create only: the registration was submitted.
  final ValueChanged<CreatedRegistration>? onCreated;

  /// Edit only: the changes were saved.
  final VoidCallback? onSaved;

  @override
  ConsumerState<RegistrationForm> createState() => RegistrationFormState();
}

/// State of [RegistrationForm].
class RegistrationFormState extends ConsumerState<RegistrationForm> {
  final Map<String, TextEditingController> _text =
      <String, TextEditingController>{
        for (final String k in _textKeys) k: TextEditingController(),
      };
  final Map<String, String?> _options = <String, String?>{};
  final Map<String, String?> _location = <String, String?>{};
  final Map<String, String?> _native = <String, String?>{};
  final Map<String, bool?> _flags = <String, bool?>{};
  final Map<String, String> _errors = <String, String>{};
  final GlobalKey _topKey = GlobalKey();

  late final RegistrationDraftStore _store;
  String _mode = 'NEW_FAMILY';
  String? _familyCode;
  DateTime? _dob;
  DateTime? _dom;
  bool _sameAsPresent = false;
  bool _copyingPlace = false;
  bool _declaration = false;
  bool _submitting = false;
  bool _dirty = false;
  bool _done = false;
  String? _banner;
  Map<String, Object?>? _stashed;

  bool get _isEdit => widget.existing != null;
  String get _storeKey => widget.existing?.id ?? 'new';
  bool get _isHead =>
      _isEdit ? widget.existing!.member.isHead : _mode == 'NEW_FAMILY';

  @override
  void initState() {
    super.initState();
    _store = ref.read(registrationDraftStoreProvider);
    _stashed = _store.peek(_storeKey);
    final RegistrationDetail? e = widget.existing;
    if (e != null) {
      final MemberDto m = e.member;
      _text['fullName']!.text = m.fullName;
      _text['fatherOrGuardianName']!.text = m.fatherOrGuardianName ?? '';
      _text['mobile']!.text = _digits(m.mobile);
      _text['email']!.text = m.email ?? '';
      _dob = m.dateOfBirth == null ? null : DateTime.tryParse(m.dateOfBirth!);
      for (final MemberOptionField f in memberOptionFields) {
        _options[f.idKey] = m.text(f.idKey);
      }
      _text['gotraBedagu']!.text = m.gotraBedagu ?? '';
      _text['rdNumber']!.text = m.rdNumber ?? '';
      _text['postalAddress']!.text = m.postalAddress ?? '';
      _text['remarks']!.text = m.remarks ?? '';
      _native
        ..['nativeDistrictId'] = m.nativeDistrictId
        ..['nativeTalukId'] = m.nativeTalukId
        ..['nativeGramPanchayatId'] = m.nativeGramPanchayatId
        ..['nativeVillageId'] = m.nativeVillageId;
      _flags
        ..['agricultureLand'] = m.agricultureLand
        ..['ownSite'] = m.ownSite
        ..['ownBuilding'] = m.ownBuilding;
      _dom = m.dateOfMarriage == null
          ? null
          : DateTime.tryParse(m.dateOfMarriage!);
    } else if (widget.initialFamilyCode != null) {
      _mode = 'EXISTING_FAMILY';
      _familyCode = widget.initialFamilyCode;
    }
  }

  @override
  void dispose() {
    setUnloadGuard(false);
    if (_dirty && !_done) {
      _store.put(_storeKey, _snapshot());
    }
    for (final TextEditingController c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  static String _digits(String? mobile) {
    if (mobile == null) return '';
    String d = mobile.replaceAll(RegExp(r'\D'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    return d;
  }

  // ───── Unsaved changes ─────

  /// True when the form holds details that were not saved.
  bool get hasUnsavedChanges => _dirty && !_done;

  void _touch([String? field]) {
    if (!_dirty) {
      _dirty = true;
      setUnloadGuard(true);
    }
    if (field != null) _errors.remove(field);
    setState(() {});
  }

  Map<String, Object?> _snapshot() => <String, Object?>{
    'text': <String, String>{
      for (final MapEntry<String, TextEditingController> e in _text.entries)
        e.key: e.value.text,
    },
    'options': Map<String, String?>.of(_options),
    'location': Map<String, String?>.of(_location),
    'native': Map<String, String?>.of(_native),
    'flags': Map<String, bool?>.of(_flags),
    'dob': _dob,
    'dom': _dom,
    'sameAsPresent': _sameAsPresent,
    'mode': _mode,
    'familyCode': _familyCode,
    'declaration': _declaration,
  };

  void _restore(Map<String, Object?> s) {
    (s['text']! as Map<String, String>).forEach(
      (String k, String v) => _text[k]?.text = v,
    );
    _options
      ..clear()
      ..addAll(s['options']! as Map<String, String?>);
    _location
      ..clear()
      ..addAll(s['location']! as Map<String, String?>);
    _native
      ..clear()
      ..addAll(s['native']! as Map<String, String?>);
    _flags
      ..clear()
      ..addAll(s['flags']! as Map<String, bool?>);
    _dob = s['dob'] as DateTime?;
    _dom = s['dom'] as DateTime?;
    _sameAsPresent = s['sameAsPresent']! as bool;
    _mode = s['mode']! as String;
    _familyCode = s['familyCode'] as String?;
    _declaration = s['declaration']! as bool;
    _stashed = null;
    _store.remove(_storeKey);
    _errors.clear();
    _touch();
  }

  Future<void> _cancel() async {
    if (hasUnsavedChanges) {
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: _isEdit ? 'Discard your changes?' : 'Discard this registration?',
        message: 'The details you entered are not saved.',
        confirmLabel: _isEdit ? 'Discard changes' : 'Discard registration',
        cancelLabel: 'Keep editing',
        destructive: true,
      );
      if (!r.confirmed || !mounted) return;
    }
    _done = true;
    _store.remove(_storeKey);
    setUnloadGuard(false);
    widget.onCancel();
  }

  // ───── Field settings ─────

  FieldSetting _fs(String key, String fallback) =>
      widget.config.field(key, fallback);

  bool _visible(String key) => _fs(key, key).visible;

  bool _required(String key) {
    if (key == 'relationshipId' && _isHead) return false;
    return _fs(key, key).required;
  }

  String _value(String key) => _text[key]!.text.trim();

  /// True when the chosen marital status is "Married" (option code
  /// `MARRIED`; the label when the server sends no code).
  bool get _married {
    final String? id = _options['maritalStatusId'];
    if (id == null || !_visible('maritalStatusId')) return false;
    for (final OptionItem o
        in widget.config.options['MARITAL_STATUS'] ?? const <OptionItem>[]) {
      if (o.id == id) {
        return o.code != null
            ? o.code == 'MARRIED'
            : o.label.trim().toLowerCase() == 'married';
      }
    }
    // An option that is no longer offered, still on this record.
    final MemberDto? m = widget.existing?.member;
    return m != null &&
        m.text('maritalStatusId') == id &&
        (m.text('maritalStatus') ?? '').trim().toLowerCase() == 'married';
  }

  bool get _dateOfMarriageShown => _visible('dateOfMarriage') && _married;

  // ───── Validation and submit ─────

  bool _validate() {
    final Map<String, String> e = <String, String>{};
    void need(String key, bool filled) {
      if (_visible(key) && _required(key) && !filled) {
        e[key] = '${_fs(key, key).label} is required.';
      }
    }

    if (!_isEdit) {
      if (_mode == 'NEW_FAMILY') {
        if (_location['districtId'] == null) {
          e['districtId'] = 'Select a district.';
        }
        if (_location['talukId'] == null) e['talukId'] = 'Select a taluk.';
        need('gramPanchayatId', _location['gramPanchayatId'] != null);
        need('villageId', _location['villageId'] != null);
        need('addressLine', _value('addressLine').isNotEmpty);
        need('pincode', _value('pincode').isNotEmpty);
        final String pin = _value('pincode');
        if (pin.isNotEmpty && !RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) {
          e['pincode'] = 'Enter a valid 6-digit PIN code.';
        }
      } else if (_familyCode == null) {
        e['familyCode'] = 'Select the family this member joins.';
      }
    }

    final String name = _value('fullName');
    if (name.length < 2) {
      e['fullName'] = 'Enter the full name (at least 2 characters).';
    } else if (!RegExp(r"^[\p{L}\p{M} .'\-]+$", unicode: true).hasMatch(name)) {
      e['fullName'] = 'Use letters, spaces, full stops and hyphens only.';
    }
    if (_dob == null) e['dateOfBirth'] = 'Select the date of birth.';
    for (final MemberOptionField f in memberOptionFields) {
      if (f.idKey == 'relationshipId' && _isHead) continue;
      need(f.idKey, _options[f.idKey] != null);
    }
    if (_options['genderId'] == null) e['genderId'] = 'Select the gender.';
    need('fatherOrGuardianName', _value('fatherOrGuardianName').isNotEmpty);

    // Date of marriage: asked, and needed, only for a married member.
    if (_dateOfMarriageShown) {
      if (_dom == null) {
        e['dateOfMarriage'] =
            '${_fs('dateOfMarriage', 'Date of marriage').label} is required.';
      } else if (_dob != null && _dom!.isBefore(_dob!)) {
        e['dateOfMarriage'] =
            'The date of marriage cannot be before the date of birth.';
      }
    }
    for (final String k in nativePlaceKeys) {
      if (_nativeShown(k)) need(k, _native[k] != null);
    }
    for (final String k in memberYesNoKeys) {
      need(k, _flags[k] != null);
    }
    for (final String k in _memberExtraTextKeys) {
      need(k, _value(k).isNotEmpty);
    }

    final String mobile = _value('mobile');
    need('mobile', mobile.isNotEmpty);
    if (mobile.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      e['mobile'] = 'Enter a 10-digit mobile number starting with 6 to 9.';
    }
    final String email = _value('email');
    need('email', email.isNotEmpty);
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      e['email'] = 'Enter a valid email address.';
    }
    final String aadhaar = _value('aadhaar').replaceAll(RegExp(r'[\s-]'), '');
    // On edit a blank Aadhaar keeps the number on record.
    final bool aadhaarOnRecord =
        _isEdit && widget.existing!.member.aadhaar != null;
    need('aadhaar', aadhaar.isNotEmpty || aadhaarOnRecord);
    if (aadhaar.isNotEmpty && !RegExp(r'^\d{12}$').hasMatch(aadhaar)) {
      e['aadhaar'] = 'Enter the 12-digit Aadhaar number.';
    }

    if (_isEdit) {
      if (_value('reason').length < 5) {
        e['reason'] = 'Say why the record is being changed (5+ characters).';
      }
    } else if (!_declaration) {
      e['declaration'] = 'Confirm the declaration to continue.';
    }

    setState(() {
      _errors
        ..clear()
        ..addAll(e);
      _banner = e.isEmpty
          ? null
          : 'Some details need correcting. See the highlighted fields.';
    });
    return e.isEmpty;
  }

  Map<String, dynamic> _memberBody() {
    String? text(String key) {
      if (!_visible(key)) return null;
      final String v = _value(key);
      return v.isEmpty ? null : v;
    }

    final String aadhaar = _value('aadhaar').replaceAll(RegExp(r'[\s-]'), '');
    return <String, dynamic>{
      'fullName': _value('fullName'),
      'dateOfBirth': DmstFormat.apiDate(_dob!),
      for (final MemberOptionField f in memberOptionFields)
        f.idKey: (f.idKey == 'relationshipId' && _isHead) || !_visible(f.idKey)
            ? null
            : _options[f.idKey],
      'fatherOrGuardianName': text('fatherOrGuardianName'),
      'mobile': text('mobile'),
      'email': text('email'),
      for (final String k in nativePlaceKeys)
        k: _nativeShown(k) ? _native[k] : null,
      'dateOfMarriage': _dateOfMarriageShown && _dom != null
          ? DmstFormat.apiDate(_dom!)
          : null,
      for (final String k in memberYesNoKeys) k: _visible(k) ? _flags[k] : null,
      for (final String k in _memberExtraTextKeys) k: text(k),
      // Omitted on edit when blank: the server then keeps the stored number.
      if (_visible('aadhaar') && aadhaar.isNotEmpty)
        'aadhaar': aadhaar
      else if (!_isEdit)
        'aadhaar': null,
    };
  }

  Map<String, dynamic> _createBody() => <String, dynamic>{
    'mode': _mode,
    'declaration': true,
    if (_mode == 'NEW_FAMILY')
      'family': <String, dynamic>{
        'districtId': _location['districtId'],
        'talukId': _location['talukId'],
        'gramPanchayatId': _visible('gramPanchayatId')
            ? _location['gramPanchayatId']
            : null,
        'villageId': _visible('villageId') ? _location['villageId'] : null,
        'addressLine': _visible('addressLine') && _value('addressLine') != ''
            ? _value('addressLine')
            : null,
        'pincode': _visible('pincode') && _value('pincode') != ''
            ? _value('pincode')
            : null,
      }
    else
      'familyCode': _familyCode,
    'member': _memberBody(),
  };

  /// Maps a failed request onto the inputs. The API prefixes schema errors
  /// (`member.fullName`, `family.pincode`) and sends business-rule errors
  /// bare (`genderId`), so fields are matched on the last path segment.
  void _applyError(Object error) {
    final ApiException e = ApiException.from(error);
    final Map<String, String> shown = <String, String>{};
    final List<String> other = <String>[];
    e.fieldErrors.forEach((String path, String message) {
      String key = path.split('.').last;
      if (key == 'aadhaarLast4') key = 'aadhaar';
      if (_rendered(key)) {
        shown[key] = message;
      } else if (key != '_') {
        other.add(message);
      } else {
        other.add(message);
      }
    });
    final bool onlyFields =
        e.code == 'VALIDATION_FAILED' && shown.isNotEmpty && other.isEmpty;
    setState(() {
      _errors
        ..clear()
        ..addAll(shown);
      _banner = onlyFields
          ? 'Some details need correcting. See the highlighted fields.'
          : <String>[e.message, ...other].join(' ');
    });
  }

  bool _rendered(String key) {
    if (key == 'familyCode') return !_isEdit && _mode == 'EXISTING_FAMILY';
    if (key == 'declaration') return !_isEdit;
    if (key == 'reason') return _isEdit;
    if (key == 'dateOfBirth' || key == 'fullName') return true;
    if (_locationKeys.contains(key) ||
        key == 'addressLine' ||
        key == 'pincode') {
      return !_isEdit && _mode == 'NEW_FAMILY' && _visible(key);
    }
    if (key == 'relationshipId' && _isHead) return false;
    if (key == 'dateOfMarriage') return _dateOfMarriageShown;
    if (nativePlaceKeys.contains(key)) return _nativeShown(key);
    if (memberOptionField(key) != null ||
        _textKeys.contains(key) ||
        memberYesNoKeys.contains(key)) {
      return _visible(key);
    }
    return false;
  }

  /// Native place levels cascade: a level shows only under a shown parent.
  bool _nativeShown(String key) {
    final int level = nativePlaceKeys.indexOf(key);
    for (int i = 0; i <= level; i++) {
      if (!_visible(nativePlaceKeys[i])) return false;
    }
    return true;
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? c = _topKey.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: DmstMotion.of(c),
          alignment: 0.05,
        );
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_validate()) {
      _scrollToTop();
      return;
    }
    setState(() => _submitting = true);
    final RegistrationRepository repo = ref.read(
      registrationRepositoryProvider,
    );
    try {
      if (_isEdit) {
        await repo.update(
          widget.existing!.id,
          member: _memberBody(),
          reason: _value('reason'),
        );
        if (!mounted) return;
        _finish();
        ref.invalidate(registrationDetailProvider(widget.existing!.id));
        ref.invalidate(alertsProvider);
        showAdminMessage(context, 'Changes saved');
        widget.onSaved?.call();
      } else {
        final CreatedRegistration created = await repo.create(_createBody());
        if (!mounted) return;
        _finish();
        ref.invalidate(alertsProvider);
        showAdminMessage(context, 'Registration submitted');
        widget.onCreated?.call(created);
      }
    } on Object catch (e) {
      if (!mounted) return;
      _applyError(e);
      _scrollToTop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _finish() {
    _done = true;
    _store.remove(_storeKey);
    setUnloadGuard(false);
  }

  // ───── Inputs ─────

  Widget _textField(
    String key,
    String fallbackLabel, {
    String? hint,
    int? maxLength,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    TextCapitalization capitalization = TextCapitalization.none,
    String? helperOverride,
  }) {
    final FieldSetting f = _fs(key, fallbackLabel);
    final bool required = _required(key);
    return DmstTextField(
      controller: _text[key],
      label: f.label,
      hint: hint,
      helperText: helperOverride ?? f.helpText,
      errorText: _errors[key],
      required: required,
      optional: !required,
      enabled: !_submitting,
      maxLength: maxLength,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      textCapitalization: capitalization,
      onChanged: (_) => _touch(key),
    );
  }

  Widget _optionField(MemberOptionField field) {
    final FieldSetting f = _fs(field.idKey, field.label);
    final bool required = _required(field.idKey);
    final String? value = _options[field.idKey];
    final List<DmstOption<String>> items = <DmstOption<String>>[
      for (final OptionItem o
          in widget.config.options[field.category] ?? const <OptionItem>[])
        DmstOption<String>(value: o.id, label: o.label),
    ];
    // An option that was deactivated after this record was saved.
    if (value != null &&
        !items.any((DmstOption<String> o) => o.value == value)) {
      final String? old = widget.existing?.member.text(field.labelKey);
      items.add(
        DmstOption<String>(
          value: value,
          label: '${old ?? 'Previous option'} (no longer offered)',
        ),
      );
    }
    return DmstDropdown<String>(
      label: f.label,
      hint: 'Select',
      helperText: field.idKey == 'relationshipId' ? null : f.helpText,
      errorText: _errors[field.idKey],
      required: required,
      optional: !required,
      clearable: !required,
      enabled: !_submitting,
      items: items,
      value: value,
      onChanged: (String? v) {
        _options[field.idKey] = v;
        _touch(field.idKey);
      },
    );
  }

  /// One level of a district → taluk → gram panchayat → village cascade.
  /// [values] holds the chosen ids (present place or native place); a
  /// [locked] level shows its value but cannot be changed.
  Widget _locationField(
    String key,
    String fallbackLabel,
    AsyncValue<List<LookupItem>>? source, {
    required String? parent,
    required String parentName,
    required List<String> clears,
    Map<String, String?>? values,
    bool alwaysRequired = false,
    bool locked = false,
    VoidCallback? afterChange,
  }) {
    final Map<String, String?> target = values ?? _location;
    final FieldSetting f = _fs(key, fallbackLabel);
    final bool required = alwaysRequired || f.required;
    final List<LookupItem> list = source?.valueOrNull ?? const <LookupItem>[];
    final bool root = key == 'districtId' || key == 'nativeDistrictId';
    final bool waitingForParent = !root && parent == null;
    final bool failed = source != null && source.hasError && !source.isLoading;
    return DmstDropdown<String>(
      label: f.label,
      hint: waitingForParent
          ? 'Select the $parentName first'
          : (source != null && source.isLoading ? 'Loading' : 'Select'),
      helperText: failed
          ? null
          : (!waitingForParent &&
                    source != null &&
                    source.hasValue &&
                    list.isEmpty
                ? 'No entries are set up here yet.'
                : f.helpText),
      errorText:
          _errors[key] ??
          (failed ? 'Could not load the list. Check your connection.' : null),
      required: required,
      optional: !required,
      clearable: !required && !locked,
      enabled: !_submitting && !waitingForParent && !locked,
      items: <DmstOption<String>>[
        for (final LookupItem i in list)
          DmstOption<String>(value: i.id, label: i.name),
      ],
      value: list.any((LookupItem i) => i.id == target[key])
          ? target[key]
          : null,
      onChanged: (String? v) {
        target[key] = v;
        for (final String c in clears) {
          target[c] = null;
          _errors.remove(c);
        }
        afterChange?.call();
        _touch(key);
      },
    );
  }

  // ───── Native place ─────

  bool get _presentInForm => !_isEdit && _mode == 'NEW_FAMILY';

  /// Keeps the native place equal to the present place while "Same as
  /// present place" is ticked on a new family.
  void _syncNativeFromPresent() {
    if (!_sameAsPresent || !_presentInForm) return;
    _nativeOf.forEach((String present, String native) {
      _native[native] = _location[present];
      _errors.remove(native);
    });
  }

  Future<void> _setSameAsPresent(bool on) async {
    if (!on) {
      _sameAsPresent = false;
      _touch('sameAsPresent');
      return;
    }
    if (_presentInForm) {
      if (_location['districtId'] == null || _location['talukId'] == null) {
        setState(
          () => _errors['sameAsPresent'] =
              'Select the present district and taluk first.',
        );
        return;
      }
      _sameAsPresent = true;
      _syncNativeFromPresent();
      _touch('sameAsPresent');
      return;
    }
    if (!_isEdit && _familyCode == null) {
      setState(() => _errors['sameAsPresent'] = 'Select the family first.');
      return;
    }
    setState(() {
      _copyingPlace = true;
      _errors.remove('sameAsPresent');
    });
    Map<String, String?>? ids;
    try {
      final RegLocation place = _isEdit
          ? widget.existing!.member.location
          : (await ref
                    .read(registrationRepositoryProvider)
                    .family(_familyCode!))
                .location;
      ids = await _resolvePlace(place);
    } on Object {
      ids = null;
    }
    if (!mounted) return;
    if (ids == null || ids['districtId'] == null || ids['talukId'] == null) {
      setState(() {
        _copyingPlace = false;
        _errors['sameAsPresent'] =
            'The present place could not be copied. Select the native '
            'place below.';
      });
      return;
    }
    final Map<String, String?> found = ids;
    _nativeOf.forEach((String present, String native) {
      _native[native] = found[present];
      _errors.remove(native);
    });
    _copyingPlace = false;
    _sameAsPresent = true;
    _touch('sameAsPresent');
  }

  /// Ids of a place known by its names (an existing family's address).
  Future<Map<String, String?>> _resolvePlace(RegLocation l) async {
    String? match(List<LookupItem> items, String? name) {
      if (name == null) return null;
      final String n = name.trim().toLowerCase();
      for (final LookupItem i in items) {
        if (i.name.trim().toLowerCase() == n) return i.id;
      }
      return null;
    }

    final String? d = match(
      await ref.read(districtsProvider.future),
      l.district,
    );
    final String? t = d == null
        ? null
        : match(await ref.read(taluksProvider(d).future), l.taluk);
    final String? g = t == null
        ? null
        : match(
            await ref.read(gramPanchayatsProvider(t).future),
            l.gramPanchayat,
          );
    final String? v = g == null
        ? null
        : match(await ref.read(villagesProvider(g).future), l.village);
    return <String, String?>{
      'districtId': d,
      'talukId': t,
      'gramPanchayatId': g,
      'villageId': v,
    };
  }

  List<Widget> _nativeFields() {
    final String? district = _native['nativeDistrictId'];
    final String? taluk = _native['nativeTalukId'];
    final String? gp = _native['nativeGramPanchayatId'];
    final bool locked = _sameAsPresent;
    return <Widget>[
      DmstFormSpan.full(
        child: DmstCheckbox(
          value: _sameAsPresent,
          label: 'Same as present place',
          subtitle: _copyingPlace
              ? 'Copying the present place'
              : 'Copies the district, taluk, gram panchayat and village of '
                    'the present place.',
          errorText: _errors['sameAsPresent'],
          onChanged: _submitting || _copyingPlace ? null : _setSameAsPresent,
        ),
      ),
      if (_nativeShown('nativeDistrictId'))
        _locationField(
          'nativeDistrictId',
          'Native district',
          ref.watch(districtsProvider),
          values: _native,
          parent: null,
          parentName: '',
          clears: const <String>[
            'nativeTalukId',
            'nativeGramPanchayatId',
            'nativeVillageId',
          ],
          locked: locked,
        ),
      if (_nativeShown('nativeTalukId'))
        _locationField(
          'nativeTalukId',
          'Native taluk',
          district == null ? null : ref.watch(taluksProvider(district)),
          values: _native,
          parent: district,
          parentName: 'native district',
          clears: const <String>['nativeGramPanchayatId', 'nativeVillageId'],
          locked: locked,
        ),
      if (_nativeShown('nativeGramPanchayatId'))
        _locationField(
          'nativeGramPanchayatId',
          'Native gram panchayat',
          taluk == null ? null : ref.watch(gramPanchayatsProvider(taluk)),
          values: _native,
          parent: taluk,
          parentName: 'native taluk',
          clears: const <String>['nativeVillageId'],
          locked: locked,
        ),
      if (_nativeShown('nativeVillageId'))
        _locationField(
          'nativeVillageId',
          'Native village',
          gp == null ? null : ref.watch(villagesProvider(gp)),
          values: _native,
          parent: gp,
          parentName: 'native gram panchayat',
          clears: const <String>[],
          locked: locked,
        ),
    ];
  }

  // ───── Other new inputs ─────

  Widget _yesNoField(String key, String fallbackLabel) {
    final FieldSetting f = _fs(key, fallbackLabel);
    final bool required = _required(key);
    return DmstRadioGroup<bool>(
      label: f.label,
      helperText: f.helpText,
      errorText: _errors[key],
      required: required,
      optional: !required,
      direction: Axis.horizontal,
      options: const <DmstOption<bool>>[
        DmstOption<bool>(value: true, label: 'Yes'),
        DmstOption<bool>(value: false, label: 'No'),
      ],
      value: _flags[key],
      onChanged: _submitting
          ? null
          : (bool v) {
              _flags[key] = v;
              _touch(key);
            },
    );
  }

  Widget _textArea(String key, String fallbackLabel, {int maxLength = 500}) {
    final FieldSetting f = _fs(key, fallbackLabel);
    final bool required = _required(key);
    return DmstTextArea(
      controller: _text[key],
      label: f.label,
      helperText: f.helpText,
      errorText: _errors[key],
      required: required,
      optional: !required,
      enabled: !_submitting,
      minLines: 2,
      maxLines: 5,
      maxLength: maxLength,
      onChanged: (_) => _touch(key),
    );
  }

  List<Widget> _familyFields() {
    final String? district = _location['districtId'];
    final String? taluk = _location['talukId'];
    final String? gp = _location['gramPanchayatId'];
    return <Widget>[
      _locationField(
        'districtId',
        'District',
        ref.watch(districtsProvider),
        parent: null,
        parentName: '',
        clears: const <String>['talukId', 'gramPanchayatId', 'villageId'],
        alwaysRequired: true,
        afterChange: _syncNativeFromPresent,
      ),
      _locationField(
        'talukId',
        'Taluk',
        district == null ? null : ref.watch(taluksProvider(district)),
        parent: district,
        parentName: 'district',
        clears: const <String>['gramPanchayatId', 'villageId'],
        alwaysRequired: true,
        afterChange: _syncNativeFromPresent,
      ),
      if (_visible('gramPanchayatId'))
        _locationField(
          'gramPanchayatId',
          'Gram panchayat',
          taluk == null ? null : ref.watch(gramPanchayatsProvider(taluk)),
          parent: taluk,
          parentName: 'taluk',
          clears: const <String>['villageId'],
          afterChange: _syncNativeFromPresent,
        ),
      if (_visible('villageId'))
        _locationField(
          'villageId',
          'Village',
          gp == null ? null : ref.watch(villagesProvider(gp)),
          parent: gp,
          parentName: 'gram panchayat',
          clears: const <String>[],
          afterChange: _syncNativeFromPresent,
        ),
      if (_visible('addressLine'))
        DmstFormSpan.full(
          child: _textField('addressLine', 'Address', maxLength: 300),
        ),
      if (_visible('pincode'))
        _textField(
          'pincode',
          'PIN code',
          keyboardType: TextInputType.number,
          formatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
        ),
    ];
  }

  Future<List<DmstOption<String>>> _searchFamilies(String query) async {
    final Paged<FamilyRow> page = await ref
        .read(registrationRepositoryProvider)
        .families(ListQuery(search: query, pageSize: 10));
    return <DmstOption<String>>[
      for (final FamilyRow f in page.items)
        DmstOption<String>(
          value: f.familyCode,
          label: f.familyCode,
          subtitle: <String>[?f.headName, ?f.place].join(', '),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final RegistrationDetail? e = widget.existing;
    final bool newFamily = !_isEdit && _mode == 'NEW_FAMILY';

    // Qualification, job, caste and the old gotra dropdown (hidden by the
    // field settings once Gotra / Bedagu is asked as text).
    final List<Widget> community = <Widget>[
      for (final MemberOptionField f in memberOptionFields.skip(3).take(4))
        if (_visible(f.idKey)) _optionField(f),
      if (_visible('gotraBedagu'))
        _textField(
          'gotraBedagu',
          'Gotra / Bedagu',
          maxLength: 100,
          capitalization: TextCapitalization.words,
        ),
    ];
    // Y/N questions, plus the old dropdowns while the settings show them.
    final List<Widget> property = <Widget>[
      for (final String k in memberYesNoKeys)
        if (_visible(k)) _yesNoField(k, memberFieldLabels[k]!),
      for (final MemberOptionField f in memberOptionFields.skip(7))
        if (_visible(f.idKey)) _optionField(f),
    ];
    final List<Widget> other = <Widget>[
      if (_visible('rdNumber')) _textField('rdNumber', 'RD No.', maxLength: 50),
      if (_visible('remarks'))
        DmstFormSpan.full(child: _textArea('remarks', 'Remarks')),
    ];
    final bool nativeShown = _nativeShown('nativeDistrictId');
    final List<Widget> contact = <Widget>[
      if (_visible('mobile'))
        DmstPhoneField(
          controller: _text['mobile'],
          label: _fs('mobile', 'Mobile number').label,
          helperText: _isEdit
              ? 'Changing the number means it must be verified again.'
              : _fs('mobile', 'Mobile number').helpText,
          errorText: _errors['mobile'],
          required: _required('mobile'),
          enabled: !_submitting,
          onChanged: (_) => _touch('mobile'),
        ),
      if (_visible('email'))
        _textField(
          'email',
          'Email address',
          keyboardType: TextInputType.emailAddress,
        ),
      if (_visible('aadhaar'))
        _textField(
          'aadhaar',
          'Aadhaar number',
          hint: e?.member.aadhaar,
          keyboardType: TextInputType.number,
          formatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[\d\s-]')),
            LengthLimitingTextInputFormatter(14),
          ],
          helperOverride: e?.member.aadhaar != null
              ? 'Leave blank to keep the number on record '
                    '(${e!.member.aadhaar}).'
              : null,
        ),
      if (_visible('postalAddress'))
        DmstFormSpan.full(
          child: _textArea('postalAddress', 'Postal address', maxLength: 300),
        ),
    ];

    return Column(
      key: _topKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_stashed != null) ...<Widget>[
          DmstBanner(
            title: 'You left this form with unsaved details',
            message: 'Restore them to continue where you stopped.',
            actionLabel: 'Restore details',
            onAction: () => _restore(_stashed!),
            onDismiss: () {
              _store.remove(_storeKey);
              setState(() => _stashed = null);
            },
          ),
          const SizedBox(height: DmstSpacing.md),
        ],
        if (_banner != null) ...<Widget>[
          AdminInlineError(_banner),
          const SizedBox(height: DmstSpacing.md),
        ],
        AdminPanel(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!_isEdit) ...<Widget>[
                DmstFormSection(
                  title: 'Family',
                  description: newFamily
                      ? 'The person you register becomes the head of the '
                            'new family. The family address is the present '
                            'residential place.'
                      : 'The person you register is added to this family '
                            'and shares its present place.',
                  columns: 2,
                  children: <Widget>[
                    DmstFormSpan.full(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: DmstSegmented<String>(
                          segments: const <DmstOption<String>>[
                            DmstOption<String>(
                              value: 'NEW_FAMILY',
                              label: 'New family',
                            ),
                            DmstOption<String>(
                              value: 'EXISTING_FAMILY',
                              label: 'Add to an existing family',
                            ),
                          ],
                          value: _mode,
                          onChanged: _submitting
                              ? null
                              : (String v) {
                                  _mode = v;
                                  _sameAsPresent = false;
                                  _errors.clear();
                                  _touch();
                                },
                        ),
                      ),
                    ),
                    if (newFamily)
                      ..._familyFields()
                    else
                      DmstFormSpan.full(
                        child: DmstSearchSelect<String>(
                          label: 'Family',
                          hint: 'Select family',
                          searchHint: 'Search by Family ID or member name',
                          emptyText: 'No family matches',
                          required: true,
                          enabled: !_submitting,
                          errorText: _errors['familyCode'],
                          loader: _searchFamilies,
                          value: _familyCode,
                          valueLabel: _familyCode,
                          onChanged: (String? v) {
                            _familyCode = v;
                            _sameAsPresent = false;
                            _touch('familyCode');
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: DmstSpacing.xxl),
              ],
              DmstFormSection(
                title: 'Personal details',
                description: 'As printed on the identity document.',
                columns: 2,
                children: <Widget>[
                  _textField(
                    'fullName',
                    'Full name',
                    maxLength: 120,
                    capitalization: TextCapitalization.words,
                  ),
                  _optionField(memberOptionFields[0]),
                  DmstDateField(
                    label: _fs('dateOfBirth', 'Date of birth').label,
                    helperText: _fs('dateOfBirth', 'Date of birth').helpText,
                    errorText: _errors['dateOfBirth'],
                    required: true,
                    enabled: !_submitting,
                    firstDate: DateTime(DateTime.now().year - 120),
                    lastDate: DateTime.now(),
                    value: _dob,
                    onChanged: (DateTime? d) {
                      _dob = d;
                      _touch('dateOfBirth');
                    },
                  ),
                  if (!_isHead && _visible('relationshipId'))
                    _optionField(memberOptionFields[1]),
                  if (_visible('fatherOrGuardianName'))
                    _textField(
                      'fatherOrGuardianName',
                      'Father / husband name',
                      maxLength: 120,
                      capitalization: TextCapitalization.words,
                    ),
                  if (_visible('maritalStatusId'))
                    _optionField(memberOptionFields[2]),
                  if (_dateOfMarriageShown)
                    DmstDateField(
                      label: _fs('dateOfMarriage', 'Date of marriage').label,
                      helperText: _fs(
                        'dateOfMarriage',
                        'Date of marriage',
                      ).helpText,
                      errorText: _errors['dateOfMarriage'],
                      required: true,
                      enabled: !_submitting,
                      firstDate: _dob ?? DateTime(DateTime.now().year - 120),
                      lastDate: DateTime.now(),
                      value: _dom,
                      onChanged: (DateTime? d) {
                        _dom = d;
                        _touch('dateOfMarriage');
                      },
                    ),
                ],
              ),
              if (contact.isNotEmpty) ...<Widget>[
                const SizedBox(height: DmstSpacing.xxl),
                DmstFormSection(
                  title: 'Contact and identity',
                  columns: 2,
                  children: contact,
                ),
              ],
              if (nativeShown) ...<Widget>[
                const SizedBox(height: DmstSpacing.xxl),
                DmstFormSection(
                  title: 'Native place',
                  description: 'Where the member comes from.',
                  columns: 2,
                  children: _nativeFields(),
                ),
              ],
              if (community.isNotEmpty) ...<Widget>[
                const SizedBox(height: DmstSpacing.xxl),
                DmstFormSection(
                  title: 'Education, work and community',
                  columns: 2,
                  children: community,
                ),
              ],
              if (property.isNotEmpty) ...<Widget>[
                const SizedBox(height: DmstSpacing.xxl),
                DmstFormSection(
                  title: 'Property',
                  columns: 2,
                  children: property,
                ),
              ],
              if (other.isNotEmpty) ...<Widget>[
                const SizedBox(height: DmstSpacing.xxl),
                DmstFormSection(
                  title: 'Other details',
                  columns: 2,
                  children: other,
                ),
              ],
              const SizedBox(height: DmstSpacing.xxl),
              if (_isEdit)
                DmstTextArea(
                  controller: _text['reason'],
                  label: 'Reason for the change',
                  helperText: 'Recorded in the history of this registration.',
                  errorText: _errors['reason'],
                  required: true,
                  enabled: !_submitting,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 500,
                  onChanged: (_) => _touch('reason'),
                )
              else
                DmstCheckbox(
                  value: _declaration,
                  label:
                      'The applicant confirmed that these details are '
                      'correct and agreed to be registered.',
                  errorText: _errors['declaration'],
                  onChanged: _submitting
                      ? null
                      : (bool v) {
                          _declaration = v;
                          _touch('declaration');
                        },
                ),
              const SizedBox(height: DmstSpacing.xl),
              Divider(height: 1, color: t.border),
              const SizedBox(height: DmstSpacing.md),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: DmstSpacing.xs,
                runSpacing: DmstSpacing.xs,
                children: <Widget>[
                  DmstButton.text(
                    label: 'Cancel',
                    onPressed: _submitting ? null : _cancel,
                  ),
                  DmstButton(
                    label: _isEdit ? 'Save changes' : 'Submit registration',
                    size: DmstButtonSize.md,
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
