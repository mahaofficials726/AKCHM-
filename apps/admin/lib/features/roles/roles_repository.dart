import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';

/// Key of the role that always holds every permission.
const String superAdminRoleKey = 'SUPER_ADMIN';

/// A role, as `GET /admin/roles` returns it.
class Role {
  /// Creates a role.
  const Role({
    required this.id,
    required this.key,
    required this.name,
    required this.isSystem,
    required this.permissions,
    this.description,
    this.adminCount = 0,
    this.updatedAt,
  });

  /// Parses the API row.
  factory Role.fromJson(Map<String, dynamic> j) => Role(
    id: Json.string(j, 'id'),
    key: Json.string(j, 'key'),
    name: Json.string(j, 'name'),
    description: Json.stringOrNull(j, 'description'),
    isSystem: Json.boolean(j, 'isSystem'),
    permissions: Json.strings(j, 'permissions').toSet(),
    adminCount: Json.integer(j, 'adminCount'),
    updatedAt: Json.date(j, 'updatedAt'),
  );

  /// Record id.
  final String id;

  /// Stable key, e.g. `APPROVAL_OFFICER`.
  final String key;

  /// Role name.
  final String name;

  /// What the role is for.
  final String? description;

  /// System roles come with the product and cannot be deleted.
  final bool isSystem;

  /// Permission codes the role grants.
  final Set<String> permissions;

  /// Administrators holding the role.
  final int adminCount;

  /// Last change.
  final DateTime? updatedAt;

  /// The Super Admin role cannot be edited at all.
  bool get isSuperAdmin => isSystem && key == superAdminRoleKey;
}

/// An administrator, as `GET /admin/administrators` returns it.
class Administrator {
  /// Creates an administrator.
  const Administrator({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    required this.isSuperAdmin,
    this.phone,
    this.roleId,
    this.roleName,
    this.lastLoginAt,
    this.createdAt,
  });

  /// Parses the API row.
  factory Administrator.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic>? role = Json.map(j, 'role');
    return Administrator(
      id: Json.string(j, 'id'),
      name: Json.string(j, 'name'),
      email: Json.string(j, 'email'),
      phone: Json.stringOrNull(j, 'phone'),
      status: Json.string(j, 'status', 'ACTIVE'),
      isSuperAdmin: Json.boolean(j, 'isSuperAdmin'),
      roleId: role == null ? null : Json.stringOrNull(role, 'id'),
      roleName: role == null ? null : Json.stringOrNull(role, 'name'),
      lastLoginAt: Json.date(j, 'lastLoginAt'),
      createdAt: Json.date(j, 'createdAt'),
    );
  }

  /// Record id.
  final String id;

  /// Full name.
  final String name;

  /// Sign-in email; cannot change.
  final String email;

  /// Phone number, when given.
  final String? phone;

  /// `ACTIVE` or `DISABLED`.
  final String status;

  /// The built-in super admin account.
  final bool isSuperAdmin;

  /// Id of the role held.
  final String? roleId;

  /// Name of the role held.
  final String? roleName;

  /// Last sign-in; null when never signed in.
  final DateTime? lastLoginAt;

  /// When the account was created.
  final DateTime? createdAt;

  /// True unless disabled.
  bool get isActive => status != 'DISABLED';
}

/// Roles and administrators endpoints.
class RolesRepository {
  /// Creates the repository.
  const RolesRepository(this._api);

  final ApiClient _api;

  /// `GET /admin/roles` — all roles, by name.
  Future<List<Role>> roles() =>
      _api.getItems<Role>('/admin/roles', fromJson: Role.fromJson);

  /// `POST /admin/roles`.
  Future<void> createRole({
    required String key,
    required String name,
    required String? description,
    required Set<String> permissions,
  }) => _api.post(
    '/admin/roles',
    body: <String, dynamic>{
      'key': key.trim().toUpperCase(),
      ..._roleBody(name, description, permissions),
    },
  );

  /// `PUT /admin/roles/:id` — `permissions` replaces the whole set.
  Future<void> updateRole(
    String id, {
    required String name,
    required String? description,
    required Set<String> permissions,
  }) => _api.put(
    '/admin/roles/${Uri.encodeComponent(id)}',
    body: _roleBody(name, description, permissions),
  );

  Map<String, dynamic> _roleBody(
    String name,
    String? description,
    Set<String> permissions,
  ) => <String, dynamic>{
    'name': name.trim(),
    'description': (description ?? '').trim().isEmpty
        ? null
        : description!.trim(),
    // Catalogue order keeps the request stable and readable in the audit log.
    'permissions': <String>[
      for (final PermInfo p in Perms.catalogue)
        if (permissions.contains(p.code)) p.code,
      // Codes newer than this build's catalogue are kept as they are.
      ...permissions.where((String c) => Perms.info(c) == null),
    ],
  };

  /// `DELETE /admin/roles/:id` — refused (409) for system roles and roles
  /// that administrators hold.
  Future<void> deleteRole(String id) =>
      _api.delete('/admin/roles/${Uri.encodeComponent(id)}');

  /// `GET /admin/administrators` — paged, by name.
  Future<Paged<Administrator>> administrators(ListQuery query) =>
      _api.getPage<Administrator>(
        '/admin/administrators',
        query: query,
        fromJson: Administrator.fromJson,
      );

  /// `POST /admin/administrators`.
  Future<void> createAdministrator({
    required String name,
    required String email,
    required String? phone,
    required String password,
    required String roleId,
  }) => _api.post(
    '/admin/administrators',
    body: <String, dynamic>{
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
      'password': password,
      'roleId': roleId,
    },
  );

  /// `PATCH /admin/administrators/:id` — only the given keys change.
  Future<void> updateAdministrator(String id, Map<String, dynamic> changes) =>
      _api.patch(
        '/admin/administrators/${Uri.encodeComponent(id)}',
        body: changes,
      );
}

/// Roles repository.
final Provider<RolesRepository> rolesRepositoryProvider =
    Provider<RolesRepository>(
      (Ref ref) => RolesRepository(ref.watch(apiClientProvider)),
    );

/// All roles.
final AutoDisposeFutureProvider<List<Role>> rolesProvider =
    FutureProvider.autoDispose<List<Role>>(
      (Ref ref) => ref.watch(rolesRepositoryProvider).roles(),
    );

/// Controller of the administrators list.
final PagedListProvider<Administrator> administratorsListProvider =
    pagedListProvider<Administrator>(
      (Ref ref, ListQuery query) =>
          ref.read(rolesRepositoryProvider).administrators(query),
      initial: const ListQuery(pageSize: 20),
    );

/// The rule the API applies to role and administrator names: letters,
/// spaces, dots, apostrophes and hyphens.
final RegExp personNamePattern = RegExp(r"^[\p{L}\p{M} .'-]+$", unicode: true);

/// Client check of a name; null when it passes.
String? validatePersonName(String value, String what) {
  final String v = value.trim();
  if (v.length < 2) return 'Enter $what of at least 2 characters.';
  if (!personNamePattern.hasMatch(v)) {
    return 'Use letters, spaces, dots and hyphens only.';
  }
  return null;
}

/// Client check of a password against the API rule; null when it passes.
String? validateNewPassword(String value) {
  if (value.length < 8) return 'Use at least 8 characters.';
  if (!RegExp('[A-Za-z]').hasMatch(value) || !RegExp(r'\d').hasMatch(value)) {
    return 'Use letters and at least one number.';
  }
  return null;
}
