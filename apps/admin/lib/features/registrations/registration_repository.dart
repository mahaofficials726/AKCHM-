import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';

/// Registrations, families, members and drafts endpoints.
class RegistrationRepository {
  /// Creates the repository.
  const RegistrationRepository(this._api);

  final ApiClient _api;

  /// `GET /admin/registrations` — paged, sortable, filterable.
  Future<Paged<RegistrationRow>> list(ListQuery query) =>
      _api.getPage<RegistrationRow>(
        '/admin/registrations',
        query: query,
        fromJson: RegistrationRow.fromJson,
      );

  /// `GET /admin/registrations/counts` — totals for the view tabs, within
  /// the given location filters.
  Future<RegistrationCounts> counts(Map<String, String> location) async =>
      RegistrationCounts.fromJson(
        await _api.getMap('/admin/registrations/counts', query: location),
      );

  /// `GET /admin/registrations/:id`.
  Future<RegistrationDetail> detail(String id) async =>
      RegistrationDetail.fromJson(
        await _api.getMap('/admin/registrations/${Uri.encodeComponent(id)}'),
      );

  /// `POST /admin/registrations`.
  Future<CreatedRegistration> create(Map<String, dynamic> body) async =>
      CreatedRegistration.fromJson(
        Map<String, dynamic>.from(
          await _api.post('/admin/registrations', body: body) as Map,
        ),
      );

  /// `PATCH /admin/registrations/:id` — full member input plus a reason.
  Future<void> update(
    String id, {
    required Map<String, dynamic> member,
    required String reason,
  }) => _api.patch(
    '/admin/registrations/${Uri.encodeComponent(id)}',
    body: <String, dynamic>{'member': member, 'reason': reason},
  );

  /// `GET /admin/families` — paged, newest first (no sorting).
  Future<Paged<FamilyRow>> families(ListQuery query) => _api.getPage<FamilyRow>(
    '/admin/families',
    query: query.copyWith(clearSort: true),
    fromJson: FamilyRow.fromJson,
  );

  /// `GET /admin/families/:code`.
  Future<FamilyDetail> family(String code) async => FamilyDetail.fromJson(
    await _api.getMap('/admin/families/${Uri.encodeComponent(code)}'),
  );

  /// `GET /admin/members/:code`.
  Future<MemberDto> member(String code) async => MemberDto.fromJson(
    await _api.getMap('/admin/members/${Uri.encodeComponent(code)}'),
  );

  /// `GET /admin/drafts` — paged, most recently edited first.
  Future<Paged<DraftRow>> drafts(ListQuery query) => _api.getPage<DraftRow>(
    '/admin/drafts',
    query: ListQuery(page: query.page, pageSize: query.pageSize),
    fromJson: DraftRow.fromJson,
  );

  /// `GET /public/registration-config` — field settings and dropdown options.
  ///
  /// The public endpoint is used on purpose: `/admin/masters/fields` needs
  /// `masters.view`, which registration officers do not hold.
  Future<RegistrationConfig> config() async => RegistrationConfig.fromJson(
    await _api.getMap('/public/registration-config', auth: false),
  );
}

/// Registrations repository.
final Provider<RegistrationRepository> registrationRepositoryProvider =
    Provider<RegistrationRepository>(
      (Ref ref) => RegistrationRepository(ref.watch(apiClientProvider)),
    );

/// Default query of the registrations list.
const ListQuery registrationsInitialQuery = ListQuery(
  sort: 'submittedAt',
  dir: SortDir.desc,
);

/// Controller of the registrations list screen.
final PagedListProvider<RegistrationRow> registrationsListProvider =
    pagedListProvider<RegistrationRow>(
      (Ref ref, ListQuery query) =>
          ref.read(registrationRepositoryProvider).list(query),
      initial: registrationsInitialQuery,
    );

/// View-tab totals for a set of location filters (encoded as a
/// `key=value&…` string so the family argument has value equality).
final AutoDisposeFutureProviderFamily<RegistrationCounts, String>
registrationCountsProvider = FutureProvider.autoDispose
    .family<RegistrationCounts, String>(
      (Ref ref, String location) => ref
          .watch(registrationRepositoryProvider)
          .counts(Uri.splitQueryString(location)),
    );

/// One registration by id.
final AutoDisposeFutureProviderFamily<RegistrationDetail, String>
registrationDetailProvider = FutureProvider.autoDispose
    .family<RegistrationDetail, String>(
      (Ref ref, String id) =>
          ref.watch(registrationRepositoryProvider).detail(id),
    );

/// Controller of the families list screen.
final PagedListProvider<FamilyRow> familiesListProvider =
    pagedListProvider<FamilyRow>(
      (Ref ref, ListQuery query) =>
          ref.read(registrationRepositoryProvider).families(query),
    );

/// One family by Family ID.
final AutoDisposeFutureProviderFamily<FamilyDetail, String>
familyDetailProvider = FutureProvider.autoDispose.family<FamilyDetail, String>(
  (Ref ref, String code) =>
      ref.watch(registrationRepositoryProvider).family(code),
);

/// One member by Member ID.
final AutoDisposeFutureProviderFamily<MemberDto, String> memberDetailProvider =
    FutureProvider.autoDispose.family<MemberDto, String>(
      (Ref ref, String code) =>
          ref.watch(registrationRepositoryProvider).member(code),
    );

/// Controller of the drafts list screen.
final PagedListProvider<DraftRow> draftsListProvider =
    pagedListProvider<DraftRow>(
      (Ref ref, ListQuery query) =>
          ref.read(registrationRepositoryProvider).drafts(query),
    );

/// Field settings and dropdown options for the registration form.
final AutoDisposeFutureProvider<RegistrationConfig> registrationConfigProvider =
    FutureProvider.autoDispose<RegistrationConfig>(
      (Ref ref) => ref.watch(registrationRepositoryProvider).config(),
    );
