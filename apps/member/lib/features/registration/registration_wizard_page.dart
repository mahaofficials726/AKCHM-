import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/form_widgets.dart';
import '../profile/profile_repository.dart';
import 'registration_form.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_steps.dart';
import 'registration_success_page.dart';

/// The 8-step "Personal Registration" wizard.
///
/// Opens empty, from a saved [draft], or — with [resubmitId] and [member] —
/// prefilled from a registration an officer sent back for correction.
class RegistrationWizardPage extends ConsumerStatefulWidget {
  /// Creates the wizard.
  const RegistrationWizardPage({
    super.key,
    this.draft,
    this.resubmitId,
    this.member,
  });

  /// Draft to continue.
  final Draft? draft;

  /// Registration being corrected.
  final String? resubmitId;

  /// That registration's member values.
  final Map<String, dynamic>? member;

  @override
  ConsumerState<RegistrationWizardPage> createState() =>
      _RegistrationWizardPageState();
}

class _RegistrationWizardPageState
    extends ConsumerState<RegistrationWizardPage> {
  final RegistrationForm _form = RegistrationForm();
  final List<GlobalKey<FormState>> _keys = List<GlobalKey<FormState>>.generate(
    8,
    (_) => GlobalKey<FormState>(),
  );
  final ScrollController _scroll = ScrollController();
  Map<String, String> _errors = <String, String>{};
  int _step = 0;
  bool _declared = false;
  bool _declareError = false;
  bool _busy = false;
  bool _savingDraft = false;
  bool _dirty = false;
  bool _prefilled = false;

  bool get _resubmit => widget.resubmitId != null;

  static const int _reviewStep = 7;

  @override
  void initState() {
    super.initState();
    if (widget.draft != null) {
      _form.loadDraft(widget.draft!);
      _step = widget.draft!.step.clamp(0, _reviewStep);
      _prefilled = true;
    } else if (widget.member != null) {
      _form.loadMember(widget.member!);
      _prefilled = true;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _form.dispose();
    super.dispose();
  }

  void _prefillFrom(Profile p) {
    if (_prefilled) return;
    _prefilled = true;
    if (p.hasSelfMember) {
      _form.isSelf = false;
      if (p.familyCodes.isNotEmpty) {
        _form
          ..mode = FamilyMode.existingFamily
          ..familyCode = p.familyCodes.first;
      }
    } else {
      _form
        ..isSelf = true
        ..fullName = p.account.displayName
        ..mobile = p.account.mobile
        ..email = p.account.email ?? '';
    }
  }

  void _update(VoidCallback change, [List<String> clear = const <String>[]]) {
    setState(() {
      change();
      _dirty = true;
      for (final String k in clear) {
        _errors.remove(k);
      }
    });
  }

  void _goTo(int step) {
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() {
    if (!(_keys[_step].currentState?.validate() ?? true)) return;
    if (_step == 4 &&
        !_resubmit &&
        _form.mode == FamilyMode.existingFamily &&
        _form.family == null) {
      showMessage(
        context,
        'Tap "Find family" to check the Family ID.',
        error: true,
      );
      return;
    }
    _goTo(_step + 1);
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
    } else {
      _goTo(_step - 1);
    }
  }

  Future<void> _saveDraft() async {
    setState(() => _savingDraft = true);
    try {
      _form.draftId = await ref
          .read(registrationRepositoryProvider)
          .saveDraft(
            id: _form.draftId,
            mode: _form.mode.code,
            familyCode: _form.mode == FamilyMode.existingFamily
                ? _form.familyCode.trim().toUpperCase()
                : null,
            step: _step,
            data: _form.draftJson(),
          );
      _dirty = false;
      ref.invalidate(myRegistrationsProvider);
      if (mounted) {
        showMessage(
          context,
          _form.aadhaar.isEmpty
              ? 'Draft saved.'
              : 'Draft saved. For your safety the Aadhaar number is not saved; enter it again before submitting.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  Future<void> _submit(RegistrationConfig config) async {
    setState(() => _declareError = !_declared);
    if (!_declared) return;
    // Re-check every step: a draft may have been saved half-filled.
    for (int i = 0; i < _reviewStep; i++) {
      if (!_stepComplete(i, config)) {
        _goTo(i);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _keys[i].currentState?.validate(),
        );
        showMessage(
          context,
          tf(
            context,
            'Please complete "{title}".',
            <String, Object?>{'title': t(context, wizardSteps[i].title)},
          ),
          error: true,
        );
        return;
      }
    }
    setState(() => _busy = true);
    final bool married = _form.isMarried(config.list('MARITAL_STATUS'));
    final RegistrationRepository repo = ref.read(
      registrationRepositoryProvider,
    );
    try {
      if (_resubmit) {
        await repo.resubmit(
          widget.resubmitId!,
          _form.memberJson(married: married),
        );
        ref.invalidate(myRegistrationsProvider);
        if (!mounted) return;
        _dirty = false;
        Navigator.of(context).pop(true);
        showMessage(
          context,
          'Corrections sent. The office will review your registration again.',
        );
        return;
      }
      final SubmitResult r = await repo.submit(
        _form.submitBody(married: married),
      );
      ref
        ..invalidate(myRegistrationsProvider)
        ..invalidate(profileProvider);
      if (!mounted) return;
      _dirty = false;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              RegistrationSuccessPage(result: r, name: _form.fullName),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final Map<String, String> errs = <String, String>{
        for (final MapEntry<String, String> f in e.fieldErrors.entries)
          normalizeErrorKey(f.key): f.value,
      };
      setState(() => _errors = errs);
      final int target = _firstStepWithError(errs);
      if (target >= 0) {
        _goTo(target);
        showMessage(context, e.message, error: true);
      } else {
        showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int _firstStepWithError(Map<String, String> errs) {
    for (int i = 0; i < wizardSteps.length; i++) {
      if (wizardSteps[i].keys.any(errs.containsKey)) return i;
    }
    return -1;
  }

  /// Whether step [i]'s required values are present (used before submit,
  /// when the step's form is not on screen).
  bool _stepComplete(int i, RegistrationConfig config) {
    final RegistrationForm f = _form;
    bool need(String k, {bool fallback = false}) =>
        config.required(k, fallback: fallback);
    switch (i) {
      case 0:
        return f.fullName.trim().length >= 2 &&
            (!need('fatherOrGuardianName', fallback: true) ||
                f.fatherOrGuardianName.trim().length >= 2) &&
            f.genderId != null &&
            f.dateOfBirth != null &&
            (!(need('mobile') || f.isSelf) || f.mobile.length == 10);
      case 1:
        return (!need('email') || f.email.isNotEmpty) &&
            (!need('aadhaar') || f.aadhaar.isNotEmpty) &&
            (!need('postalAddress') || f.postalAddress.trim().isNotEmpty);
      case 2:
        return (!need('casteCategoryId', fallback: true) ||
                f.casteCategoryId != null) &&
            (!need('gotraBedagu') || f.gotraBedagu.trim().isNotEmpty) &&
            (!need('rdNumber') || f.rdNumber.trim().isNotEmpty);
      case 3:
        return f.native.district != null && f.native.taluk != null;
      case 4:
        if (_resubmit)
          return f.mode == FamilyMode.newFamily || f.relationshipId != null;
        return f.mode == FamilyMode.newFamily
            ? f.present.district != null && f.present.taluk != null
            : f.family != null && f.relationshipId != null;
      case 5:
        return (!need('educationId') || f.educationId != null) &&
            (!need('occupationId') || f.occupationId != null);
      case 6:
        final bool married = f.isMarried(config.list('MARITAL_STATUS'));
        return (!need('maritalStatusId') || f.maritalStatusId != null) &&
            (!married || f.dateOfMarriage != null) &&
            (!need('agricultureLand') || f.agricultureLand != null) &&
            (!need('ownSite') || f.ownSite != null) &&
            (!need('ownBuilding') || f.ownBuilding != null);
      default:
        return true;
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty || _resubmit) return true;
    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(t(context, 'Leave registration?')),
        content: Text(
          t(
            context,
            'Save what you have entered as a draft, so you can continue later?',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, 'stay'),
            child: Text(t(context, 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: Text(t(context, 'Discard')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.maroon),
            onPressed: () => Navigator.pop(context, 'save'),
            child: Text(t(context, 'Save draft')),
          ),
        ],
      ),
    );
    if (choice == 'save') {
      await _saveDraft();
      return !_dirty;
    }
    return choice == 'discard';
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<RegistrationConfig> config = ref.watch(
      registrationConfigProvider,
    );
    final AsyncValue<Profile> profile = ref.watch(profileProvider);
    return PopScope(
      canPop: !_dirty || _resubmit,
      onPopInvokedWithResult: (bool didPop, Object? _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Brand.cream,
        body: SafeArea(
          child: switch ((config, profile)) {
            (
              AsyncData<RegistrationConfig>(
                value: final RegistrationConfig cfg,
              ),
              AsyncData<Profile>(value: final Profile p),
            ) =>
              _body(cfg, p),
            (AsyncError<RegistrationConfig>(:final Object error), _) ||
            (_, AsyncError<Profile>(:final Object error)) => _LoadError(
              message: errorText(error),
              onRetry: () {
                ref
                  ..invalidate(registrationConfigProvider)
                  ..invalidate(profileProvider);
              },
            ),
            _ => const Center(
              child: CircularProgressIndicator(color: Brand.maroon),
            ),
          },
        ),
      ),
    );
  }

  Widget _body(RegistrationConfig config, Profile profile) {
    _prefillFrom(profile);
    if (!config.registrationOpen && !_resubmit) {
      return _LoadError(
        message: t(
          context,
          'Registration through the app is currently closed. Please contact the office.',
        ),
      );
    }
    final StepContext c = StepContext(
      context: context,
      form: _form,
      config: config,
      repo: ref.read(registrationRepositoryProvider),
      errors: _errors,
      canChooseSelf: !profile.hasSelfMember,
      accountMobile: profile.account.mobile,
      accountName: profile.account.displayName,
      resubmit: _resubmit,
      update: _update,
    );
    final String title = _step == _reviewStep
        ? t(context, 'Review & Submit')
        : t(context, wizardSteps[_step].title);
    return Column(
      children: <Widget>[
        _Header(
          title: t(
            context,
            _resubmit ? 'Correct Registration' : 'Personal Registration',
          ),
          step: _step,
          stepTitle: title,
          onBack: () async {
            if (_step > 0) return _back();
            if (await _confirmLeave() && mounted) {
              _dirty = false;
              if (mounted) Navigator.of(context).pop();
            }
          },
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _step == _reviewStep
                    ? _review(c)
                    : Form(
                        key: _keys[_step],
                        child: SectionCard(
                          icon: wizardSteps[_step].icon,
                          title: t(context, wizardSteps[_step].title),
                          children: wizardSteps[_step].build(c),
                        ),
                      ),
              ),
            ),
          ),
        ),
        _BottomBar(
          showDraft: !_resubmit,
          savingDraft: _savingDraft,
          onDraft: _saveDraft,
          primaryLabel: t(
            context,
            _step == _reviewStep
                ? (_resubmit ? 'Send Corrections' : 'Submit Registration')
                : 'Continue',
          ),
          busy: _busy,
          onPrimary: _step == _reviewStep ? () => _submit(config) : _next,
        ),
      ],
    );
  }

  Widget _review(StepContext c) {
    final RegistrationForm f = _form;
    final bool married = f.isMarried(c.config.list('MARITAL_STATUS'));
    String yn(bool? v) => v == null ? '—' : t(context, v ? 'Yes' : 'No');
    String clean(String s) => s.trim().isEmpty ? '—' : s.trim();
    final List<(int, List<(String, String)>)> sections =
        <(int, List<(String, String)>)>[
          (
            0,
            <(String, String)>[
              (
                t(context, 'Registering'),
                t(context, f.isSelf ? 'Myself' : 'A family member'),
              ),
              (t(context, 'Full name'), clean(f.fullName)),
              (
                t(context, "Father's / Husband's name"),
                clean(f.fatherOrGuardianName),
              ),
              (t(context, 'Gender'), c.label('GENDER', f.genderId)),
              (
                t(context, 'Date of birth'),
                f.dateOfBirth == null
                    ? '—'
                    : '${DateField.format(f.dateOfBirth!)} (${tf(context, '{age} years', <String, Object?>{'age': f.age})})',
              ),
              (
                t(context, 'Mobile'),
                f.mobile.isEmpty ? '—' : '+91 ${f.mobile}',
              ),
            ],
          ),
          (
            1,
            <(String, String)>[
              (t(context, 'Email'), clean(f.email)),
              (
                t(context, 'Aadhaar'),
                f.aadhaar.length == 12
                    ? 'XXXX XXXX ${f.aadhaar.substring(8)}'
                    : (f.aadhaar.isEmpty ? '—' : f.aadhaar),
              ),
              (t(context, 'Postal address'), clean(f.postalAddress)),
              if (!_resubmit && f.mode == FamilyMode.newFamily)
                (t(context, 'PIN code'), clean(f.pincode)),
            ],
          ),
          (
            2,
            <(String, String)>[
              (t(context, 'Caste'), c.label('CASTE_CATEGORY', f.casteCategoryId)),
              (t(context, 'Gotra / Bedagu'), clean(f.gotraBedagu)),
              (t(context, 'RD No.'), clean(f.rdNumber)),
            ],
          ),
          (
            3,
            <(String, String)>[
              (
                t(context, 'Native place'),
                f.native.isEmpty ? '—' : f.native.describe(),
              ),
            ],
          ),
          (
            4,
            <(String, String)>[
              if (_resubmit)
                (t(context, 'Family ID'), clean(f.familyCode))
              else if (f.mode == FamilyMode.newFamily)
                (
                  t(context, 'Present residence'),
                  f.present.isEmpty ? '—' : f.present.describe(),
                )
              else ...<(String, String)>[
                (t(context, 'Family ID'), clean(f.familyCode.toUpperCase())),
                (t(context, 'Family'), f.family?.place ?? '—'),
              ],
              if (f.mode == FamilyMode.existingFamily)
                (
                  t(context, 'Relationship to head'),
                  c.label('RELATIONSHIP', f.relationshipId),
                ),
            ],
          ),
          (
            5,
            <(String, String)>[
              (t(context, 'Qualification'), c.label('EDUCATION', f.educationId)),
              (t(context, 'Job'), c.label('OCCUPATION', f.occupationId)),
            ],
          ),
          (
            6,
            <(String, String)>[
              (
                t(context, 'Marital status'),
                c.label('MARITAL_STATUS', f.maritalStatusId),
              ),
              if (married)
                (
                  t(context, 'Date of marriage'),
                  f.dateOfMarriage == null
                      ? '—'
                      : DateField.format(f.dateOfMarriage!),
                ),
              (t(context, 'Agriculture land'), yn(f.agricultureLand)),
              (t(context, 'Own site'), yn(f.ownSite)),
              (t(context, 'Own building'), yn(f.ownBuilding)),
              (t(context, 'Remarks'), clean(f.remarks)),
            ],
          ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(
            t(context, 'Please verify your information before submitting.'),
            style: const TextStyle(fontSize: 15, color: Brand.ink),
          ),
        ),
        for (final (int step, List<(String, String)> rows)
            in sections) ...<Widget>[
          _ReviewCard(
            title: t(context, wizardSteps[step].title),
            complete: _stepComplete(step, c.config),
            rows: rows,
            onEdit: () => _goTo(step),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Checkbox(
              key: const ValueKey<String>('declaration'),
              value: _declared,
              activeColor: Brand.maroon,
              side: BorderSide(
                color: _declareError ? Brand.error : Brand.maroon,
                width: 1.5,
              ),
              onChanged: (bool? v) => setState(() {
                _declared = v ?? false;
                if (_declared) _declareError = false;
              }),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  t(
                    context,
                    'I confirm that the above information is correct and I agree to the Terms & Conditions.',
                  ),
                  style: TextStyle(fontSize: 14, height: 1.4, color: Brand.ink),
                ),
              ),
            ),
          ],
        ),
        if (_declareError)
          Padding(
            padding: EdgeInsets.only(left: 14),
            child: Text(
              t(context, 'Please confirm the declaration'),
              style: const TextStyle(fontSize: 13, color: Brand.error),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.step,
    required this.stepTitle,
    required this.onBack,
  });

  final String title;
  final int step;
  final String stepTitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                tooltip: t(context, 'Back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded, color: Brand.maroon),
              ),
              Expanded(
                child: Text(
                  t(context, title),
                  style: const TextStyle(
                    fontFamilyFallback: Brand.serifFallback,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Brand.maroon,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '${t(context, 'Step')} ${step + 1} ${t(context, 'of')} 8 : ${t(context, stepTitle)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Brand.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label:
                      '${t(context, 'Step')} ${step + 1} ${t(context, 'of')} 8',
                  child: Row(
                    children: <Widget>[
                      for (int i = 0; i < 8; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 5,
                            decoration: BoxDecoration(
                              color: i <= step
                                  ? Brand.maroon
                                  : const Color(0xFFE6D3CE),
                              borderRadius: const BorderRadius.all(
                                Radius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.showDraft,
    required this.savingDraft,
    required this.onDraft,
    required this.primaryLabel,
    required this.busy,
    required this.onPrimary,
  });

  final bool showDraft;
  final bool savingDraft;
  final VoidCallback onDraft;
  final String primaryLabel;
  final bool busy;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: Brand.cream,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          if (showDraft) ...<Widget>[
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 52,
                child: OutlinedButton(
                  key: const ValueKey<String>('saveDraft'),
                  onPressed: savingDraft ? null : onDraft,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Brand.maroon,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Brand.maroon, width: 1.5),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(18)),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: savingDraft
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(t(context, 'Save Draft')),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 3,
            child: BrandButton(
              key: const ValueKey<String>('next'),
              label: primaryLabel,
              busy: busy,
              onPressed: onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.title,
    required this.complete,
    required this.rows,
    required this.onEdit,
  });

  final String title;
  final bool complete;
  final List<(String, String)> rows;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        border: Border.all(
          color: complete ? const Color(0xFFEBD9D3) : Brand.error,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                complete
                    ? Icons.check_circle_rounded
                    : Icons.error_outline_rounded,
                color: complete ? Brand.success : Brand.error,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Brand.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: tf(
                  context,
                  'Edit {title}',
                  <String, Object?>{'title': title},
                ),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, color: Brand.maroon),
              ),
            ],
          ),
          for (final (String k, String v) in rows)
            Padding(
              padding: const EdgeInsets.only(left: 30, right: 10, top: 2),
              child: Text.rich(
                TextSpan(
                  text: '$k: ',
                  style: const TextStyle(color: Brand.inkMuted),
                  children: <InlineSpan>[
                    TextSpan(
                      text: v,
                      style: const TextStyle(color: Brand.ink),
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 14, height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off_rounded, size: 48, color: Brand.maroon),
            const SizedBox(height: 12),
            Text(
              t(context, message),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            if (onRetry != null)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.maroon),
                onPressed: onRetry,
                child: Text(t(context, 'Retry')),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(t(context, 'Go back')),
            ),
          ],
        ),
      ),
    );
  }
}
