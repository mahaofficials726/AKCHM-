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
  late final Future<List<SupportRequest>> _history = ref
      .read(profileRepositoryProvider)
      .mySupport();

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
              style: TextStyle(fontSize: 13, color: Brand.inkMuted),
            ),
            FutureBuilder<List<SupportRequest>>(
              future: _history,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<List<SupportRequest>> snap,
                  ) {
                    final List<SupportRequest> items =
                        snap.data ?? const <SupportRequest>[];
                    if (items.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 28),
                        Text(
                          t(context, 'My requests'),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Brand.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final SupportRequest r in items) _RequestCard(r),
                      ],
                    );
                  },
            ),
          ],
        ),
      ),
    );
  }
}

const Map<String, String> _statusLabel = <String, String>{
  'OPEN': 'Open',
  'IN_PROGRESS': 'In progress',
  'RESOLVED': 'Resolved',
  'CLOSED': 'Closed',
};

class _RequestCard extends StatelessWidget {
  const _RequestCard(this.r);

  final SupportRequest r;

  @override
  Widget build(BuildContext context) {
    final bool done = r.status == 'RESOLVED' || r.status == 'CLOSED';
    final DateTime? at = r.createdAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.primary.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  r.subject,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Brand.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t(context, _statusLabel[r.status] ?? r.status),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: done ? Brand.success : Brand.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            at == null
                ? r.ticketNo
                : '${r.ticketNo} · ${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}/${at.year}',
            style: TextStyle(fontSize: 12, color: Brand.inkMuted),
          ),
          const SizedBox(height: 8),
          Text(r.message, style: TextStyle(fontSize: 14, color: Brand.ink)),
          if (r.adminReply != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Brand.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t(context, 'Reply from the office'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Brand.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r.adminReply!,
                    style: TextStyle(fontSize: 14, color: Brand.ink),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
