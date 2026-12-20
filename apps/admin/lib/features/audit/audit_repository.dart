import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'audit_models.dart';

/// Audit log endpoints.
class AuditRepository {
  /// Creates the repository.
  const AuditRepository(this._api);

  final ApiClient _api;

  /// `GET /admin/audit` — paged; filters `actorType`, `action`,
  /// `entityType`, `from`, `to`; search `q` (matches the summary).
  Future<Paged<AuditEntry>> list(ListQuery query) {
    // The list filters hold calendar dates; the API compares instants, so
    // send the start and the end of the chosen days in Indian time.
    final Object? from = query.filter('from');
    final Object? to = query.filter('to');
    return _api.getPage<AuditEntry>(
      '/admin/audit',
      query: query,
      extra: <String, dynamic>{
        if (from is DateTime)
          'from': '${DmstFormat.apiDate(from)}T00:00:00+05:30',
        if (to is DateTime)
          'to': '${DmstFormat.apiDate(to)}T23:59:59.999+05:30',
      },
      fromJson: AuditEntry.fromJson,
    );
  }

  /// `GET /admin/audit/:id` — `{item}`; null when the entry does not exist.
  Future<AuditEntry?> get(String id) async {
    final Map<String, dynamic> data = await _api.getMap(
      '/admin/audit/${Uri.encodeComponent(id)}',
    );
    final Map<String, dynamic>? item = Json.map(data, 'item');
    return item == null ? null : AuditEntry.fromJson(item);
  }
}

/// Audit repository.
final Provider<AuditRepository> auditRepositoryProvider =
    Provider<AuditRepository>(
      (Ref ref) => AuditRepository(ref.watch(apiClientProvider)),
    );

/// Controller of the audit list screen.
final PagedListProvider<AuditEntry> auditListProvider =
    pagedListProvider<AuditEntry>(
      (Ref ref, ListQuery query) =>
          ref.read(auditRepositoryProvider).list(query),
      initial: const ListQuery(pageSize: 20),
    );

/// One audit entry by id.
final AutoDisposeFutureProviderFamily<AuditEntry?, String> auditEntryProvider =
    FutureProvider.autoDispose.family<AuditEntry?, String>(
      (Ref ref, String id) => ref.watch(auditRepositoryProvider).get(id),
    );
