import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'onboarding_models.dart';

/// Onboarding endpoints.
class OnboardingRepository {
  /// Creates the repository.
  const OnboardingRepository(this._api);

  final ApiClient _api;

  String _member(String memberId) =>
      '/admin/onboardings/${Uri.encodeComponent(memberId)}';

  /// `GET /admin/onboardings` — `{items, total, page, pageSize, counts}`.
  /// Filters: `view`, `status`, location ids; search `q`. No sorting.
  Future<(Paged<OnboardingRow>, OnboardingCounts)> list(ListQuery query) async {
    final Map<String, dynamic> data = await _api.getMap(
      '/admin/onboardings',
      query: query.toQueryParameters(),
    );
    try {
      return (
        Paged<OnboardingRow>.fromJson(data, OnboardingRow.fromJson),
        OnboardingCounts.fromJson(Json.map(data, 'counts')),
      );
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `GET /admin/onboardings/:memberId`; null when the member does not exist.
  Future<OnboardingDetail?> detail(String memberId) async {
    try {
      return OnboardingDetail.fromJson(await _api.getMap(_member(memberId)));
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  /// `GET /admin/onboardings/families/:code`; null for an unknown family.
  Future<OnboardingFamily?> family(String code) async {
    try {
      return OnboardingFamily.fromJson(
        await _api.getMap(
          '/admin/onboardings/families/${Uri.encodeComponent(code)}',
        ),
      );
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  /// `POST …/items/:key` — sets a step. [note] is required by the server for
  /// `FAILED` and `SKIPPED`; leaving it out clears the stored note.
  Future<OnboardingDetail> setItem(
    String memberId,
    String key, {
    required String status,
    String? note,
  }) async => _detail(
    await _api.post(
      '${_member(memberId)}/items/${Uri.encodeComponent(key)}',
      body: <String, dynamic>{
        'status': status,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  /// `POST …/welcome` — sends the welcome message and completes that step.
  Future<OnboardingDetail> sendWelcome(String memberId) async =>
      _detail(await _api.post('${_member(memberId)}/welcome'));

  /// `POST …/account` — creates or links a sign-in; the result carries
  /// `message`.
  Future<OnboardingDetail> createAccess(String memberId) async =>
      _detail(await _api.post('${_member(memberId)}/account'));

  OnboardingDetail _detail(dynamic data) {
    if (data is! Map) {
      throw ApiException.from(
        const FormatException('Expected the onboarding record.'),
      );
    }
    return OnboardingDetail.fromJson(Map<String, dynamic>.from(data));
  }
}

/// Onboarding repository.
final Provider<OnboardingRepository> onboardingRepositoryProvider =
    Provider<OnboardingRepository>(
      (Ref ref) => OnboardingRepository(ref.watch(apiClientProvider)),
    );

/// Status counts of the latest list response (all approved members,
/// whatever the filters).
final AutoDisposeStateProvider<OnboardingCounts?> onboardingCountsProvider =
    StateProvider.autoDispose<OnboardingCounts?>((Ref ref) => null);

/// Controller of the onboarding list screen.
final PagedListProvider<OnboardingRow> onboardingListProvider =
    pagedListProvider<OnboardingRow>((Ref ref, ListQuery query) async {
      final (Paged<OnboardingRow> page, OnboardingCounts counts) = await ref
          .read(onboardingRepositoryProvider)
          .list(query);
      try {
        ref.read(onboardingCountsProvider.notifier).state = counts;
      } on Object {
        // The screen was closed while the request was in flight.
      }
      return page;
    }, initial: const ListQuery(pageSize: 20));

/// One member's onboarding by member id.
final AutoDisposeFutureProviderFamily<OnboardingDetail?, String>
onboardingDetailProvider = FutureProvider.autoDispose
    .family<OnboardingDetail?, String>(
      (Ref ref, String memberId) =>
          ref.watch(onboardingRepositoryProvider).detail(memberId),
    );

/// One family's onboarding by Family ID.
final AutoDisposeFutureProviderFamily<OnboardingFamily?, String>
onboardingFamilyProvider = FutureProvider.autoDispose
    .family<OnboardingFamily?, String>(
      (Ref ref, String code) =>
          ref.watch(onboardingRepositoryProvider).family(code),
    );
