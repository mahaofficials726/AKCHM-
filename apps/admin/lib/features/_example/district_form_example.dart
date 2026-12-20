// Worked example for screen builders: an unpaged list plus a create/edit
// form in a dialog, using the shared helpers. Reachable in debug builds at
// /_example/districts. Copy the patterns, not the file.
import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';

/// A district row of `GET /admin/masters/districts`.
class ExampleDistrict {
  /// Creates a district.
  const ExampleDistrict({
    required this.id,
    required this.name,
    required this.code,
    required this.isActive,
    required this.sortOrder,
    required this.taluks,
  });

  /// Parses the API row.
  factory ExampleDistrict.fromJson(Map<String, dynamic> j) => ExampleDistrict(
    id: Json.string(j, 'id'),
    name: Json.string(j, 'name'),
    code: Json.string(j, 'code'),
    isActive: Json.boolean(j, 'isActive', true),
    sortOrder: Json.integer(j, 'sortOrder'),
    taluks: Json.integer(j, 'taluks'),
  );

  /// Record id.
  final String id;

  /// District name.
  final String name;

  /// Short code used in member IDs.
  final String code;

  /// Inactive districts are hidden from registration.
  final bool isActive;

  /// Position in lists.
  final int sortOrder;

  /// Number of taluks in the district.
  final int taluks;
}

/// 1. Data: a provider per request. `ref.invalidate` reloads it.
final AutoDisposeFutureProvider<List<ExampleDistrict>>
exampleDistrictsProvider = FutureProvider.autoDispose<List<ExampleDistrict>>(
  (Ref ref) => ref
      .watch(apiClientProvider)
      .getItems<ExampleDistrict>(
        '/admin/masters/districts',
        fromJson: ExampleDistrict.fromJson,
      ),
);

/// 2. Page: [AdminPage] + [AsyncValueView]; actions gated with [Can].
class DistrictsExamplePage extends ConsumerWidget {
  /// Creates the page.
  const DistrictsExamplePage({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    ExampleDistrict? district,
  ]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          _DistrictFormDialog(district: district),
    );
    if (saved == true) {
      ref.invalidate(exampleDistrictsProvider);
      ref.invalidate(districtsProvider); // shared lookup used by filters
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final bool canManage = can(ref, Perms.mastersManage);
    return AdminPage(
      title: 'Districts',
      maxWidth: 900,
      actions: <Widget>[
        Can(
          Perms.mastersManage,
          child: DmstButton(
            label: 'Add district',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => _edit(context, ref),
          ),
        ),
      ],
      child: AsyncValueView<List<ExampleDistrict>>(
        value: ref.watch(exampleDistrictsProvider),
        what: 'districts',
        onRetry: () => ref.invalidate(exampleDistrictsProvider),
        data: (List<ExampleDistrict> items) => AdminPanel(
          padding: EdgeInsets.zero,
          child: items.isEmpty
              ? AdminEmptyView(
                  title: 'No districts yet',
                  message: 'Districts are the first level of a family address.',
                  action: canManage
                      ? DmstButton.secondary(
                          label: 'Add district',
                          size: DmstButtonSize.md,
                          onPressed: () => _edit(context, ref),
                        )
                      : null,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final ExampleDistrict d in items)
                      ListTile(
                        title: Text(d.name),
                        subtitle: Text(
                          '${d.code}, ${d.taluks} ${d.taluks == 1 ? 'taluk' : 'taluks'}'
                          '${d.isActive ? '' : ', inactive'}',
                        ),
                        trailing: canManage
                            ? Icon(
                                LucideIcons.pencil,
                                size: 16,
                                color: t.textSecondary,
                              )
                            : null,
                        onTap: canManage ? () => _edit(context, ref, d) : null,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 3. Form: [FormSubmitController] holds the in-flight flag, the banner
/// message and the field messages the API returns in `details.fields`.
class _DistrictFormDialog extends ConsumerStatefulWidget {
  const _DistrictFormDialog({this.district});

  final ExampleDistrict? district;

  @override
  ConsumerState<_DistrictFormDialog> createState() =>
      _DistrictFormDialogState();
}

class _DistrictFormDialogState extends ConsumerState<_DistrictFormDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.district?.name,
  );
  late final TextEditingController _code = TextEditingController(
    text: widget.district?.code,
  );
  late bool _active = widget.district?.isActive ?? true;
  // Field names are the request body keys, so server messages land on them.
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'name', 'code'},
  );

  bool get _isNew => widget.district == null;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // Client checks that save a round trip; the server validates again.
    _form.clearAll();
    if (_name.text.trim().length < 2) {
      _form.setFieldError('name', 'Enter the district name.');
    }
    if (_code.text.trim().isEmpty) {
      _form.setFieldError('code', 'Enter a short code, for example BLR.');
    }
    if (_form.hasErrors) return;

    final ApiClient api = ref.read(apiClientProvider);
    final Map<String, dynamic> body = <String, dynamic>{
      'name': _name.text.trim(),
      'code': _code.text.trim().toUpperCase(),
      'sortOrder': widget.district?.sortOrder ?? 0,
      if (!_isNew) 'isActive': _active,
    };
    final bool ok = await _form.run(
      () => _isNew
          ? api.post('/admin/masters/districts', body: body)
          : api.put(
              '/admin/masters/districts/${widget.district!.id}',
              body: body,
            ),
    );
    if (!ok || !mounted) return;
    // The action keeps one name: button "Save district" → "District saved".
    showAdminMessage(context, _isNew ? 'District added' : 'District saved');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ListenableBuilder(
            listenable: _form,
            builder: (BuildContext context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _isNew ? 'Add district' : 'Edit district',
                  style: DmstTypography.title1.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 20),
                if (_form.message != null) ...<Widget>[
                  AdminInlineError(_form.message),
                  const SizedBox(height: 16),
                ],
                DmstTextField(
                  controller: _name,
                  label: 'District name',
                  required: true,
                  autofocus: true,
                  enabled: !_form.submitting,
                  errorText: _form['name'],
                  onChanged: (_) => _form.clear('name'),
                ),
                const SizedBox(height: 16),
                DmstTextField(
                  controller: _code,
                  label: 'Code',
                  required: true,
                  helperText: 'Short code used in member IDs.',
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(10),
                  ],
                  enabled: !_form.submitting,
                  errorText: _form['code'],
                  onChanged: (_) => _form.clear('code'),
                  onSubmitted: (_) => _save(),
                ),
                if (!_isNew) ...<Widget>[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text(
                      'Inactive districts cannot be chosen in new registrations.',
                    ),
                    value: _active,
                    onChanged: _form.submitting
                        ? null
                        : (bool v) => setState(() => _active = v),
                  ),
                ],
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
                      label: _isNew ? 'Add district' : 'Save district',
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
