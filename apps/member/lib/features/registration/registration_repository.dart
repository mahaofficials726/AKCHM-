import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import 'registration_models.dart';

/// Registration, drafts and the lookups the wizard needs.
class RegistrationRepository {
  /// Creates the repository.
  RegistrationRepository(this._api);

  final ApiClient _api;

  /// Field rules and dropdown lists.
  Future<RegistrationConfig> config() async => RegistrationConfig.fromJson(
    await _api.getMap('/public/registration-config', auth: false),
  );

  Future<List<Place>> _places(String path, [Map<String, dynamic>? query]) =>
      _api.getItems(path, query: query, fromJson: Place.fromJson);

  /// All districts.
  Future<List<Place>> districts() => _places('/public/locations/districts');

  /// Taluks of a district.
  Future<List<Place>> taluks(String districtId) => _places(
    '/public/locations/taluks',
    <String, dynamic>{'districtId': districtId},
  );

  /// Gram panchayats of a taluk.
  Future<List<Place>> gramPanchayats(String talukId) => _places(
    '/public/locations/gram-panchayats',
    <String, dynamic>{'talukId': talukId},
  );

  /// Villages of a gram panchayat.
  Future<List<Place>> villages(String gramPanchayatId) => _places(
    '/public/locations/villages',
    <String, dynamic>{'gramPanchayatId': gramPanchayatId},
  );

  /// Looks up a family by Family ID.
  Future<FamilyPreview> findFamily(String familyCode) async =>
      FamilyPreview.fromJson(
        Map<String, dynamic>.from(
          await _api.post(
                '/registrations/family-lookup',
                body: <String, dynamic>{'familyCode': familyCode.trim()},
              )
              as Map,
        ),
      );

  /// Submits a registration.
  Future<SubmitResult> submit(Map<String, dynamic> body) async =>
      SubmitResult.fromJson(
        Map<String, dynamic>.from(
          await _api.post('/member/registrations', body: body) as Map,
        ),
      );

  /// Resubmits a registration that was sent back for correction.
  Future<void> resubmit(
    String registrationId,
    Map<String, dynamic> member,
  ) async {
    await _api.put(
      '/me/registrations/$registrationId',
      body: <String, dynamic>{'member': member},
    );
  }

  /// Submitted registrations and drafts, newest first.
  Future<List<RegistrationSummary>> mine() async {
    final List<dynamic> results = await Future.wait<dynamic>(<Future<dynamic>>[
      _api.getItems(
        '/me/registrations',
        fromJson: RegistrationSummary.fromJson,
      ),
      _api.getItems('/me/drafts', fromJson: Draft.fromJson),
    ]);
    final List<RegistrationSummary> all = <RegistrationSummary>[
      ...(results[1] as List<Draft>).map(RegistrationSummary.fromDraft),
      ...results[0] as List<RegistrationSummary>,
    ];
    all.sort(
      (RegistrationSummary a, RegistrationSummary b) =>
          (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)),
    );
    return all;
  }

  /// Full detail of one submitted registration.
  Future<Map<String, dynamic>> detail(String id) =>
      _api.getMap('/me/registrations/$id');

  /// Creates ([id] null) or updates a draft; returns its id.
  Future<String> saveDraft({
    String? id,
    required String mode,
    String? familyCode,
    required int step,
    required Map<String, dynamic> data,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'mode': mode,
      'familyCode': familyCode,
      'step': step,
      'data': data,
    };
    final dynamic res = id == null
        ? await _api.post('/me/drafts', body: body)
        : await _api.put('/me/drafts/$id', body: body);
    return '${(res as Map)['id']}';
  }

  /// Deletes a draft.
  Future<void> deleteDraft(String id) async => _api.delete('/me/drafts/$id');
}

/// The registration repository.
final Provider<RegistrationRepository> registrationRepositoryProvider =
    Provider<RegistrationRepository>(
      (Ref ref) => RegistrationRepository(ref.watch(apiClientProvider)),
    );

/// Cached registration config.
final FutureProvider<RegistrationConfig> registrationConfigProvider =
    FutureProvider<RegistrationConfig>(
      (Ref ref) => ref.watch(registrationRepositoryProvider).config(),
    );

/// "My Registrations" list.
final FutureProvider<List<RegistrationSummary>> myRegistrationsProvider =
    FutureProvider<List<RegistrationSummary>>(
      (Ref ref) => ref.watch(registrationRepositoryProvider).mine(),
    );
