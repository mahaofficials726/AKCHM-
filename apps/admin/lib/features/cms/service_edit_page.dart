import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';
import 'document_form.dart' show cmsAllServicesProvider;

/// Service editor — `/cms/services/new` and `/cms/services/:id`.
///
/// A service has no separate draft text: saving a published service changes
/// what members see at once, and the screen says so.
class ServiceEditPage extends ConsumerWidget {
  /// Creates the page.
  const ServiceEditPage({super.key, this.id});

  /// Service id; null creates a service.
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? serviceId = id;
    if (serviceId == null) return const _ServiceEditor(service: null);
    final AsyncValue<ServiceDetail> s = ref.watch(serviceProvider(serviceId));
    if (s.hasValue && !s.hasError) {
      final ServiceDetail d = s.requireValue;
      return _ServiceEditor(
        key: ValueKey<String>('${d.id}-${d.updatedAt}-${d.status}'),
        service: d,
      );
    }
    return AdminPage(
      title: 'Edit service',
      child: AsyncValueView<ServiceDetail>(
        value: s,
        what: 'this service',
        onRetry: () => ref.invalidate(serviceProvider(serviceId)),
        data: (ServiceDetail _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _Faq {
  _Faq([String question = '', String answer = ''])
    : question = TextEditingController(text: question),
      answer = TextEditingController(text: answer);

  final TextEditingController question;
  final TextEditingController answer;

  void dispose() {
    question.dispose();
    answer.dispose();
  }
}

class _ServiceEditor extends ConsumerStatefulWidget {
  const _ServiceEditor({super.key, required this.service});

  final ServiceDetail? service;

  @override
  ConsumerState<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends ConsumerState<_ServiceEditor> {
  static const List<(String, String)> _actionTypes = <(String, String)>[
    ('NONE', 'No button'),
    ('URL', 'Open a web link'),
    ('PHONE', 'Call a phone number'),
    ('EMAIL', 'Send an email'),
    ('REGISTRATION', 'Start registration in the app'),
  ];

  Map<String, dynamic> get _j =>
      widget.service?.json ?? const <String, dynamic>{};

  TextEditingController _c(String key) =>
      TextEditingController(text: Json.string(_j, key));

  late final TextEditingController _title = _c('title');
  late final TextEditingController _slug = _c('slug');
  late final TextEditingController _short = _c('shortDescription');
  late final TextEditingController _description = _c('description');
  late final TextEditingController _instructions = _c('instructions');
  late final TextEditingController _icon = _c('icon');
  late final TextEditingController _contactName = _c('contactName');
  late final TextEditingController _contactPhone = _c('contactPhone');
  late final TextEditingController _contactEmail = _c('contactEmail');
  late final TextEditingController _actionLabel = _c('actionLabel');
  late final TextEditingController _actionTarget = _c('actionTarget');
  late String? _categoryId = Json.stringOrNull(_j, 'categoryId');
  late String? _imageId = Json.stringOrNull(_j, 'imageId');
  late String? _imageUrl = Json.stringOrNull(_j, 'imageUrl');
  late bool _featured = Json.boolean(_j, 'isFeatured');
  late String _actionType = Json.string(_j, 'actionType', 'NONE');
  late List<String> _benefits = Json.strings(_j, 'benefits');
  late List<String> _eligibility = Json.strings(_j, 'eligibility');
  late List<String> _documents = Json.strings(_j, 'documents');
  late final List<_Faq> _faqs = <_Faq>[
    for (final Map<String, dynamic> f in Json.list(
      _j,
      'faqs',
      (Map<String, dynamic> m) => m,
    ))
      _Faq(Json.string(f, 'question'), Json.string(f, 'answer')),
  ];

  // Every field error is rendered next to its input (paths such as
  // `faqs.0.question` are dynamic), so no fixed field set.
  final FormSubmitController _form = FormSubmitController();
  late final String _stored;
  bool _busy = false;

  ServiceDetail? get _service => widget.service;
  bool get _isNew => _service == null;
  String get _status => _service?.status ?? 'DRAFT';
  bool get _dirty => cmsCanonicalJson(_body()) != _stored;

  List<TextEditingController> get _controllers => <TextEditingController>[
    _title,
    _slug,
    _short,
    _description,
    _instructions,
    _icon,
    _contactName,
    _contactPhone,
    _contactEmail,
    _actionLabel,
    _actionTarget,
  ];

  @override
  void initState() {
    super.initState();
    _stored = cmsCanonicalJson(_body());
    // Field messages are read outside the ListenableBuilder too.
    _form.addListener(_rebuild);
    for (final TextEditingController c in _controllers) {
      c.addListener(_changed);
    }
    for (final _Faq f in _faqs) {
      f.question.addListener(_changed);
      f.answer.addListener(_changed);
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    // Re-check on every edit once messages are showing, so a corrected
    // field loses its message.
    if (_form.hasErrors && !_form.submitting) {
      _validate();
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controllers) {
      c.dispose();
    }
    for (final _Faq f in _faqs) {
      f.dispose();
    }
    _form.dispose();
    super.dispose();
  }

  static String? _orNull(String text) =>
      text.trim().isEmpty ? null : text.trim();

  static List<String> _clean(List<String> items) => <String>[
    for (final String s in items)
      if (s.trim().isNotEmpty) s.trim(),
  ];

  bool get _needsTarget =>
      _actionType == 'URL' || _actionType == 'PHONE' || _actionType == 'EMAIL';

  Map<String, dynamic> _body() => <String, dynamic>{
    'title': _title.text.trim(),
    if (_slug.text.trim().isNotEmpty) 'slug': _slug.text.trim(),
    'categoryId': _categoryId,
    'shortDescription': _short.text.trim(),
    'description': _description.text,
    'imageId': _imageId,
    'icon': _orNull(_icon.text),
    'benefits': _clean(_benefits),
    'eligibility': _clean(_eligibility),
    'documents': _clean(_documents),
    'instructions': _orNull(_instructions.text) == null
        ? null
        : _instructions.text,
    'contactName': _orNull(_contactName.text),
    'contactPhone': _orNull(_contactPhone.text),
    'contactEmail': _orNull(_contactEmail.text),
    'actionType': _actionType,
    'actionLabel': _actionType == 'NONE' ? null : _orNull(_actionLabel.text),
    'actionTarget': _needsTarget ? _orNull(_actionTarget.text) : null,
    'isFeatured': _featured,
    'faqs': <Map<String, String>>[
      for (final _Faq f in _faqs)
        <String, String>{
          'question': f.question.text.trim(),
          'answer': f.answer.text.trim(),
        },
    ],
  };

  bool _validate() {
    _form.clearAll();
    if (_title.text.trim().length < 3) {
      _form.setFieldError('title', 'Enter a title of at least 3 characters.');
    }
    final String slug = _slug.text.trim();
    if (slug.isNotEmpty &&
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug)) {
      _form.setFieldError(
        'slug',
        'Use lowercase letters, digits and single hyphens.',
      );
    }
    if (_short.text.trim().length < 10) {
      _form.setFieldError('shortDescription', 'Write at least 10 characters.');
    }
    final String email = _contactEmail.text.trim();
    if (email.isNotEmpty && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      _form.setFieldError('contactEmail', 'Enter an email address.');
    }
    if (_actionType != 'NONE' && _actionLabel.text.trim().isEmpty) {
      _form.setFieldError('actionLabel', 'Give the button a label.');
    }
    final String target = _actionTarget.text.trim();
    final String? targetError = switch (_actionType) {
      'URL' when !target.startsWith('https://') =>
        'Use a link starting with https://',
      'PHONE' when !RegExp(r'^\+?\d[\d\s-]{6,}$').hasMatch(target) =>
        'Enter a phone number.',
      'EMAIL' when !RegExp(r'^\S+@\S+\.\S+$').hasMatch(target) =>
        'Enter an email address.',
      _ => null,
    };
    if (targetError != null) _form.setFieldError('actionTarget', targetError);
    for (int i = 0; i < _faqs.length; i++) {
      if (_faqs[i].question.text.trim().length < 3) {
        _form.setFieldError('faqs.$i.question', 'Write the question.');
      }
      if (_faqs[i].answer.text.trim().isEmpty) {
        _form.setFieldError('faqs.$i.answer', 'Write the answer.');
      }
    }
    return !_form.hasErrors;
  }

  void _reloadLists() {
    ref.invalidate(servicesListProvider);
    ref.invalidate(cmsAllServicesProvider);
    ref.invalidate(serviceCategoriesProvider);
  }

  /// Saves the service; returns its id, or null when it failed.
  Future<String?> _save({bool announce = true}) async {
    if (!_validate()) return null;
    String? id;
    final bool ok = await _form.run(() async {
      // New services go to the end of the list; existing ones keep their
      // place (the API resets an omitted sortOrder to 0).
      final int sortOrder = _isNew
          ? (await ref.read(cmsAllServicesProvider.future)).length
          : Json.integer(_j, 'sortOrder');
      id = await cmsSlugGuard(
        'service',
        () => ref.read(cmsRepositoryProvider).saveService(
          _service?.id,
          <String, dynamic>{..._body(), 'sortOrder': sortOrder},
        ),
      );
    });
    if (!ok || !mounted) return null;
    _reloadLists();
    if (announce) {
      showAdminMessage(
        context,
        _status == 'PUBLISHED' ? 'Changes saved' : 'Draft saved',
      );
      _after(id!);
    }
    return id;
  }

  void _after(String id) {
    if (_isNew) {
      context.go('/cms/services/$id');
    } else {
      ref.invalidate(serviceProvider(id));
    }
  }

  Future<void> _setStatus(String action) async {
    final String name = _title.text.trim().isEmpty
        ? 'this service'
        : '"${_title.text.trim()}"';
    final (String title, String message, String confirm, String status, String done) =
        switch (action) {
          'publish' => (
            'Publish $name?',
            '${_dirty ? 'Your changes are saved first. ' : ''}Members see this service in the app straight away.',
            'Publish',
            'PUBLISHED',
            'Service published',
          ),
          'unpublish' => (
            'Unpublish $name?',
            'Members no longer see this service, and it stops being featured. You can publish it again.',
            'Unpublish',
            'DRAFT',
            'Service unpublished',
          ),
          'archive' => (
            'Archive $name?',
            'Members no longer see this service, and it stops being featured. It stays in the list and can be moved back to drafts.',
            'Archive',
            'ARCHIVED',
            'Service archived',
          ),
          _ => (
            'Move $name to drafts?',
            'It stays hidden from members until you publish it.',
            'Move to drafts',
            'DRAFT',
            'Service moved to drafts',
          ),
        };
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: title,
      message: message,
      confirmLabel: confirm,
      destructive: action == 'archive' || action == 'unpublish',
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      String? id = _service?.id;
      if (action == 'publish' && (_dirty || id == null)) {
        id = await _save(announce: false);
        if (id == null) return;
      }
      await ref.read(cmsRepositoryProvider).setServiceStatus(id!, status);
      if (!mounted) return;
      _reloadLists();
      showAdminMessage(context, done);
      _after(id);
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _faqEditor(bool on) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_faqs.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No questions yet.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            ),
          ),
        for (int i = 0; i < _faqs.length; i++)
          Container(
            key: ObjectKey(_faqs[i]),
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
                        'Question ${i + 1}',
                        style: DmstTypography.title3.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    if (on) ...<Widget>[
                      DmstIconButton(
                        icon: LucideIcons.arrowUp,
                        tooltip: 'Move question ${i + 1} up',
                        onPressed: i == 0
                            ? null
                            : () => setState(
                                () => _faqs.insert(i - 1, _faqs.removeAt(i)),
                              ),
                      ),
                      DmstIconButton(
                        icon: LucideIcons.arrowDown,
                        tooltip: 'Move question ${i + 1} down',
                        onPressed: i == _faqs.length - 1
                            ? null
                            : () => setState(
                                () => _faqs.insert(i + 1, _faqs.removeAt(i)),
                              ),
                      ),
                      DmstIconButton(
                        icon: LucideIcons.trash2,
                        tooltip: 'Remove question ${i + 1}',
                        onPressed: () =>
                            setState(() => _faqs.removeAt(i).dispose()),
                      ),
                    ],
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      DmstTextField(
                        controller: _faqs[i].question,
                        label: 'Question',
                        readOnly: !on,
                        maxLength: 300,
                        errorText: _form['faqs.$i.question'],
                      ),
                      const SizedBox(height: 12),
                      DmstTextArea(
                        controller: _faqs[i].answer,
                        label: 'Answer',
                        readOnly: !on,
                        minLines: 2,
                        maxLines: 8,
                        maxLength: 3000,
                        errorText: _form['faqs.$i.answer'],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (on)
          Align(
            alignment: Alignment.centerLeft,
            child: DmstButton.text(
              label: 'Add question',
              icon: LucideIcons.plus,
              size: DmstButtonSize.sm,
              onPressed: _faqs.length >= 30
                  ? null
                  : () => setState(() {
                      final _Faq f = _Faq();
                      f.question.addListener(_changed);
                      f.answer.addListener(_changed);
                      _faqs.add(f);
                    }),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ServiceDetail? s = _service;
    final bool canManage = can(ref, Perms.cmsServices);
    final bool canStatus = canManage && can(ref, Perms.cmsPublish);
    final bool dirty = _dirty;
    final bool working = _busy || _form.submitting;
    final bool on = canManage && !working;
    final bool live = _status == 'PUBLISHED';
    final bool publishable = canStatus && !live;
    final bool savePrimary = dirty || !publishable;
    final List<ServiceCategory> categories =
        ref.watch(serviceCategoriesProvider).valueOrNull ??
        const <ServiceCategory>[];
    final (String targetLabel, String targetHint) = switch (_actionType) {
      'PHONE' => ('Phone number', '+91 821 400 0100'),
      'EMAIL' => ('Email address', 'name@example.org'),
      _ => ('Web link', 'https://'),
    };

    final Widget main = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CmsBlock(
            first: true,
            title: 'Service',
            child: DmstFormGrid(
              children: <Widget>[
                DmstTextField(
                  controller: _title,
                  label: 'Title',
                  required: true,
                  autofocus: _isNew && canManage,
                  readOnly: !on,
                  maxLength: 120,
                  errorText: _form['title'],
                ),
                DmstTextField(
                  controller: _slug,
                  label: 'Address',
                  optional: _isNew,
                  readOnly: !on,
                  maxLength: 80,
                  helperText: _isNew
                      ? 'Leave empty to make it from the title.'
                      : 'Lowercase letters, digits and hyphens.',
                  errorText: _form['slug'],
                ),
                DmstFormSpan.full(
                  child: DmstTextField(
                    controller: _short,
                    label: 'Short description',
                    required: true,
                    readOnly: !on,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 240,
                    showCounter: true,
                    helperText: 'Shown on the service card in the list.',
                    errorText: _form['shortDescription'],
                  ),
                ),
              ],
            ),
          ),
          CmsBlock(
            title: 'Description',
            child: CmsMarkdownField(
              controller: _description,
              label: 'Full description',
              enabled: on,
              maxLength: 30000,
              errorText: _form['description'],
            ),
          ),
          CmsBlock(
            title: 'Benefits, eligibility and documents',
            description: 'Each line is shown to members as one bullet point.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CmsStringListField(
                  label: 'Benefits',
                  initial: _benefits,
                  enabled: on,
                  itemName: 'benefit',
                  addLabel: 'Add benefit',
                  errorFor: (int i) => _form['benefits.$i'],
                  onChanged: (List<String> v) => setState(() => _benefits = v),
                ),
                const SizedBox(height: 16),
                CmsStringListField(
                  label: 'Who can apply',
                  initial: _eligibility,
                  enabled: on,
                  itemName: 'condition',
                  addLabel: 'Add condition',
                  errorFor: (int i) => _form['eligibility.$i'],
                  onChanged: (List<String> v) =>
                      setState(() => _eligibility = v),
                ),
                const SizedBox(height: 16),
                CmsStringListField(
                  label: 'Documents to bring',
                  initial: _documents,
                  enabled: on,
                  itemName: 'document',
                  addLabel: 'Add document',
                  errorFor: (int i) => _form['documents.$i'],
                  onChanged: (List<String> v) => setState(() => _documents = v),
                ),
              ],
            ),
          ),
          CmsBlock(
            title: 'How to apply',
            child: CmsMarkdownField(
              controller: _instructions,
              label: 'Steps',
              enabled: on,
              minLines: 6,
              maxLength: 20000,
              errorText: _form['instructions'],
            ),
          ),
          CmsBlock(
            title: 'Contact',
            child: DmstFormGrid(
              columns: 3,
              children: <Widget>[
                DmstTextField(
                  controller: _contactName,
                  label: 'Contact name',
                  readOnly: !on,
                  maxLength: 100,
                  errorText: _form['contactName'],
                ),
                DmstTextField(
                  controller: _contactPhone,
                  label: 'Contact phone',
                  readOnly: !on,
                  maxLength: 20,
                  keyboardType: TextInputType.phone,
                  errorText: _form['contactPhone'],
                ),
                DmstTextField(
                  controller: _contactEmail,
                  label: 'Contact email',
                  readOnly: !on,
                  maxLength: 200,
                  keyboardType: TextInputType.emailAddress,
                  errorText: _form['contactEmail'],
                ),
              ],
            ),
          ),
          CmsBlock(
            title: 'Button on the service screen',
            child: DmstFormGrid(
              columns: 3,
              children: <Widget>[
                DmstDropdown<String>(
                  label: 'Button does',
                  value: _actionType,
                  enabled: on,
                  errorText: _form['actionType'],
                  items: <DmstOption<String>>[
                    for (final (String v, String l) in _actionTypes)
                      DmstOption<String>(value: v, label: l),
                  ],
                  onChanged: (String? v) =>
                      setState(() => _actionType = v ?? 'NONE'),
                ),
                if (_actionType != 'NONE')
                  DmstTextField(
                    controller: _actionLabel,
                    label: 'Button label',
                    required: true,
                    readOnly: !on,
                    maxLength: 40,
                    errorText: _form['actionLabel'],
                  ),
                if (_needsTarget)
                  DmstTextField(
                    controller: _actionTarget,
                    label: targetLabel,
                    hint: targetHint,
                    required: true,
                    readOnly: !on,
                    maxLength: 500,
                    errorText: _form['actionTarget'],
                  ),
              ],
            ),
          ),
          CmsBlock(
            title: 'Questions and answers',
            child: _faqEditor(on),
          ),
        ],
      ),
    );

    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AdminPanel(
          title: 'Listing',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DmstDropdown<String>(
                label: 'Category',
                hint: 'No category',
                value: categories.any((ServiceCategory c) => c.id == _categoryId)
                    ? _categoryId
                    : null,
                enabled: on,
                clearable: true,
                errorText: _form['categoryId'],
                items: <DmstOption<String>>[
                  for (final ServiceCategory c in categories)
                    DmstOption<String>(
                      value: c.id,
                      label: c.name,
                      subtitle: c.isActive ? null : 'Inactive',
                    ),
                ],
                onChanged: (String? v) => setState(() => _categoryId = v),
              ),
              const SizedBox(height: 16),
              DmstSwitch(
                value: _featured,
                label: 'Featured',
                subtitle:
                    'Listed with the featured services. Applies only while published.',
                onChanged: on ? (bool v) => setState(() => _featured = v) : null,
              ),
              const SizedBox(height: 16),
              DmstTextField(
                controller: _icon,
                label: 'Icon name',
                readOnly: !on,
                maxLength: 40,
                helperText: 'Name of the app icon, for example school.',
                errorText: _form['icon'],
              ),
              const SizedBox(height: 16),
              CmsImageField(
                label: 'Picture',
                imageId: _imageId,
                imageUrl: _imageUrl,
                purpose: 'service',
                enabled: on,
                errorText: _form['imageId'],
                onChanged: (String? id, String? url) => setState(() {
                  _imageId = id;
                  _imageUrl = url;
                }),
              ),
            ],
          ),
        ),
        if (s != null) ...<Widget>[
          const SizedBox(height: 16),
          AdminPanel(
            title: 'Publishing',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AdminDetailRow.widget(
                  'Status',
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DmstStatusChip(s.status),
                  ),
                ),
                AdminDetailRow(
                  'Last published',
                  s.publishedAt == null
                      ? 'Never'
                      : DmstFormat.dateTime(s.publishedAt),
                ),
                AdminDetailRow(
                  'Last changed',
                  DmstFormat.dateTime(s.updatedAt),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return CmsUnsavedGuard(
      dirty: dirty,
      child: ListenableBuilder(
        listenable: _form,
        builder: (BuildContext context, _) => AdminPage(
          title: s == null ? 'New service' : s.title,
          subtitle: s == null
              ? 'Saved as a draft first. Members see it after you publish.'
              : null,
          titleTrailing: s == null ? null : DmstStatusChip(s.status),
          actions: <Widget>[
            DmstButton.text(
              label: 'Back to services',
              onPressed: working
                  ? null
                  : () => cmsGuardedGo(
                      context,
                      dirty: dirty,
                      location: '/cms/services',
                    ),
            ),
            if (canStatus && s != null && _status != 'ARCHIVED')
              DmstButton.text(
                label: 'Archive',
                onPressed: working ? null : () => _setStatus('archive'),
              ),
            if (canStatus && live)
              DmstButton(
                label: 'Unpublish',
                variant: DmstButtonVariant.dangerOutline,
                size: DmstButtonSize.md,
                onPressed: working ? null : () => _setStatus('unpublish'),
              ),
            if (canStatus && _status == 'ARCHIVED')
              DmstButton.secondary(
                label: 'Move to drafts',
                size: DmstButtonSize.md,
                onPressed: working ? null : () => _setStatus('draft'),
              ),
            if (canManage)
              DmstButton(
                label: live ? 'Save changes' : 'Save draft',
                variant: savePrimary
                    ? DmstButtonVariant.primary
                    : DmstButtonVariant.secondary,
                size: DmstButtonSize.md,
                loading: _form.submitting && !_busy,
                onPressed: working || !dirty ? null : () => _save(),
              ),
            if (publishable && _status != 'ARCHIVED')
              DmstButton(
                label: 'Publish',
                variant: savePrimary
                    ? DmstButtonVariant.secondary
                    : DmstButtonVariant.primary,
                size: DmstButtonSize.md,
                loading: _busy,
                onPressed: working ? null : () => _setStatus('publish'),
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!canManage)
                const CmsReadOnlyBanner('this service', needs: 'Manage services'),
              if (canManage && !canStatus && s != null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: DmstBanner(
                    message:
                        'You can edit this service. Publishing, unpublishing and archiving also need the "Publish content" permission.',
                  ),
                ),
              if (canManage && live) ...<Widget>[
                const DmstBanner(
                  tone: DmstTone.warning,
                  message:
                      'This service is published. Members see your changes as soon as you save.',
                ),
                const SizedBox(height: 16),
              ],
              if (_form.hasErrors) ...<Widget>[
                AdminInlineError(
                  _form.message ??
                      'Some fields need correcting. They are marked below.',
                ),
                const SizedBox(height: 16),
              ],
              CmsTwoColumn(main: main, side: side),
            ],
          ),
        ),
      ),
    );
  }
}
