import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'document_form.dart' show cmsAllServicesProvider;

/// Service categories — `/cms/service-categories`. Groups members use to
/// filter the services list in the app.
class ServiceCategoriesPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const ServiceCategoriesPage({super.key});

  @override
  ConsumerState<ServiceCategoriesPage> createState() =>
      _ServiceCategoriesPageState();
}

class _ServiceCategoriesPageState extends ConsumerState<ServiceCategoriesPage> {
  bool _busy = false;

  void _reload() {
    ref.invalidate(serviceCategoriesProvider);
    ref.invalidate(cmsAllServicesProvider);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showAdminMessage(context, done);
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      _reload();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(List<ServiceCategory> all, [ServiceCategory? c]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          _CategoryDialog(category: c, nextPosition: all.length),
    );
    if (saved == true) _reload();
  }

  Future<void> _move(List<ServiceCategory> all, int index, int by) {
    final List<ServiceCategory> next = List<ServiceCategory>.of(all);
    next.insert(index + by, next.removeAt(index));
    return _run(
      () => ref.read(cmsRepositoryProvider).reorderCategories(next),
      'Category order saved',
    );
  }

  Future<void> _setActive(ServiceCategory c, bool active) async {
    if (!active) {
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: 'Deactivate "${c.name}"?',
        message:
            'Members can no longer filter services by this category. '
            'Its ${c.serviceCount} ${c.serviceCount == 1 ? 'service stays' : 'services stay'} visible in the full list.',
        confirmLabel: 'Deactivate category',
        destructive: true,
      );
      if (!r.confirmed) return;
    }
    await _run(
      () => ref
          .read(cmsRepositoryProvider)
          .saveCategory(c.id, c.toBody(isActive: active)),
      active ? 'Category activated' : 'Category deactivated',
    );
  }

  Future<void> _delete(ServiceCategory c) async {
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Delete "${c.name}"?',
      message: 'The category is removed for good. It has no services.',
      confirmLabel: 'Delete category',
      destructive: true,
    );
    if (!r.confirmed) return;
    await _run(
      () => ref.read(cmsRepositoryProvider).deleteCategory(c.id),
      'Category deleted',
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool canManage = can(ref, Perms.cmsServices);
    final AsyncValue<List<ServiceCategory>> value = ref.watch(
      serviceCategoriesProvider,
    );
    final List<ServiceCategory> loaded =
        value.valueOrNull ?? const <ServiceCategory>[];

    return AdminPage(
      title: 'Service categories',
      subtitle:
          'Members filter the services list by these, in this order.',
      maxWidth: 1000,
      actions: <Widget>[
        if (canManage)
          DmstButton(
            label: 'Add category',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: value.hasValue ? () => _edit(loaded) : null,
          ),
      ],
      child: AsyncValueView<List<ServiceCategory>>(
        value: value,
        what: 'service categories',
        onRetry: () => ref.invalidate(serviceCategoriesProvider),
        data: (List<ServiceCategory> items) => AdminPanel(
          padding: EdgeInsets.zero,
          child: items.isEmpty
              ? AdminEmptyView(
                  title: 'No service categories yet',
                  message:
                      'Categories such as Education or Health group the services in the app.',
                  action: canManage
                      ? DmstButton.secondary(
                          label: 'Add category',
                          size: DmstButtonSize.md,
                          onPressed: () => _edit(items),
                        )
                      : null,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: 2,
                      child: _busy || value.isLoading
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                    for (int i = 0; i < items.length; i++)
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
                        decoration: BoxDecoration(
                          border: i == items.length - 1
                              ? null
                              : Border(bottom: BorderSide(color: t.border)),
                        ),
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 32,
                              child: Text(
                                '${i + 1}',
                                style: DmstTypography.monoNum.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    items[i].name,
                                    style: DmstTypography.title3.copyWith(
                                      color: t.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${items[i].serviceCount} ${items[i].serviceCount == 1 ? 'service' : 'services'}'
                                    '${items[i].icon == null ? '' : ', icon ${items[i].icon}'}',
                                    style: DmstTypography.caption.copyWith(
                                      color: t.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            DmstStatusChip(
                              items[i].isActive ? 'ACTIVE' : 'INACTIVE',
                            ),
                            if (canManage) ...<Widget>[
                              const SizedBox(width: 8),
                              DmstIconButton(
                                icon: LucideIcons.arrowUp,
                                tooltip: 'Move ${items[i].name} up',
                                onPressed: _busy || i == 0
                                    ? null
                                    : () => _move(items, i, -1),
                              ),
                              DmstIconButton(
                                icon: LucideIcons.arrowDown,
                                tooltip: 'Move ${items[i].name} down',
                                onPressed: _busy || i == items.length - 1
                                    ? null
                                    : () => _move(items, i, 1),
                              ),
                              DmstMenuButton<String>(
                                tooltip: 'Actions for ${items[i].name}',
                                enabled: !_busy,
                                items: <DmstMenuItem<String>>[
                                  const DmstMenuItem<String>(
                                    value: 'edit',
                                    label: 'Edit category',
                                    icon: LucideIcons.pencil,
                                  ),
                                  DmstMenuItem<String>(
                                    value: 'active',
                                    label: items[i].isActive
                                        ? 'Deactivate category'
                                        : 'Activate category',
                                    icon: items[i].isActive
                                        ? LucideIcons.eyeOff
                                        : LucideIcons.eye,
                                  ),
                                  DmstMenuItem<String>(
                                    value: 'delete',
                                    label: items[i].serviceCount == 0
                                        ? 'Delete category'
                                        : 'Delete category (has services)',
                                    icon: LucideIcons.trash2,
                                    destructive: true,
                                    dividerBefore: true,
                                    enabled: items[i].serviceCount == 0,
                                  ),
                                ],
                                onSelected: (String action) => switch (action) {
                                  'edit' => _edit(items, items[i]),
                                  'active' => _setActive(
                                    items[i],
                                    !items[i].isActive,
                                  ),
                                  _ => _delete(items[i]),
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _CategoryDialog extends ConsumerStatefulWidget {
  const _CategoryDialog({this.category, required this.nextPosition});

  final ServiceCategory? category;
  final int nextPosition;

  @override
  ConsumerState<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends ConsumerState<_CategoryDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.category?.name,
  );
  late final TextEditingController _slug = TextEditingController(
    text: widget.category?.slug,
  );
  late final TextEditingController _icon = TextEditingController(
    text: widget.category?.icon,
  );
  late bool _active = widget.category?.isActive ?? true;
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'name', 'slug', 'icon'},
  );

  bool get _isNew => widget.category == null;

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    _icon.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _form.clearAll();
    if (_name.text.trim().length < 2) {
      _form.setFieldError('name', 'Enter the category name.');
    }
    final String slug = _slug.text.trim();
    if (slug.isNotEmpty &&
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug)) {
      _form.setFieldError(
        'slug',
        'Use lowercase letters, digits and single hyphens.',
      );
    }
    if (_form.hasErrors) return;
    final bool ok = await _form.run(
      () => cmsSlugGuard(
        'category',
        () => ref
            .read(cmsRepositoryProvider)
            .saveCategory(widget.category?.id, <String, dynamic>{
              'name': _name.text.trim(),
              if (slug.isNotEmpty) 'slug': slug,
              'icon': _icon.text.trim().isEmpty ? null : _icon.text.trim(),
              'sortOrder': widget.category?.sortOrder ?? widget.nextPosition,
              'isActive': _active,
            }),
      ),
    );
    if (!ok || !mounted) return;
    showAdminMessage(context, _isNew ? 'Category added' : 'Category saved');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ListenableBuilder(
            listenable: _form,
            builder: (BuildContext context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _isNew ? 'Add category' : 'Edit category',
                  style: DmstTypography.title1.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 20),
                if (_form.message != null) ...<Widget>[
                  AdminInlineError(_form.message),
                  const SizedBox(height: 16),
                ],
                DmstTextField(
                  controller: _name,
                  label: 'Category name',
                  required: true,
                  autofocus: true,
                  maxLength: 60,
                  enabled: !_form.submitting,
                  errorText: _form['name'],
                  onChanged: (_) => _form.clear('name'),
                ),
                const SizedBox(height: 16),
                DmstTextField(
                  controller: _slug,
                  label: 'Address',
                  optional: true,
                  maxLength: 80,
                  enabled: !_form.submitting,
                  helperText: _isNew
                      ? 'Leave empty to make it from the name, for example education.'
                      : 'Lowercase letters, digits and hyphens.',
                  errorText: _form['slug'],
                  onChanged: (_) => _form.clear('slug'),
                ),
                const SizedBox(height: 16),
                DmstTextField(
                  controller: _icon,
                  label: 'Icon name',
                  optional: true,
                  maxLength: 40,
                  enabled: !_form.submitting,
                  helperText:
                      'Name of the icon the app shows, for example school.',
                  errorText: _form['icon'],
                  onChanged: (_) => _form.clear('icon'),
                ),
                const SizedBox(height: 12),
                DmstSwitch(
                  value: _active,
                  label: 'Active',
                  subtitle:
                      'Inactive categories are not offered as a filter in the app.',
                  onChanged: _form.submitting
                      ? null
                      : (bool v) => setState(() => _active = v),
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    DmstButton.text(
                      label: 'Cancel',
                      onPressed: _form.submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                    DmstButton(
                      label: _isNew ? 'Add category' : 'Save category',
                      size: DmstButtonSize.md,
                      loading: _form.submitting,
                      onPressed: _save,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
