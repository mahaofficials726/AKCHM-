import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

/// Opens the editor for [template]. Completes with true when it was saved.
/// With [canEdit] false the template is shown read-only.
Future<bool> showTemplateEditor(
  BuildContext context,
  NotificationTemplate template, {
  required bool canEdit,
}) async {
  final bool? saved = await showDmstDialog<bool>(
    context: context,
    barrierDismissible: !canEdit,
    builder: (BuildContext context) =>
        TemplateEditDialog(template: template, canEdit: canEdit),
  );
  return saved ?? false;
}

/// One template, a section per channel: on/off, wording, the placeholders
/// it may use and a preview with sample values.
class TemplateEditDialog extends ConsumerStatefulWidget {
  /// Creates the dialog.
  const TemplateEditDialog({
    super.key,
    required this.template,
    required this.canEdit,
  });

  /// The template as the list loaded it.
  final NotificationTemplate template;

  /// False shows the template without controls to change it.
  final bool canEdit;

  @override
  ConsumerState<TemplateEditDialog> createState() => _TemplateEditDialogState();
}

class _TemplateEditDialogState extends ConsumerState<TemplateEditDialog> {
  final FormSubmitController _form = FormSubmitController(
    fields: <String>{
      'smsBody',
      'emailSubject',
      'emailBody',
      'pushTitle',
      'pushBody',
    },
  );
  NotificationChannel _channel = NotificationChannel.sms;
  late bool _smsOn = widget.template.smsEnabled;
  late bool _emailOn = widget.template.emailEnabled;
  late bool _pushOn = widget.template.pushEnabled;
  late final TextEditingController _smsBody = _controller(
    widget.template.smsBody,
  );
  late final TextEditingController _emailSubject = _controller(
    widget.template.emailSubject,
  );
  late final TextEditingController _emailBody = _controller(
    widget.template.emailBody,
  );
  late final TextEditingController _pushTitle = _controller(
    widget.template.pushTitle,
  );
  late final TextEditingController _pushBody = _controller(
    widget.template.pushBody,
  );

  TextEditingController _controller(String? text) =>
      TextEditingController(text: text ?? '')
        ..addListener(() => setState(() {}));

  @override
  void initState() {
    super.initState();
    _channel = widget.template.enabledChannels.isEmpty
        ? NotificationChannel.sms
        : widget.template.enabledChannels.first;
  }

  @override
  void dispose() {
    _form.dispose();
    for (final TextEditingController c in <TextEditingController>[
      _smsBody,
      _emailSubject,
      _emailBody,
      _pushTitle,
      _pushBody,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _on => switch (_channel) {
    NotificationChannel.sms => _smsOn,
    NotificationChannel.email => _emailOn,
    NotificationChannel.push => _pushOn,
  };

  TextEditingController get _body => switch (_channel) {
    NotificationChannel.sms => _smsBody,
    NotificationChannel.email => _emailBody,
    NotificationChannel.push => _pushBody,
  };

  TextEditingController? get _heading => switch (_channel) {
    NotificationChannel.sms => null,
    NotificationChannel.email => _emailSubject,
    NotificationChannel.push => _pushTitle,
  };

  String get _bodyField => switch (_channel) {
    NotificationChannel.sms => 'smsBody',
    NotificationChannel.email => 'emailBody',
    NotificationChannel.push => 'pushBody',
  };

  String? get _headingField => switch (_channel) {
    NotificationChannel.sms => null,
    NotificationChannel.email => 'emailSubject',
    NotificationChannel.push => 'pushTitle',
  };

  void _setOn(bool v) => setState(() {
    switch (_channel) {
      case NotificationChannel.sms:
        _smsOn = v;
      case NotificationChannel.email:
        _emailOn = v;
      case NotificationChannel.push:
        _pushOn = v;
    }
  });

  /// Adds `{{variable}}` at the cursor of the message field.
  void _insert(String variable) {
    final TextEditingController c = _body;
    final String token = '{{$variable}}';
    final TextSelection sel = c.selection;
    final int start = sel.isValid ? sel.start : c.text.length;
    final int end = sel.isValid ? sel.end : c.text.length;
    c.value = TextEditingValue(
      text: c.text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    _form.clear(_bodyField);
  }

  static String? _orNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text;

  /// A channel that is switched on needs wording; otherwise members would
  /// get an empty message.
  bool _validate() {
    final List<(bool, TextEditingController, String, NotificationChannel)>
    checks = <(bool, TextEditingController, String, NotificationChannel)>[
      (_smsOn, _smsBody, 'smsBody', NotificationChannel.sms),
      (_emailOn, _emailSubject, 'emailSubject', NotificationChannel.email),
      (_emailOn, _emailBody, 'emailBody', NotificationChannel.email),
      (_pushOn, _pushTitle, 'pushTitle', NotificationChannel.push),
      (_pushOn, _pushBody, 'pushBody', NotificationChannel.push),
    ];
    NotificationChannel? first;
    _form.clearAll();
    for (final (
          bool on,
          TextEditingController c,
          String field,
          NotificationChannel ch,
        )
        in checks) {
      if (on && c.text.trim().isEmpty) {
        _form.setFieldError(
          field,
          'Write the wording, or switch ${ch.label} off.',
        );
        first ??= ch;
      }
    }
    if (first != null) setState(() => _channel = first!);
    return first == null;
  }

  Future<void> _save() async {
    if (!_validate()) return;
    final NotificationTemplate t = widget.template;
    final bool ok = await _form.run(
      () => ref
          .read(notificationRepositoryProvider)
          .saveTemplate(t.key, <String, dynamic>{
            'name': t.name,
            'description': t.description,
            'variables': t.variables,
            'smsEnabled': _smsOn,
            'smsBody': _orNull(_smsBody),
            'emailEnabled': _emailOn,
            'emailSubject': _orNull(_emailSubject),
            'emailBody': _orNull(_emailBody),
            'pushEnabled': _pushOn,
            'pushTitle': _orNull(_pushTitle),
            'pushBody': _orNull(_pushBody),
          }),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final NotificationTemplate tpl = widget.template;
    final bool edit = widget.canEdit;
    final TextEditingController? heading = _heading;
    final List<String> unknown = unknownTemplateVariables(
      '${heading?.text ?? ''} ${_body.text}',
      tpl.variables,
    );

    return ListenableBuilder(
      listenable: _form,
      builder: (BuildContext context, _) => DmstDialog(
        title: tpl.name,
        message: tpl.description,
        maxWidth: 720,
        showClose: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!edit) ...<Widget>[
              const AdminInlineError(
                'Your role can read this template but not change it.',
                info: true,
              ),
              const SizedBox(height: 12),
            ],
            AdminInlineError(_form.message),
            if (_form.message != null) const SizedBox(height: 12),
            DmstSegmented<NotificationChannel>(
              expanded: true,
              segments: <DmstOption<NotificationChannel>>[
                for (final NotificationChannel c in NotificationChannel.values)
                  DmstOption<NotificationChannel>(value: c, label: c.label),
              ],
              value: _channel,
              onChanged: (NotificationChannel c) =>
                  setState(() => _channel = c),
            ),
            const SizedBox(height: 16),
            DmstSwitch(
              value: _on,
              label: 'Send by ${_channel.label}',
              subtitle: _on
                  ? 'Members get this message by ${_channel.label}.'
                  : 'Nothing is sent by ${_channel.label}.',
              onChanged: edit && !_form.submitting ? _setOn : null,
            ),
            const SizedBox(height: 16),
            if (heading != null) ...<Widget>[
              DmstTextField(
                key: ValueKey<String>('heading-${_channel.name}'),
                label: _channel == NotificationChannel.email
                    ? 'Subject'
                    : 'Title',
                controller: heading,
                readOnly: !edit,
                maxLength: 200,
                errorText: _form[_headingField!],
                onChanged: (_) => _form.clear(_headingField!),
              ),
              const SizedBox(height: 12),
            ],
            DmstTextArea(
              key: ValueKey<String>('body-${_channel.name}'),
              label: 'Message',
              controller: _body,
              readOnly: !edit,
              minLines: _channel == NotificationChannel.email ? 6 : 3,
              maxLines: 10,
              maxLength: _channel == NotificationChannel.email ? 10000 : 4000,
              errorText: _form[_bodyField],
              onChanged: (_) => _form.clear(_bodyField),
            ),
            if (tpl.variables.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                edit
                    ? 'Placeholders are replaced with the real value when '
                          'the message is sent. Choose one to add it to the '
                          'message.'
                    : 'Placeholders are replaced with the real value when '
                          'the message is sent.',
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String v in tpl.variables)
                    Tooltip(
                      message: 'Example: ${templateSampleValues[v] ?? v}',
                      child: ActionChip(
                        label: Text('{{$v}}'),
                        onPressed: edit ? () => _insert(v) : null,
                      ),
                    ),
                ],
              ),
            ],
            if (unknown.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              DmstBanner(
                tone: DmstTone.warning,
                message:
                    'This template cannot fill '
                    '${unknown.map((String v) => '{{$v}}').join(', ')}. '
                    'Members would see it exactly as written.',
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Preview with sample values',
              style: DmstTypography.label.copyWith(color: t.textPrimary),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.isDark ? t.surfaceRaised : t.background,
                borderRadius: DmstRadius.brMd,
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (heading != null && heading.text.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        renderTemplatePreview(heading.text),
                        style: DmstTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                  Text(
                    _body.text.trim().isEmpty
                        ? 'No message written for ${_channel.label}.'
                        : renderTemplatePreview(_body.text),
                    style: DmstTypography.body.copyWith(
                      color: _body.text.trim().isEmpty
                          ? t.textSecondary
                          : t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: edit
            ? <Widget>[
                DmstButton.secondary(
                  label: 'Cancel',
                  size: DmstButtonSize.md,
                  onPressed: _form.submitting
                      ? null
                      : () => Navigator.of(context).pop(false),
                ),
                DmstButton(
                  label: 'Save template',
                  size: DmstButtonSize.md,
                  loading: _form.submitting,
                  onPressed: _save,
                ),
              ]
            : <Widget>[
                DmstButton.secondary(
                  label: 'Close',
                  size: DmstButtonSize.md,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
      ),
    );
  }
}
