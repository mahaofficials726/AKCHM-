import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// Form sections in the order the registration form shows them.
/// Sections the server does not name here still show, after these.
const List<(String, String)> _sections = <(String, String)>[
  ('location', 'Present place (family address)'),
  ('native', 'Native place'),
  ('personal', 'Personal details'),
  ('contact', 'Contact'),
  ('identity', 'Identity'),
  ('other', 'Education, work and community'),
  ('property', 'Property'),
];

/// Registration fields — `/masters/fields`. Which fields the registration
/// form shows and requires, with their label and help text. Edits are held
/// on the page until "Save changes"; saving needs `masters.fields`.
class RegistrationFieldsPage extends ConsumerWidget {
  /// Creates the page.
  const RegistrationFieldsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canEdit = can(ref, Perms.mastersFields);
    final AsyncValue<List<FieldSetting>> value = ref.watch(
      fieldSettingsProvider,
    );
    return AdminPage(
      title: 'Registration fields',
      subtitle:
          'What the registration form asks, in the app and for officers '
          'here.',
      maxWidth: 1100,
      scrollable: false,
      child: AsyncValueView<List<FieldSetting>>(
        value: value,
        what: 'the registration fields',
        loadingLabel: 'Loading registration fields',
        onRetry: () => ref.invalidate(fieldSettingsProvider),
        data: (List<FieldSetting> items) => items.isEmpty
            ? const AdminEmptyView(
                title: 'No registration fields are set up',
                message:
                    'The field list is created when the system is '
                    'installed. Ask your system administrator to run the '
                    'setup again.',
              )
            : RegistrationFieldsEditor(
                // A reload replaces the editor and its pending edits.
                key: ObjectKey(items),
                items: items,
                canEdit: canEdit,
                onSave: ref.read(mastersRepositoryProvider).saveFields,
              ),
      ),
    );
  }
}

/// The field table with its pending edits.
class RegistrationFieldsEditor extends StatefulWidget {
  /// Creates the editor.
  const RegistrationFieldsEditor({
    super.key,
    required this.items,
    required this.canEdit,
    required this.onSave,
  });

  /// Saved settings.
  final List<FieldSetting> items;

  /// False shows everything read-only.
  final bool canEdit;

  /// Saves the changed rows and answers the full saved list.
  final Future<List<FieldSetting>> Function(List<FieldSetting> changed) onSave;

  @override
  State<RegistrationFieldsEditor> createState() =>
      _RegistrationFieldsEditorState();
}

class _RegistrationFieldsEditorState extends State<RegistrationFieldsEditor> {
  late List<FieldSetting> _saved = widget.items;
  final Map<String, FieldSetting> _edits = <String, FieldSetting>{};
  bool _saving = false;
  String? _error;

  FieldSetting _current(FieldSetting saved) => _edits[saved.fieldKey] ?? saved;

  List<FieldSetting> get _changed => <FieldSetting>[
    for (final FieldSetting f in _saved)
      if (_edits[f.fieldKey]?.differsFrom(f) ?? false) _edits[f.fieldKey]!,
  ];

  void _set(FieldSetting next) => setState(() {
    _edits[next.fieldKey] = next;
    _error = null;
  });

  void _discard() => setState(() {
    _edits.clear();
    _error = null;
  });

  Future<void> _save() async {
    final List<FieldSetting> changed = _changed;
    if (changed.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final List<FieldSetting> saved = await widget.onSave(changed);
      if (!mounted) return;
      setState(() {
        _saved = saved;
        _edits.clear();
      });
      showAdminMessage(context, 'Changes saved');
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editWording(FieldSetting field) async {
    final FieldSetting? next = await showDmstDialog<FieldSetting>(
      context: context,
      builder: (BuildContext context) => _WordingDialog(field: field),
    );
    if (next != null) _set(next);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<String> known = <String>[
      for (final (String, String) s in _sections) s.$1,
    ];
    // Sections the app does not know yet still show, under their own key.
    final List<(String, String)> sections = <(String, String)>[
      ..._sections,
      for (final String key in <String>{
        for (final FieldSetting f in _saved)
          if (!known.contains(f.section)) f.section,
      })
        (key, enumLabel(key)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!widget.canEdit)
          const MastersReadOnlyNotice('the registration fields')
        else ...<Widget>[
          UnsavedChangesBar(
            count: _changed.length,
            saving: _saving,
            onSave: _save,
            onDiscard: _discard,
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: DmstSpacing.xs),
            AdminInlineError(_error),
          ],
          const SizedBox(height: DmstSpacing.md),
        ],
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final (String, String) section in sections)
                  if (_saved.any((FieldSetting f) => f.section == section.$1))
                    Padding(
                      padding: const EdgeInsets.only(bottom: DmstSpacing.lg),
                      child: _Section(
                        title: section.$2,
                        fields:
                            <FieldSetting>[
                              for (final FieldSetting f in _saved)
                                if (f.section == section.$1) f,
                            ]..sort(
                              (FieldSetting a, FieldSetting b) =>
                                  a.sortOrder.compareTo(b.sortOrder),
                            ),
                        current: _current,
                        changed: (FieldSetting f) =>
                            _edits[f.fieldKey]?.differsFrom(f) ?? false,
                        enabled: widget.canEdit && !_saving,
                        canEdit: widget.canEdit,
                        onChanged: _set,
                        onEditWording: _editWording,
                      ),
                    ),
                Text(
                  'Fields marked "Always asked" are needed to issue Family '
                  'and Member IDs, so they cannot be hidden or made '
                  'optional. A hidden field is never required.',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.fields,
    required this.current,
    required this.changed,
    required this.enabled,
    required this.canEdit,
    required this.onChanged,
    required this.onEditWording,
  });

  final String title;
  final List<FieldSetting> fields;
  final FieldSetting Function(FieldSetting saved) current;
  final bool Function(FieldSetting saved) changed;
  final bool enabled;
  final bool canEdit;
  final ValueChanged<FieldSetting> onChanged;
  final ValueChanged<FieldSetting> onEditWording;

  static const double _switchWidth = 96;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle head = DmstTypography.overline.copyWith(
      color: t.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: DmstTypography.title2.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: DmstSpacing.xs),
        AdminPanel(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                color: t.background,
                padding: const EdgeInsets.symmetric(
                  horizontal: DmstSpacing.md,
                  vertical: DmstSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(child: Text('FIELD', style: head)),
                    SizedBox(
                      width: _switchWidth,
                      child: Text('SHOWN', style: head),
                    ),
                    SizedBox(
                      width: _switchWidth,
                      child: Text('REQUIRED', style: head),
                    ),
                    if (canEdit) const SizedBox(width: 40),
                  ],
                ),
              ),
              for (final FieldSetting saved in fields)
                _FieldRow(
                  field: current(saved),
                  changed: changed(saved),
                  enabled: enabled,
                  canEdit: canEdit,
                  switchWidth: _switchWidth,
                  onChanged: onChanged,
                  onEditWording: onEditWording,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.field,
    required this.changed,
    required this.enabled,
    required this.canEdit,
    required this.switchWidth,
    required this.onChanged,
    required this.onEditWording,
  });

  final FieldSetting field;
  final bool changed;
  final bool enabled;
  final bool canEdit;
  final double switchWidth;
  final ValueChanged<FieldSetting> onChanged;
  final ValueChanged<FieldSetting> onEditWording;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool editable = enabled && !field.locked;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: DmstSpacing.md,
        vertical: DmstSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: DmstSpacing.xs,
                  runSpacing: DmstSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      field.label,
                      style: DmstTypography.bodyStrong.copyWith(
                        color: field.visible ? t.textPrimary : t.textSecondary,
                      ),
                    ),
                    if (field.locked)
                      const DmstStatusChip.tone(
                        label: 'Always asked',
                        tone: DmstTone.neutral,
                        icon: LucideIcons.lock,
                      ),
                    if (changed)
                      const DmstStatusChip.tone(
                        label: 'Not saved',
                        tone: DmstTone.warning,
                      ),
                  ],
                ),
                if ((field.helpText ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      field.helpText!,
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: switchWidth,
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstSwitch(
                key: ValueKey<String>('visible-${field.fieldKey}'),
                value: field.visible,
                semanticLabel: 'Show ${field.label} on the form',
                onChanged: editable
                    ? (bool v) => onChanged(field.copyWith(visible: v))
                    : null,
              ),
            ),
          ),
          SizedBox(
            width: switchWidth,
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstSwitch(
                key: ValueKey<String>('required-${field.fieldKey}'),
                value: field.required,
                semanticLabel: 'Require ${field.label}',
                // Only a field that is shown can be required.
                onChanged: editable && field.visible
                    ? (bool v) => onChanged(field.copyWith(required: v))
                    : null,
              ),
            ),
          ),
          if (canEdit)
            DmstIconButton(
              key: ValueKey<String>('wording-${field.fieldKey}'),
              icon: LucideIcons.pencil,
              tooltip: 'Edit the wording of ${field.label}',
              iconSize: 16,
              onPressed: enabled ? () => onEditWording(field) : null,
            ),
        ],
      ),
    );
  }
}

/// Edits the label and help text of one field. Pops the changed field; the
/// page saves it with the other pending edits.
class _WordingDialog extends StatefulWidget {
  const _WordingDialog({required this.field});

  final FieldSetting field;

  @override
  State<_WordingDialog> createState() => _WordingDialogState();
}

class _WordingDialogState extends State<_WordingDialog> {
  late final TextEditingController _label = TextEditingController(
    text: widget.field.label,
  );
  late final TextEditingController _help = TextEditingController(
    text: widget.field.helpText,
  );
  String? _labelError;

  @override
  void dispose() {
    _label.dispose();
    _help.dispose();
    super.dispose();
  }

  void _apply() {
    final String label = _label.text.trim();
    if (label.length < 2) {
      setState(() => _labelError = 'Enter a label of at least 2 characters.');
      return;
    }
    final String help = _help.text.trim();
    Navigator.of(context).pop(
      widget.field.copyWith(
        label: label,
        helpText: () => help.isEmpty ? null : help,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DmstDialog(
    title: 'Edit wording',
    message:
        'The new wording appears on the form after you save the changes on '
        'the page.',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DmstTextField(
          controller: _label,
          label: 'Label',
          required: true,
          autofocus: true,
          maxLength: 60,
          showCounter: true,
          errorText: _labelError,
          onChanged: (_) {
            if (_labelError != null) setState(() => _labelError = null);
          },
        ),
        const SizedBox(height: DmstSpacing.md),
        DmstTextArea(
          controller: _help,
          label: 'Help text under the field',
          optional: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 200,
        ),
      ],
    ),
    actions: <Widget>[
      DmstButton.text(
        label: 'Cancel',
        onPressed: () => Navigator.of(context).pop(),
      ),
      DmstButton(
        label: 'Update wording',
        size: DmstButtonSize.md,
        onPressed: _apply,
      ),
    ],
  );
}
