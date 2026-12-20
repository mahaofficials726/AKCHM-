import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/form_widgets.dart';
import '../../shared/widgets/tab_header.dart';
import 'my_registrations_tab.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_wizard_page.dart';

/// One submitted registration: status, IDs, every field and its history.
class RegistrationDetailPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const RegistrationDetailPage({super.key, required this.id});

  /// Registration id.
  final String id;

  @override
  ConsumerState<RegistrationDetailPage> createState() =>
      _RegistrationDetailPageState();
}

class _RegistrationDetailPageState
    extends ConsumerState<RegistrationDetailPage> {
  late Future<Map<String, dynamic>> _data = _load();

  Future<Map<String, dynamic>> _load() =>
      ref.read(registrationRepositoryProvider).detail(widget.id);

  Future<void> _correct(Map<String, dynamic> member) async {
    final bool? sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            RegistrationWizardPage(resubmitId: widget.id, member: member),
      ),
    );
    if (sent == true) setState(() => _data = _load());
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Registration',
      child: FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder:
            (BuildContext context, AsyncSnapshot<Map<String, dynamic>> snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(color: Brand.maroon),
                );
              }
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          t(context, errorText(snap.error!)),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Brand.maroon,
                          ),
                          onPressed: () => setState(() => _data = _load()),
                          child: Text(t(context, 'Retry')),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return _content(snap.data!);
            },
      ),
    );
  }

  Widget _content(Map<String, dynamic> d) {
    final RegStatus status = RegStatus.parse(Json.string(d, 'status'));
    final Map<String, dynamic> m = Json.map(d, 'member') ?? <String, dynamic>{};
    final String? reason =
        Json.stringOrNull(d, 'correctionReason') ??
        Json.stringOrNull(d, 'rejectionReason');
    final List<Map<String, dynamic>> timeline = Json.list(
      d,
      'timeline',
      (Map<String, dynamic> e) => e,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                Json.string(d, 'regNo'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Brand.maroon,
                ),
              ),
            ),
            StatusChip(status),
          ],
        ),
        if (reason != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusColors(status).$1,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
            ),
            child: Text(
              '${t(context, status == RegStatus.rejected ? 'Reason for rejection' : 'Correction requested')}: $reason',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: statusColors(status).$2,
              ),
            ),
          ),
        ],
        if (status == RegStatus.correction) ...<Widget>[
          const SizedBox(height: 12),
          BrandButton(
            label: 'Correct & Resubmit',
            onPressed: () => _correct(m),
          ),
        ],
        const SizedBox(height: 14),
        ...memberSections(context, m),
        if (timeline.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            icon: Icons.history_rounded,
            title: 'History',
            children: <Widget>[
              for (final Map<String, dynamic> tItem in timeline)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Padding(
                        padding: EdgeInsets.only(top: 5),
                        child: Icon(Icons.circle, size: 9, color: Brand.maroon),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${t(context, _actionLabel(Json.string(tItem, 'action')))}'
                          '${Json.date(tItem, 'at') == null ? '' : ' · ${DateField.format(Json.date(tItem, 'at')!.toLocal())}'}'
                          '${Json.stringOrNull(tItem, 'reason') == null ? '' : '\n${Json.string(tItem, 'reason')}'}',
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: Brand.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  static String _actionLabel(String a) {
    final String s = a.replaceAll('_', ' ').toLowerCase();
    return s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';
  }
}

/// All member fields, grouped, as read-only cards.
List<Widget> memberSections(BuildContext context, Map<String, dynamic> m) {
  String v(String k) => Json.stringOrNull(m, k) ?? '—';
  String vt(String k) {
    final String? raw = Json.stringOrNull(m, k);
    return raw == null ? '—' : t(context, raw);
  }

  final Map<String, dynamic>? extra = Json.map(m, 'extra');
  String yn(String k) =>
      m[k] is bool ? t(context, (m[k] as bool) ? 'Yes' : 'No') : '—';
  String date(String k) {
    final DateTime? d = Json.date(m, k);
    return d == null ? '—' : DateField.format(d);
  }

  String place(Map<String, dynamic>? p) {
    if (p == null) return '—';
    final String s = <String?>[
      Json.stringOrNull(p, 'village'),
      Json.stringOrNull(p, 'gramPanchayat'),
      Json.stringOrNull(p, 'taluk'),
      Json.stringOrNull(p, 'district'),
    ].whereType<String>().join(', ');
    return s.isEmpty ? '—' : s;
  }

  final int? age = Json.intOrNull(m, 'age');
  final Map<String, dynamic>? present = Json.map(m, 'location');
  final List<(IconData, String, List<(String, String)>)>
  groups = <(IconData, String, List<(String, String)>)>[
    (
      Icons.badge_outlined,
      'Identity',
      <(String, String)>[
        ('Sl No.', v('serialNo')),
        ('Personal ID', v('memberCode')),
        ('Family ID', v('familyCode')),
        ('Name', v('fullName')),
        ("Father's / Husband's name", v('fatherOrGuardianName')),
        ('Gender', vt('gender')),
        (
          'Date of birth',
          '${date('dateOfBirth')}${age == null ? '' : ' (${tf(context, '{age} years', <String, Object?>{'age': age})})'}',
        ),
        ('Caste', vt('casteCategory')),
        ('Gotra / Bedagu', Json.stringOrNull(m, 'gotraBedagu') ?? v('gotra')),
        ('Aadhaar', v('aadhaar')),
      ],
    ),
    (
      Icons.contact_mail_outlined,
      'Contact',
      <(String, String)>[
        ('Phone', v('mobile')),
        ('Email', v('email')),
        (
          'Postal address',
          Json.stringOrNull(m, 'postalAddress') ??
              (present == null
                  ? '—'
                  : (Json.stringOrNull(present, 'addressLine') ?? '—')),
        ),
      ],
    ),
    (
      Icons.home_work_outlined,
      'Places',
      <(String, String)>[
        ('Native place', place(Json.map(m, 'nativePlace'))),
        ('Present residence', place(present)),
        if (present != null && Json.stringOrNull(present, 'pincode') != null)
          ('PIN code', Json.string(present, 'pincode')),
      ],
    ),
    (
      Icons.school_outlined,
      'Education & Job',
      <(String, String)>[
        ('Qualification', vt('education')),
        ('Job', vt('occupation')),
        if (extra != null &&
            Json.stringOrNull(extra, 'futureAspiration') != null)
          ('Future aspiration', Json.string(extra, 'futureAspiration')),
      ],
    ),
    (
      Icons.real_estate_agent_outlined,
      'Marriage & Property',
      <(String, String)>[
        ('Marital status', vt('maritalStatus')),
        ('Date of marriage', date('dateOfMarriage')),
        ('Agriculture land', yn('agricultureLand')),
        ('Own site', yn('ownSite')),
        ('Own building', yn('ownBuilding')),
      ],
    ),
    (
      Icons.notes_rounded,
      'Other',
      <(String, String)>[('RD No.', v('rdNumber')), ('Remarks', v('remarks'))],
    ),
  ];
  return <Widget>[
    for (final (IconData icon, String title, List<(String, String)> rows)
        in groups) ...<Widget>[
      SectionCard(
        icon: icon,
        title: t(context, title),
        children: <Widget>[
          for (final (String k, String val) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: Text(
                      t(context, k),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Brand.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: Text(
                      val,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: Brand.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
    ],
  ];
}
