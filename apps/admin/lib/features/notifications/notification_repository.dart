import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';

/// Notification and support endpoints.
class NotificationRepository {
  /// Creates the repository.
  const NotificationRepository(this._api);

  final ApiClient _api;

  /// `GET /admin/notifications/templates` — `{items}`, ordered by name.
  Future<List<NotificationTemplate>> templates() => _api.getItems(
    '/admin/notifications/templates',
    fromJson: NotificationTemplate.fromJson,
  );

  /// `PUT /admin/notifications/templates/:key` — the whole template.
  Future<NotificationTemplate> saveTemplate(
    String key,
    Map<String, dynamic> body,
  ) async {
    final dynamic data = await _api.put(
      '/admin/notifications/templates/${Uri.encodeComponent(key)}',
      body: body,
    );
    return NotificationTemplate.fromJson(
      Map<String, dynamic>.from(data as Map),
    );
  }

  /// `GET /admin/notifications/outbox` — paged, newest first; filters
  /// `channel`, `status`.
  Future<Paged<OutboxMessage>> outbox(ListQuery query) => _api.getPage(
    '/admin/notifications/outbox',
    query: query,
    fromJson: OutboxMessage.fromJson,
  );

  /// `GET /admin/notifications/support` — paged, newest first; filter
  /// `status`.
  Future<Paged<SupportRequest>> support(ListQuery query) => _api.getPage(
    '/admin/notifications/support',
    query: query,
    fromJson: SupportRequest.fromJson,
  );

  /// `PATCH /admin/notifications/support/:id` — sets the status and the
  /// single reply (null clears it). Answers the request without `account`.
  Future<SupportRequest> updateSupport(
    String id, {
    required String status,
    required String? adminReply,
  }) async {
    final dynamic data = await _api.patch(
      '/admin/notifications/support/${Uri.encodeComponent(id)}',
      body: <String, dynamic>{'status': status, 'adminReply': adminReply},
    );
    return SupportRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }
}

/// Notification repository.
final Provider<NotificationRepository> notificationRepositoryProvider =
    Provider<NotificationRepository>(
      (Ref ref) => NotificationRepository(ref.watch(apiClientProvider)),
    );

/// The six notification templates.
final AutoDisposeFutureProvider<List<NotificationTemplate>>
notificationTemplatesProvider =
    FutureProvider.autoDispose<List<NotificationTemplate>>(
      (Ref ref) => ref.watch(notificationRepositoryProvider).templates(),
    );

/// Controller of the outbox screen.
final PagedListProvider<OutboxMessage> outboxListProvider =
    pagedListProvider<OutboxMessage>(
      (Ref ref, ListQuery query) =>
          ref.read(notificationRepositoryProvider).outbox(query),
      initial: const ListQuery(pageSize: 20),
    );

/// Controller of the support requests screen.
final PagedListProvider<SupportRequest> supportListProvider =
    pagedListProvider<SupportRequest>(
      (Ref ref, ListQuery query) =>
          ref.read(notificationRepositoryProvider).support(query),
      initial: const ListQuery(pageSize: 20),
    );
