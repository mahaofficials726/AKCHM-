import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';

/// Settings and CMS endpoints (`/admin/cms/*`, `/admin/uploads`).
class CmsRepository {
  /// Creates the repository.
  const CmsRepository(this._api);

  final ApiClient _api;

  static String _e(String v) => Uri.encodeComponent(v);

  static Map<String, dynamic> _map(dynamic v) =>
      Map<String, dynamic>.from(v as Map);

  // ───── Uploads ─────

  /// `POST /admin/uploads?purpose=` → `{id, url, mime, size, width, height}`.
  Future<Map<String, dynamic>> upload(
    PickedUpload file, {
    required String purpose,
    void Function(int sent, int total)? onProgress,
  }) => _api.upload(
    '/admin/uploads',
    bytes: file.bytes,
    filename: file.name,
    mimeType: file.mimeType,
    query: <String, dynamic>{'purpose': purpose},
    onProgress: onProgress,
  );

  // ───── Documents ─────

  /// `GET /admin/cms/documents`.
  Future<List<CmsDocumentSummary>> documents() => _api.getItems(
    '/admin/cms/documents',
    fromJson: CmsDocumentSummary.fromJson,
  );

  /// `GET /admin/cms/documents/:key`.
  Future<CmsDocument> document(String key) async => CmsDocument.fromJson(
    await _api.getMap('/admin/cms/documents/${_e(key)}'),
  );

  /// `PUT /admin/cms/documents/:key` — saves the draft.
  Future<void> saveDocumentDraft(String key, Map<String, dynamic> data) =>
      _api.put('/admin/cms/documents/${_e(key)}', body: data);

  /// `POST /admin/cms/documents/:key/publish`.
  Future<void> publishDocument(String key) =>
      _api.post('/admin/cms/documents/${_e(key)}/publish');

  /// `GET /admin/cms/documents/:key/revisions` — newest first.
  Future<List<CmsRevision>> revisions(String key) => _api.getItems(
    '/admin/cms/documents/${_e(key)}/revisions',
    fromJson: CmsRevision.fromJson,
  );

  /// `POST …/revisions/:version/restore` — copies a version into the draft.
  Future<void> restoreRevision(String key, int version) =>
      _api.post('/admin/cms/documents/${_e(key)}/revisions/$version/restore');

  // ───── Pages ─────

  /// `GET /admin/cms/pages`.
  Future<List<CmsPage>> pages() =>
      _api.getItems('/admin/cms/pages', fromJson: CmsPage.fromJson);

  /// `GET /admin/cms/pages/:id`.
  Future<CmsPage> page(String id) async =>
      CmsPage.fromJson(await _api.getMap('/admin/cms/pages/${_e(id)}'));

  /// `POST /admin/cms/pages` or `PUT /admin/cms/pages/:id`.
  Future<CmsPage> savePage(String? id, Map<String, dynamic> body) async =>
      CmsPage.fromJson(
        _map(
          id == null
              ? await _api.post('/admin/cms/pages', body: body)
              : await _api.put('/admin/cms/pages/${_e(id)}', body: body),
        ),
      );

  /// `POST /admin/cms/pages/:id/publish` or `/unpublish`.
  Future<CmsPage> setPagePublished(String id, bool published) async =>
      CmsPage.fromJson(
        _map(
          await _api.post(
            '/admin/cms/pages/${_e(id)}/${published ? 'publish' : 'unpublish'}',
          ),
        ),
      );

  // ───── Announcements ─────

  /// `GET /admin/cms/announcements`.
  Future<List<Announcement>> announcements() => _api.getItems(
    '/admin/cms/announcements',
    fromJson: Announcement.fromJson,
  );

  /// `POST /admin/cms/announcements` or `PUT …/:id`.
  Future<void> saveAnnouncement(String? id, Map<String, dynamic> body) =>
      id == null
      ? _api.post('/admin/cms/announcements', body: body)
      : _api.put('/admin/cms/announcements/${_e(id)}', body: body);

  /// `POST /admin/cms/announcements/:id/status`.
  Future<void> setAnnouncementStatus(String id, String status) => _api.post(
    '/admin/cms/announcements/${_e(id)}/status',
    body: <String, dynamic>{'status': status},
  );

  // ───── Service categories ─────

  /// `GET /admin/cms/service-categories`.
  Future<List<ServiceCategory>> categories() => _api.getItems(
    '/admin/cms/service-categories',
    fromJson: ServiceCategory.fromJson,
  );

  /// `POST /admin/cms/service-categories` or `PUT …/:id`.
  Future<void> saveCategory(String? id, Map<String, dynamic> body) => id == null
      ? _api.post('/admin/cms/service-categories', body: body)
      : _api.put('/admin/cms/service-categories/${_e(id)}', body: body);

  /// `DELETE /admin/cms/service-categories/:id`.
  Future<void> deleteCategory(String id) =>
      _api.delete('/admin/cms/service-categories/${_e(id)}');

  /// Writes the positions of [ordered]. There is no reorder endpoint for
  /// categories: each row whose position changed is saved with its new
  /// `sortOrder`.
  Future<void> reorderCategories(List<ServiceCategory> ordered) async {
    for (int i = 0; i < ordered.length; i++) {
      if (ordered[i].sortOrder != i) {
        await saveCategory(ordered[i].id, ordered[i].toBody(sortOrder: i));
      }
    }
  }

  // ───── Services ─────

  /// `GET /admin/cms/services` — filters `q`, `status`, `categoryId`.
  Future<Paged<ServiceRow>> services(ListQuery query) => _api.getPage(
    '/admin/cms/services',
    query: query,
    paging: false,
    fromJson: ServiceRow.fromJson,
  );

  /// `GET /admin/cms/services/:id`.
  Future<ServiceDetail> service(String id) async => ServiceDetail.fromJson(
    await _api.getMap('/admin/cms/services/${_e(id)}'),
  );

  /// `POST /admin/cms/services` or `PUT …/:id`; returns the saved id.
  Future<String> saveService(String? id, Map<String, dynamic> body) async =>
      Json.string(
        _map(
          id == null
              ? await _api.post('/admin/cms/services', body: body)
              : await _api.put('/admin/cms/services/${_e(id)}', body: body),
        ),
        'id',
      );

  /// `POST /admin/cms/services/:id/status`.
  Future<void> setServiceStatus(String id, String status) => _api.post(
    '/admin/cms/services/${_e(id)}/status',
    body: <String, dynamic>{'status': status},
  );

  /// `POST /admin/cms/services/reorder`.
  Future<void> reorderServices(List<String> ids) => _api.post(
    '/admin/cms/services/reorder',
    body: <String, dynamic>{'ids': ids},
  );

  // ───── Policies ─────

  /// `GET /admin/cms/policies`.
  Future<List<Policy>> policies() =>
      _api.getItems('/admin/cms/policies', fromJson: Policy.fromJson);

  /// `GET /admin/cms/policies/:id` — with versions.
  Future<Policy> policy(String id) async =>
      Policy.fromJson(await _api.getMap('/admin/cms/policies/${_e(id)}'));

  /// `POST /admin/cms/policies` or `PUT …/:id` (settings); returns the id.
  Future<String> savePolicy(String? id, Map<String, dynamic> body) async =>
      Json.string(
        _map(
          id == null
              ? await _api.post('/admin/cms/policies', body: body)
              : await _api.put('/admin/cms/policies/${_e(id)}', body: body),
        ),
        'id',
      );

  /// `POST /admin/cms/policies/:id/versions` — starts a draft version.
  Future<void> startPolicyVersion(String id) =>
      _api.post('/admin/cms/policies/${_e(id)}/versions');

  /// `PUT /admin/cms/policy-versions/:versionId` — saves a draft version.
  Future<void> savePolicyVersion(String versionId, Map<String, dynamic> body) =>
      _api.put('/admin/cms/policy-versions/${_e(versionId)}', body: body);

  /// `POST /admin/cms/policy-versions/:versionId/publish`.
  Future<void> publishPolicyVersion(String versionId) =>
      _api.post('/admin/cms/policy-versions/${_e(versionId)}/publish');

  /// `POST /admin/cms/policies/:id/archive` or `/restore`.
  Future<void> setPolicyArchived(String id, bool archived) => _api.post(
    '/admin/cms/policies/${_e(id)}/${archived ? 'archive' : 'restore'}',
  );

  /// `GET /admin/cms/policies/:id/acknowledgements` — `versionId`, paged.
  Future<Paged<PolicyAcknowledgement>> acknowledgements(
    String policyId,
    ListQuery query,
  ) => _api.getPage(
    '/admin/cms/policies/${_e(policyId)}/acknowledgements',
    query: query,
    fromJson: PolicyAcknowledgement.fromJson,
  );
}

/// Runs a save and turns the server's uniqueness conflict (409 with no field
/// message) into a message on the `slug` field, naming [what] ("page").
Future<T> cmsSlugGuard<T>(String what, Future<T> Function() save) async {
  try {
    return await save();
  } on ApiException catch (e) {
    if (e.code != 'CONFLICT' || e.fieldErrors.isNotEmpty) rethrow;
    final Object? d = e.details;
    final bool slug = d is Map && d['target'] is List
        ? (d['target'] as List<dynamic>).contains('slug')
        : false;
    if (!slug) rethrow;
    throw ApiException(
      kind: e.kind,
      code: 'VALIDATION_FAILED',
      message: e.message,
      statusCode: e.statusCode,
      details: <String, dynamic>{
        'fields': <String, String>{
          'slug':
              'Another $what already uses this address. Choose a different one.',
        },
      },
    );
  }
}

/// CMS repository.
final Provider<CmsRepository> cmsRepositoryProvider = Provider<CmsRepository>(
  (Ref ref) => CmsRepository(ref.watch(apiClientProvider)),
);

/// Opens the image file dialog. Overridden in tests.
final Provider<Future<PickedUpload?> Function()> cmsImagePickerProvider =
    Provider<Future<PickedUpload?> Function()>(
      (Ref ref) =>
          () => pickFile(allowedExtensions: imageUploadExtensions),
    );

/// Turns a whole unpaged list into one "page", applying the search text and
/// the filters of [query] locally (for endpoints without `q`).
Paged<T> cmsLocalPage<T>(
  List<T> all,
  ListQuery query, {
  required String Function(T row) text,
  bool Function(T row, Map<String, Object?> filters)? where,
}) {
  final String needle = query.search.trim().toLowerCase();
  final List<T> rows = all
      .where(
        (T r) =>
            (needle.isEmpty || text(r).toLowerCase().contains(needle)) &&
            (where == null || where(r, query.filters)),
      )
      .toList(growable: false);
  return Paged<T>(
    items: rows,
    page: 1,
    pageSize: rows.isEmpty ? 20 : rows.length,
    total: rows.length,
    pages: 1,
  );
}

/// The four documents with their publish state.
final AutoDisposeFutureProvider<List<CmsDocumentSummary>> cmsDocumentsProvider =
    FutureProvider.autoDispose<List<CmsDocumentSummary>>(
      (Ref ref) => ref.watch(cmsRepositoryProvider).documents(),
    );

/// One document by key.
final AutoDisposeFutureProviderFamily<CmsDocument, String> cmsDocumentProvider =
    FutureProvider.autoDispose.family<CmsDocument, String>(
      (Ref ref, String key) => ref.watch(cmsRepositoryProvider).document(key),
    );

/// Published versions of a document.
final AutoDisposeFutureProviderFamily<List<CmsRevision>, String>
cmsRevisionsProvider = FutureProvider.autoDispose
    .family<List<CmsRevision>, String>(
      (Ref ref, String key) => ref.watch(cmsRepositoryProvider).revisions(key),
    );

/// Pages list (search by title or address, filter `status`).
final PagedListProvider<CmsPage> cmsPagesListProvider =
    pagedListProvider<CmsPage>(
      (Ref ref, ListQuery q) async => cmsLocalPage<CmsPage>(
        await ref.read(cmsRepositoryProvider).pages(),
        q,
        text: (CmsPage p) => '${p.title} ${p.slug}',
        where: (CmsPage p, Map<String, Object?> f) =>
            f['status'] == null || f['status'] == p.status,
      ),
    );

/// One page by id.
final AutoDisposeFutureProviderFamily<CmsPage, String> cmsPageProvider =
    FutureProvider.autoDispose.family<CmsPage, String>(
      (Ref ref, String id) => ref.watch(cmsRepositoryProvider).page(id),
    );

/// Announcements list (search by title, filter `state`).
final PagedListProvider<Announcement> announcementsListProvider =
    pagedListProvider<Announcement>((Ref ref, ListQuery q) async {
      final DateTime now = DateTime.now();
      return cmsLocalPage<Announcement>(
        await ref.read(cmsRepositoryProvider).announcements(),
        q,
        text: (Announcement a) => a.title,
        where: (Announcement a, Map<String, Object?> f) =>
            f['state'] == null || f['state'] == a.stateAt(now),
      );
    });

/// Service categories in display order.
final AutoDisposeFutureProvider<List<ServiceCategory>>
serviceCategoriesProvider = FutureProvider.autoDispose<List<ServiceCategory>>(
  (Ref ref) => ref.watch(cmsRepositoryProvider).categories(),
);

/// Services list (server filters `q`, `status`, `categoryId`).
final PagedListProvider<ServiceRow> servicesListProvider =
    pagedListProvider<ServiceRow>(
      (Ref ref, ListQuery q) => ref.read(cmsRepositoryProvider).services(q),
    );

/// One service by id.
final AutoDisposeFutureProviderFamily<ServiceDetail, String> serviceProvider =
    FutureProvider.autoDispose.family<ServiceDetail, String>(
      (Ref ref, String id) => ref.watch(cmsRepositoryProvider).service(id),
    );

/// Policies list (search by title, filter `status`).
final PagedListProvider<Policy> policiesListProvider =
    pagedListProvider<Policy>(
      (Ref ref, ListQuery q) async => cmsLocalPage<Policy>(
        await ref.read(cmsRepositoryProvider).policies(),
        q,
        text: (Policy p) => '${p.title} ${p.slug}',
        where: (Policy p, Map<String, Object?> f) =>
            f['status'] == null || f['status'] == p.status,
      ),
    );

/// One policy with its versions.
final AutoDisposeFutureProviderFamily<Policy, String> policyProvider =
    FutureProvider.autoDispose.family<Policy, String>(
      (Ref ref, String id) => ref.watch(cmsRepositoryProvider).policy(id),
    );

/// Acknowledgements of a policy, paged; filter `versionId`.
final AutoDisposeStateNotifierProviderFamily<
  PagedListController<PolicyAcknowledgement>,
  PagedListState<PolicyAcknowledgement>,
  String
>
policyAcknowledgementsProvider = pagedListFamily<PolicyAcknowledgement, String>(
  (Ref ref, ListQuery q, String policyId) =>
      ref.read(cmsRepositoryProvider).acknowledgements(policyId, q),
  initial: (String _) => const ListQuery(pageSize: 25),
);
