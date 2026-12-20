import 'package:dmst_core/dmst_core.dart';

/// One audit log entry, as `GET /admin/audit` returns it.
class AuditEntry {
  /// Creates an entry.
  const AuditEntry({
    required this.id,
    required this.actorType,
    required this.actorName,
    required this.action,
    required this.entityType,
    required this.summary,
    this.actorId,
    this.entityId,
    this.before,
    this.after,
    this.ip,
    this.createdAt,
  });

  /// Parses the API row.
  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
    id: Json.string(j, 'id'),
    actorType: Json.string(j, 'actorType'),
    actorId: Json.stringOrNull(j, 'actorId'),
    actorName: Json.string(j, 'actorName'),
    action: Json.string(j, 'action'),
    entityType: Json.string(j, 'entityType'),
    entityId: Json.stringOrNull(j, 'entityId'),
    summary: Json.string(j, 'summary'),
    before: j['before'],
    after: j['after'],
    ip: Json.stringOrNull(j, 'ip'),
    createdAt: Json.date(j, 'createdAt'),
  );

  /// Entry id.
  final String id;

  /// `ADMIN`, `MEMBER` or `SYSTEM`.
  final String actorType;

  /// Id of the actor, when known.
  final String? actorId;

  /// Name of who did it.
  final String actorName;

  /// Action code, e.g. `admin.login`.
  final String action;

  /// Kind of record affected, e.g. `Registration`.
  final String entityType;

  /// Id of the record affected.
  final String? entityId;

  /// One-line description.
  final String summary;

  /// Record state before the change (JSON), when captured.
  final Object? before;

  /// Record state after the change (JSON), when captured.
  final Object? after;

  /// Client IP address.
  final String? ip;

  /// When it happened.
  final DateTime? createdAt;

  /// Action in words: `registration.approve` → "Registration approve".
  String get actionLabel => enumLabel(action);

  /// Record kind in words: `AdminUser` → "Admin user".
  String get recordLabel => enumLabel(entityType);
}
