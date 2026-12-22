import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/validators.dart';
import '../../shared/widgets/bound_text_field.dart';
import '../../shared/widgets/form_widgets.dart';
import 'registration_form.dart';
import 'registration_models.dart';
import 'registration_repository.dart';

/// What every step needs.
class StepContext {
  /// Creates the context.
  const StepContext({
    required this.context,
    required this.form,
    required this.config,
    required this.repo,
    required this.errors,
    required this.canChooseSelf,
    required this.accountMobile,
    required this.accountName,
    required this.resubmit,
    required this.update,
    this.refreshConfig,
  });

  final BuildContext context;

  /// Form values.
  final RegistrationForm form;

  /// Field rules and lists.
  final RegistrationConfig config;

  /// For lookups.
  final RegistrationRepository repo;

  /// Server errors by field key.
  final Map<String, String> errors;

  /// Whether "Myself" may be chosen (the account has no own record yet).
  final bool canChooseSelf;

  /// Account mobile, to prefill "Myself".
  final String accountMobile;

  /// Account name, to prefill "Myself".
  final String accountName;

  /// Editing a registration sent back for correction: family and present
  /// place cannot change.
  final bool resubmit;

  /// Loads the lists again from the server (used when a dropdown has no
  /// choices, e.g. the list was added in the admin panel after the app
  /// cached it).
  final Future<RegistrationConfig> Function()? refreshConfig;

  /// Applies a change and rebuilds; [clear] removes that field's server error.
  final void Function(VoidCallback change, [List<String> clear]) update;

  // Present place keys are the family's location keys on the server.
  static String _k(String key) =>
      key.startsWith('present.') ? key.substring(8) : key;

  /// Whether [key] is asked.
  bool shows(String key) => config.visible(_k(key));

  /// Whether [key] must be filled.
  bool needs(String key, {bool fallback = false}) =>
      config.required(_k(key), fallback: fallback);

  /// Option with [id] in [category].
  Option? option(String category, String? id) {
    if (id == null) return null;
    for (final Option o in config.list(category)) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Label of option [id] in [category], or '—'.
  String label(String category, String? id) {
    final Option? opt = option(category, id);
    return opt == null ? '—' : t(context, opt.label);
  }
}

/// One page of the wizard.
class WizardStep {
  /// Creates a step.
  const WizardStep({
    required this.title,
    required this.icon,
    required this.keys,
    required this.build,
  });

  /// Title, e.g. "Personal & Identity".
  final String title;

  /// Section icon.
  final IconData icon;

  /// Server field keys shown on this step (to route errors here).
  final List<String> keys;

  /// Builds the step's fields.
  final List<Widget> Function(StepContext c) build;
}

Widget _optionPicker(
  StepContext c, {
  required String key,
  required String category,
  required String label,
  required String? value,
  required ValueChanged<String?> onChanged,
  IconData? icon,
  bool fallbackRequired = false,
}) {
  return PickerField<Option>(
    key: ValueKey<String>('field-$key'),
    label: t(c.context, label),
    icon: icon,
    value: c.option(category, value),
    required: c.needs(key, fallback: fallbackRequired),
    load: () async {
      final List<Option> cached = c.config.list(category);
      if (cached.isNotEmpty || c.refreshConfig == null) return cached;
      // Nothing cached for this list: ask the server again before showing
      // an empty dropdown.
      return (await c.refreshConfig!()).list(category);
    },
    itemLabel: (Option o) => t(c.context, o.label),
    isSame: (Option a, Option b) => a.id == b.id,
    serverError: c.errors[key],
    onChanged: (Option? o) => c.update(() => onChanged(o?.id), <String>[key]),
  );
}

/// Server error key for a typed village name: `nativeVillageId` →
/// `nativeVillageName`, `present.villageId` → `present.villageName`.
String villageNameKey(String idKey) => idKey.endsWith('Id')
    ? '${idKey.substring(0, idKey.length - 2)}Name'
    : idKey;

/// The four cascading place pickers for [chain].
List<Widget> placePickers(
  StepContext c, {
  required PlaceChain chain,
  required String prefix,
  required String Function(String part) key,
  bool enabled = true,
}) {
  final String d = key('District');
  final String talukKey = key('Taluk');
  final String g = key('GramPanchayat');
  final String v = key('Village');
  PickerField<PlaceRef> picker({
    required String k,
    required String label,
    required PlaceRef? value,
    required Future<List<Place>> Function() load,
    required bool on,
    required String disabledHint,
    required void Function(PlaceRef?) set,
    bool fallbackRequired = false,
  }) => PickerField<PlaceRef>(
    key: ValueKey<String>('field-$k'),
    label: t(c.context, label),
    icon: Icons.location_on_outlined,
    value: value,
    enabled: enabled && on,
    disabledHint: disabledHint,
    required: c.needs(k, fallback: fallbackRequired),
    load: () async => (await load()).map(PlaceRef.of).toList(),
    itemLabel: (PlaceRef p) => p.name,
    serverError: c.errors[k],
    onChanged: (PlaceRef? p) => c.update(() => set(p), <String>[k]),
  );

  return <Widget>[
    picker(
      k: d,
      label: '$prefix District',
      value: chain.district,
      load: c.repo.districts,
      on: true,
      disabledHint: 'Select',
      fallbackRequired: true,
      set: (PlaceRef? p) {
        if (p == chain.district) return;
        chain
          ..district = p
          ..taluk = null
          ..gramPanchayat = null
          ..villageName = '';
      },
    ),
    fieldGap,
    picker(
      k: talukKey,
      label: '$prefix Taluk',
      value: chain.taluk,
      load: () => c.repo.taluks(chain.district!.id),
      on: chain.district != null,
      disabledHint: 'Select district first',
      fallbackRequired: true,
      set: (PlaceRef? p) {
        if (p == chain.taluk) return;
        chain
          ..taluk = p
          ..gramPanchayat = null
          ..villageName = '';
      },
    ),
    if (c.shows(g) || chain.gramPanchayat != null) ...<Widget>[
      fieldGap,
      picker(
        k: g,
        label: '$prefix Gram Panchayat',
        value: chain.gramPanchayat,
        load: () => c.repo.gramPanchayats(chain.taluk!.id),
        on: chain.taluk != null,
        disabledHint: 'Select taluk first',
        // A typed village name is kept when only the gram panchayat changes.
        set: (PlaceRef? p) => chain.gramPanchayat = p,
      ),
    ],
    if (c.shows(v) || chain.villageName.isNotEmpty) ...<Widget>[
      fieldGap,
      // The village is typed: the office's village lists are incomplete.
      BoundTextField(
        key: ValueKey<String>('field-$v'),
        label: t(c.context, '$prefix Village'),
        required: c.needs(v),
        initial: chain.villageName,
        hint: t(c.context, 'Enter the village name'),
        icon: Icons.location_on_outlined,
        maxLength: 120,
        textCapitalization: TextCapitalization.words,
        readOnly: !enabled,
        validator: c.needs(v)
            ? tValidator(
                c.context,
                Validators.required('Enter the village name'),
              )
            : null,
        serverError: c.errors[v] ?? c.errors[villageNameKey(v)],
        onChanged: (String text) => c.update(
          () => chain.villageName = text,
          <String>[v, villageNameKey(v)],
        ),
      ),
    ],
  ];
}

const Map<bool, String> _yesNo = <bool, String>{true: 'Yes', false: 'No'};

/// The eight steps. The last one (review) is built by the wizard itself.
final List<WizardStep> wizardSteps = <WizardStep>[
  WizardStep(
    title: 'Personal & Identity',
    icon: Icons.badge_outlined,
    keys: const <String>[
      'isSelf',
      'fullName',
      'fatherOrGuardianName',
      'genderId',
      'dateOfBirth',
      'mobile',
    ],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      final List<Option> genders = c.config.list('GENDER');
      final DateTime today = DateTime.now();
      return <Widget>[
        if (!c.resubmit) ...<Widget>[
          if (c.canChooseSelf)
            RadioRow<bool>(
              label: 'This registration is for',
              value: f.isSelf,
              choices: const <bool, String>{
                true: 'Myself',
                false: 'A person in my family',
              },
              onChanged: (bool v) => c.update(() {
                f.isSelf = v;
                if (v) {
                  if (f.mobile.isEmpty) f.mobile = c.accountMobile;
                  if (f.fullName.isEmpty) f.fullName = c.accountName;
                }
              }, <String>['isSelf']),
            )
          else
            const _Note(
              'You have already registered yourself. This registration is for another person in your family.',
            ),
          fieldGap,
        ],
        BoundTextField(
          key: const ValueKey<String>('field-fullName'),
          label: 'Full Name',
          required: true,
          initial: f.fullName,
          hint: 'Enter full name',
          icon: Icons.person_outline_rounded,
          textCapitalization: TextCapitalization.words,
          validator: tValidator(c.context, Validators.name),
          serverError: c.errors['fullName'],
          onChanged: (String v) =>
              c.update(() => f.fullName = v, <String>['fullName']),
        ),
        if (c.shows('fatherOrGuardianName')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-fatherOrGuardianName'),
            label: "Father's / Husband's Name",
            required: c.needs('fatherOrGuardianName', fallback: true),
            initial: f.fatherOrGuardianName,
            hint: "Enter father's / husband's name",
            icon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            validator: tValidator(
              c.context,
              c.needs('fatherOrGuardianName', fallback: true)
                  ? Validators.name
                  : Validators.optionalName,
            ),
            serverError: c.errors['fatherOrGuardianName'],
            onChanged: (String v) => c.update(
              () => f.fatherOrGuardianName = v,
              <String>['fatherOrGuardianName'],
            ),
          ),
        ],
        fieldGap,
        RadioRow<String>(
          key: const ValueKey<String>('field-genderId'),
          label: 'Gender',
          required: true,
          value: f.genderId,
          choices: <String, String>{
            for (final Option o in genders) o.id: o.label,
          },
          serverError: c.errors['genderId'],
          onChanged: (String v) =>
              c.update(() => f.genderId = v, <String>['genderId']),
        ),
        fieldGap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 3,
              child: DateField(
                key: const ValueKey<String>('field-dateOfBirth'),
                label: 'Date of Birth',
                required: true,
                value: f.dateOfBirth,
                // Support older members as well; the registration spec allows
                // dates of birth from 1 January 1900 onward.
                firstDate: DateTime(1900, 1, 1),
                lastDate: today,
                serverError: c.errors['dateOfBirth'],
                validator: (DateTime? d) {
                  final int? age = f.age;
                  if (d != null &&
                      age != null &&
                      age < c.config.minimumAgeYears) {
                    return tf(
                      c.context,
                      'Must be at least {age} years old',
                      <String, Object?>{'age': c.config.minimumAgeYears},
                    );
                  }
                  return null;
                },
                onChanged: (DateTime d) =>
                    c.update(() => f.dateOfBirth = d, <String>['dateOfBirth']),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const RequiredLabel('Age (auto)'),
                  InputDecorator(
                    decoration: brandDecoration(),
                    child: Text(
                      f.age == null
                          ? '--'
                          : tf(c.context, '{age} years', <String, Object?>{
                              'age': f.age,
                            }),
                      style: TextStyle(fontSize: 16, color: Brand.ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (c.shows('mobile')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-mobile'),
            label: 'Mobile Number',
            required: c.needs('mobile') || f.isSelf,
            initial: f.mobile,
            hint: 'Enter mobile number',
            prefixText: '+91',
            keyboardType: TextInputType.phone,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: tValidator(
              c.context,
              (c.needs('mobile') || f.isSelf)
                  ? Validators.mobile
                  : Validators.optionalMobile,
            ),
            serverError: c.errors['mobile'],
            onChanged: (String v) =>
                c.update(() => f.mobile = v, <String>['mobile']),
          ),
        ],
      ];
    },
  ),
  WizardStep(
    title: 'Contact Information',
    icon: Icons.contact_mail_outlined,
    keys: const <String>[
      'email',
      'aadhaar',
      'postalAddress',
      'present.addressLine',
      'present.pincode',
    ],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      return <Widget>[
        if (c.shows('email')) ...<Widget>[
          BoundTextField(
            key: const ValueKey<String>('field-email'),
            label: 'Email Address',
            required: c.needs('email'),
            initial: f.email,
            hint: 'Enter email address',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            validator: tValidator(
              c.context,
              c.needs('email') ? Validators.email : Validators.optionalEmail,
            ),
            serverError: c.errors['email'],
            onChanged: (String v) =>
                c.update(() => f.email = v, <String>['email']),
          ),
          fieldGap,
        ],
        // Aadhaar is mandatory for every new registration from the app.
        // (Corrections keep the number already on record.)
        ...<Widget>[
          BoundTextField(
            key: const ValueKey<String>('field-aadhaar'),
            label: 'Aadhaar Number',
            required: !c.resubmit,
            initial: f.aadhaar,
            hint: 'Enter 12-digit Aadhaar number',
            icon: Icons.credit_card_outlined,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            validator: (String? v) => !c.resubmit && (v ?? '').isEmpty
                ? t(c.context, 'Enter the Aadhaar number')
                : tMaybe(c.context, Validators.aadhaar(v)),
            serverError: c.errors['aadhaar'],
            onChanged: (String v) =>
                c.update(() => f.aadhaar = v, <String>['aadhaar']),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              t(
                c.context,
                c.config.fields['aadhaar']?.helpText ??
                    'Required. Stored encrypted and used to prevent duplicate registrations; only authorised staff can see the full number.',
              ),
              style: TextStyle(fontSize: 13, color: Brand.inkMuted),
            ),
          ),
          fieldGap,
        ],
        if (c.shows('postalAddress'))
          BoundTextField(
            key: const ValueKey<String>('field-postalAddress'),
            label: 'Postal Address',
            required: c.needs('postalAddress'),
            initial: f.postalAddress,
            hint: 'House no., street, area, town',
            icon: Icons.home_outlined,
            maxLines: 3,
            maxLength: 500,
            validator: c.needs('postalAddress')
                ? tValidator(
                    c.context,
                    Validators.required('Enter the postal address'),
                  )
                : null,
            serverError:
                c.errors['postalAddress'] ?? c.errors['present.addressLine'],
            onChanged: (String v) => c.update(
              () => f.postalAddress = v,
              <String>['postalAddress', 'present.addressLine'],
            ),
          ),
        if (!c.resubmit &&
            f.mode == FamilyMode.newFamily &&
            c.shows('pincode')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-pincode'),
            label: 'PIN Code',
            required: c.needs('pincode'),
            initial: f.pincode,
            hint: 'Enter PIN',
            icon: Icons.pin_drop_outlined,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            validator: (String? v) => c.needs('pincode') && (v ?? '').isEmpty
                ? t(c.context, 'Enter the PIN code')
                : tMaybe(c.context, Validators.pincode(v)),
            serverError: c.errors['present.pincode'],
            onChanged: (String v) =>
                c.update(() => f.pincode = v, <String>['present.pincode']),
          ),
        ],
      ];
    },
  ),
  WizardStep(
    title: 'Community Details',
    icon: Icons.groups_outlined,
    keys: const <String>[
      'casteCategoryId',
      'gotraBedagu',
      'gotraId',
      'rdNumber',
    ],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      return <Widget>[
        _optionPicker(
          c,
          key: 'casteCategoryId',
          category: 'CASTE',
          label: 'Caste',
          icon: Icons.diversity_3_outlined,
          value: f.casteCategoryId,
          fallbackRequired: true,
          onChanged: (String? v) => f.casteCategoryId = v,
        ),
        if (c.shows('gotraBedagu')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-gotraBedagu'),
            label: 'Gotra / Bedagu',
            required: c.needs('gotraBedagu'),
            initial: f.gotraBedagu,
            hint: 'Enter gotra / bedagu',
            icon: Icons.account_tree_outlined,
            maxLength: 120,
            validator: c.needs('gotraBedagu')
                ? tValidator(
                    c.context,
                    Validators.required('Enter the gotra / bedagu'),
                  )
                : null,
            serverError: c.errors['gotraBedagu'],
            onChanged: (String v) =>
                c.update(() => f.gotraBedagu = v, <String>['gotraBedagu']),
          ),
        ],
        if (c.shows('rdNumber')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-rdNumber'),
            label: 'RD No.',
            required: c.needs('rdNumber'),
            initial: f.rdNumber,
            hint: 'Enter RD number (caste certificate)',
            icon: Icons.numbers_rounded,
            maxLength: 60,
            validator: c.needs('rdNumber')
                ? tValidator(
                    c.context,
                    Validators.required('Enter the RD number'),
                  )
                : null,
            serverError: c.errors['rdNumber'],
            onChanged: (String v) =>
                c.update(() => f.rdNumber = v, <String>['rdNumber']),
          ),
        ],
      ];
    },
  ),
  WizardStep(
    title: 'Native Place',
    icon: Icons.home_work_outlined,
    keys: const <String>[
      'nativeDistrictId',
      'nativeTalukId',
      'nativeGramPanchayatId',
      'nativeVillageId',
      'nativeVillageName',
    ],
    build: (StepContext c) => <Widget>[
      const _Note('Where your family originally comes from.'),
      fieldGap,
      ...placePickers(
        c,
        chain: c.form.native,
        prefix: 'Native',
        key: (String part) => 'native${part}Id',
      ),
    ],
  ),
  WizardStep(
    title: 'Present Residence & Family',
    icon: Icons.location_city_outlined,
    keys: const <String>[
      'present.districtId',
      'present.talukId',
      'present.gramPanchayatId',
      'present.villageId',
      'present.villageName',
      'familyCode',
      'relationshipId',
    ],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      if (c.resubmit) {
        return <Widget>[
          _Note(
            f.familyCode.isEmpty
                ? t(
                    c.context,
                    'The family and present residence of this registration cannot be changed here.',
                  )
                : tf(
                    c.context,
                    'Family ID {code}. The family and present residence cannot be changed here.',
                    <String, Object?>{'code': f.familyCode},
                  ),
          ),
          if (f.mode == FamilyMode.existingFamily) ...<Widget>[
            fieldGap,
            _optionPicker(
              c,
              key: 'relationshipId',
              category: 'RELATIONSHIP',
              label: 'Relationship to Head of Family',
              icon: Icons.family_restroom_outlined,
              value: f.relationshipId,
              fallbackRequired: true,
              onChanged: (String? v) => f.relationshipId = v,
            ),
          ],
        ];
      }
      return <Widget>[
        RadioRow<FamilyMode>(
          key: const ValueKey<String>('field-mode'),
          label: 'Family',
          required: true,
          value: f.mode,
          choices: const <FamilyMode, String>{
            FamilyMode.newFamily: 'Start a new family',
            FamilyMode.existingFamily: 'Join existing Family ID',
          },
          onChanged: (FamilyMode m) =>
              c.update(() => f.mode = m, <String>['familyCode']),
        ),
        fieldGap,
        if (f.mode == FamilyMode.newFamily) ...<Widget>[
          if (!f.native.isEmpty)
            CheckboxListTile(
              key: const ValueKey<String>('sameAsNative'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: Brand.primary,
              value:
                  f.present.district != null &&
                  f.present.district == f.native.district &&
                  f.present.taluk == f.native.taluk &&
                  f.present.villageName == f.native.villageName &&
                  f.present.gramPanchayat == f.native.gramPanchayat,
              title: Text(t(c.context, 'Same as native place')),
              onChanged: (bool? v) => c.update(
                () {
                  if (v ?? false) {
                    f.present.copyFrom(f.native);
                  } else {
                    f.present
                      ..district = null
                      ..taluk = null
                      ..gramPanchayat = null
                      ..villageName = '';
                  }
                },
                <String>[
                  'present.districtId',
                  'present.talukId',
                  'present.gramPanchayatId',
                  'present.villageId',
                ],
              ),
            ),
          ...placePickers(
            c,
            chain: f.present,
            prefix: 'Present',
            key: (String part) =>
                'present.${part[0].toLowerCase()}${part.substring(1)}Id',
          ),
          fieldGap,
          const _Note(
            'Your Personal ID is made from the present district and taluk, e.g. BENG-ANEK-0001-01.',
          ),
        ] else
          _FamilyLookup(c: c),
      ];
    },
  ),
  WizardStep(
    title: 'Education & Job',
    icon: Icons.school_outlined,
    keys: const <String>['educationId', 'educationOther', 'occupationId'],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      final Option? education = c.option('EDUCATION', f.educationId);
      final bool isSchoolStudent = (education?.label ?? '')
          .toLowerCase()
          .contains('school');
      return <Widget>[
        if (c.shows('educationId'))
          _optionPicker(
            c,
            key: 'educationId',
            category: 'EDUCATION',
            label: 'Qualification',
            icon: Icons.school_outlined,
            value: f.educationId,
            onChanged: (String? v) => f.educationId = v,
          ),
        if (c.shows('occupationId')) ...<Widget>[
          fieldGap,
          _optionPicker(
            c,
            key: 'occupationId',
            category: 'OCCUPATION',
            label: 'Job',
            icon: Icons.work_outline_rounded,
            value: f.occupationId,
            onChanged: (String? v) => f.occupationId = v,
          ),
        ],
        if (isSchoolStudent) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-futureAspiration'),
            label: 'What do you want to become in the future?',
            hint: 'For example: Doctor, Teacher, Engineer',
            icon: Icons.lightbulb_outline_rounded,
            initial: f.futureAspiration,
            maxLength: 120,
            onChanged: (String v) => f.futureAspiration = v,
          ),
        ],
      ];
    },
  ),
  WizardStep(
    title: 'Marriage & Property',
    icon: Icons.real_estate_agent_outlined,
    keys: const <String>[
      'maritalStatusId',
      'dateOfMarriage',
      'agricultureLand',
      'ownSite',
      'ownBuilding',
      'remarks',
    ],
    build: (StepContext c) {
      final RegistrationForm f = c.form;
      final List<Option> marital = c.config.list('MARITAL_STATUS');
      final bool married = f.isMarried(marital);
      return <Widget>[
        if (c.shows('maritalStatusId'))
          RadioRow<String>(
            key: const ValueKey<String>('field-maritalStatusId'),
            label: 'Marital Status',
            required: c.needs('maritalStatusId'),
            value: f.maritalStatusId,
            choices: <String, String>{
              for (final Option o in marital) o.id: o.label,
            },
            serverError: c.errors['maritalStatusId'],
            onChanged: (String v) => c.update(
              () => f.maritalStatusId = v,
              <String>['maritalStatusId', 'dateOfMarriage'],
            ),
          ),
        if (married && c.shows('dateOfMarriage')) ...<Widget>[
          fieldGap,
          DateField(
            key: const ValueKey<String>('field-dateOfMarriage'),
            label: 'Date of Marriage',
            required: true,
            value: f.dateOfMarriage,
            firstDate: f.dateOfBirth ?? DateTime(1900),
            lastDate: DateTime.now(),
            serverError: c.errors['dateOfMarriage'],
            onChanged: (DateTime d) => c.update(
              () => f.dateOfMarriage = d,
              <String>['dateOfMarriage'],
            ),
          ),
        ],
        for (final (
              String key,
              String label,
              bool? value,
              void Function(bool) set,
            )
            y
            in <(String, String, bool?, void Function(bool))>[
              (
                'agricultureLand',
                'Agriculture Land',
                f.agricultureLand,
                (bool v) => f.agricultureLand = v,
              ),
              ('ownSite', 'Own Site', f.ownSite, (bool v) => f.ownSite = v),
              (
                'ownBuilding',
                'Own Building',
                f.ownBuilding,
                (bool v) => f.ownBuilding = v,
              ),
            ])
          if (c.shows(y.$1)) ...<Widget>[
            fieldGap,
            RadioRow<bool>(
              key: ValueKey<String>('field-${y.$1}'),
              label: y.$2,
              required: c.needs(y.$1),
              value: y.$3,
              choices: _yesNo,
              serverError: c.errors[y.$1],
              onChanged: (bool v) => c.update(() => y.$4(v), <String>[y.$1]),
            ),
          ],
        if (c.shows('remarks')) ...<Widget>[
          fieldGap,
          BoundTextField(
            key: const ValueKey<String>('field-remarks'),
            label: 'Remarks',
            required: c.needs('remarks'),
            initial: f.remarks,
            hint: 'Anything else the office should know',
            icon: Icons.notes_rounded,
            maxLines: 3,
            maxLength: 1000,
            validator: c.needs('remarks')
                ? tValidator(c.context, Validators.required('Enter remarks'))
                : null,
            serverError: c.errors['remarks'],
            onChanged: (String v) =>
                c.update(() => f.remarks = v, <String>['remarks']),
          ),
        ],
      ];
    },
  ),
];

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Brand.selected,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 20, color: Brand.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t(context, text),
              style: TextStyle(fontSize: 14, height: 1.4, color: Brand.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _FamilyLookup extends StatefulWidget {
  const _FamilyLookup({required this.c});

  final StepContext c;

  @override
  State<_FamilyLookup> createState() => _FamilyLookupState();
}

class _FamilyLookupState extends State<_FamilyLookup> {
  bool _busy = false;
  String? _error;

  Future<void> _find() async {
    final RegistrationForm f = widget.c.form;
    if (f.familyCode.trim().length < 3) {
      setState(() => _error = t(context, 'Enter the Family ID'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final FamilyPreview p = await widget.c.repo.findFamily(f.familyCode);
      widget.c.update(() => f.family = p, <String>['familyCode']);
    } on ApiException catch (e) {
      widget.c.update(() => f.family = null);
      if (mounted) {
        setState(() => _error = e.fieldError('familyCode') ?? e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StepContext c = widget.c;
    final RegistrationForm f = c.form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        BoundTextField(
          key: const ValueKey<String>('field-familyCode'),
          label: 'Family ID',
          required: true,
          initial: f.familyCode,
          hint: 'e.g. BENG-ANEK-0001',
          icon: Icons.family_restroom_outlined,
          textCapitalization: TextCapitalization.characters,
          validator: (String? v) {
            if ((v ?? '').trim().length < 3) {
              return t(context, 'Enter the Family ID');
            }
            if (f.family == null ||
                f.family!.familyCode.toUpperCase() !=
                    f.familyCode.trim().toUpperCase()) {
              return t(context, 'Tap "Find family" to check this Family ID');
            }
            return null;
          },
          serverError: _error ?? c.errors['familyCode'],
          onChanged: (String v) => c.update(() {
            f.familyCode = v;
            f.family = null;
          }, <String>['familyCode']),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _find,
            style: OutlinedButton.styleFrom(
              foregroundColor: Brand.primary,
              side: BorderSide(color: Brand.primary),
            ),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search_rounded),
            label: Text(t(context, 'Find family')),
          ),
        ),
        if (f.family != null) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Brand.successSurface,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              border: Border.all(color: Brand.success.withValues(alpha: 0.4)),
            ),
            child: Text(
              tf(
                context,
                'Family {code}\n{place}\nHead: {head} · People: {count}',
                <String, Object?>{
                  'code': f.family!.familyCode,
                  'place': f.family!.place,
                  'head': f.family!.headName ?? '—',
                  'count': f.family!.memberCount,
                },
              ),
              style: TextStyle(fontSize: 14, height: 1.5, color: Brand.ink),
            ),
          ),
        ],
        fieldGap,
        _optionPicker(
          c,
          key: 'relationshipId',
          category: 'RELATIONSHIP',
          label: 'Relationship to Head of Family',
          icon: Icons.family_restroom_outlined,
          value: f.relationshipId,
          fallbackRequired: true,
          onChanged: (String? v) => f.relationshipId = v,
        ),
      ],
    );
  }
}

/// Maps a server field path to the wizard's key.
String normalizeErrorKey(String key) {
  if (key.startsWith('member.')) return key.substring(7);
  if (key.startsWith('family.')) return 'present.${key.substring(7)}';
  const Set<String> familyKeys = <String>{
    'districtId',
    'talukId',
    'gramPanchayatId',
    'villageId',
    'villageName',
    'addressLine',
    'pincode',
  };
  if (familyKeys.contains(key)) return 'present.$key';
  return key;
}

/// Shows a list of server errors that did not match any field.
void showUnplacedErrors(BuildContext context, Map<String, String> errors) {
  if (errors.isEmpty) return;
  showMessage(context, errors.values.first, error: true);
}
