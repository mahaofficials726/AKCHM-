// Temporary: parses real payloads from the dev backend through the models.
// Deleted after verification.
import 'package:dio/dio.dart';
import 'package:dmst_admin/features/dashboard/dashboard_models.dart';
import 'package:dmst_admin/features/registrations/registration_models.dart';
import 'package:dmst_admin/features/search/search_page.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('live payloads parse', () async {
    const String base = 'http://localhost:4000/api/v1';
    final Dio dio = Dio(BaseOptions(validateStatus: (_) => true));
    Future<String> token(String email) async {
      final Response<dynamic> r = await dio.post<dynamic>(
        '$base/admin/auth/login',
        data: <String, dynamic>{'email': email, 'password': 'ChangeMe@2026'},
      );
      return (r.data as Map)['accessToken'] as String;
    }

    final String t = await token('superadmin@dmst.local');
    Future<Map<String, dynamic>> get(String path, [String? tok]) async {
      final Response<dynamic> r = await dio.get<dynamic>(
        '$base$path',
        options: Options(
          headers: <String, String>{'Authorization': 'Bearer ${tok ?? t}'},
        ),
      );
      expect(r.statusCode, 200, reason: '$path -> ${r.data}');
      return Map<String, dynamic>.from(r.data as Map);
    }

    final DashboardData d = DashboardData.fromJson(
      await get('/admin/dashboard'),
    );
    // ignore: avoid_print
    print(
      'dashboard: kpis=${d.kpis.length} growth=${d.growth.length} '
      'districts=${d.byDistrict.length} taluks=${d.byTaluk.length} '
      'latest=${d.latestRegistrations.length} decisions=${d.latestApprovalActivity.length} '
      'activity=${d.recentAdminActivity.length} review=${d.pending.review} from=${d.from}',
    );
    expect(d.growth, isNotEmpty);
    expect(d.kpi('totalMembers'), greaterThan(0));

    final Paged<RegistrationRow> regs = Paged<RegistrationRow>.fromJson(
      await get('/admin/registrations?pageSize=100&sort=memberName&dir=asc'),
      RegistrationRow.fromJson,
    );
    // ignore: avoid_print
    print(
      'registrations: ${regs.items.length}/${regs.total} pages=${regs.pages}',
    );
    expect(
      regs.items.every((RegistrationRow r) => r.regNo.startsWith('REG-')),
      isTrue,
    );
    for (final String f in <String>[
      'status=APPROVED',
      'queue=contact',
      'view=incomplete',
      'type=NEW_FAMILY',
      'channel=APP',
      'from=2026-12-01&to=2026-12-12',
    ]) {
      final Paged<RegistrationRow> p = Paged<RegistrationRow>.fromJson(
        await get('/admin/registrations?$f'),
        RegistrationRow.fromJson,
      );
      // ignore: avoid_print
      print('  filter $f -> ${p.total}');
    }
    final RegistrationCounts c = RegistrationCounts.fromJson(
      await get('/admin/registrations/counts'),
    );
    expect(c.all, regs.total);

    int withHistoryChanges = 0;
    int withWarnings = 0;
    for (final RegistrationRow r in regs.items) {
      final RegistrationDetail det = RegistrationDetail.fromJson(
        await get('/admin/registrations/${r.id}'),
      );
      expect(det.regNo, r.regNo);
      expect(det.member.memberCode, r.memberCode);
      expect(det.history, isNotEmpty);
      expect(det.familyMembers, isNotEmpty);
      if (det.history.any((HistoryEntry h) => h.changes.isNotEmpty)) {
        withHistoryChanges++;
      }
      if (det.warnings.isNotEmpty) withWarnings++;
    }
    // ignore: avoid_print
    print(
      'details parsed: ${regs.items.length}, with changes=$withHistoryChanges, with warnings=$withWarnings',
    );

    final Paged<FamilyRow> fams = Paged<FamilyRow>.fromJson(
      await get('/admin/families?pageSize=100'),
      FamilyRow.fromJson,
    );
    int members = 0;
    for (final FamilyRow f in fams.items) {
      final FamilyDetail fd = FamilyDetail.fromJson(
        await get('/admin/families/${f.familyCode}'),
      );
      expect(fd.familyCode, f.familyCode);
      for (final MemberDto m in fd.members) {
        final MemberDto md = MemberDto.fromJson(
          await get('/admin/members/${m.memberCode}'),
        );
        expect(md.fullName, m.fullName);
        expect(md.registrationId, isNotNull);
        members++;
      }
    }
    // ignore: avoid_print
    print('families parsed: ${fams.items.length}, members parsed: $members');

    final Paged<DraftRow> drafts = Paged<DraftRow>.fromJson(
      await get('/admin/drafts'),
      DraftRow.fromJson,
    );
    // ignore: avoid_print
    print('drafts: ${drafts.total}');

    final SearchResults s = SearchResults.fromJson(
      await get('/admin/search?q=HNS'),
    );
    // ignore: avoid_print
    print(
      'search: regs=${s.registrations.length} families=${s.families.length}',
    );

    final Response<dynamic> cfgRes = await dio.get<dynamic>(
      '$base/public/registration-config',
    );
    final RegistrationConfig cfg = RegistrationConfig.fromJson(
      Map<String, dynamic>.from(cfgRes.data as Map),
    );
    // ignore: avoid_print
    print(
      'config: fields=${cfg.fields.length} required=${cfg.fields.values.where((FieldSetting f) => f.required).map((FieldSetting f) => f.key).toList()} '
      'options=${cfg.options.map((String k, List<OptionItem> v) => MapEntry<String, int>(k, v.length))}',
    );
    expect(cfg.fields.length, 21);

    // Masking for a role without registrations.viewContact (report viewer
    // cannot open registrations; onboarding officer can and sees contact).
    final String rt = await token('reports@dmst.local');
    final Response<dynamic> forbidden = await dio.get<dynamic>(
      '$base/admin/registrations',
      options: Options(
        headers: <String, String>{'Authorization': 'Bearer $rt'},
      ),
    );
    // ignore: avoid_print
    print('report viewer /registrations -> ${forbidden.statusCode}');
    final DashboardData rd = DashboardData.fromJson(
      await get('/admin/dashboard', rt),
    );
    expect(rd.growth, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
