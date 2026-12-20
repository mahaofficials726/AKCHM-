import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'categories_page.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// Options of one dropdown list — `/masters/categories/:key`. Add, rename,
/// reorder, activate / deactivate and delete (unused options only).
class CategoryOptionsPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const CategoryOptionsPage({super.key, required this.categoryKey});

  /// Route value `key`.
  final String categoryKey;

  @override
  ConsumerState<CategoryOptionsPage> createState() =>
      _CategoryOptionsPageState();
}

class _CategoryOptionsPageState extends ConsumerState<CategoryOptionsPage> {
  /// True while a reorder or status change is being saved.
  bool _busy = false;

  AutoDisposeFutureProvider<CategoryOptions> get _provider =>
      categoryOptionsProvider(widget.categoryKey);

  void _reload() {
    ref.invalidate(_provider);
    ref.invalidate(categoriesProvider);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showAdminMessage(context, done);
    } on Object catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      _reload();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _form(List<MasterOption> all, [MasterOption? option]) async {
    final bool? saved = await showDmstDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => _OptionFormDialog(
        categoryKey: widget.categoryKey,
        option: option,
        nextSortOrder: all.isEmpty
            ? 10
            : all
                      .map((MasterOption o) => o.sortOrder)
                      .reduce((int a, int b) => a > b ? a : b) +
                  10,
      ),
    );
    if (saved == true) _reload();
  }

  /// Moves [option] one place up or down. Positions are renumbered 10, 20,
  /// 30… and only the options whose position changed are saved.
  Future<void> _move(List<MasterOption> all, MasterOption option, int by) {
    final List<MasterOption> next = List<MasterOption>.of(all);
    final int from = next.indexWhere((MasterOption o) => o.id == option.id);
    final int to = from + by;
    if (from < 0 || to < 0 || to >= next.length) return Future<void>.value();
    next.insert(to, next.removeAt(from));
    final MastersRepository repo = ref.read(mastersRepositoryProvider);
    return _run(() async {
      for (int i = 0; i < next.length; i++) {
        final int order = (i + 1) * 10;
        if (next[i].sortOrder == order) continue;
        await repo.updateOption(
          next[i].id,
          label: next[i].label,
          sortOrder: order,
          isActive: next[i].isActive,
        );
      }
    }, 'Order saved');
  }

  Future<void> _setActive(MasterOption o, bool active) async {
    if (!active) {
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: 'Deactivate "${o.label}"?',
        message:
            'It will no longer be offered in new registrations. '
            '${o.usedBy == 0 ? 'No member record uses it.' : '${DmstFormat.number(o.usedBy)} member '
                      '${o.usedBy == 1 ? 'record keeps' : 'records keep'} it.'}'
            ' You can activate it again at any time.',
        confirmLabel: 'Deactivate option',
        destructive: true,
      );
      if (!r.confirmed) return;
    }
    await _run(
      () => ref
          .read(mastersRepositoryProvider)
          .updateOption(
            o.id,
            label: o.label,
            sortOrder: o.sortOrder,
            isActive: active,
          ),
      active ? 'Option activated' : 'Option deactivated',
    );
  }

  Future<void> _delete(MasterOption o) async {
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Delete "${o.label}"?',
      message:
          'No member record uses this option, so it can be removed for '
          'good. This cannot be undone.',
      confirmLabel: 'Delete option',
      destructive: true,
    );
    if (!r.confirmed) return;
    await _run(
      () => ref.read(mastersRepositoryProvider).deleteOption(o.id),
      'Option deleted',
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canManage = can(ref, Perms.mastersManage);
    final AsyncValue<CategoryOptions> value = ref.watch(_provider);
    final CategoryOptions? data = value.valueOrNull;
    final List<MasterOption> options = data?.options ?? const <MasterOption>[];

    return AdminPage(
      title: data?.category.label ?? 'Category options',
      subtitle: data?.category.description,
      titleTrailing: data == null
          ? null
          : CategoryTypeChip(data.category.isSystem),
      maxWidth: 1100,
      actions: <Widget>[
        if (canManage && data != null)
          DmstButton(
            label: 'Add option',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => _form(options),
          ),
      ],
      child:
          value.hasError &&
              !value.isLoading &&
              ApiException.from(value.error!).isNotFound
          ? AdminEmptyView(
              icon: LucideIcons.fileSearch,
              title: 'This list does not exist',
              message:
                  'It may have been opened from an old link. Choose a list '
                  'from member categories.',
              action: DmstButton.secondary(
                label: 'Open member categories',
                size: DmstButtonSize.md,
                onPressed: () => context.go('/masters/categories'),
              ),
            )
          : AsyncValueView<CategoryOptions>(
              value: value,
              what: 'this list',
              loadingLabel: 'Loading options',
              onRetry: () => ref.invalidate(_provider),
              data: (CategoryOptions d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!canManage)
                    const MastersReadOnlyNotice('the options of this list'),
                  if (d.category.isSystem)
                    const Padding(
                      padding: EdgeInsets.only(bottom: DmstSpacing.md),
                      child: DmstBanner(
                        icon: LucideIcons.lock,
                        message:
                            'The registration form uses this list, so the '
                            'list itself cannot be renamed or removed. Its '
                            'options can be changed.',
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(bottom: DmstSpacing.md),
                      child: DmstBanner(
                        message:
                            'This is a custom list. Its options are kept, '
                            'but the registration form does not show it.',
                      ),
                    ),
                  DmstDataTable<MasterOption>(
                    rows: d.options,
                    rowId: (MasterOption o) => o.id,
                    loading: _busy,
                    emptyTitle: 'No options yet',
                    emptyMessage:
                        'Options added here are offered in the order shown.',
                    emptyState: canManage
                        ? DmstEmptyState(
                            compact: true,
                            title: 'No options yet',
                            message:
                                'Options added here are offered in the '
                                'order shown.',
                            actionLabel: 'Add option',
                            onAction: () => _form(d.options),
                          )
                        : null,
                    columns: <DmstColumn<MasterOption>>[
                      if (canManage)
                        DmstColumn<MasterOption>(
                          label: 'Order',
                          width: 104,
                          cell: (BuildContext context, MasterOption o) {
                            final int i = d.options.indexOf(o);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                DmstIconButton(
                                  icon: LucideIcons.arrowUp,
                                  tooltip: 'Move ${o.label} up',
                                  size: 32,
                                  iconSize: 16,
                                  onPressed: _busy || i == 0
                                      ? null
                                      : () => _move(d.options, o, -1),
                                ),
                                DmstIconButton(
                                  icon: LucideIcons.arrowDown,
                                  tooltip: 'Move ${o.label} down',
                                  size: 32,
                                  iconSize: 16,
                                  onPressed: _busy || i == d.options.length - 1
                                      ? null
                                      : () => _move(d.options, o, 1),
                                ),
                              ],
                            );
                          },
                        ),
                      DmstColumn<MasterOption>(
                        label: 'Option',
                        flex: 3,
                        minWidth: 180,
                        cell: (BuildContext context, MasterOption o) =>
                            AdminCellText(o.label, strong: true),
                      ),
                      DmstColumn<MasterOption>.text(
                        label: 'Code',
                        flex: 2,
                        minWidth: 140,
                        text: (MasterOption o) => o.code,
                      ),
                      DmstColumn<MasterOption>.text(
                        label: 'Members',
                        width: 110,
                        numeric: true,
                        tooltip: 'Member records that use the option',
                        text: (MasterOption o) => DmstFormat.number(o.usedBy),
                      ),
                      DmstColumn<MasterOption>(
                        label: 'Status',
                        width: 120,
                        cell: (BuildContext context, MasterOption o) =>
                            ActiveChip(o.isActive),
                      ),
                      if (canManage)
                        DmstColumn<MasterOption>(
                          label: '',
                          width: 56,
                          cell: (BuildContext context, MasterOption o) =>
                              DmstMenuButton<String>(
                                tooltip: 'Actions for ${o.label}',
                                enabled: !_busy,
                                items: <DmstMenuItem<String>>[
                                  const DmstMenuItem<String>(
                                    value: 'rename',
                                    label: 'Rename option',
                                    icon: LucideIcons.pencil,
                                  ),
                                  if (o.isActive)
                                    const DmstMenuItem<String>(
                                      value: 'deactivate',
                                      label: 'Deactivate option',
                                      icon: LucideIcons.circleOff,
                                    )
                                  else
                                    const DmstMenuItem<String>(
                                      value: 'activate',
                                      label: 'Activate option',
                                      icon: LucideIcons.circleCheck,
                                    ),
                                  // The API refuses to delete an option
                                  // that member records use.
                                  if (o.usedBy == 0)
                                    const DmstMenuItem<String>(
                                      value: 'delete',
                                      label: 'Delete option',
                                      icon: LucideIcons.trash2,
                                      destructive: true,
                                      dividerBefore: true,
                                    ),
                                ],
                                onSelected: (String action) => switch (action) {
                                  'rename' => _form(d.options, o),
                                  'deactivate' => _setActive(o, false),
                                  'activate' => _setActive(o, true),
                                  _ => _delete(o),
                                },
                              ),
                        ),
                    ],
                  ),
                  if (canManage &&
                      d.options.any((MasterOption o) => o.usedBy > 0))
                    Padding(
                      padding: const EdgeInsets.only(top: DmstSpacing.sm),
                      child: Text(
                        'An option that member records use cannot be '
                        'deleted. Deactivate it to stop offering it.',
                        style: DmstTypography.caption.copyWith(
                          color: context.dmst.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _OptionFormDialog extends ConsumerStatefulWidget {
  const _OptionFormDialog({
    required this.categoryKey,
    required this.nextSortOrder,
    this.option,
  });

  final String categoryKey;
  final int nextSortOrder;
  final MasterOption? option;

  @override
  ConsumerState<_OptionFormDialog> createState() => _OptionFormDialogState();
}

class _OptionFormDialogState extends ConsumerState<_OptionFormDialog> {
  late final TextEditingController _label = TextEditingController(
    text: widget.option?.label,
  );
  late final TextEditingController _code = TextEditingController(
    text: widget.option?.code,
  );
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'label', 'code'},
  );
  bool _codeEdited = false;

  bool get _isNew => widget.option == null;

  @override
  void dispose() {
    _label.dispose();
    _code.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _form.clearAll();
    final String code = _code.text.trim().toUpperCase();
    if (_label.text.trim().isEmpty) {
      _form.setFieldError('label', 'Enter the text members will see.');
    }
    if (_isNew && !RegExp(r'^[A-Z0-9_]{1,40}$').hasMatch(code)) {
      _form.setFieldError(
        'code',
        'Use up to 40 capital letters, digits or underscores.',
      );
    }
    if (_form.hasErrors) return;
    final MastersRepository repo = ref.read(mastersRepositoryProvider);
    final MasterOption? o = widget.option;
    final bool ok = await _form.run(
      () => o == null
          ? repo.createOption(
              widget.categoryKey,
              label: _label.text,
              code: code,
              sortOrder: widget.nextSortOrder,
            )
          : repo.updateOption(
              o.id,
              label: _label.text,
              sortOrder: o.sortOrder,
              isActive: o.isActive,
            ),
    );
    if (!ok || !mounted) return;
    showAdminMessage(context, _isNew ? 'Option added' : 'Option renamed');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (BuildContext context, _) => DmstDialog(
      title: _isNew ? 'Add option' : 'Rename option',
      message: _isNew || widget.option!.usedBy == 0
          ? null
          : 'Member records that use this option show the new text.',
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
            label: 'Option text',
            required: true,
            autofocus: true,
            maxLength: 100,
            enabled: !_form.submitting,
            errorText: _form['label'],
            onChanged: (String v) {
              _form.clear('label');
              if (_isNew && !_codeEdited) _code.text = suggestMasterCode(v);
            },
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstTextField(
            controller: _code,
            label: 'Code',
            required: _isNew,
            readOnly: !_isNew,
            helperText: _isNew
                ? 'Identifies the option in exports. It cannot be changed '
                      'later.'
                : 'The code cannot be changed.',
            textCapitalization: TextCapitalization.characters,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(40),
            ],
            enabled: !_form.submitting,
            errorText: _form['code'],
            onChanged: (_) {
              _codeEdited = true;
              _form.clear('code');
            },
          ),
        ],
      ),
      actions: <Widget>[
        DmstButton.text(
          label: 'Cancel',
          onPressed: _form.submitting
              ? null
              : () => Navigator.of(context).pop(false),
        ),
        DmstButton(
          label: _isNew ? 'Add option' : 'Rename option',
          size: DmstButtonSize.md,
          loading: _form.submitting,
          onPressed: _save,
        ),
      ],
    ),
  );
}
