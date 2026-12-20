import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_repository.dart';
import 'cms_unload_stub.dart'
    if (dart.library.js_interop) 'cms_unload_web.dart';

// ───── Unsaved changes ─────

/// Asks before throwing away edits. True when the administrator chose to
/// discard them.
Future<bool> confirmLeaveUnsaved(BuildContext context) async {
  final DmstConfirmResult r = await confirmDmst(
    context,
    title: 'Leave without saving?',
    message: 'The changes you made on this screen have not been saved.',
    confirmLabel: 'Discard changes',
    cancelLabel: 'Keep editing',
    destructive: true,
  );
  return r.confirmed;
}

/// Goes to [location]; asks first when [dirty].
Future<void> cmsGuardedGo(
  BuildContext context, {
  required bool dirty,
  required String location,
}) async {
  if (dirty && !await confirmLeaveUnsaved(context)) return;
  if (context.mounted) context.go(location);
}

/// Guards an editor with unsaved changes: back navigation asks first, and
/// the browser warns on reload or tab close.
class CmsUnsavedGuard extends StatefulWidget {
  /// Creates the guard.
  const CmsUnsavedGuard({super.key, required this.dirty, required this.child});

  /// True while there are unsaved edits.
  final bool dirty;

  /// The editor.
  final Widget child;

  @override
  State<CmsUnsavedGuard> createState() => _CmsUnsavedGuardState();
}

class _CmsUnsavedGuardState extends State<CmsUnsavedGuard> {
  bool _allow = false;

  @override
  void initState() {
    super.initState();
    setLeaveWarning(widget.dirty);
  }

  @override
  void didUpdateWidget(CmsUnsavedGuard old) {
    super.didUpdateWidget(old);
    if (old.dirty != widget.dirty) setLeaveWarning(widget.dirty);
  }

  @override
  void dispose() {
    setLeaveWarning(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.dirty || _allow,
    onPopInvokedWithResult: (bool didPop, Object? _) async {
      if (didPop) return;
      if (!await confirmLeaveUnsaved(context) || !context.mounted) return;
      setState(() => _allow = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    },
    child: widget.child,
  );
}

// ───── Layout ─────

/// Main column with a narrower side column; stacked below [breakpoint].
class CmsTwoColumn extends StatelessWidget {
  /// Creates the layout.
  const CmsTwoColumn({
    super.key,
    required this.main,
    required this.side,
    this.breakpoint = 900,
    this.sideFirstWhenStacked = false,
  });

  /// Wide column.
  final Widget main;

  /// Narrow column (state, actions, history).
  final Widget side;

  /// Width below which the columns stack.
  final double breakpoint;

  /// Puts [side] above [main] on narrow widths, so state and actions stay
  /// near the top.
  final bool sideFirstWhenStacked;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) => c.maxWidth < breakpoint
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: sideFirstWhenStacked
                ? <Widget>[side, const SizedBox(height: 16), main]
                : <Widget>[main, const SizedBox(height: 16), side],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 7, child: main),
              const SizedBox(width: 20),
              Expanded(flex: 3, child: side),
            ],
          ),
  );
}

/// Banner for administrators who may look but not change.
class CmsReadOnlyBanner extends StatelessWidget {
  /// Creates the banner. [what] completes "You can view … but not change it."
  const CmsReadOnlyBanner(this.what, {super.key, this.needs});

  /// "this page", "branding".
  final String what;

  /// Name of the missing permission, in words.
  final String? needs;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DmstBanner(
      icon: LucideIcons.lock,
      message:
          'You can view $what but not change it.'
          '${needs == null ? '' : ' Changing it needs the "$needs" permission.'}'
          ' Ask an administrator who manages roles for access.',
    ),
  );
}

/// Chip for content whose saved draft differs from what members see.
class CmsUnpublishedChip extends StatelessWidget {
  /// Creates the chip.
  const CmsUnpublishedChip({super.key});

  @override
  Widget build(BuildContext context) => const DmstStatusChip.tone(
    label: 'Unpublished changes',
    tone: DmstTone.warning,
  );
}

/// Title, optional description and content, separated from the previous
/// block by a hairline. For form blocks that are not a field grid.
class CmsBlock extends StatelessWidget {
  /// Creates the block.
  const CmsBlock({
    super.key,
    required this.title,
    required this.child,
    this.description,
    this.first = false,
  });

  /// Block heading.
  final String title;

  /// One line under the heading.
  final String? description;

  /// Content.
  final Widget child;

  /// True for the first block of a panel (no divider above).
  final bool first;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!first) ...<Widget>[
          const SizedBox(height: 24),
          Divider(height: 1, color: t.border),
          const SizedBox(height: 24),
        ],
        Semantics(
          header: true,
          child: Text(
            title,
            style: DmstTypography.title2.copyWith(color: t.textPrimary),
          ),
        ),
        if (description != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            description!,
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
        ],
        const SizedBox(height: 16),
        child,
      ],
    );
  }
}

// ───── Markdown ─────

/// Markdown editor with a live preview: side by side when there is room,
/// "Write" and "Preview" tabs otherwise.
class CmsMarkdownField extends StatefulWidget {
  /// Creates the field.
  const CmsMarkdownField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.required = false,
    this.errorText,
    this.helperText,
    this.maxLength,
    this.minLines = 12,
    this.maxLines = 28,
    this.sideBySide = true,
    this.onChanged,
  });

  /// Text being edited.
  final TextEditingController controller;

  /// Field label.
  final String label;

  /// False shows the text read-only.
  final bool enabled;

  /// Marks the label as required.
  final bool required;

  /// Message under the editor.
  final String? errorText;

  /// Hint under the editor.
  final String? helperText;

  /// Character limit.
  final int? maxLength;

  /// Editor height in lines.
  final int minLines;

  /// Editor grows to this many lines, then scrolls.
  final int maxLines;

  /// False always uses tabs (dialogs, short fields).
  final bool sideBySide;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  @override
  State<CmsMarkdownField> createState() => _CmsMarkdownFieldState();
}

class _CmsMarkdownFieldState extends State<CmsMarkdownField> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(CmsMarkdownField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Widget editor = DmstTextArea(
      controller: widget.controller,
      label: widget.label,
      required: widget.required,
      readOnly: !widget.enabled,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      errorText: widget.errorText,
      helperText:
          widget.helperText ??
          'Markdown: ## heading, **bold**, - list item, [link text](https://…).',
      onChanged: widget.onChanged,
    );
    final Widget preview = CmsMarkdownPreview(
      widget.controller.text,
      minHeight: widget.minLines * 21.0 + 24,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        if (widget.sideBySide && c.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: editor),
              const SizedBox(width: 16),
              Expanded(
                child: DmstLabeled(label: 'Preview', child: preview),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DmstTabs(
              tabs: const <DmstTab>[DmstTab('Write'), DmstTab('Preview')],
              index: _tab,
              onChanged: (int i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 12),
            if (_tab == 0)
              editor
            else
              DmstLabeled(label: '${widget.label} preview', child: preview),
          ],
        );
      },
    );
  }
}

/// Bordered box showing Markdown as members will read it.
class CmsMarkdownPreview extends StatelessWidget {
  /// Creates the preview of [text].
  const CmsMarkdownPreview(this.text, {super.key, this.minHeight = 120});

  /// Markdown source.
  final String text;

  /// Minimum box height.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: t.border),
      ),
      child: text.trim().isEmpty
          ? Text(
              'Nothing to preview yet. The text appears here as members will read it.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          : DmstMarkdown(text),
    );
  }
}

// ───── Image upload ─────

/// Picks an image, uploads it through `POST /admin/uploads` and reports the
/// upload id. Shows a thumbnail of the current image.
class CmsImageField extends ConsumerStatefulWidget {
  /// Creates the field.
  const CmsImageField({
    super.key,
    required this.label,
    required this.imageId,
    required this.imageUrl,
    required this.onChanged,
    this.purpose = 'content',
    this.enabled = true,
    this.helperText,
    this.errorText,
  });

  /// Field label.
  final String label;

  /// Current upload id.
  final String? imageId;

  /// URL of the current image, for the thumbnail.
  final String? imageUrl;

  /// Called with the new id and URL (both null when removed).
  final void Function(String? id, String? url) onChanged;

  /// `purpose` label stored with the upload.
  final String purpose;

  /// False hides the pick and remove actions.
  final bool enabled;

  /// Hint under the field.
  final String? helperText;

  /// Server message for this field.
  final String? errorText;

  @override
  ConsumerState<CmsImageField> createState() => _CmsImageFieldState();
}

class _CmsImageFieldState extends ConsumerState<CmsImageField> {
  static const int _maxBytes = 5 * 1024 * 1024;

  double? _progress;
  String? _error;
  String? _name;
  String? _info;

  Future<void> _pick() async {
    final PickedUpload? file;
    try {
      file = await ref.read(cmsImagePickerProvider)();
    } on Object {
      if (mounted) {
        setState(() => _error = 'The file could not be read. Choose it again.');
      }
      return;
    }
    if (file == null || !mounted) return;
    if (file.size > _maxBytes) {
      setState(
        () => _error =
            'This file is ${DmstFormat.fileSize(file!.size)}. Choose an image of 5 MB or less.',
      );
      return;
    }
    setState(() {
      _error = null;
      _progress = 0;
    });
    try {
      final Map<String, dynamic> res = await ref
          .read(cmsRepositoryProvider)
          .upload(
            file,
            purpose: widget.purpose,
            onProgress: (int sent, int total) {
              if (mounted && total > 0) {
                setState(() => _progress = sent / total);
              }
            },
          );
      if (!mounted) return;
      final int? w = Json.intOrNull(res, 'width');
      final int? h = Json.intOrNull(res, 'height');
      setState(() {
        _progress = null;
        _name = file!.name;
        _info = <String>[
          DmstFormat.fileSize(Json.intOrNull(res, 'size') ?? file.size),
          if (w != null && h != null) '$w × $h px',
        ].join(', ');
      });
      widget.onChanged(Json.string(res, 'id'), Json.stringOrNull(res, 'url'));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = errorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool has = widget.imageId != null;
    final Widget field = DmstFileUploadField(
      label: widget.label,
      optional: true,
      fileName: has ? (_name ?? 'Image uploaded') : null,
      fileInfo: has ? _info : null,
      progress: _progress,
      errorText: _error ?? widget.errorText,
      helperText: widget.helperText ?? 'PNG, JPG, WebP or ICO, up to 5 MB.',
      placeholder: 'No image chosen',
      pickLabel: 'Choose image',
      replaceLabel: 'Replace image',
      enabled: widget.enabled,
      onPick: widget.enabled ? _pick : null,
      onRemove: widget.enabled && has
          ? () {
              setState(() {
                _name = null;
                _info = null;
                _error = null;
              });
              widget.onChanged(null, null);
            }
          : null,
    );
    if (!has || widget.imageUrl == null) return field;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Container(
          width: 64,
          height: 64,
          margin: const EdgeInsets.only(right: 12, bottom: 22),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: t.background,
            borderRadius: DmstRadius.brMd,
            border: Border.all(color: t.border),
          ),
          child: Image.network(
            widget.imageUrl!,
            fit: BoxFit.contain,
            semanticLabel: '${widget.label}, current image',
            errorBuilder: (BuildContext context, Object e, StackTrace? s) =>
                Icon(LucideIcons.imageOff, size: 20, color: t.textSecondary),
          ),
        ),
        Expanded(child: field),
      ],
    );
  }
}

// ───── List of short texts ─────

/// Editable, reorderable list of one-line texts (benefits, documents…).
/// Give it a new [key] to reset it from outside.
class CmsStringListField extends StatefulWidget {
  /// Creates the field.
  const CmsStringListField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.enabled = true,
    this.maxItems = 30,
    this.itemMaxLength = 300,
    this.addLabel = 'Add item',
    this.itemName = 'item',
    this.helperText,
    this.errorFor,
  });

  /// Field label.
  final String label;

  /// Starting items.
  final List<String> initial;

  /// Called with every item (blank ones included) after each change.
  final ValueChanged<List<String>> onChanged;

  /// False shows the list read-only.
  final bool enabled;

  /// Most items allowed.
  final int maxItems;

  /// Longest item allowed.
  final int itemMaxLength;

  /// Label of the add button ("Add benefit").
  final String addLabel;

  /// Singular noun for tooltips ("benefit").
  final String itemName;

  /// Hint under the label.
  final String? helperText;

  /// Server message for the item at an index.
  final String? Function(int index)? errorFor;

  @override
  State<CmsStringListField> createState() => _CmsStringListFieldState();
}

class _CmsStringListFieldState extends State<CmsStringListField> {
  late final List<TextEditingController> _items = <TextEditingController>[
    for (final String s in widget.initial) TextEditingController(text: s),
  ];

  @override
  void dispose() {
    for (final TextEditingController c in _items) {
      c.dispose();
    }
    super.dispose();
  }

  void _emit() => widget.onChanged(
    _items.map((TextEditingController c) => c.text).toList(),
  );

  void _move(int i, int by) {
    setState(() => _items.insert(i + by, _items.removeAt(i)));
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool on = widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DmstFieldLabel(widget.label, optional: true),
        if (widget.helperText != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.helperText!,
              style: DmstTypography.caption.copyWith(color: t.textSecondary),
            ),
          ),
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              on ? 'None yet.' : 'None.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
          ),
        for (int i = 0; i < _items.length; i++)
          Padding(
            key: ObjectKey(_items[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: DmstTextField(
                    controller: _items[i],
                    readOnly: !on,
                    maxLength: widget.itemMaxLength,
                    errorText: widget.errorFor?.call(i),
                    onChanged: (_) => _emit(),
                  ),
                ),
                if (on) ...<Widget>[
                  const SizedBox(width: 4),
                  DmstIconButton(
                    icon: LucideIcons.arrowUp,
                    tooltip: 'Move ${widget.itemName} ${i + 1} up',
                    onPressed: i == 0 ? null : () => _move(i, -1),
                  ),
                  DmstIconButton(
                    icon: LucideIcons.arrowDown,
                    tooltip: 'Move ${widget.itemName} ${i + 1} down',
                    onPressed: i == _items.length - 1
                        ? null
                        : () => _move(i, 1),
                  ),
                  DmstIconButton(
                    icon: LucideIcons.trash2,
                    tooltip: 'Remove ${widget.itemName} ${i + 1}',
                    onPressed: () {
                      setState(() => _items.removeAt(i).dispose());
                      _emit();
                    },
                  ),
                ],
              ],
            ),
          ),
        if (on)
          Align(
            alignment: Alignment.centerLeft,
            child: DmstButton.text(
              label: widget.addLabel,
              icon: LucideIcons.plus,
              size: DmstButtonSize.sm,
              onPressed: _items.length >= widget.maxItems
                  ? null
                  : () {
                      setState(() => _items.add(TextEditingController()));
                      _emit();
                    },
            ),
          ),
      ],
    );
  }
}

// ───── Colour ─────

/// `#RRGGBB` for [c].
String cmsHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Parses `#RRGGBB` only (what the API accepts); null otherwise.
Color? cmsParseHex(String? hex) =>
    hex != null && RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex.trim())
    ? DmstBrand.parseHex(hex.trim())
    : null;

/// How labels read on a fill colour, by the design system's rule: white or
/// Midnight Navy, whichever contrasts more.
class CmsContrast {
  /// Evaluates [fill].
  CmsContrast(Color fill)
    : onColor = DmstColors.onColor(fill),
      ratio = DmstColors.contrast(DmstColors.onColor(fill), fill);

  /// Label colour the theme will use on the fill.
  final Color onColor;

  /// WCAG contrast ratio of that label.
  final double ratio;

  /// At least 4.5:1 (AA for text).
  bool get passes => ratio >= 4.5;

  /// "white" or "navy".
  String get onName => onColor == DmstColors.white ? 'white' : 'navy';

  /// One sentence for under the field.
  String get sentence => passes
      ? 'Labels on this colour are $onName, contrast ${ratio.toStringAsFixed(1)}:1.'
      : 'Neither white nor navy labels reach 4.5:1 on this colour '
            '(best ${ratio.toStringAsFixed(1)}:1). Choose a darker or lighter shade.';
}

/// Colour input: hex text, preset swatches, a picker dialog and a live
/// swatch showing the label colour the theme will choose.
class CmsColorField extends StatefulWidget {
  /// Creates the field.
  const CmsColorField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.nullable = false,
    this.enabled = true,
    this.errorText,
    this.helperText,
  });

  /// Field label.
  final String label;

  /// `#RRGGBB`, or null when not set.
  final String? value;

  /// Called with the text as typed (null when cleared and [nullable]).
  final ValueChanged<String?> onChanged;

  /// True when "no colour" is allowed.
  final bool nullable;

  /// False shows the colour read-only.
  final bool enabled;

  /// Server message.
  final String? errorText;

  /// Hint (what the colour is used for).
  final String? helperText;

  /// Design-system colours offered as one-tap choices.
  static const List<(String, Color)> presets = <(String, Color)>[
    ('Midnight navy', DmstColors.navy),
    ('Royal blue', DmstColors.royal),
    ('Electric blue', DmstColors.electric),
    ('Premium violet', DmstColors.violet),
    ('Soft cyan', DmstColors.cyan),
    ('Green', DmstColors.success),
    ('Amber', DmstColors.warning),
    ('Red', DmstColors.danger),
  ];

  @override
  State<CmsColorField> createState() => _CmsColorFieldState();
}

class _CmsColorFieldState extends State<CmsColorField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value ?? '',
  );

  @override
  void didUpdateWidget(CmsColorField old) {
    super.didUpdateWidget(old);
    final String v = widget.value ?? '';
    if (v != _text.text) _text.text = v;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _set(String? hex) {
    _text.text = hex ?? '';
    widget.onChanged(hex);
  }

  Future<void> _openPicker(Color start) async {
    final Color? picked = await showDmstDialog<Color>(
      context: context,
      builder: (BuildContext context) =>
          _ColorPickerDialog(title: widget.label, start: start),
    );
    if (picked != null) _set(cmsHex(picked));
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String raw = _text.text.trim();
    final Color? color = cmsParseHex(raw);
    final CmsContrast? contrast = color == null ? null : CmsContrast(color);
    final String? localError = raw.isEmpty
        ? (widget.nullable ? null : 'Enter a colour like #2864F0.')
        : (color == null ? 'Use six hex digits after #, like #2864F0.' : null);

    final Widget swatch = Tooltip(
      message: widget.enabled ? 'Pick ${widget.label.toLowerCase()}' : '',
      child: Semantics(
        button: widget.enabled,
        label: 'Pick ${widget.label.toLowerCase()}',
        child: InkWell(
          borderRadius: DmstRadius.brMd,
          onTap: widget.enabled
              ? () => _openPicker(color ?? DmstColors.royal)
              : null,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color ?? t.background,
              borderRadius: DmstRadius.brMd,
              border: Border.all(color: t.border),
            ),
            child: color == null
                ? Icon(LucideIcons.pipette, size: 18, color: t.textSecondary)
                : Text(
                    'Aa',
                    style: DmstTypography.bodyStrong.copyWith(
                      color: contrast!.onColor,
                    ),
                  ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DmstFieldLabel(
          widget.label,
          required: !widget.nullable,
          optional: widget.nullable,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            swatch,
            const SizedBox(width: 8),
            Expanded(
              child: DmstTextField(
                controller: _text,
                hint: widget.nullable ? 'Not set' : '#2864F0',
                readOnly: !widget.enabled,
                maxLength: 7,
                errorText: widget.errorText ?? localError,
                helperText: contrast?.sentence ?? widget.helperText,
                onChanged: (String v) {
                  final String s = v.trim();
                  widget.onChanged(s.isEmpty && widget.nullable ? null : s);
                  setState(() {});
                },
              ),
            ),
          ],
        ),
        if (contrast != null && !contrast.passes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: DmstStatusChip.tone(
              label: 'Low contrast',
              tone: DmstTone.warning,
            ),
          ),
        if (widget.enabled) ...<Widget>[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final (String name, Color c) in CmsColorField.presets)
                Tooltip(
                  message: '$name ${cmsHex(c)}',
                  child: Semantics(
                    button: true,
                    label: 'Use $name',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _set(cmsHex(c)),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: color == c ? t.textPrimary : t.border,
                            width: color == c ? 2 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.nullable && raw.isNotEmpty)
                DmstButton.text(
                  label: 'Clear colour',
                  size: DmstButtonSize.sm,
                  onPressed: () => _set(null),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.start});

  final String title;
  final Color start;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSLColor _hsl = HSLColor.fromColor(widget.start);

  Widget _slider(
    String label,
    double value,
    double max,
    String shown,
    ValueChanged<double> onChanged,
  ) {
    final DmstTokens t = context.dmst;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: DmstTypography.label.copyWith(color: t.textPrimary),
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            max: max,
            label: shown,
            semanticFormatterCallback: (_) => '$label $shown',
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            shown,
            textAlign: TextAlign.end,
            style: DmstTypography.caption.copyWith(color: t.textSecondary),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color c = _hsl.toColor();
    final CmsContrast contrast = CmsContrast(c);
    return DmstDialog(
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              borderRadius: DmstRadius.brMd,
              border: Border.all(color: t.border),
            ),
            child: Text(
              '${cmsHex(c)}  Button label',
              style: DmstTypography.bodyStrong.copyWith(
                color: contrast.onColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            contrast.sentence,
            style: DmstTypography.caption.copyWith(
              color: contrast.passes ? t.textSecondary : t.onSoft(t.warning),
            ),
          ),
          const SizedBox(height: 12),
          _slider(
            'Hue',
            _hsl.hue,
            360,
            '${_hsl.hue.round()}°',
            (double v) => setState(() => _hsl = _hsl.withHue(v)),
          ),
          _slider(
            'Saturation',
            _hsl.saturation,
            1,
            '${(_hsl.saturation * 100).round()}%',
            (double v) => setState(() => _hsl = _hsl.withSaturation(v)),
          ),
          _slider(
            'Lightness',
            _hsl.lightness,
            1,
            '${(_hsl.lightness * 100).round()}%',
            (double v) => setState(() => _hsl = _hsl.withLightness(v)),
          ),
        ],
      ),
      actions: <Widget>[
        DmstButton.text(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        DmstButton(
          label: 'Use this colour',
          size: DmstButtonSize.md,
          onPressed: () => Navigator.of(context).pop(c),
        ),
      ],
    );
  }
}
