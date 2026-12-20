import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';

/// Chip for what members experience: Draft, Published, Expired or Archived.
/// "Expired" is a published announcement whose end date has passed.
class AnnouncementStateChip extends StatelessWidget {
  /// Creates the chip for [state] (`Announcement.stateAt`).
  const AnnouncementStateChip(this.state, {super.key});

  /// `DRAFT`, `PUBLISHED`, `EXPIRED` or `ARCHIVED`.
  final String state;

  @override
  Widget build(BuildContext context) => state == 'EXPIRED'
      ? const DmstStatusChip.tone(label: 'Expired', tone: DmstTone.warning)
      : DmstStatusChip(state);
}

/// Announcements — `/cms/announcements`. List with create and edit in a
/// dialog; publish, unpublish and archive from the row menu.
class AnnouncementsPage extends ConsumerWidget {
  /// Creates the page.
  const AnnouncementsPage({super.key});

  Future<void> _open(
    BuildContext context,
    WidgetRef ref, [
    Announcement? a,
  ]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => _AnnouncementDialog(announcement: a),
    );
    if (saved == true) {
      await ref.read(announcementsListProvider.notifier).refresh();
    }
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    Announcement a,
    String action,
  ) async {
    final bool expired =
        a.expiresAt != null && !a.expiresAt!.isAfter(DateTime.now());
    final (
      String title,
      String message,
      String confirm,
      String status,
      String done,
    ) = switch (action) {
      'publish' => (
        'Publish "${a.title}"?',
        expired
            ? 'Its end date (${DmstFormat.date(a.expiresAt)}) has passed, so members will still not see it. '
                  'Change the end date first if it should appear.'
            : 'Members see it in the app straight away'
                  '${a.expiresAt == null ? '.' : ', until the end of ${DmstFormat.date(a.expiresAt)}.'}',
        'Publish',
        'PUBLISHED',
        'Announcement published',
      ),
      'unpublish' => (
        'Unpublish "${a.title}"?',
        'Members no longer see it. It goes back to drafts and can be published again.',
        'Unpublish',
        'DRAFT',
        'Announcement unpublished',
      ),
      'archive' => (
        'Archive "${a.title}"?',
        'Members no longer see it. Archived announcements stay in this list and can be moved back to drafts.',
        'Archive',
        'ARCHIVED',
        'Announcement archived',
      ),
      _ => (
        'Move "${a.title}" to drafts?',
        'It stays hidden from members until you publish it.',
        'Move to drafts',
        'DRAFT',
        'Announcement moved to drafts',
      ),
    };
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: title,
      message: message,
      confirmLabel: confirm,
      destructive: action == 'archive' || action == 'unpublish',
    );
    if (!r.confirmed) return;
    try {
      await ref.read(cmsRepositoryProvider).setAnnouncementStatus(a.id, status);
      if (context.mounted) showAdminMessage(context, done);
      await ref.read(announcementsListProvider.notifier).refresh();
    } on ApiException catch (e) {
      if (context.mounted) showApiError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final PagedListState<Announcement> state = ref.watch(
      announcementsListProvider,
    );
    final PagedListController<Announcement> list = ref.read(
      announcementsListProvider.notifier,
    );
    final bool canEdit = can(ref, Perms.cmsEdit);
    final bool canPublish = can(ref, Perms.cmsPublish);
    final DateTime now = DateTime.now();

    return AdminPage(
      title: 'Announcements',
      subtitle:
          'News members read in the app. Pinned announcements come first, then the newest.',
      actions: <Widget>[
        if (canEdit)
          DmstButton(
            label: 'New announcement',
            icon: LucideIcons.plus,
            size: DmstButtonSize.md,
            onPressed: () => _open(context, ref),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            searchHint: 'Search by title',
            initialSearch: state.query.search,
            onSearch: list.setSearch,
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All statuses',
                value: state.query.filter('state') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('DRAFT', 'Draft'),
                  AdminFilterOption<String>('PUBLISHED', 'Published'),
                  AdminFilterOption<String>('EXPIRED', 'Expired'),
                  AdminFilterOption<String>('ARCHIVED', 'Archived'),
                ],
                onChanged: (String? v) => list.setFilter('state', v),
              ),
            ],
          ),
          AdminPagedTable<Announcement>(
            state: state,
            controller: list,
            what: 'announcements',
            showFooter: false,
            minWidth: 820,
            emptyTitle: 'No announcements yet',
            emptyMessage:
                'Announcements you publish appear on the home screen of the app.',
            emptyAction: canEdit
                ? DmstButton.secondary(
                    label: 'New announcement',
                    size: DmstButtonSize.md,
                    onPressed: () => _open(context, ref),
                  )
                : null,
            filteredEmptyTitle: 'No announcements match',
            onRowTap: (Announcement a) => _open(context, ref, a),
            columns: <AdminColumn<Announcement>>[
              AdminColumn<Announcement>(
                label: 'Title',
                flex: 4,
                cell: (BuildContext context, Announcement a) => Row(
                  children: <Widget>[
                    if (a.pinned)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Tooltip(
                          message: 'Pinned',
                          child: Icon(
                            LucideIcons.pin,
                            size: 16,
                            color: t.textSecondary,
                            semanticLabel: 'Pinned',
                          ),
                        ),
                      ),
                    Expanded(child: AdminCellText(a.title, strong: true)),
                  ],
                ),
              ),
              AdminColumn<Announcement>(
                label: 'Status',
                width: 130,
                cell: (BuildContext context, Announcement a) => Align(
                  alignment: Alignment.centerLeft,
                  child: AnnouncementStateChip(a.stateAt(now)),
                ),
              ),
              AdminColumn<Announcement>.text(
                label: 'Published',
                width: 180,
                value: (Announcement a) => a.publishedAt == null
                    ? 'Not yet'
                    : DmstFormat.dateTime(a.publishedAt),
              ),
              AdminColumn<Announcement>.text(
                label: 'Shown until',
                width: 180,
                value: (Announcement a) => a.expiresAt == null
                    ? 'No end date'
                    : DmstFormat.dateTime(a.expiresAt),
              ),
              if (canEdit || canPublish)
                AdminColumn<Announcement>(
                  label: '',
                  width: 56,
                  cell: (BuildContext context, Announcement a) =>
                      DmstMenuButton<String>(
                        tooltip: 'Actions for "${a.title}"',
                        items: <DmstMenuItem<String>>[
                          DmstMenuItem<String>(
                            value: 'edit',
                            label: canEdit
                                ? 'Edit announcement'
                                : 'View announcement',
                            icon: canEdit ? LucideIcons.pencil : LucideIcons.eye,
                          ),
                          if (canPublish && a.status == 'DRAFT')
                            const DmstMenuItem<String>(
                              value: 'publish',
                              label: 'Publish',
                              icon: LucideIcons.send,
                            ),
                          if (canPublish && a.status == 'PUBLISHED')
                            const DmstMenuItem<String>(
                              value: 'unpublish',
                              label: 'Unpublish',
                              icon: LucideIcons.eyeOff,
                            ),
                          if (canPublish && a.status != 'ARCHIVED')
                            const DmstMenuItem<String>(
                              value: 'archive',
                              label: 'Archive',
                              icon: LucideIcons.archive,
                              destructive: true,
                              dividerBefore: true,
                            ),
                          if (canPublish && a.status == 'ARCHIVED')
                            const DmstMenuItem<String>(
                              value: 'draft',
                              label: 'Move to drafts',
                              icon: LucideIcons.archiveRestore,
                            ),
                        ],
                        onSelected: (String action) => action == 'edit'
                            ? _open(context, ref, a)
                            : _setStatus(context, ref, a, action),
                      ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnnouncementDialog extends ConsumerStatefulWidget {
  const _AnnouncementDialog({this.announcement});

  final Announcement? announcement;

  @override
  ConsumerState<_AnnouncementDialog> createState() =>
      _AnnouncementDialogState();
}

class _AnnouncementDialogState extends ConsumerState<_AnnouncementDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.announcement?.title,
  );
  late final TextEditingController _body = TextEditingController(
    text: widget.announcement?.body,
  );
  late bool _pinned = widget.announcement?.pinned ?? false;
  late String? _imageId = widget.announcement?.imageId;
  late String? _imageUrl = widget.announcement?.imageUrl;
  late final DateTime? _originalUntil = _istDay(widget.announcement?.expiresAt);
  late DateTime? _until = _originalUntil;
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{'title', 'body', 'imageId', 'expiresAt'},
  );

  Announcement? get _a => widget.announcement;

  /// The Indian calendar day of an instant, as a local date for the picker.
  static DateTime? _istDay(DateTime? instant) {
    final DateTime? ist = DmstFormat.toIst(instant);
    return ist == null ? null : DateTime(ist.year, ist.month, ist.day);
  }

  bool get _dirty {
    final Announcement? a = _a;
    return _title.text != (a?.title ?? '') ||
        _body.text != (a?.body ?? '') ||
        _pinned != (a?.pinned ?? false) ||
        _imageId != a?.imageId ||
        _until != _originalUntil;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_dirty && !await confirmLeaveUnsaved(context)) return;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    _form.clearAll();
    if (_title.text.trim().length < 3) {
      _form.setFieldError('title', 'Enter a title of at least 3 characters.');
    }
    if (_body.text.trim().length < 3) {
      _form.setFieldError('body', 'Write the announcement text.');
    }
    if (_form.hasErrors) return;
    // The end date means "until the end of that day in India". An untouched
    // date keeps its exact stored time.
    final String? expiresAt = _until == null
        ? null
        : (_until == _originalUntil
              ? _a!.expiresAt!.toUtc().toIso8601String()
              : '${DmstFormat.apiDate(_until!)}T23:59:59+05:30');
    final bool ok = await _form.run(
      () => ref
          .read(cmsRepositoryProvider)
          .saveAnnouncement(_a?.id, <String, dynamic>{
            'title': _title.text.trim(),
            'body': _body.text.trim(),
            'imageId': _imageId,
            'pinned': _pinned,
            'expiresAt': expiresAt,
          }),
    );
    if (!ok || !mounted) return;
    showAdminMessage(
      context,
      _a == null
          ? 'Draft saved'
          : (_a!.status == 'PUBLISHED' ? 'Changes saved' : 'Draft saved'),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Announcement? a = _a;
    final bool canEdit = can(ref, Perms.cmsEdit);
    final bool live = a?.status == 'PUBLISHED';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _close();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ListenableBuilder(
              listenable: _form,
              builder: (BuildContext context, _) {
                final bool on = canEdit && !_form.submitting;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          a == null
                              ? 'New announcement'
                              : (canEdit
                                    ? 'Edit announcement'
                                    : 'Announcement'),
                          style: DmstTypography.title1.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        if (a != null)
                          AnnouncementStateChip(a.stateAt(DateTime.now())),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!canEdit) const CmsReadOnlyBanner('this announcement'),
                    if (canEdit && live) ...<Widget>[
                      const DmstBanner(
                        tone: DmstTone.warning,
                        message:
                            'This announcement is published. Members see your changes as soon as you save.',
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_form.message != null) ...<Widget>[
                      AdminInlineError(_form.message),
                      const SizedBox(height: 16),
                    ],
                    DmstTextField(
                      controller: _title,
                      label: 'Title',
                      required: true,
                      autofocus: a == null && canEdit,
                      readOnly: !on,
                      maxLength: 140,
                      errorText: _form['title'],
                      onChanged: (_) => _form.clear('title'),
                    ),
                    const SizedBox(height: 16),
                    CmsMarkdownField(
                      controller: _body,
                      label: 'Text',
                      required: true,
                      enabled: on,
                      sideBySide: false,
                      minLines: 6,
                      maxLines: 14,
                      maxLength: 5000,
                      errorText: _form['body'],
                      onChanged: (_) => _form.clear('body'),
                    ),
                    const SizedBox(height: 16),
                    CmsImageField(
                      label: 'Picture',
                      imageId: _imageId,
                      imageUrl: _imageUrl,
                      purpose: 'announcement',
                      enabled: on,
                      errorText: _form['imageId'],
                      onChanged: (String? id, String? url) => setState(() {
                        _imageId = id;
                        _imageUrl = url;
                      }),
                    ),
                    const SizedBox(height: 16),
                    DmstDateField(
                      label: 'Show until',
                      optional: true,
                      value: _until,
                      clearable: true,
                      enabled: on,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(DateTime.now().year + 5, 12, 31),
                      hint: 'No end date',
                      helperText:
                          'Members stop seeing it at the end of this day. Leave empty to show it until you unpublish or archive it.',
                      errorText: _form['expiresAt'],
                      onChanged: (DateTime? d) => setState(() => _until = d),
                    ),
                    const SizedBox(height: 12),
                    DmstSwitch(
                      value: _pinned,
                      label: 'Pin to the top',
                      subtitle:
                          'Pinned announcements are listed before all others.',
                      onChanged: on
                          ? (bool v) => setState(() => _pinned = v)
                          : null,
                    ),
                    if (a == null && canEdit) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        'New announcements are saved as drafts. Publish from the list when ready.',
                        style: DmstTypography.caption.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        DmstButton.text(
                          label: canEdit ? 'Cancel' : 'Close',
                          onPressed: _form.submitting ? null : _close,
                        ),
                        if (canEdit)
                          DmstButton(
                            label: live ? 'Save changes' : 'Save draft',
                            size: DmstButtonSize.md,
                            loading: _form.submitting,
                            onPressed: _save,
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
