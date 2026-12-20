import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// Workflow — `/masters/workflow`. The switches and limits that shape
/// registration, verification and approval, each explained in plain words.
/// Saving needs `masters.workflow`.
class WorkflowPage extends ConsumerWidget {
  /// Creates the page.
  const WorkflowPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canEdit = can(ref, Perms.mastersWorkflow);
    return AdminPage(
      title: 'Workflow',
      subtitle:
          'What a registration must pass before it can be approved, and '
          'the limits applied to families and drafts.',
      maxWidth: 900,
      scrollable: false,
      child: AsyncValueView<WorkflowSettings>(
        value: ref.watch(workflowProvider),
        what: 'the workflow settings',
        loadingLabel: 'Loading workflow settings',
        onRetry: () => ref.invalidate(workflowProvider),
        data: (WorkflowSettings s) => WorkflowEditor(
          key: ObjectKey(s),
          settings: s,
          canEdit: canEdit,
          onSave: ref.read(mastersRepositoryProvider).saveWorkflow,
        ),
      ),
    );
  }
}

/// One whole-number setting of the form.
class _NumberSpec {
  const _NumberSpec(
    this.key,
    this.label,
    this.unit,
    this.min,
    this.max,
    this.help,
  );

  final String key;
  final String label;
  final String unit;
  final int min;
  final int max;
  final String help;
}

const _NumberSpec _maxMembers = _NumberSpec(
  'maxMembersPerFamily',
  'Largest family',
  'members',
  1,
  100,
  'A family that has reached this size cannot add another member.',
);
const _NumberSpec _minAge = _NumberSpec(
  'minimumAgeYears',
  'Minimum age',
  'years',
  0,
  100,
  'A member younger than this on the day of registration is refused. '
      '0 allows every age.',
);
const _NumberSpec _sharedMobile = _NumberSpec(
  'sharedMobileWarnThreshold',
  'Shared mobile warning',
  'members',
  2,
  50,
  'Officers see a warning on a registration when this many members use '
      'the same mobile number. It does not block the registration.',
);
const _NumberSpec _draftDays = _NumberSpec(
  'draftRetentionDays',
  'Keep drafts for',
  'days',
  1,
  365,
  'How long the app tells members an unfinished registration is kept.',
);
const _NumberSpec _staleDays = _NumberSpec(
  'incompleteAfterDays',
  'Mark drafts as stale after',
  'days',
  1,
  90,
  'A draft untouched for this long is flagged in the drafts list so an '
      'officer can follow up.',
);

/// The settings form with its pending edits.
class WorkflowEditor extends StatefulWidget {
  /// Creates the editor.
  const WorkflowEditor({
    super.key,
    required this.settings,
    required this.canEdit,
    required this.onSave,
  });

  /// Saved settings.
  final WorkflowSettings settings;

  /// False shows everything read-only.
  final bool canEdit;

  /// Saves the whole object and answers what was stored.
  final Future<WorkflowSettings> Function(WorkflowSettings settings) onSave;

  @override
  State<WorkflowEditor> createState() => _WorkflowEditorState();
}

class _WorkflowEditorState extends State<WorkflowEditor> {
  late WorkflowSettings _saved = widget.settings;
  late Map<String, bool> _flags = _flagsOf(_saved);
  final Map<String, TextEditingController> _numbers =
      <String, TextEditingController>{};
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{for (final _NumberSpec s in _specs) s.key},
  );

  static const List<_NumberSpec> _specs = <_NumberSpec>[
    _maxMembers,
    _minAge,
    _sharedMobile,
    _draftDays,
    _staleDays,
  ];

  static Map<String, bool> _flagsOf(WorkflowSettings s) => <String, bool>{
    'otpEnabled': s.otpEnabled,
    'requireContactVerification': s.requireContactVerification,
    'identityVerificationEnabled': s.identityVerificationEnabled,
    'allowMemberSelfRegistration': s.allowMemberSelfRegistration,
  };

  static Map<String, int> _numbersOf(WorkflowSettings s) => <String, int>{
    'maxMembersPerFamily': s.maxMembersPerFamily,
    'minimumAgeYears': s.minimumAgeYears,
    'sharedMobileWarnThreshold': s.sharedMobileWarnThreshold,
    'draftRetentionDays': s.draftRetentionDays,
    'incompleteAfterDays': s.incompleteAfterDays,
  };

  @override
  void initState() {
    super.initState();
    final Map<String, int> values = _numbersOf(_saved);
    for (final _NumberSpec s in _specs) {
      _numbers[s.key] = TextEditingController(text: '${values[s.key]}');
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _numbers.values) {
      c.dispose();
    }
    _form.dispose();
    super.dispose();
  }

  int get _changes {
    final Map<String, bool> flags = _flagsOf(_saved);
    final Map<String, int> numbers = _numbersOf(_saved);
    return <bool>[
      for (final String k in flags.keys) _flags[k] != flags[k],
      for (final _NumberSpec s in _specs)
        _numbers[s.key]!.text.trim() != '${numbers[s.key]}',
    ].where((bool changed) => changed).length;
  }

  void _discard() {
    final Map<String, int> values = _numbersOf(_saved);
    for (final _NumberSpec s in _specs) {
      _numbers[s.key]!.text = '${values[s.key]}';
    }
    _form.clearAll();
    setState(() => _flags = _flagsOf(_saved));
  }

  Future<void> _save() async {
    _form.clearAll();
    final Map<String, int> n = <String, int>{};
    for (final _NumberSpec s in _specs) {
      final int? v = int.tryParse(_numbers[s.key]!.text.trim());
      if (v == null || v < s.min || v > s.max) {
        _form.setFieldError(
          s.key,
          'Enter a whole number from ${s.min} to ${s.max}.',
        );
      } else {
        n[s.key] = v;
      }
    }
    if (_form.hasErrors) return;
    final WorkflowSettings next = WorkflowSettings(
      otpEnabled: _flags['otpEnabled']!,
      requireContactVerification: _flags['requireContactVerification']!,
      identityVerificationEnabled: _flags['identityVerificationEnabled']!,
      allowMemberSelfRegistration: _flags['allowMemberSelfRegistration']!,
      maxMembersPerFamily: n['maxMembersPerFamily']!,
      sharedMobileWarnThreshold: n['sharedMobileWarnThreshold']!,
      draftRetentionDays: n['draftRetentionDays']!,
      incompleteAfterDays: n['incompleteAfterDays']!,
      minimumAgeYears: n['minimumAgeYears']!,
    );
    WorkflowSettings? stored;
    final bool ok = await _form.run(
      () async => stored = await widget.onSave(next),
    );
    if (!ok || !mounted) return;
    final WorkflowSettings s = stored ?? next;
    final Map<String, int> values = _numbersOf(s);
    for (final _NumberSpec spec in _specs) {
      _numbers[spec.key]!.text = '${values[spec.key]}';
    }
    setState(() {
      _saved = s;
      _flags = _flagsOf(s);
    });
    showAdminMessage(context, 'Changes saved');
  }

  bool get _enabled => widget.canEdit && !_form.submitting;

  Widget _switch(String key, String label, String on, String off) => Padding(
    padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xs),
    child: DmstSwitch(
      key: ValueKey<String>(key),
      value: _flags[key]!,
      label: label,
      subtitle: 'On: $on\nOff: $off',
      onChanged: _enabled ? (bool v) => setState(() => _flags[key] = v) : null,
    ),
  );

  Widget _number(_NumberSpec s) => DmstTextField(
    key: ValueKey<String>(s.key),
    controller: _numbers[s.key],
    label: '${s.label} (${s.unit})',
    helperText: '${s.help} ${s.min} to ${s.max}.',
    keyboardType: TextInputType.number,
    inputFormatters: <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ],
    readOnly: !widget.canEdit,
    enabled: !_form.submitting,
    errorText: _form[s.key],
    onChanged: (_) {
      _form.clear(s.key);
      setState(() {});
    },
  );

  Widget _group(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: DmstSpacing.lg),
    child: AdminPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (BuildContext context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!widget.canEdit)
          const MastersReadOnlyNotice('the workflow settings')
        else ...<Widget>[
          UnsavedChangesBar(
            count: _changes,
            saving: _form.submitting,
            onSave: _save,
            onDiscard: _discard,
          ),
          if (_form.message != null) ...<Widget>[
            const SizedBox(height: DmstSpacing.xs),
            AdminInlineError(_form.message),
          ],
          const SizedBox(height: DmstSpacing.md),
        ],
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _group('Mobile number verification', <Widget>[
                  _switch(
                    'otpEnabled',
                    'Confirm mobile numbers with a one-time code',
                    'a member creating an account in the app must enter a '
                        'code sent to their mobile number.',
                    'accounts are created without the code, so mobile '
                        'numbers reach officers unverified.',
                  ),
                  _switch(
                    'requireContactVerification',
                    'Require a verified mobile number before review',
                    'a registration can be marked verified or approved only '
                        'after its mobile number is verified. Until then it '
                        'waits in the mobile verification queue, not the '
                        'review queue.',
                    'officers can verify and approve a registration whose '
                        'mobile number was never verified.',
                  ),
                ]),
                _group('Identity check', <Widget>[
                  _switch(
                    'identityVerificationEnabled',
                    'Require an identity check before approval',
                    'officers record the outcome of an identity check on '
                        'each registration, and only a registration with a '
                        'verified identity can be approved. This also '
                        'applies to registrations already waiting.',
                    'no identity check is recorded and approval does not '
                        'wait for one.',
                  ),
                ]),
                _group('Registration', <Widget>[
                  _switch(
                    'allowMemberSelfRegistration',
                    'Let members register from the app',
                    'families can fill in and submit registrations in the '
                        'member app.',
                    'the app stops accepting registrations. Officers can '
                        'still register members here.',
                  ),
                  const SizedBox(height: DmstSpacing.sm),
                  DmstFormGrid(
                    children: <Widget>[
                      _number(_maxMembers),
                      _number(_minAge),
                      _number(_sharedMobile),
                    ],
                  ),
                ]),
                _group('Drafts', <Widget>[
                  DmstFormGrid(
                    children: <Widget>[
                      _number(_draftDays),
                      _number(_staleDays),
                    ],
                  ),
                ]),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
