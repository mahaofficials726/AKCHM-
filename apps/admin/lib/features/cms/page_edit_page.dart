import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';

/// Page editor — `/cms/pages/new` and `/cms/pages/:id`.
///
/// Saving stores the draft only; members keep seeing the published text
/// until "Publish" copies the draft over it.
class PageEditPage extends ConsumerWidget {
  /// Creates the page.
  const PageEditPage({super.key, this.id});

  /// Page id; null creates a page.
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? pageId = id;
    if (pageId == null) return const _PageEditor(page: null);
    final AsyncValue<CmsPage> page = ref.watch(cmsPageProvider(pageId));
    if (page.hasValue && !page.hasError) {
      final CmsPage p = page.requireValue;
      // A new key after every save or publish resets the form to the
      // stored state.
      return _PageEditor(
        key: ValueKey<String>('${p.id}-${p.updatedAt}-${p.status}'),
        page: p,
      );
    }
    return AdminPage(
      title: 'Edit page',
      child: AsyncValueView<CmsPage>(
        value: page,
        what: 'this page',
        onRetry: () => ref.invalidate(cmsPageProvider(pageId)),
        data: (CmsPage _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _PageEditor extends ConsumerStatefulWidget {
  const _PageEditor({super.key, required this.page});

  final CmsPage? page;

  @override
  ConsumerState<_PageEditor> createState() => _PageEditorState();
}

class _PageEditorState extends ConsumerState<_PageEditor> {
  static final RegExp _slugRule = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');

  late final TextEditingController _title = TextEditingController(
    text: widget.page?.title,
  );
  late final TextEditingController _slug = TextEditingController(
    text: widget.page?.slug,
  );
  late final TextEditingController _summary = TextEditingController(
    text: widget.page?.summary,
  );
  late final TextEditingController _body = TextEditingController(
    text: widget.page?.draftBody,
  );
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'title', 'slug', 'summary', 'body'},
  );
  bool _slugTouched = false;
  bool _busy = false;

  CmsPage? get _page => widget.page;
  bool get _isNew => _page == null;

  bool get _dirty {
    final CmsPage? p = _page;
    if (p == null) {
      return _title.text.trim().isNotEmpty ||
          _summary.text.trim().isNotEmpty ||
          _body.text.trim().isNotEmpty;
    }
    return _title.text != p.title ||
        _slug.text != p.slug ||
        _summary.text != (p.summary ?? '') ||
        _body.text != p.draftBody;
  }

  @override
  void initState() {
    super.initState();
    for (final TextEditingController c in <TextEditingController>[
      _title,
      _slug,
      _summary,
      _body,
    ]) {
      c.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _title.dispose();
    _slug.dispose();
    _summary.dispose();
    _body.dispose();
    _form.dispose();
    super.dispose();
  }

  bool _validate() {
    _form.clearAll();
    if (_title.text.trim().length < 2) {
      _form.setFieldError('title', 'Enter the page title.');
    }
    if (!_slugRule.hasMatch(_slug.text.trim())) {
      _form.setFieldError(
        'slug',
        'Use lowercase letters, digits and single hyphens, for example about-us.',
      );
    }
    return !_form.hasErrors;
  }

  /// Saves the draft. Returns the stored page, or null when it failed.
  Future<CmsPage?> _saveDraft({bool announce = true}) async {
    if (!_validate()) return null;
    CmsPage? saved;
    final bool ok = await _form.run(() async {
      saved = await cmsSlugGuard(
        'page',
        () => ref
            .read(cmsRepositoryProvider)
            .savePage(_page?.id, <String, dynamic>{
              'title': _title.text.trim(),
              'slug': _slug.text.trim(),
              'summary': _summary.text.trim().isEmpty
                  ? null
                  : _summary.text.trim(),
              'body': _body.text,
            }),
      );
    });
    if (!ok || !mounted) return null;
    ref.invalidate(cmsPagesListProvider);
    if (announce) {
      showAdminMessage(context, 'Draft saved');
      _afterChange(saved!.id);
    }
    return saved;
  }

  void _afterChange(String id) {
    if (_isNew) {
      context.go('/cms/pages/$id');
    } else {
      ref.invalidate(cmsPageProvider(id));
    }
  }

  Future<void> _publish() async {
    final String title = _title.text.trim().isEmpty
        ? 'this page'
        : '"${_title.text.trim()}"';
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Publish $title?',
      message: _dirty
          ? 'Your changes are saved first. Members then see this text in the app straight away.'
          : 'Members see the saved draft in the app straight away.',
      confirmLabel: 'Publish',
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      String? id = _page?.id;
      if (_dirty || id == null) {
        id = (await _saveDraft(announce: false))?.id;
        if (id == null) return;
      }
      await ref.read(cmsRepositoryProvider).setPagePublished(id, true);
      if (!mounted) return;
      ref.invalidate(cmsPagesListProvider);
      showAdminMessage(context, 'Page published');
      _afterChange(id);
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unpublish() async {
    final CmsPage p = _page!;
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Unpublish "${p.title}"?',
      message:
          'Members can no longer open this page. The text is kept and you can publish it again.',
      confirmLabel: 'Unpublish',
      destructive: true,
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(cmsRepositoryProvider).setPagePublished(p.id, false);
      if (!mounted) return;
      ref.invalidate(cmsPagesListProvider);
      showAdminMessage(context, 'Page unpublished');
      ref.invalidate(cmsPageProvider(p.id));
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? get _subtitle {
    final CmsPage? p = _page;
    if (p == null) return 'Saved as a draft first. Members see it after you publish.';
    final String saved = 'Draft last saved ${DmstFormat.dateTime(p.updatedAt)}.';
    return p.isPublished
        ? 'Published ${DmstFormat.dateTime(p.publishedAt)}. $saved'
        : saved;
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final CmsPage? p = _page;
    final bool canEdit = can(ref, Perms.cmsEdit);
    final bool canPublish = can(ref, Perms.cmsPublish);
    final bool dirty = _dirty;
    final bool working = _busy || _form.submitting;
    // Publish is offered when it would change what members see.
    final bool publishable =
        canPublish &&
        (p == null
            ? canEdit
            : !p.isPublished || p.hasUnpublishedChanges || dirty);
    // One primary button: saving comes first while there are edits.
    final bool savePrimary = dirty || !publishable;

    return CmsUnsavedGuard(
      dirty: dirty,
      child: ListenableBuilder(
        listenable: _form,
        builder: (BuildContext context, _) => AdminPage(
          title: p == null ? 'New page' : p.title,
          subtitle: _subtitle,
          titleTrailing: p == null
              ? null
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    DmstStatusChip(p.status),
                    if (p.hasUnpublishedChanges) const CmsUnpublishedChip(),
                  ],
                ),
          actions: <Widget>[
            DmstButton.text(
              label: 'Back to pages',
              onPressed: working
                  ? null
                  : () => cmsGuardedGo(
                      context,
                      dirty: dirty,
                      location: '/cms/pages',
                    ),
            ),
            if (canPublish && p != null && p.isPublished)
              DmstButton(
                label: 'Unpublish',
                variant: DmstButtonVariant.dangerOutline,
                size: DmstButtonSize.md,
                onPressed: working ? null : _unpublish,
              ),
            if (canEdit)
              DmstButton(
                label: 'Save draft',
                variant: savePrimary
                    ? DmstButtonVariant.primary
                    : DmstButtonVariant.secondary,
                size: DmstButtonSize.md,
                loading: _form.submitting && !_busy,
                onPressed: working || !dirty ? null : () => _saveDraft(),
              ),
            if (publishable)
              DmstButton(
                label: 'Publish',
                variant: savePrimary
                    ? DmstButtonVariant.secondary
                    : DmstButtonVariant.primary,
                size: DmstButtonSize.md,
                loading: _busy,
                onPressed: working ? null : _publish,
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!canEdit)
                CmsReadOnlyBanner(
                  'this page',
                  needs: canPublish ? 'Edit content drafts' : null,
                ),
              if (_form.message != null) ...<Widget>[
                AdminInlineError(_form.message),
                const SizedBox(height: 16),
              ],
              AdminPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DmstFormGrid(
                      children: <Widget>[
                        DmstTextField(
                          controller: _title,
                          label: 'Title',
                          required: true,
                          readOnly: !canEdit,
                          maxLength: 120,
                          autofocus: _isNew && canEdit,
                          errorText: _form['title'],
                          onChanged: (String v) {
                            _form.clear('title');
                            if (_isNew && !_slugTouched) {
                              _slug.text = cmsSlugify(v);
                            }
                          },
                        ),
                        DmstTextField(
                          controller: _slug,
                          label: 'Page address',
                          required: true,
                          readOnly: !canEdit,
                          maxLength: 80,
                          helperText: p != null && p.isPublished
                              ? 'Links to this page stop working if you change it.'
                              : 'Lowercase letters, digits and hyphens, for example about-us.',
                          errorText: _form['slug'],
                          onChanged: (_) {
                            _slugTouched = true;
                            _form.clear('slug');
                          },
                        ),
                        DmstFormSpan.full(
                          child: DmstTextField(
                            controller: _summary,
                            label: 'Summary',
                            optional: true,
                            readOnly: !canEdit,
                            maxLength: 300,
                            showCounter: true,
                            helperText:
                                'One or two sentences shown under the title in lists.',
                            errorText: _form['summary'],
                            onChanged: (_) => _form.clear('summary'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    CmsMarkdownField(
                      controller: _body,
                      label: 'Page text',
                      enabled: canEdit,
                      maxLength: 50000,
                      minLines: 16,
                      errorText: _form['body'],
                      onChanged: (_) => _form.clear('body'),
                    ),
                  ],
                ),
              ),
              if (p != null &&
                  p.publishedBody != null &&
                  (p.hasUnpublishedChanges || !p.isPublished)) ...<Widget>[
                const SizedBox(height: 16),
                AdminPanel(
                  title: p.isPublished
                      ? 'What members see now'
                      : 'Last published text',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${p.publishedTitle ?? p.title}, published ${DmstFormat.dateTime(p.publishedAt)}',
                        style: DmstTypography.body.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CmsMarkdownPreview(p.publishedBody!),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
