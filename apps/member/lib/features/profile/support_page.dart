import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/brand_field.dart';
import '../../shared/widgets/form_widgets.dart';
import '../../shared/widgets/tab_header.dart';
import 'profile_repository.dart';

/// Sends a request to the office; it appears under Support Requests in admin.
class SupportPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const SupportPage({super.key, this.subject});

  /// Prefilled subject.
  final String? subject;

  @override
  ConsumerState<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends ConsumerState<SupportPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _subject = TextEditingController(
    text: widget.subject ?? '',
  );
  final TextEditingController _message = TextEditingController();
  late String _category = widget.subject == null ? 'GENERAL' : 'OTHER';
  bool _busy = false;

  static const Map<String, String> _categories = <String, String>{
    'GENERAL': 'General question',
    'REGISTRATION': 'Registration',
    'ACCOUNT': 'Account / sign-in',
    'DATA_CORRECTION': 'Correct my details',
    'TECHNICAL': 'App problem',
    'PRIVACY': 'Privacy',
    'OTHER': 'Other / services',
  };

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final String ticket = await ref
          .read(profileRepositoryProvider)
          .raiseSupport(
            category: _category,
            subject: _subject.text,
            message: _message.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      showMessage(
        context,
        t(
          context,
          ticket.isEmpty
              ? 'Request sent.'
              : 'Request {ticket} sent. The office will contact you.',
        ).replaceAll('{ticket}', ticket),
      );
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Help & Support',
      subtitle: 'We are here to help',
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            PickerField<String>(
              label: 'Topic',
              required: true,
              value: _category,
              load: () async => _categories.keys.toList(),
              itemLabel: (String k) => t(context, _categories[k] ?? k),
              onChanged: (String? v) =>
                  setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 14),
            BrandTextField(
              controller: _subject,
              label: 'Subject',
              hint: 'Short summary',
              maxLength: 120,
              validator: (String? v) => (v ?? '').trim().length < 4
                  ? t(context, 'Add a short subject (4+ characters)')
                  : null,
            ),
            const SizedBox(height: 14),
            BrandTextField(
              controller: _message,
              label: 'Message',
              hint: 'Describe what you need',
              maxLines: 6,
              maxLength: 4000,
              validator: (String? v) => (v ?? '').trim().length < 10
                  ? t(context, 'Describe the issue (10+ characters)')
                  : null,
            ),
            const SizedBox(height: 20),
            BrandButton(label: 'Send Request', busy: _busy, onPressed: _send),
            const SizedBox(height: 12),
            Text(
              t(
                context,
                'Your request goes to the Mahasabha office with your name and mobile number.',
              ),
              style: const TextStyle(fontSize: 13, color: Brand.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
