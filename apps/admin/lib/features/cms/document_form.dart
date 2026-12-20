import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';
import 'document_schema.dart';

/// Every service, for the "featured services" picker.
final AutoDisposeFutureProvider<List<ServiceRow>> cmsAllServicesProvider =
    FutureProvider.autoDispose<List<ServiceRow>>(
      (Ref ref) async =>
          (await ref.watch(cmsRepositoryProvider).services(const ListQuery()))
              .items,
    );

/// Typed form for one CMS document, generated from its [DocSchema].
///
/// The form edits [data] in place and calls [onChanged] after every edit.
/// Give it a new [key] whenever [data] is replaced from outside (after a
/// save, a restore or a discard) so the inputs start from the new values.
class CmsDocumentForm extends ConsumerStatefulWidget {
  /// Creates the form.
  const CmsDocumentForm({
    super.key,
    required this.schema,
    required this.data,
    required this.onChanged,
    this.preview = const <String, dynamic>{},
    this.enabled = true,
    this.errors = const <String, String>{},
  });

  /// Which document.
  final DocSchema schema;

  /// The document being edited (mutated in place).
  final Map<String, dynamic> data;

  /// The server's preview of the document: image URLs next to image ids.
  final Map<String, dynamic> preview;

  /// False renders every field read-only.
  final bool enabled;

  /// Messages by field path (`address.postalCode`, `social.0.url`).
  final Map<String, String> errors;

  /// Called after every edit.
  final VoidCallback onChanged;

  @override
  ConsumerState<CmsDocumentForm> createState() => _CmsDocumentFormState();
}

class _CmsDocumentFormState extends ConsumerState<CmsDocumentForm> {
  // Bumped when a list changes shape, so item inputs are rebuilt from data.
  int _gen = 0;
  final Map<String, String> _uploadedUrls = <String, String>{};
  final Map<String, TextEditingController> _markdown =
      <String, TextEditingController>{};

  Map<String, dynamic> get _data => widget.data;
  bool get _on => widget.enabled;

  @override
  void dispose() {
    for (final TextEditingController c in _markdown.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(String path, Object? value) {
    docSet(_data, path, value);
    widget.onChanged();
  }

  List<dynamic> _list(String path) {
    final Object? v = docGet(_data, path);
    if (v is List) return v;
    final List<dynamic> fresh = <dynamic>[];
    docSet(_data, path, fresh);
    return fresh;
  }

  void _reshape(VoidCallback change) {
    setState(() {
      change();
      _gen++;
    });
    widget.onChanged();
  }

  String? _imageUrl(String path, String? id) {
    if (id == null) return null;
    final String? uploaded = _uploadedUrls[id];
    if (uploaded != null) return uploaded;
    if (docGet(widget.preview, path) != id) return null;
    final Object? url = docGet(
      widget.preview,
      path.replaceFirst(RegExp(r'Id$'), 'Url'),
    );
    return url is String ? url : null;
  }

  Widget _field(DocField f, String path) {
    final Object? v = docGet(_data, path);
    final String? error = widget.errors[path];
    switch (f) {
      case DocText():
        final String text = v is String ? v : '';
        return DmstTextField(
          key: ValueKey<String>('$path#$_gen'),
          initialValue: text,
          label: f.label,
          required: f.required,
          readOnly: !_on,
          maxLength: f.max,
          showCounter: f.lines > 1,
          minLines: f.lines > 1 ? f.lines : null,
          maxLines: f.lines > 1 ? f.lines + 5 : 1,
          keyboardType: switch (f.kind) {
            DocTextKind.url => TextInputType.url,
            DocTextKind.email => TextInputType.emailAddress,
            DocTextKind.phone => TextInputType.phone,
            DocTextKind.pin => TextInputType.number,
            DocTextKind.plain =>
              f.lines > 1 ? TextInputType.multiline : TextInputType.text,
          },
          helperText: f.helper,
          errorText: error ?? (text.trim().isEmpty ? null : f.check(text)),
          onChanged: (String s) => _set(path, s),
        );
      case DocMarkdown():
        final TextEditingController c = _markdown.putIfAbsent(
          path,
          () => TextEditingController(text: v is String ? v : ''),
        );
        return CmsMarkdownField(
          controller: c,
          label: f.label,
          enabled: _on,
          maxLength: f.max,
          errorText: error,
          helperText: f.helper,
          onChanged: (String s) => _set(path, s),
        );
      case DocColor():
        return CmsColorField(
          label: f.label,
          value: v is String ? v : null,
          nullable: f.nullable,
          enabled: _on,
          errorText: error,
          helperText: f.helper,
          onChanged: (String? hex) => _set(path, hex),
        );
      case DocImage():
        final String? id = v is String && v.isNotEmpty ? v : null;
        return CmsImageField(
          label: f.label,
          imageId: id,
          imageUrl: _imageUrl(path, id),
          purpose: f.purpose,
          enabled: _on,
          helperText: f.helper,
          errorText: error,
          onChanged: (String? newId, String? url) {
            if (newId != null && url != null) _uploadedUrls[newId] = url;
            _set(path, newId);
          },
        );
      case DocBool():
        return DmstSwitch(
          value: v == true,
          label: f.label,
          subtitle: f.helper,
          onChanged: _on ? (bool b) => _set(path, b) : null,
        );
      case DocInt():
        return DmstDropdown<int>(
          label: f.label,
          value: v is num ? v.toInt() : null,
          enabled: _on,
          helperText: f.helper,
          errorText: error,
          items: <DmstOption<int>>[
            for (int i = f.min; i <= f.max; i++)
              DmstOption<int>(value: i, label: '$i'),
          ],
          onChanged: (int? n) => _set(path, n ?? f.min),
        );
      case DocChoice():
        return DmstDropdown<String>(
          label: f.label,
          value: v is String ? v : null,
          enabled: _on,
          helperText: f.helper,
          errorText: error,
          items: <DmstOption<String>>[
            for (final (String value, String label) in f.options)
              DmstOption<String>(value: value, label: label),
          ],
          onChanged: (String? s) {
            if (s != null) _set(path, s);
          },
        );
      case DocStrings():
        return CmsStringListField(
          key: ValueKey<String>('$path#$_gen'),
          label: f.label,
          initial: <String>[
            if (v is List)
              for (final Object? e in v) '$e',
          ],
          enabled: _on,
          maxItems: f.max,
          itemMaxLength: f.itemMax,
          itemName: f.itemName,
          addLabel: 'Add ${f.itemName}',
          helperText: f.helper,
          errorFor: (int i) => widget.errors['$path.$i'],
          onChanged: (List<String> items) => _set(path, items),
        );
      case DocObjects():
        return _objects(f, path);
      case DocToggleOrder():
        return _toggleOrder(f, path);
      case DocServices():
        return _services(f, path);
    }
  }

  Widget _grid(List<DocField> fields, String prefix) => DmstFormGrid(
    children: <Widget>[
      for (final DocField f in fields)
        f.wide
            ? DmstFormSpan.full(child: _field(f, '$prefix${f.key}'))
            : _field(f, '$prefix${f.key}'),
    ],
  );

  Widget _listHeader(String label, String? helper, String? error) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: DmstTypography.label.copyWith(color: t.textPrimary)),
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              helper,
              style: DmstTypography.caption.copyWith(color: t.textSecondary),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              error,
              style: DmstTypography.caption.copyWith(color: t.danger),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _moveButtons(String what, int i, int length, List<dynamic> list) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstIconButton(
            icon: LucideIcons.arrowUp,
            tooltip: 'Move $what up',
            onPressed: i == 0
                ? null
                : () => _reshape(() => list.insert(i - 1, list.removeAt(i))),
          ),
          DmstIconButton(
            icon: LucideIcons.arrowDown,
            tooltip: 'Move $what down',
            onPressed: i == length - 1
                ? null
                : () => _reshape(() => list.insert(i + 1, list.removeAt(i))),
          ),
        ],
      );

  Widget _objects(DocObjects f, String path) {
    final DmstTokens t = context.dmst;
    final List<dynamic> items = _list(path);
    final String cap = '${f.itemName[0].toUpperCase()}${f.itemName.substring(1)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _listHeader(f.label, f.helper, widget.errors[path]),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'None yet.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
          ),
        for (int i = 0; i < items.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
            decoration: BoxDecoration(
              borderRadius: DmstRadius.brMd,
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '$cap ${i + 1}',
                        style: DmstTypography.title3.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    if (_on) ...<Widget>[
                      _moveButtons(
                        '${f.itemName} ${i + 1}',
                        i,
                        items.length,
                        items,
                      ),
                      DmstIconButton(
                        icon: LucideIcons.trash2,
                        tooltip: 'Remove ${f.itemName} ${i + 1}',
                        onPressed: () => _reshape(() => items.removeAt(i)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _grid(f.fields, '$path.$i.'),
                ),
              ],
            ),
          ),
        if (_on)
          Align(
            alignment: Alignment.centerLeft,
            child: DmstButton.text(
              label: 'Add ${f.itemName}',
              icon: LucideIcons.plus,
              size: DmstButtonSize.sm,
              onPressed: items.length >= f.max
                  ? null
                  : () => _reshape(() => items.add(cmsCloneJson(f.blank))),
            ),
          ),
      ],
    );
  }

  Widget _toggleOrder(DocToggleOrder f, String path) {
    final DmstTokens t = context.dmst;
    final List<dynamic> items = _list(path);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < items.length; i++)
          if (items[i] case final Map<dynamic, dynamic> item)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: i == items.length - 1 ? Colors.transparent : t.border,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}',
                      style: DmstTypography.monoNum.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: DmstSwitch(
                      value: item['visible'] == true,
                      label: f.names['${item['key']}'] ?? '${item['key']}',
                      subtitle: item['visible'] == true ? 'Shown' : 'Hidden',
                      onChanged: _on
                          ? (bool b) {
                              setState(() => item['visible'] = b);
                              widget.onChanged();
                            }
                          : null,
                    ),
                  ),
                  if (_on)
                    _moveButtons(
                      f.names['${item['key']}'] ?? 'section',
                      i,
                      items.length,
                      items,
                    ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _services(DocServices f, String path) {
    final DmstTokens t = context.dmst;
    final List<dynamic> ids = _list(path);
    final AsyncValue<List<ServiceRow>> all = ref.watch(cmsAllServicesProvider);
    final List<ServiceRow> services = all.valueOrNull ?? const <ServiceRow>[];
    ServiceRow? find(Object? id) {
      for (final ServiceRow s in services) {
        if (s.id == id) return s;
      }
      return null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _listHeader(f.label, f.helper, widget.errors[path]),
        if (all.hasError && !all.isLoading)
          DmstBanner(
            tone: DmstTone.danger,
            message:
                'The list of services could not be loaded. ${errorMessage(all.error!)}',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(cmsAllServicesProvider),
          ),
        if (ids.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No service is featured.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
          ),
        for (int i = 0; i < ids.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        find(ids[i])?.title ??
                            (all.isLoading
                                ? 'Loading service'
                                : 'A service that no longer exists'),
                        style: DmstTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      if (find(ids[i]) case final ServiceRow s
                          when s.status != 'PUBLISHED')
                        DmstStatusChip(
                          s.status,
                          label: 'Not published, hidden from members',
                        ),
                    ],
                  ),
                ),
                if (_on) ...<Widget>[
                  _moveButtons('service ${i + 1}', i, ids.length, ids),
                  DmstIconButton(
                    icon: LucideIcons.trash2,
                    tooltip: 'Stop featuring this service',
                    onPressed: () => _reshape(() => ids.removeAt(i)),
                  ),
                ],
              ],
            ),
          ),
        if (_on && ids.length < f.max)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: DmstSearchSelect<String>(
              key: ValueKey<String>('$path-add#$_gen'),
              hint: 'Add a published service',
              searchHint: 'Search services',
              emptyText: 'No other published service',
              value: null,
              options: <DmstOption<String>>[
                for (final ServiceRow s in services)
                  if (s.status == 'PUBLISHED' && !ids.contains(s.id))
                    DmstOption<String>(
                      value: s.id,
                      label: s.title,
                      subtitle: s.category,
                    ),
              ],
              onChanged: (String? id) {
                if (id != null) _reshape(() => ids.add(id));
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (int i = 0; i < widget.schema.sections.length; i++)
        CmsBlock(
          first: i == 0,
          title: widget.schema.sections[i].title,
          description: widget.schema.sections[i].description,
          child: _grid(widget.schema.sections[i].fields, ''),
        ),
    ],
  );
}
