import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// Member categories — `/masters/categories`. The dropdown lists of the
/// registration form (gender, relationship, occupation, …); a row opens
/// the options of that list.
class CategoriesPage extends ConsumerWidget {
  /// Creates the page.
  const CategoriesPage({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final String? key = await showDmstDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => const _CategoryFormDialog(),
    );
    if (key == null) return;
    ref.invalidate(categoriesProvider);
    if (context.mounted) context.go('/masters/categories/$key');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canManage = can(ref, Perms.mastersManage);
    return AdminPage(
      title: 'Member categories',
      subtitle:
          'The lists members choose from when registering. Open a list to '
          'change its options.',
      maxWidth: 1100,
      actions: <Widget>[
        if (canManage)
          DmstButton(
            label: 'Add list',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => _add(context, ref),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!canManage) const MastersReadOnlyNotice('member categories'),
          AsyncValueView<List<MasterCategory>>(
            value: ref.watch(categoriesProvider),
            what: 'member categories',
            loadingLabel: 'Loading member categories',
            onRetry: () => ref.invalidate(categoriesProvider),
            data: (List<MasterCategory> items) => DmstDataTable<MasterCategory>(
              rows: items,
              rowId: (MasterCategory c) => c.key,
              onRowTap: (MasterCategory c) =>
                  context.go('/masters/categories/${c.key}'),
              emptyTitle: 'No lists yet',
              emptyMessage:
                  'Lists such as gender and occupation appear here once '
                  'they are set up.',
              columns: <DmstColumn<MasterCategory>>[
                DmstColumn<MasterCategory>(
                  label: 'List',
                  flex: 2,
                  minWidth: 180,
                  cell: (BuildContext context, MasterCategory c) =>
                      AdminCellText(c.label, strong: true),
                ),
                DmstColumn<MasterCategory>.text(
                  label: 'Used for',
                  flex: 4,
                  minWidth: 220,
                  text: (MasterCategory c) => c.description,
                ),
                DmstColumn<MasterCategory>.text(
                  label: 'Options',
                  width: 100,
                  numeric: true,
                  text: (MasterCategory c) => DmstFormat.number(c.optionCount),
                ),
                DmstColumn<MasterCategory>(
                  label: 'Type',
                  width: 170,
                  tooltip:
                      'Registration form lists feed a field of the form and '
                      'cannot be removed. Custom lists are your own.',
                  cell: (BuildContext context, MasterCategory c) =>
                      CategoryTypeChip(c.isSystem),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Registration form" (protected) or "Custom" chip of a dropdown list.
class CategoryTypeChip extends StatelessWidget {
  /// Creates the chip.
  const CategoryTypeChip(this.isSystem, {super.key});

  /// True for the lists the registration form depends on.
  final bool isSystem;

  @override
  Widget build(BuildContext context) => isSystem
      ? const DmstStatusChip.tone(
          label: 'Registration form',
          tone: DmstTone.info,
          icon: LucideIcons.lock,
        )
      : const DmstStatusChip.tone(label: 'Custom', tone: DmstTone.neutral);
}

/// Turns a label into a code: "Blood group" → `BLOOD_GROUP`.
String suggestMasterCode(String label) => label
    .trim()
    .toUpperCase()
    .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

class _CategoryFormDialog extends ConsumerStatefulWidget {
  const _CategoryFormDialog();

  @override
  ConsumerState<_CategoryFormDialog> createState() =>
      _CategoryFormDialogState();
}

class _CategoryFormDialogState extends ConsumerState<_CategoryFormDialog> {
  final TextEditingController _label = TextEditingController();
  final TextEditingController _key = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'label', 'key', 'description'},
  );
  bool _keyEdited = false;

  @override
  void dispose() {
    _label.dispose();
    _key.dispose();
    _description.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _form.clearAll();
    final String key = _key.text.trim().toUpperCase();
    if (_label.text.trim().length < 2) {
      _form.setFieldError('label', 'Enter a name for the list.');
    }
    if (!RegExp(r'^[A-Z][A-Z0-9_]{2,30}$').hasMatch(key)) {
      _form.setFieldError(
        'key',
        'Use 3 to 31 capital letters, digits or underscores, starting with '
            'a letter.',
      );
    }
    if (_form.hasErrors) return;
    final bool ok = await _form.run(
      () => ref
          .read(mastersRepositoryProvider)
          .createCategory(
            key: key,
            label: _label.text,
            description: _description.text,
          ),
    );
    if (!ok) {
      // A duplicate code comes back as a general conflict with no field.
      if (_form['key'] == null &&
          (_form.message ?? '').contains('already exists')) {
        _form.clearAll();
        _form.setFieldError('key', 'Another list already uses this code.');
      }
      return;
    }
    if (!mounted) return;
    showAdminMessage(context, 'List added');
    Navigator.of(context).pop(key);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (BuildContext context, _) => DmstDialog(
      title: 'Add list',
      message:
          'A custom list is kept with its options, but the registration '
          'form does not show it until a field is built for it. A list '
          'cannot be renamed or removed after it is added.',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_form.message != null) ...<Widget>[
            AdminInlineError(_form.message),
            const SizedBox(height: DmstSpacing.md),
          ],
          DmstTextField(
            controller: _label,
            label: 'List name',
            hint: 'Blood group',
            required: true,
            autofocus: true,
            maxLength: 100,
            enabled: !_form.submitting,
            errorText: _form['label'],
            onChanged: (String v) {
              _form.clear('label');
              if (!_keyEdited) _key.text = suggestMasterCode(v);
            },
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstTextField(
            controller: _key,
            label: 'Code',
            required: true,
            helperText: 'Identifies the list. It cannot be changed later.',
            textCapitalization: TextCapitalization.characters,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(31),
            ],
            enabled: !_form.submitting,
            errorText: _form['key'],
            onChanged: (_) {
              _keyEdited = true;
              _form.clear('key');
            },
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstTextArea(
            controller: _description,
            label: 'What it is used for',
            optional: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            enabled: !_form.submitting,
            errorText: _form['description'],
          ),
        ],
      ),
      actions: <Widget>[
        DmstButton.text(
          label: 'Cancel',
          onPressed: _form.submitting
              ? null
              : () => Navigator.of(context).pop(),
        ),
        DmstButton(
          label: 'Add list',
          size: DmstButtonSize.md,
          loading: _form.submitting,
          onPressed: _save,
        ),
      ],
    ),
  );
}
