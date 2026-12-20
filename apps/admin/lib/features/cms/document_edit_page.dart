import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';
import 'document_form.dart';
import 'document_schema.dart';

/// Document editor — `/cms/documents/:key` (organisation details, branding,
/// home screen, footer).
///
/// "Save draft" stores the form; "Publish" makes the saved draft the version
/// members see and adds it to the version history; "Discard draft" returns
/// the draft to the published version.
class DocumentEditPage extends ConsumerWidget {
  /// Creates the page.
  const DocumentEditPage({super.key, required this.docKey});

  /// `organization`, `branding`, `home` or `footer`.
  final String docKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DocSchema? schema = cmsDocSchemas[docKey];
    if (schema == null) {
      return AdminPage(
        title: 'Edit document',
        child: AdminEmptyView(
          icon: LucideIcons.fileSearch,
          title: 'This content does not exist',
          message:
              'The link may be incomplete. Choose the content to edit from the list.',
          action: DmstButton.secondary(
            label: 'Go to branding and documents',
            size: DmstButtonSize.md,
            onPressed: () => context.go('/cms/documents'),
          ),
        ),
      );
    }
    final AsyncValue<CmsDocument> doc = ref.watch(cmsDocumentProvider(docKey));
    if (doc.hasValue && !doc.hasError) {
      final CmsDocument d = doc.requireValue;
      // A new key after every save, publish or restore resets the form to
      // the stored draft.
      return _DocumentEditor(
        key: ValueKey<String>(
          '${d.key}-${d.updatedAt}-${d.publishedVersion}-${d.hasUnpublishedChanges}',
        ),
        doc: d,
        schema: schema,
      );
    }
    return AdminPage(
      title: schema.title,
      child: AsyncValueView<CmsDocument>(
        value: doc,
        what: schema.title.toLowerCase(),
        onRetry: () => ref.invalidate(cmsDocumentProvider(docKey)),
        data: (CmsDocument _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _DocumentEditor extends ConsumerStatefulWidget {
  const _DocumentEditor({super.key, required this.doc, required this.schema});

  final CmsDocument doc;
  final DocSchema schema;

  @override
  ConsumerState<_DocumentEditor> createState() => _DocumentEditorState();
}

class _DocumentEditorState extends ConsumerState<_DocumentEditor> {
  late Map<String, dynamic> _work = _freshDraft();
  late final String _stored = cmsCanonicalJson(_freshDraft());
  Map<String, String> _errors = const <String, String>{};
  String? _message;
  bool _saving = false;
  bool _busy = false;
  int _formGen = 0;

  CmsDocument get _doc => widget.doc;

  /// An editable copy of the stored draft.
  Map<String, dynamic> _freshDraft() {
    final Map<String, dynamic> copy =
        cmsCloneJson(widget.doc.draft)! as Map<String, dynamic>;
    docNormalize(widget.schema, copy);
    return copy;
  }

  String get _key => _doc.key;
  String get _name => widget.schema.title;
  bool get _dirty => cmsCanonicalJson(_work) != _stored;

  void _reload() {
    ref.invalidate(cmsDocumentProvider(_key));
    ref.invalidate(cmsRevisionsProvider(_key));
    ref.invalidate(cmsDocumentsProvider);
  }

  /// Saves the draft; true on success.
  Future<bool> _saveDraft({bool announce = true}) async {
    final Map<String, String> local = docValidate(widget.schema, _work);
    if (local.isNotEmpty) {
      setState(() {
        _errors = local;
        _message =
            'Some fields need correcting before the draft can be saved. They are marked below.';
      });
      return false;
    }
    setState(() {
      _saving = true;
      _errors = const <String, String>{};
      _message = null;
    });
    try {
      await ref.read(cmsRepositoryProvider).saveDocumentDraft(_key, _work);
      if (!mounted) return true;
      if (announce) {
        showAdminMessage(context, 'Draft saved');
        _reload();
      }
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      setState(() {
        _errors = e.fieldErrors;
        _message = e.fieldErrors.isEmpty
            ? e.message
            : 'Some fields need correcting before the draft can be saved. They are marked below.';
      });
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish() async {
    final bool saveFirst = _dirty || _doc.updatedAt == null;
    final String effect = _key == 'branding'
        ? 'The member app and this portal switch to these names, logos and colours straight away.'
        : 'Members see this content in the app straight away.';
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Publish ${_name.toLowerCase()}?',
      message: saveFirst && _dirty
          ? 'Your changes are saved first. $effect'
          : effect,
      confirmLabel: 'Publish',
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      if (saveFirst && !await _saveDraft(announce: false)) return;
      await ref.read(cmsRepositoryProvider).publishDocument(_key);
      if (!mounted) return;
      showAdminMessage(context, '$_name published');
      if (_key == 'branding') ref.invalidate(brandingProvider);
      _reload();
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard() async {
    final bool serverDraft =
        _doc.hasUnpublishedChanges && _doc.publishedVersion > 0;
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Discard draft?',
      message: serverDraft
          ? 'The draft goes back to published version ${_doc.publishedVersion}. '
                'Every change made since then is lost.'
          : 'The changes you have not saved are lost.',
      confirmLabel: 'Discard draft',
      destructive: true,
    );
    if (!r.confirmed || !mounted) return;
    if (!serverDraft) {
      setState(() {
        _work = _freshDraft();
        _errors = const <String, String>{};
        _message = null;
        _formGen++;
      });
      showAdminMessage(context, 'Draft discarded');
      return;
    }
    setState(() => _busy = true);
    try {
      // There is no discard endpoint: restoring the published version into
      // the draft has the same result.
      await ref
          .read(cmsRepositoryProvider)
          .restoreRevision(_key, _doc.publishedVersion);
      if (!mounted) return;
      showAdminMessage(context, 'Draft discarded');
      _reload();
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(CmsRevision rev) async {
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Restore version ${rev.version} as the draft?',
      message:
          'The current draft${_dirty ? ', including your unsaved changes,' : ''} is replaced by version ${rev.version}. '
          'Nothing changes for members until you publish.',
      confirmLabel: 'Restore as draft',
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(cmsRepositoryProvider).restoreRevision(_key, rev.version);
      if (!mounted) return;
      showAdminMessage(context, 'Version ${rev.version} restored as draft');
      _reload();
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view(CmsRevision rev, bool canEdit) async {
    final bool? restore = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _RevisionDialog(
        schema: widget.schema,
        revision: rev,
        canRestore: canEdit,
      ),
    );
    if (restore == true && mounted) await _restore(rev);
  }

  @override
  Widget build(BuildContext context) {
    final bool brandingOk = _key != 'branding' || can(ref, Perms.cmsBranding);
    final bool canEdit = can(ref, Perms.cmsEdit) && brandingOk;
    final bool canPublish = can(ref, Perms.cmsPublish) && brandingOk;
    final bool dirty = _dirty;
    final bool working = _saving || _busy;
    final bool publishable =
        canPublish &&
        (_doc.hasUnpublishedChanges || dirty || _doc.publishedVersion == 0);
    final bool savePrimary = dirty || !publishable;
    final bool discardable =
        canEdit && (dirty || (_doc.hasUnpublishedChanges && _doc.publishedVersion > 0));

    final Widget main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!canEdit)
          CmsReadOnlyBanner(
            _name.toLowerCase(),
            needs: !can(ref, Perms.cmsEdit)
                ? 'Edit content drafts'
                : 'Change branding',
          ),
        if (_message != null) ...<Widget>[
          AdminInlineError(_message),
          const SizedBox(height: 16),
        ],
        AdminPanel(
          child: CmsDocumentForm(
            key: ValueKey<int>(_formGen),
            schema: widget.schema,
            data: _work,
            preview: _doc.preview,
            enabled: canEdit && !working,
            errors: _errors,
            onChanged: () => setState(() {
              if (_errors.isNotEmpty) {
                _errors = docValidate(widget.schema, _work);
                if (_errors.isEmpty) _message = null;
              }
            }),
          ),
        ),
      ],
    );

    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_key == 'branding') ...<Widget>[
          AdminPanel(
            title: 'Preview',
            child: CmsBrandPreview(
              data: _work,
              logoUrl: _doc.preview['logoUrl'] as String?,
            ),
          ),
          const SizedBox(height: 16),
        ],
        AdminPanel(
          title: 'Publishing',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AdminDetailRow(
                'Published',
                _doc.publishedVersion == 0
                    ? 'Not published yet'
                    : 'Version ${_doc.publishedVersion}, ${DmstFormat.dateTime(_doc.publishedAt)}',
              ),
              AdminDetailRow.widget(
                'Draft',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: dirty
                      ? const DmstStatusChip.tone(
                          label: 'Unsaved changes',
                          tone: DmstTone.warning,
                        )
                      : _doc.hasUnpublishedChanges
                      ? const CmsUnpublishedChip()
                      : const DmstStatusChip.tone(
                          label: 'Same as published',
                          tone: DmstTone.neutral,
                        ),
                ),
              ),
              AdminDetailRow(
                'Draft saved',
                DmstFormat.dateTime(_doc.updatedAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AdminPanel(
          title: 'Version history',
          child: _History(
            docKey: _key,
            current: _doc.publishedVersion,
            busy: working,
            onView: (CmsRevision rev) => _view(rev, canEdit),
          ),
        ),
      ],
    );

    return CmsUnsavedGuard(
      dirty: dirty,
      child: AdminPage(
        title: _name,
        subtitle: widget.schema.summary,
        actions: <Widget>[
          DmstButton.text(
            label: 'Back to documents',
            onPressed: working
                ? null
                : () => cmsGuardedGo(
                    context,
                    dirty: dirty,
                    location: '/cms/documents',
                  ),
          ),
          if (canEdit)
            DmstButton.text(
              label: 'Discard draft',
              onPressed: working || !discardable ? null : _discard,
            ),
          if (canEdit)
            DmstButton(
              label: 'Save draft',
              variant: savePrimary
                  ? DmstButtonVariant.primary
                  : DmstButtonVariant.secondary,
              size: DmstButtonSize.md,
              loading: _saving && !_busy,
              onPressed: working || !dirty ? null : () => _saveDraft(),
            ),
          if (canPublish)
            DmstButton(
              label: 'Publish',
              variant: savePrimary
                  ? DmstButtonVariant.secondary
                  : DmstButtonVariant.primary,
              size: DmstButtonSize.md,
              loading: _busy,
              tooltip: publishable
                  ? null
                  : 'The draft is the same as the published version',
              onPressed: working || !publishable || (dirty && !canEdit)
                  ? null
                  : _publish,
            ),
        ],
        child: CmsTwoColumn(main: main, side: side),
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History({
    required this.docKey,
    required this.current,
    required this.busy,
    required this.onView,
  });

  final String docKey;
  final int current;
  final bool busy;
  final void Function(CmsRevision rev) onView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final AsyncValue<List<CmsRevision>> revs = ref.watch(
      cmsRevisionsProvider(docKey),
    );
    if (revs.hasError && !revs.isLoading) {
      return DmstErrorState(
        compact: true,
        message: errorMessage(revs.error!),
        onRetry: () => ref.invalidate(cmsRevisionsProvider(docKey)),
      );
    }
    final List<CmsRevision>? items = revs.valueOrNull;
    if (items == null) {
      return const AdminLoadingView(padding: EdgeInsets.all(16));
    }
    if (items.isEmpty) {
      return Text(
        'No versions yet. Each publish adds one here.',
        style: DmstTypography.body.copyWith(color: t.textSecondary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final CmsRevision r in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            'Version ${r.version}',
                            style: DmstTypography.bodyStrong.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                          if (r.version == current)
                            const DmstStatusChip('PUBLISHED'),
                        ],
                      ),
                      Text(
                        '${DmstFormat.dateTime(r.publishedAt)}'
                        '${r.publishedBy == null ? '' : ' by ${r.publishedBy}'}',
                        style: DmstTypography.caption.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                DmstButton.text(
                  label: 'View',
                  size: DmstButtonSize.sm,
                  tooltip: 'View version ${r.version}',
                  onPressed: busy ? null : () => onView(r),
                ),
              ],
            ),
          ),
        if (items.length >= 50)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'The 50 most recent versions are listed.',
              style: DmstTypography.caption.copyWith(color: t.textSecondary),
            ),
          ),
      ],
    );
  }
}

class _RevisionDialog extends StatelessWidget {
  const _RevisionDialog({
    required this.schema,
    required this.revision,
    required this.canRestore,
  });

  final DocSchema schema;
  final CmsRevision revision;
  final bool canRestore;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '${schema.title}, version ${revision.version}',
                          style: DmstTypography.title1.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        Text(
                          'Published ${DmstFormat.dateTime(revision.publishedAt)}'
                          '${revision.publishedBy == null ? '' : ' by ${revision.publishedBy}'}',
                          style: DmstTypography.body.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DmstIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: t.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: CmsDocumentForm(
                  schema: schema,
                  data: cmsCloneJson(revision.data)! as Map<String, dynamic>,
                  enabled: false,
                  onChanged: () {},
                ),
              ),
            ),
            Divider(height: 1, color: t.border),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  DmstButton.text(
                    label: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  if (canRestore)
                    DmstButton(
                      label: 'Restore as draft',
                      size: DmstButtonSize.md,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live sample of the branding draft: logo tile, names, a primary button and
/// a link, coloured the way the theme will colour them.
class CmsBrandPreview extends StatelessWidget {
  /// Creates the preview of the branding document [data].
  const CmsBrandPreview({super.key, required this.data, this.logoUrl});

  /// Branding draft.
  final Map<String, dynamic> data;

  /// URL of the saved logo, when it is still the one in [data].
  final String? logoUrl;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Color primary =
        cmsParseHex(data['primaryColor'] as String?) ?? DmstColors.navy;
    final Color secondary =
        cmsParseHex(data['secondaryColor'] as String?) ?? DmstColors.royal;
    final Color accent =
        cmsParseHex(data['accentColor'] as String?) ?? DmstColors.violet;
    final CmsContrast onPrimary = CmsContrast(primary);
    final double linkContrast = DmstColors.contrast(
      secondary,
      DmstColors.surface,
    );
    final String app = '${data['appName'] ?? ''}'.trim();
    final String tagline = '${data['tagline'] ?? ''}'.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: DmstColors.surface,
            borderRadius: DmstRadius.brMd,
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: DmstRadius.brMd,
                    ),
                    child: logoUrl != null && data['logoId'] != null
                        ? Image.network(
                            logoUrl!,
                            fit: BoxFit.contain,
                            semanticLabel: 'Logo',
                            errorBuilder:
                                (BuildContext c, Object e, StackTrace? s) =>
                                    Icon(
                                      LucideIcons.users,
                                      size: 22,
                                      color: onPrimary.onColor,
                                    ),
                          )
                        : Icon(
                            LucideIcons.users,
                            size: 22,
                            color: onPrimary.onColor,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          app.isEmpty ? 'App name' : app,
                          style: DmstTypography.title2.copyWith(
                            color: DmstColors.textPrimary,
                          ),
                        ),
                        if (tagline.isNotEmpty)
                          Text(
                            tagline,
                            style: DmstTypography.caption.copyWith(
                              color: DmstColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: DmstRadius.brMd,
                ),
                child: Text(
                  'Primary button',
                  style: DmstTypography.buttonMedium.copyWith(
                    color: onPrimary.onColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Link and selection',
                    style: DmstTypography.bodyStrong.copyWith(
                      color: secondary,
                      decoration: TextDecoration.underline,
                      decorationColor: secondary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: DmstColors.soft(accent, DmstColors.surface),
                      borderRadius: DmstRadius.brXs,
                    ),
                    child: Text(
                      'Accent',
                      style: DmstTypography.caption.copyWith(
                        color: Color.lerp(accent, DmstColors.textPrimary, 0.28),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Button: ${onPrimary.sentence}',
          style: DmstTypography.caption.copyWith(
            color: onPrimary.passes ? t.textSecondary : t.onSoft(t.warning),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          linkContrast >= 3
              ? 'Secondary colour on white: contrast ${linkContrast.toStringAsFixed(1)}:1.'
              : 'Secondary colour on white: contrast ${linkContrast.toStringAsFixed(1)}:1. '
                    'Below 3:1 it is hard to see as focus and selection; choose a darker shade.',
          style: DmstTypography.caption.copyWith(
            color: linkContrast >= 3 ? t.textSecondary : t.onSoft(t.warning),
          ),
        ),
      ],
    );
  }
}
