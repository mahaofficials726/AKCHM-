import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'masters_models.dart';

/// Master configuration endpoints (`/admin/masters/*`).
class MastersRepository {
  /// Creates the repository.
  const MastersRepository(this._api);

  final ApiClient _api;

  static const String _base = '/admin/masters';

  // ───── Locations ─────

  /// `GET /admin/masters/<level>` — unpaged; `q`, the parent id and
  /// `includeInactive`.
  Future<List<LocationRow>> locations(
    LocationLevel level, {
    String? parentId,
    String search = '',
    bool includeInactive = true,
  }) => _api.getItems<LocationRow>(
    '$_base/${level.pathSegment}',
    query: <String, dynamic>{
      if (search.trim().isNotEmpty) 'q': search.trim(),
      if (parentId != null && level.parentKey != null)
        level.parentKey!: parentId,
      'includeInactive': includeInactive ? 'true' : 'false',
    },
    fromJson: (Map<String, dynamic> j) => LocationRow.fromJson(level, j),
  );

  /// `POST /admin/masters/<level>`.
  Future<void> createLocation(
    LocationLevel level, {
    required String name,
    String? parentId,
    String? code,
    String? pincode,
    int sortOrder = 0,
  }) => _api.post(
    '$_base/${level.pathSegment}',
    body: <String, dynamic>{
      if (level.parentKey != null) level.parentKey!: parentId,
      ..._locationBody(level, name, code, pincode, sortOrder),
    },
  );

  /// `PUT /admin/masters/<level>/:id` — every field is required; archive
  /// and restore go through `isActive`.
  Future<void> updateLocation(
    LocationLevel level,
    String id, {
    required String name,
    required bool isActive,
    String? code,
    String? pincode,
    int sortOrder = 0,
  }) => _api.put(
    '$_base/${level.pathSegment}/${Uri.encodeComponent(id)}',
    body: <String, dynamic>{
      ..._locationBody(level, name, code, pincode, sortOrder),
      'isActive': isActive,
    },
  );

  Map<String, dynamic> _locationBody(
    LocationLevel level,
    String name,
    String? code,
    String? pincode,
    int sortOrder,
  ) {
    final String c = (code ?? '').trim();
    final String p = (pincode ?? '').trim();
    return <String, dynamic>{
      'name': name.trim(),
      if (level.codeRequired) 'code': c.toUpperCase(),
      if (level == LocationLevel.gramPanchayat) 'code': c.isEmpty ? null : c,
      if (level == LocationLevel.village) 'pincode': p.isEmpty ? null : p,
      'sortOrder': sortOrder,
    };
  }

  /// `POST /admin/masters/locations/import` — CSV text; [dryRun] checks
  /// the file without writing.
  Future<LocationImportResult> importLocations(
    String csv, {
    required bool dryRun,
  }) async {
    final dynamic data = await _api.post(
      '$_base/locations/import',
      body: <String, dynamic>{'csv': csv, 'dryRun': dryRun},
    );
    return LocationImportResult.fromJson(
      Map<String, dynamic>.from(data as Map<dynamic, dynamic>),
    );
  }

  // ───── Dropdown lists ─────

  /// `GET /admin/masters/categories`.
  Future<List<MasterCategory>> categories() => _api.getItems<MasterCategory>(
    '$_base/categories',
    fromJson: MasterCategory.fromJson,
  );

  /// `POST /admin/masters/categories`.
  Future<void> createCategory({
    required String key,
    required String label,
    String? description,
  }) => _api.post(
    '$_base/categories',
    body: <String, dynamic>{
      'key': key.trim().toUpperCase(),
      'label': label.trim(),
      if ((description ?? '').trim().isNotEmpty)
        'description': description!.trim(),
    },
  );

  /// `GET /admin/masters/categories/:key/options`.
  Future<CategoryOptions> options(String key) async => CategoryOptions.fromJson(
    await _api.getMap('$_base/categories/${Uri.encodeComponent(key)}/options'),
  );

  /// `POST /admin/masters/categories/:key/options`.
  Future<void> createOption(
    String key, {
    required String label,
    required String code,
    int sortOrder = 0,
  }) => _api.post(
    '$_base/categories/${Uri.encodeComponent(key)}/options',
    body: <String, dynamic>{
      'label': label.trim(),
      'code': code.trim().toUpperCase(),
      'sortOrder': sortOrder,
    },
  );

  /// `PUT /admin/masters/options/:id` — label, position and active flag.
  Future<void> updateOption(
    String id, {
    required String label,
    required int sortOrder,
    required bool isActive,
  }) => _api.put(
    '$_base/options/${Uri.encodeComponent(id)}',
    body: <String, dynamic>{
      'label': label.trim(),
      'sortOrder': sortOrder,
      'isActive': isActive,
    },
  );

  /// `DELETE /admin/masters/options/:id` — refused (409) while members use
  /// the option.
  Future<void> deleteOption(String id) =>
      _api.delete('$_base/options/${Uri.encodeComponent(id)}');

  // ───── Identification format ─────

  /// `GET /admin/masters/id-config`.
  Future<IdFormatState> idFormat() async =>
      IdFormatState.fromJson(await _api.getMap('$_base/id-config'));

  /// `POST /admin/masters/id-config/preview`.
  Future<IdPreview> previewIdFormat(IdFormatDraft draft) async {
    final dynamic data = await _api.post(
      '$_base/id-config/preview',
      body: draft.toJson(),
    );
    return IdPreview.fromJson(
      Map<String, dynamic>.from(data as Map<dynamic, dynamic>),
    );
  }

  /// `POST /admin/masters/id-config` — saves a new version. The API asks
  /// for `confirm: true`: issued IDs stay as they are.
  Future<void> saveIdFormat(IdFormatDraft draft) => _api.post(
    '$_base/id-config',
    body: <String, dynamic>{...draft.toJson(), 'confirm': true},
  );

  // ───── Registration fields ─────

  /// `GET /admin/masters/fields`.
  Future<List<FieldSetting>> fields() => _api.getItems<FieldSetting>(
    '$_base/fields',
    fromJson: FieldSetting.fromJson,
  );

  /// `PUT /admin/masters/fields` — send the changed rows; answers the
  /// full list.
  Future<List<FieldSetting>> saveFields(List<FieldSetting> changed) async {
    final dynamic data = await _api.put(
      '$_base/fields',
      body: <String, dynamic>{
        'items': <Map<String, dynamic>>[
          for (final FieldSetting f in changed) f.toJson(),
        ],
      },
    );
    return Json.list<FieldSetting>(
      Map<String, dynamic>.from(data as Map<dynamic, dynamic>),
      'items',
      FieldSetting.fromJson,
    );
  }

  // ───── Workflow ─────

  /// `GET /admin/masters/workflow`.
  Future<WorkflowSettings> workflow() async =>
      WorkflowSettings.fromJson(await _api.getMap('$_base/workflow'));

  /// `PUT /admin/masters/workflow` — the whole object.
  Future<WorkflowSettings> saveWorkflow(WorkflowSettings settings) async {
    final dynamic data = await _api.put(
      '$_base/workflow',
      body: settings.toJson(),
    );
    return WorkflowSettings.fromJson(
      Map<String, dynamic>.from(data as Map<dynamic, dynamic>),
    );
  }
}

/// Masters repository.
final Provider<MastersRepository> mastersRepositoryProvider =
    Provider<MastersRepository>(
      (Ref ref) => MastersRepository(ref.watch(apiClientProvider)),
    );

/// Filter key of the locations list: `true` hides archived places.
const String locationActiveOnlyFilter = 'activeOnly';

/// Controller of one level of the locations screen, keyed by
/// `(level, parentId)`; a null parent lists the whole level. The lists are
/// not paged by the API; search and the parent are sent to the server.
final AutoDisposeStateNotifierProviderFamily<
  PagedListController<LocationRow>,
  PagedListState<LocationRow>,
  (LocationLevel, String?)
>
locationListProvider = pagedListFamily<LocationRow, (LocationLevel, String?)>((
  Ref ref,
  ListQuery query,
  (LocationLevel, String?) arg,
) async {
  final List<LocationRow> rows = await ref
      .read(mastersRepositoryProvider)
      .locations(
        arg.$1,
        parentId: arg.$2,
        search: query.search,
        includeInactive: query.filter(locationActiveOnlyFilter) != true,
      );
  return Paged<LocationRow>(
    items: rows,
    page: 1,
    pageSize: rows.isEmpty ? 20 : rows.length,
    total: rows.length,
    pages: 1,
  );
});

/// Active places of [LocationLevel] under a parent, for the pickers of the
/// add form. The argument is `(level, parentId)`.
final AutoDisposeFutureProviderFamily<
  List<LocationRow>,
  (LocationLevel, String?)
>
locationChoicesProvider = FutureProvider.autoDispose
    .family<List<LocationRow>, (LocationLevel, String?)>(
      (Ref ref, (LocationLevel, String?) arg) => ref
          .watch(mastersRepositoryProvider)
          .locations(arg.$1, parentId: arg.$2, includeInactive: false),
    );

/// The dropdown lists.
final AutoDisposeFutureProvider<List<MasterCategory>> categoriesProvider =
    FutureProvider.autoDispose<List<MasterCategory>>(
      (Ref ref) => ref.watch(mastersRepositoryProvider).categories(),
    );

/// One dropdown list with its options, by key.
final AutoDisposeFutureProviderFamily<CategoryOptions, String>
categoryOptionsProvider = FutureProvider.autoDispose
    .family<CategoryOptions, String>(
      (Ref ref, String key) =>
          ref.watch(mastersRepositoryProvider).options(key),
    );

/// The identification format and its history.
final AutoDisposeFutureProvider<IdFormatState> idFormatProvider =
    FutureProvider.autoDispose<IdFormatState>(
      (Ref ref) => ref.watch(mastersRepositoryProvider).idFormat(),
    );

/// Registration field settings.
final AutoDisposeFutureProvider<List<FieldSetting>> fieldSettingsProvider =
    FutureProvider.autoDispose<List<FieldSetting>>(
      (Ref ref) => ref.watch(mastersRepositoryProvider).fields(),
    );

/// Workflow settings.
final AutoDisposeFutureProvider<WorkflowSettings> workflowProvider =
    FutureProvider.autoDispose<WorkflowSettings>(
      (Ref ref) => ref.watch(mastersRepositoryProvider).workflow(),
    );
