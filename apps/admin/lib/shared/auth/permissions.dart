import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';

/// True when the signed-in administrator holds [permission] (a `Perms.*`
/// code). A null permission means "any signed-in administrator". Rebuilds the
/// calling widget when the profile changes.
///
/// ```dart
/// if (can(ref, Perms.registrationsEdit)) …
/// ```
bool can(WidgetRef ref, String? permission) =>
    ref.watch(currentAdminProvider)?.can(permission) ?? false;

/// [can] for providers and notifiers.
bool canRead(Ref ref, String? permission) =>
    ref.read(currentAdminProvider)?.can(permission) ?? false;

/// Shows [child] only when the administrator holds the permission(s).
///
/// ```dart
/// Can(Perms.rolesManage, child: DmstButton(label: 'Add role', onPressed: …))
/// Can.any([Perms.approvalsApprove, Perms.approvalsReject], child: …)
/// ```
class Can extends ConsumerWidget {
  /// Requires one permission.
  const Can(String permission, {super.key, required this.child, this.fallback})
    : _all = const <String>[],
      _any = const <String>[],
      _single = permission;

  /// Requires at least one of [permissions].
  const Can.any(
    List<String> permissions, {
    super.key,
    required this.child,
    this.fallback,
  }) : _any = permissions,
       _all = const <String>[],
       _single = null;

  /// Requires every one of [permissions].
  const Can.all(
    List<String> permissions, {
    super.key,
    required this.child,
    this.fallback,
  }) : _all = permissions,
       _any = const <String>[],
       _single = null;

  final String? _single;
  final List<String> _any;
  final List<String> _all;

  /// Shown when allowed.
  final Widget child;

  /// Shown when not allowed (nothing by default).
  final Widget? fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AdminUser? admin = ref.watch(currentAdminProvider);
    final bool allowed =
        admin != null &&
        (_single == null || admin.can(_single)) &&
        (_any.isEmpty || admin.canAny(_any)) &&
        (_all.isEmpty || admin.canAll(_all));
    return allowed ? child : (fallback ?? const SizedBox.shrink());
  }
}
