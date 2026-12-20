import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';

/// Policy — `/cms/policies/new` and `/cms/policies/:id`.
///
/// A policy has settings and numbered versions. Only a draft version can be
/// edited; publishing it replaces the version members see, and the old one
/// stays in the history because members accepted that exact text.
class PolicyDetailPage extends ConsumerWidget {
  /// Creates the page.
  const PolicyDetailPage({super.key, this.id});

  /// Policy id; null creates a policy.
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? policyId = id;
    if (policyId == null) return const _NewPolicy();
    final AsyncValue<Policy> policy = ref.watch(policyProvider(policyId));
    if (policy.hasValue && !policy.hasError) {
      final Policy p = policy.requireValue;
      return _PolicyEditor(
        key: ValueKey<String>(
          '${p.id}-${p.updatedAt}-${p.status}-${p.versions.length}-${p.draft?.updatedAt}',
        ),
        policy: p,
      );
    }
    return AdminPage(
      title: 'Policy',
      child: AsyncValueView<Policy>(
        value: policy,
        what: 'this policy',
        onRetry: () => ref.invalidate(policyProvider(policyId)),
        data: (Policy _) => const SizedBox.shrink(),
      ),
    );
  }
}

/// The settings of a policy as form state.
class _Settings {
  _Settings([Policy? p])
    : title = TextEditingController(text: p?.title),
      slug = TextEditingController(text: p?.slug),
      sortOrder = TextEditingController(text: '${p?.sortOrder ?? 0}'),
      requires = p?.requiresAcknowledgement ?? false,
      reack = p?.reacknowledgeOnNewVersion ?? true,
      footer = p?.showInFooter ?? true;

  final TextEditingController title;
  final TextEditingController slug;
  final TextEditingController sortOrder;
  bool requires;
  bool reack;
  bool footer;

  Map<String, dynamic> body() => <String, dynamic>{
    'title': title.text.trim(),
    'slug': slug.text.trim(),
    'requiresAcknowledgement': requires,
    'reacknowledgeOnNewVersion': reack,
    'showInFooter': footer,
    'sortOrder': int.tryParse(sortOrder.text.trim()) ?? 0,
  };

  /// Sets client-side messages on [form]; true when the values are usable.
  bool validate(FormSubmitController form) {
    if (title.text.trim().length < 3) {
      form.setFieldError('title', 'Enter a title of at least 3 characters.');
    }
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug.text.trim())) {
      form.setFieldError(
        'slug',
        'Use lowercase letters, digits and single hyphens, for example privacy-policy.',
      );
    }
    return !form.hasErrors;
  }

  void dispose() {
    title.dispose();
    slug.dispose();
    sortOrder.dispose();
  }
}

class _SettingsFields extends StatelessWidget {
  const _SettingsFields({
    required this.settings,
    required this.form,
    required this.enabled,
    required this.onChanged,
    this.onTitleChanged,
    this.showTitle = true,
  });

  final _Settings settings;
  final FormSubmitController form;
  final bool enabled;
  final VoidCallback onChanged;
  final ValueChanged<String>? onTitleChanged;
  final bool showTitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (showTitle) ...<Widget>[
        DmstTextField(
          controller: settings.title,
          label: 'Title',
          required: true,
          readOnly: !enabled,
          maxLength: 120,
          errorText: form['title'],
          onChanged: (String v) {
            form.clear('title');
            onTitleChanged?.call(v);
            onChanged();
          },
        ),
        const SizedBox(height: 16),
      ],
      DmstTextField(
        controller: settings.slug,
        label: 'Address',
        required: true,
        readOnly: !enabled,
        maxLength: 80,
        helperText: 'Lowercase letters, digits and hyphens.',
        errorText: form['slug'],
        onChanged: (_) {
          form.clear('slug');
          onChanged();
        },
      ),
      const SizedBox(height: 12),
      DmstSwitch(
        value: settings.requires,
        label: 'Members must accept this policy',
        subtitle:
            'Members are asked to accept the published version before they continue in the app.',
        onChanged: enabled
            ? (bool v) {
                settings.requires = v;
                onChanged();
              }
            : null,
      ),
      DmstSwitch(
        value: settings.reack,
        label: 'Ask again for every new version',
        subtitle: settings.requires
            ? 'When off, a member who accepted any earlier version is not asked again.'
            : 'Applies only when members must accept this policy.',
        onChanged: enabled && settings.requires
            ? (bool v) {
                settings.reack = v;
                onChanged();
              }
            : null,
      ),
      DmstSwitch(
        value: settings.footer,
        label: 'Show in footer',
        subtitle: 'Links the policy from the footer of the app.',
        onChanged: enabled
            ? (bool v) {
                settings.footer = v;
                onChanged();
              }
            : null,
      ),
      const SizedBox(height: 12),
      DmstTextField(
        controller: settings.sortOrder,
        label: 'Position in lists',
        readOnly: !enabled,
        keyboardType: TextInputType.number,
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        helperText: 'Lower numbers come first.',
        errorText: form['sortOrder'],
        onChanged: (_) {
          form.clear('sortOrder');
          onChanged();
        },
      ),
    ],
  );
}

const Set<String> _settingsFields = <String>{'title', 'slug', 'sortOrder'};

class _NewPolicy extends ConsumerStatefulWidget {
  const _NewPolicy();

  @override
  ConsumerState<_NewPolicy> createState() => _NewPolicyState();
}

class _NewPolicyState extends ConsumerState<_NewPolicy> {
  final _Settings _s = _Settings();
  final FormSubmitController _form = FormSubmitController(
    fields: _settingsFields,
  );
  bool _slugTouched = false;

  bool get _dirty =>
      _s.title.text.trim().isNotEmpty || _s.slug.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _s.slug.addListener(() {
      if (_s.slug.text != cmsSlugify(_s.title.text)) _slugTouched = true;
    });
  }

  @override
  void dispose() {
    _s.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    _form.clearAll();
    if (!_s.validate(_form)) return;
    String? id;
    final bool ok = await _form.run(() async {
      id = await cmsSlugGuard(
        'policy',
        () => ref.read(cmsRepositoryProvider).savePolicy(null, _s.body()),
      );
    });
    if (!ok || !mounted) return;
    ref.invalidate(policiesListProvider);
    showAdminMessage(context, 'Policy created');
    context.go('/cms/policies/$id');
  }

  @override
  Widget build(BuildContext context) {
    final bool canEdit = can(ref, Perms.cmsPolicies);
    return CmsUnsavedGuard(
      dirty: _dirty && !_form.submitting,
      child: ListenableBuilder(
        listenable: _form,
        builder: (BuildContext context, _) => AdminPage(
          title: 'New policy',
          subtitle:
              'Creates the policy with an empty draft of version 1. You write the text next; members see nothing until you publish.',
          maxWidth: 720,
          actions: <Widget>[
            DmstButton.text(
              label: 'Back to policies',
              onPressed: _form.submitting
                  ? null
                  : () => cmsGuardedGo(
                      context,
                      dirty: _dirty,
                      location: '/cms/policies',
                    ),
            ),
            if (canEdit)
              DmstButton(
                label: 'Create policy',
                size: DmstButtonSize.md,
                loading: _form.submitting,
                onPressed: _create,
              ),
          ],
          child: canEdit
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_form.message != null) ...<Widget>[
                      AdminInlineError(_form.message),
                      const SizedBox(height: 16),
                    ],
                    AdminPanel(
                      child: _SettingsFields(
                        settings: _s,
                        form: _form,
                        enabled: !_form.submitting,
                        onChanged: () => setState(() {}),
                        onTitleChanged: (String v) {
                          if (!_slugTouched) {
                            _s.slug.text = cmsSlugify(v);
                            _slugTouched = false;
                          }
                        },
                      ),
                    ),
                  ],
                )
              : const AdminMessageView(
                  icon: LucideIcons.lock,
                  title: 'You cannot create policies',
                  message:
                      'Creating a policy needs the "Edit legal policies" permission. Ask an administrator who manages roles for access.',
                ),
        ),
      ),
    );
  }
}

class _PolicyEditor extends ConsumerStatefulWidget {
  const _PolicyEditor({super.key, required this.policy});

  final Policy policy;

  @override
  ConsumerState<_PolicyEditor> createState() => _PolicyEditorState();
}

class _PolicyEditorState extends ConsumerState<_PolicyEditor> {
  late final _Settings _s = _Settings(widget.policy);
  late final String _storedSettings = cmsCanonicalJson(_s.body());
  final FormSubmitController _settingsForm = FormSubmitController(
    fields: _settingsFields,
  );

  late final PolicyVersion? _draft = widget.policy.draft;
  late final TextEditingController _title = TextEditingController(
    text: _draft?.title,
  );
  late final TextEditingController _content = TextEditingController(
    text: _draft?.content,
  );
  late final TextEditingController _summary = TextEditingController(
    text: _draft?.changeSummary,
  );
  late final DateTime? _storedEffective = _utcDay(_draft?.effectiveDate);
  late DateTime? _effective = _storedEffective;
  final FormSubmitController _draftForm = FormSubmitController(
    fields: <String>{'title', 'content', 'changeSummary', 'effectiveDate'},
  );
  bool _busy = false;

  Policy get _p => widget.policy;

  /// The API stores the effective date as midnight UTC of the chosen day.
  static DateTime? _utcDay(DateTime? d) {
    if (d == null) return null;
    final DateTime u = d.toUtc();
    return DateTime(u.year, u.month, u.day);
  }

  bool get _settingsDirty => cmsCanonicalJson(_s.body()) != _storedSettings;

  bool get _draftDirty {
    final PolicyVersion? d = _draft;
    return d != null &&
        (_title.text != d.title ||
            _content.text != d.content ||
            _summary.text != (d.changeSummary ?? '') ||
            _effective != _storedEffective);
  }

  @override
  void initState() {
    super.initState();
    for (final Listenable l in <Listenable>[
      _title,
      _content,
      _summary,
      _settingsForm,
      _draftForm,
    ]) {
      l.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _s.dispose();
    _title.dispose();
    _content.dispose();
    _summary.dispose();
    _settingsForm.dispose();
    _draftForm.dispose();
    super.dispose();
  }

  void _reload() {
    ref.invalidate(policyProvider(_p.id));
    ref.invalidate(policiesListProvider);
  }

  Future<void> _action(Future<void> Function() run, String done) async {
    setState(() => _busy = true);
    try {
      await run();
      if (!mounted) return;
      showAdminMessage(context, done);
      _reload();
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveSettings() async {
    _settingsForm.clearAll();
    if (!_s.validate(_settingsForm)) return;
    final bool ok = await _settingsForm.run(
      () => cmsSlugGuard(
        'policy',
        () => ref.read(cmsRepositoryProvider).savePolicy(_p.id, _s.body()),
      ),
    );
    if (!ok || !mounted) return;
    showAdminMessage(context, 'Settings saved');
    _reload();
  }

  /// Saves the draft version; true on success.
  Future<bool> _saveDraft({bool announce = true, bool forPublish = false}) async {
    final PolicyVersion d = _draft!;
    _draftForm.clearAll();
    if (_title.text.trim().length < 3) {
      _draftForm.setFieldError(
        'title',
        'Enter a title of at least 3 characters.',
      );
    }
    if (forPublish && _content.text.trim().length < 50) {
      _draftForm.setFieldError(
        'content',
        'Add the full policy text (at least 50 characters) before publishing.',
      );
    }
    if (_draftForm.hasErrors) return false;
    final bool ok = await _draftForm.run(
      () => ref.read(cmsRepositoryProvider).savePolicyVersion(
        d.id,
        <String, dynamic>{
          'title': _title.text.trim(),
          'content': _content.text,
          'changeSummary': _summary.text.trim().isEmpty
              ? null
              : _summary.text.trim(),
          'effectiveDate': _effective == null
              ? null
              : DmstFormat.apiDate(_effective!),
        },
      ),
    );
    if (!ok || !mounted) return false;
    if (announce) {
      showAdminMessage(context, 'Draft saved');
      _reload();
    }
    return true;
  }

  Future<void> _publish() async {
    final PolicyVersion d = _draft!;
    if (_content.text.trim().length < 50) {
      _draftForm.setFieldError(
        'content',
        'Add the full policy text (at least 50 characters) before publishing.',
      );
      return;
    }
    final bool canEdit = can(ref, Perms.cmsPolicies);
    final String replaces = _p.current == null
        ? ''
        : ' Version ${_p.current!.version} is replaced and stays readable in the version history.';
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Publish version ${d.version} of "${_title.text.trim()}"?',
      message:
          '${_p.publishConsequence}$replaces'
          ' A published version cannot be edited afterwards.'
          '${_draftDirty ? ' Your changes are saved first.' : ''}',
      confirmLabel: 'Publish',
      icon: _p.requiresAcknowledgement ? LucideIcons.triangleAlert : null,
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      if (_draftDirty && canEdit) {
        if (!await _saveDraft(announce: false, forPublish: true)) return;
      }
      await ref.read(cmsRepositoryProvider).publishPolicyVersion(d.id);
      if (!mounted) return;
      showAdminMessage(context, 'Version ${d.version} published');
      _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.fieldErrors.containsKey('content')) {
        _draftForm.setError(e);
      } else {
        showApiError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startVersion() => _action(
    () => ref.read(cmsRepositoryProvider).startPolicyVersion(_p.id),
    'New draft version started',
  );

  Future<void> _archive(bool archive) async {
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: archive ? 'Archive "${_p.title}"?' : 'Restore "${_p.title}"?',
      message: archive
          ? 'Members no longer see this policy and are no longer asked to accept it. Its versions and acknowledgements are kept, and you can restore it.'
          : (_p.currentVersionId == null
                ? 'The policy goes back to draft. Members see it after a version is published.'
                : 'Members see version ${_p.currentVersionNumber ?? ''} again'
                      '${_p.requiresAcknowledgement ? ', and those who have not accepted it are asked to.' : '.'}'),
      confirmLabel: archive ? 'Archive policy' : 'Restore policy',
      destructive: archive,
    );
    if (!r.confirmed || !mounted) return;
    await _action(
      () => ref.read(cmsRepositoryProvider).setPolicyArchived(_p.id, archive),
      archive ? 'Policy archived' : 'Policy restored',
    );
  }

  void _viewVersion(PolicyVersion v) {
    showDmstDialog<void>(
      context: context,
      builder: (BuildContext context) {
        final DmstTokens t = context.dmst;
        return DmstDialog(
          title: 'Version ${v.version}: ${v.title}',
          maxWidth: 760,
          showClose: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                v.publishedAt == null
                    ? 'Draft, not published'
                    : 'Published ${DmstFormat.dateTime(v.publishedAt)}, effective from ${DmstFormat.date(v.effectiveDate)}',
                style: DmstTypography.body.copyWith(color: t.textSecondary),
              ),
              if (v.changeSummary != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  'What changed: ${v.changeSummary}',
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
              ],
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.55,
                ),
                child: SingleChildScrollView(
                  child: CmsMarkdownPreview(v.content),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Policy p = _p;
    final PolicyVersion? draft = _draft;
    final PolicyVersion? current = p.current;
    final bool canEdit = can(ref, Perms.cmsPolicies);
    final bool canPublish = can(ref, Perms.cmsPoliciesPublish);
    final bool working =
        _busy || _settingsForm.submitting || _draftForm.submitting;
    final bool on = canEdit && !working;
    final bool dirty = _draftDirty || _settingsDirty;
    final bool archived = p.status == 'ARCHIVED';
    final bool publishable = canPublish && draft != null && !archived;
    final bool savePrimary = _draftDirty || !publishable;

    final Widget main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (draft != null)
          AdminPanel(
            title: current == null
                ? 'Draft of version ${draft.version}'
                : 'Draft of version ${draft.version}, replacing version ${current.version}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (_draftForm.message != null) ...<Widget>[
                  AdminInlineError(_draftForm.message),
                  const SizedBox(height: 16),
                ],
                DmstFormGrid(
                  children: <Widget>[
                    DmstTextField(
                      controller: _title,
                      label: 'Title of this version',
                      required: true,
                      readOnly: !on,
                      maxLength: 120,
                      helperText:
                          'Becomes the policy title when this version is published.',
                      errorText: _draftForm['title'],
                      onChanged: (_) => _draftForm.clear('title'),
                    ),
                    DmstDateField(
                      label: 'Effective from',
                      optional: true,
                      value: _effective,
                      clearable: true,
                      enabled: on,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
                      hint: 'The day it is published',
                      helperText:
                          'Leave empty to make it effective on the day you publish.',
                      errorText: _draftForm['effectiveDate'],
                      onChanged: (DateTime? d) =>
                          setState(() => _effective = d),
                    ),
                    DmstFormSpan.full(
                      child: DmstTextField(
                        controller: _summary,
                        label: 'What changed',
                        optional: true,
                        readOnly: !on,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 500,
                        showCounter: true,
                        helperText:
                            'A short note for the version history, for example "Added the data retention period".',
                        errorText: _draftForm['changeSummary'],
                        onChanged: (_) => _draftForm.clear('changeSummary'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                CmsMarkdownField(
                  controller: _content,
                  label: 'Policy text',
                  required: true,
                  enabled: on,
                  minLines: 16,
                  maxLength: 100000,
                  errorText: _draftForm['content'],
                  onChanged: (_) => _draftForm.clear('content'),
                ),
              ],
            ),
          ),
        if (draft != null && current != null) const SizedBox(height: 16),
        if (current != null)
          AdminPanel(
            title: draft == null
                ? 'Published text, version ${current.version}'
                : 'What members see now, version ${current.version}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Published ${DmstFormat.dateTime(current.publishedAt)}, effective from ${DmstFormat.date(current.effectiveDate)}.'
                  '${draft == null ? ' Published text cannot be edited. Start a new version to change it.' : ''}',
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 12),
                CmsMarkdownPreview(current.content),
              ],
            ),
          ),
        if (draft == null && current == null)
          AdminPanel(
            child: AdminEmptyView(
              title: 'This policy has no text yet',
              message: 'Start a version to write the policy text.',
              action: canEdit
                  ? DmstButton.secondary(
                      label: 'Start new version',
                      size: DmstButtonSize.md,
                      onPressed: working ? null : _startVersion,
                    )
                  : null,
            ),
          ),
      ],
    );

    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AdminPanel(
          title: 'Publishing',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AdminDetailRow(
                'Current version',
                current == null
                    ? 'Not published yet'
                    : 'Version ${current.version}, ${DmstFormat.date(current.publishedAt)}',
              ),
              AdminDetailRow(
                'Accepted by',
                '${DmstFormat.number(p.acknowledgements)} member ${p.acknowledgements == 1 ? 'account' : 'accounts'}',
              ),
              const SizedBox(height: 4),
              Text(
                'When a new version is published: ${p.publishConsequence}',
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: DmstButton.text(
                  label: 'View acknowledgements',
                  size: DmstButtonSize.sm,
                  onPressed: () => cmsGuardedGo(
                    context,
                    dirty: dirty,
                    location: '/cms/policies/${p.id}/acknowledgements',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AdminPanel(
          title: 'Settings',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_settingsForm.message != null) ...<Widget>[
                AdminInlineError(_settingsForm.message),
                const SizedBox(height: 12),
              ],
              _SettingsFields(
                settings: _s,
                form: _settingsForm,
                enabled: on,
                // Until the first publish the policy title is its own
                // field; afterwards each published version sets it.
                showTitle: draft == null || current != null,
                onChanged: () => setState(() {}),
              ),
              if (canEdit) ...<Widget>[
                const SizedBox(height: 16),
                DmstButton.secondary(
                  label: 'Save settings',
                  size: DmstButtonSize.md,
                  loading: _settingsForm.submitting,
                  onPressed: working || !_settingsDirty ? null : _saveSettings,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        AdminPanel(
          title: 'Version history',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (p.versions.isEmpty)
                Text(
                  'No versions yet.',
                  style: DmstTypography.body.copyWith(color: t.textSecondary),
                ),
              for (final PolicyVersion v in p.versions)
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
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(
                                  'Version ${v.version}',
                                  style: DmstTypography.bodyStrong.copyWith(
                                    color: t.textPrimary,
                                  ),
                                ),
                                DmstStatusChip(
                                  v.status,
                                  label: v.status == 'ARCHIVED'
                                      ? 'Replaced'
                                      : null,
                                ),
                              ],
                            ),
                            Text(
                              v.publishedAt == null
                                  ? 'Not published'
                                  : '${DmstFormat.date(v.publishedAt)}, accepted by ${DmstFormat.number(v.acknowledgements)}',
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
                        tooltip: 'View version ${v.version}',
                        onPressed: () => _viewVersion(v),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return CmsUnsavedGuard(
      dirty: dirty,
      child: AdminPage(
        title: p.title,
        titleTrailing: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            DmstStatusChip(p.status),
            if (draft != null && current != null)
              const DmstStatusChip.tone(
                label: 'New version in draft',
                tone: DmstTone.warning,
              ),
          ],
        ),
        actions: <Widget>[
          DmstButton.text(
            label: 'Back to policies',
            onPressed: working
                ? null
                : () => cmsGuardedGo(
                    context,
                    dirty: dirty,
                    location: '/cms/policies',
                  ),
          ),
          if (canPublish)
            DmstButton.text(
              label: archived ? 'Restore policy' : 'Archive policy',
              onPressed: working ? null : () => _archive(!archived),
            ),
          if (canEdit && draft == null && current != null)
            DmstButton(
              label: 'Start new version',
              size: DmstButtonSize.md,
              loading: _busy,
              onPressed: working ? null : _startVersion,
            ),
          if (canEdit && draft != null)
            DmstButton(
              label: 'Save draft',
              variant: savePrimary
                  ? DmstButtonVariant.primary
                  : DmstButtonVariant.secondary,
              size: DmstButtonSize.md,
              loading: _draftForm.submitting && !_busy,
              onPressed: working || !_draftDirty ? null : () => _saveDraft(),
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
                'this policy',
                needs: canPublish ? null : 'Edit legal policies',
              ),
            if (canEdit && !canPublish && draft != null)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: DmstBanner(
                  message:
                      'You can edit and save this draft. Publishing a policy version needs the "Publish legal policies" permission.',
                ),
              ),
            if (archived)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: DmstBanner(
                  tone: DmstTone.warning,
                  message:
                      'This policy is archived. Members do not see it and are not asked to accept it. Restore it before publishing a version.',
                ),
              ),
            CmsTwoColumn(main: main, side: side),
          ],
        ),
      ),
    );
  }
}
