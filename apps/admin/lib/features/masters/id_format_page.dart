import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';
import 'masters_repository.dart';
import 'masters_widgets.dart';

/// Format offered when none has been saved yet.
const IdFormatDraft _defaultFormat = IdFormatDraft(
  orgPrefix: 'DMST',
  familyTemplate: '{ORG}-{DIST}-{TALUK}-{SEQ}',
  memberTemplate: '{FAMILY}-{MSEQ}',
  scope: IdScope.taluk,
  familySeqWidth: 4,
  memberSeqWidth: 2,
);

/// ID format — `/masters/id-format`. The Family ID and Member ID format in
/// use, an editor with a live preview that saves a new version, and the
/// version history. Editing needs `masters.idConfig`.
class IdFormatPage extends ConsumerWidget {
  /// Creates the page.
  const IdFormatPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canEdit = can(ref, Perms.mastersIdConfig);
    return AdminPage(
      title: 'ID format',
      subtitle:
          'How Family IDs and Member IDs are built for new registrations.',
      maxWidth: 1100,
      child: AsyncValueView<IdFormatState>(
        value: ref.watch(idFormatProvider),
        what: 'the ID format',
        loadingLabel: 'Loading the ID format',
        onRetry: () => ref.invalidate(idFormatProvider),
        data: (IdFormatState s) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!canEdit) const MastersReadOnlyNotice('the ID format'),
            if (s.active == null)
              Padding(
                padding: const EdgeInsets.only(bottom: DmstSpacing.md),
                child: DmstBanner(
                  tone: DmstTone.warning,
                  title: 'No ID format is set',
                  message: canEdit
                      ? 'Family and Member IDs cannot be issued until a '
                            'format is saved below.'
                      : 'Family and Member IDs cannot be issued until an '
                            'administrator who may change the ID format '
                            'saves one.',
                ),
              )
            else ...<Widget>[
              _CurrentFormat(state: s),
              const SizedBox(height: DmstSpacing.lg),
            ],
            if (canEdit) ...<Widget>[
              _IdFormatEditor(
                // A saved version resets the editor to the new format.
                key: ValueKey<int>(s.active?.version ?? 0),
                current: s.active,
                nextVersion: s.history.isEmpty
                    ? 1
                    : s.history
                              .map((IdFormatVersion v) => v.version)
                              .reduce((int a, int b) => a > b ? a : b) +
                          1,
                onSaved: () => ref.invalidate(idFormatProvider),
              ),
              const SizedBox(height: DmstSpacing.lg),
            ],
            if (s.history.isNotEmpty) _History(s.history),
          ],
        ),
      ),
    );
  }
}

class _CurrentFormat extends StatelessWidget {
  const _CurrentFormat({required this.state});

  final IdFormatState state;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final IdFormatVersion v = state.active!;
    final IdFormatDraft f = v.format;
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: DmstSpacing.sm,
            runSpacing: DmstSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                'Format in use',
                style: DmstTypography.title2.copyWith(color: t.textPrimary),
              ),
              DmstStatusChip.tone(
                label: 'Version ${v.version}',
                tone: DmstTone.success,
              ),
              Text(
                'since ${DmstFormat.dateTime(v.createdAt)}',
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: DmstSpacing.md),
          if (state.exampleFamily != null && state.exampleMember != null)
            _Examples(
              family: state.exampleFamily!,
              member: state.exampleMember!,
            ),
          const SizedBox(height: DmstSpacing.sm),
          AdminDetailRow(
            'Organisation prefix',
            f.orgPrefix.isEmpty ? 'None' : f.orgPrefix,
          ),
          AdminDetailRow('Family ID pattern', f.familyTemplate),
          AdminDetailRow('Member ID pattern', f.memberTemplate),
          AdminDetailRow('Family numbering', f.scope.label),
          AdminDetailRow(
            'Digits',
            '${f.familySeqWidth} in the family number, '
                '${f.memberSeqWidth} in the member number',
          ),
          AdminDetailRow(
            'Families issued',
            DmstFormat.number(v.familiesIssued),
          ),
        ],
      ),
    );
  }
}

/// Example IDs with the note on the sample codes.
class _Examples extends StatelessWidget {
  const _Examples({required this.family, required this.member, this.second});

  final String family;
  final String member;
  final String? second;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    Widget item(String label, String id) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: DmstTypography.caption.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: DmstSpacing.xxs),
        DmstIdBadge(id: id, label: label, copyable: false),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: DmstSpacing.xl,
          runSpacing: DmstSpacing.sm,
          children: <Widget>[
            item('First family', family),
            if (second != null) item('Next family', second!),
            item('Its first member', member),
          ],
        ),
        const SizedBox(height: DmstSpacing.xs),
        Text(
          'Examples for district code MYS and taluk code HNS.',
          style: DmstTypography.caption.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }
}

class _IdFormatEditor extends ConsumerStatefulWidget {
  const _IdFormatEditor({
    super.key,
    required this.current,
    required this.nextVersion,
    required this.onSaved,
  });

  final IdFormatVersion? current;
  final int nextVersion;
  final VoidCallback onSaved;

  @override
  ConsumerState<_IdFormatEditor> createState() => _IdFormatEditorState();
}

class _IdFormatEditorState extends ConsumerState<_IdFormatEditor> {
  late final IdFormatDraft _start = widget.current?.format ?? _defaultFormat;
  late final TextEditingController _prefix = TextEditingController(
    text: _start.orgPrefix,
  );
  late final TextEditingController _family = TextEditingController(
    text: _start.familyTemplate,
  );
  late final TextEditingController _member = TextEditingController(
    text: _start.memberTemplate,
  );
  late IdScope _scope = _start.scope;
  late int _familyWidth = _start.familySeqWidth;
  late int _memberWidth = _start.memberSeqWidth;

  Timer? _debounce;
  int _request = 0;
  bool _previewing = false;
  bool _saving = false;
  IdPreview? _preview;
  Map<String, String> _errors = const <String, String>{};
  String? _message;

  IdFormatDraft get _draft => IdFormatDraft(
    orgPrefix: _prefix.text.trim().toUpperCase(),
    familyTemplate: _family.text.trim(),
    memberTemplate: _member.text.trim(),
    scope: _scope,
    familySeqWidth: _familyWidth,
    memberSeqWidth: _memberWidth,
  );

  /// With no format saved yet, the defaults themselves are a change.
  bool get _changed => widget.current == null || !_draft.sameAs(_start);

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _prefix.dispose();
    _family.dispose();
    _member.dispose();
    super.dispose();
  }

  void _edited() {
    _debounce?.cancel();
    setState(() => _previewing = true);
    _debounce = Timer(const Duration(milliseconds: 400), _loadPreview);
  }

  Future<void> _loadPreview() async {
    final int id = ++_request;
    setState(() => _previewing = true);
    try {
      final IdPreview p = await ref
          .read(mastersRepositoryProvider)
          .previewIdFormat(_draft);
      if (!mounted || id != _request) return;
      setState(() {
        _preview = p;
        _errors = const <String, String>{};
        _message = null;
        _previewing = false;
      });
    } on Object catch (e) {
      if (!mounted || id != _request) return;
      final ApiException x = ApiException.from(e);
      setState(() {
        _preview = null;
        _errors = x.fieldErrors;
        // Field messages sit under their inputs; anything else is shown
        // in the preview area.
        _message = x.fieldErrors.isEmpty ? x.message : null;
        _previewing = false;
      });
    }
  }

  void _reset() {
    _prefix.text = _start.orgPrefix;
    _family.text = _start.familyTemplate;
    _member.text = _start.memberTemplate;
    _scope = _start.scope;
    _familyWidth = _start.familySeqWidth;
    _memberWidth = _start.memberSeqWidth;
    _edited();
  }

  Future<void> _save() async {
    final IdPreview? p = _preview;
    if (p == null) return;
    final IdFormatDraft draft = _draft;
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Save new ID format?',
      message:
          'Families and members registered from now on get IDs like '
          '${p.family} and ${p.member}. IDs already issued do not change. '
          '${widget.current == null ? 'This becomes version ${widget.nextVersion}.' : 'This becomes version ${widget.nextVersion}; version '
                    '${widget.current!.version} stays in the history.'}',
      confirmLabel: 'Save new ID format',
      icon: LucideIcons.hash,
    );
    if (!r.confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(mastersRepositoryProvider).saveIdFormat(draft);
      if (!mounted) return;
      showAdminMessage(context, 'New ID format saved');
      widget.onSaved();
    } on Object catch (e) {
      if (!mounted) return;
      final ApiException x = ApiException.from(e);
      setState(() {
        _errors = x.fieldErrors;
        _message = x.message;
        _preview = null;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _sample(int width) => '1'.padLeft(width, '0');

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool canSave =
        _changed && _preview != null && !_previewing && !_saving;
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            widget.current == null ? 'Set the format' : 'Change the format',
            style: DmstTypography.title2.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: DmstSpacing.xxs),
          Text(
            'Saving creates a new version for IDs issued from then on. IDs '
            'already issued are never rewritten.',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstFormGrid(
            children: <Widget>[
              DmstTextField(
                controller: _prefix,
                label: 'Organisation prefix',
                optional: true,
                helperText:
                    'Up to 8 capital letters or digits. Replaces {ORG}.',
                textCapitalization: TextCapitalization.characters,
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(8),
                ],
                enabled: !_saving,
                errorText: _errors['orgPrefix'],
                onChanged: (_) => _edited(),
              ),
              DmstDropdown<IdScope>(
                label: 'Family numbering',
                helperText: 'Where the family number starts again from 1.',
                items: <DmstOption<IdScope>>[
                  for (final IdScope s in IdScope.values)
                    DmstOption<IdScope>(value: s, label: s.label),
                ],
                value: _scope,
                enabled: !_saving,
                errorText: _errors['familyScope'],
                onChanged: (IdScope? v) {
                  if (v == null) return;
                  _scope = v;
                  _edited();
                },
              ),
              DmstTextField(
                controller: _family,
                label: 'Family ID pattern',
                required: true,
                helperText:
                    'Pieces: {ORG} prefix, {DIST} district code, {TALUK} '
                    'taluk code, {SEQ} family number. Join them with '
                    'letters, digits, - / or _.',
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(60),
                ],
                enabled: !_saving,
                errorText: _errors['familyTemplate'],
                onChanged: (_) => _edited(),
              ),
              DmstTextField(
                controller: _member,
                label: 'Member ID pattern',
                required: true,
                helperText:
                    'Must contain {FAMILY} (the Family ID) and {MSEQ} (the '
                    "member's number in the family).",
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(60),
                ],
                enabled: !_saving,
                errorText: _errors['memberTemplate'],
                onChanged: (_) => _edited(),
              ),
              DmstDropdown<int>(
                label: 'Digits in the family number',
                items: <DmstOption<int>>[
                  for (int w = 3; w <= 8; w++)
                    DmstOption<int>(
                      value: w,
                      label: '$w digits (${_sample(w)})',
                    ),
                ],
                value: _familyWidth,
                enabled: !_saving,
                errorText: _errors['familySeqWidth'],
                onChanged: (int? v) {
                  if (v == null) return;
                  _familyWidth = v;
                  _edited();
                },
              ),
              DmstDropdown<int>(
                label: 'Digits in the member number',
                items: <DmstOption<int>>[
                  for (int w = 1; w <= 4; w++)
                    DmstOption<int>(
                      value: w,
                      label:
                          '$w ${w == 1 ? 'digit' : 'digits'} (${_sample(w)})',
                    ),
                ],
                value: _memberWidth,
                enabled: !_saving,
                errorText: _errors['memberSeqWidth'],
                onChanged: (int? v) {
                  if (v == null) return;
                  _memberWidth = v;
                  _edited();
                },
              ),
            ],
          ),
          const SizedBox(height: DmstSpacing.lg),
          Container(
            padding: const EdgeInsets.all(DmstSpacing.md),
            decoration: BoxDecoration(
              color: t.background,
              borderRadius: DmstRadius.brMd,
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Preview',
                      style: DmstTypography.title3.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(width: DmstSpacing.xs),
                    if (_previewing)
                      const DmstSpinner(
                        size: 14,
                        semanticLabel: 'Updating the preview',
                      ),
                  ],
                ),
                const SizedBox(height: DmstSpacing.sm),
                if (_preview != null)
                  Opacity(
                    opacity: _previewing ? 0.5 : 1,
                    child: _Examples(
                      family: _preview!.family,
                      second: _preview!.secondFamily,
                      member: _preview!.member,
                    ),
                  )
                else if (!_previewing || _errors.isNotEmpty || _message != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _message ??
                          'Correct the highlighted settings to see the '
                              'IDs this format produces.',
                      style: DmstTypography.body.copyWith(color: t.danger),
                    ),
                  )
                else
                  Text(
                    'Working out the example IDs',
                    style: DmstTypography.body.copyWith(color: t.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: DmstSpacing.lg),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: DmstSpacing.xs,
            runSpacing: DmstSpacing.xs,
            children: <Widget>[
              if (widget.current != null && !_changed)
                Text(
                  'Same as the format in use',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              if (widget.current != null)
                DmstButton.text(
                  label: 'Discard changes',
                  onPressed: _changed && !_saving ? _reset : null,
                ),
              DmstButton(
                label: 'Save new ID format',
                size: DmstButtonSize.md,
                loading: _saving,
                onPressed: canSave ? _save : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.history);

  final List<IdFormatVersion> history;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Version history',
          style: DmstTypography.title2.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: DmstSpacing.xxs),
        Text(
          'Every family keeps the ID it was given, whichever version '
          'issued it.',
          style: DmstTypography.body.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: DmstSpacing.sm),
        DmstDataTable<IdFormatVersion>(
          rows: history,
          rowId: (IdFormatVersion v) => v.version,
          columns: <DmstColumn<IdFormatVersion>>[
            DmstColumn<IdFormatVersion>.text(
              label: 'Version',
              width: 90,
              text: (IdFormatVersion v) => '${v.version}',
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Family ID pattern',
              flex: 3,
              minWidth: 200,
              text: (IdFormatVersion v) => v.format.familyTemplate,
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Member ID pattern',
              flex: 2,
              minWidth: 150,
              text: (IdFormatVersion v) => v.format.memberTemplate,
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Prefix',
              width: 100,
              text: (IdFormatVersion v) => v.format.orgPrefix,
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Numbering',
              flex: 3,
              minWidth: 200,
              text: (IdFormatVersion v) => v.format.scope.label,
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Families issued',
              width: 140,
              numeric: true,
              text: (IdFormatVersion v) => DmstFormat.number(v.familiesIssued),
            ),
            DmstColumn<IdFormatVersion>.text(
              label: 'Saved',
              width: 180,
              text: (IdFormatVersion v) => DmstFormat.dateTime(v.createdAt),
            ),
            DmstColumn<IdFormatVersion>(
              label: 'Status',
              width: 120,
              cell: (BuildContext context, IdFormatVersion v) => v.isActive
                  ? const DmstStatusChip.tone(
                      label: 'In use',
                      tone: DmstTone.success,
                    )
                  : const DmstStatusChip.tone(
                      label: 'Replaced',
                      tone: DmstTone.neutral,
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
