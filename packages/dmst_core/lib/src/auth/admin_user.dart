import 'package:flutter/foundation.dart';

/// The signed-in administrator, exactly as `GET /admin/me` (and the `admin`
/// object of login/refresh) returns it:
/// `{id, name, email, isSuperAdmin, role, permissions}`.
@immutable
class AdminUser {
  /// Creates an administrator profile.
  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.isSuperAdmin,
    required this.role,
    required this.permissions,
  });

  /// Parses the backend profile.
  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: json['id'] as String,
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        isSuperAdmin: json['isSuperAdmin'] == true,
        role: json['role'] as String?,
        permissions: ((json['permissions'] as List<dynamic>?) ?? <dynamic>[])
            .map((dynamic e) => e.toString())
            .toSet(),
      );

  /// Administrator id.
  final String id;

  /// Display name.
  final String name;

  /// Sign-in email.
  final String email;

  /// Super admins hold every permission.
  final bool isSuperAdmin;

  /// Role name ("Super Admin", "Approval Officer", …); null when no role.
  final String? role;

  /// Permission codes (see `Perms`). The backend already expands a super
  /// admin to the full list.
  final Set<String> permissions;

  /// True when the administrator holds [permission]. A null permission means
  /// "any signed-in administrator".
  bool can(String? permission) =>
      permission == null || isSuperAdmin || permissions.contains(permission);

  /// True when at least one of [codes] is held.
  bool canAny(Iterable<String> codes) => codes.any(can);

  /// True when every one of [codes] is held.
  bool canAll(Iterable<String> codes) => codes.every(can);

  /// Up to two initials for the avatar.
  String get initials {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return email.isEmpty ? '?' : email[0].toUpperCase();
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// JSON in the backend shape.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'isSuperAdmin': isSuperAdmin,
        'role': role,
        'permissions': permissions.toList()..sort(),
      };

  @override
  bool operator ==(Object other) =>
      other is AdminUser &&
      other.id == id &&
      other.name == name &&
      other.email == email &&
      other.isSuperAdmin == isSuperAdmin &&
      other.role == role &&
      setEquals(other.permissions, permissions);

  @override
  int get hashCode => Object.hash(id, name, email, isSuperAdmin, role);
}
