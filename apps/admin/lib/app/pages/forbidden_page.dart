import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/auth/auth_controller.dart';
import '../../shared/auth/permissions.dart';
import '../../shared/widgets/state_views.dart';
import '../navigation.dart';

/// Shows [child] when the administrator holds [permission]; otherwise the
/// no-access page, inside the shell. The router wraps every route in this.
class PermissionGate extends ConsumerWidget {
  /// Creates the gate.
  const PermissionGate({
    super.key,
    required this.permission,
    required this.child,
  });

  /// `Perms.*` code; null lets every administrator through.
  final String? permission;

  /// The screen.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      can(ref, permission) ? child : const ForbiddenPage();
}

/// "You do not have access to this page" (HTTP 403 equivalent).
class ForbiddenPage extends ConsumerWidget {
  /// Creates the page. [noAccessAtAll] is for a role that grants no screen.
  const ForbiddenPage({super.key, this.noAccessAtAll = false});

  /// True when the administrator cannot open any screen.
  final bool noAccessAtAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? home = switch (ref.watch(currentAdminProvider)) {
      final admin? => homePathFor(admin),
      null => null,
    };
    if (noAccessAtAll || home == null) {
      return const AdminMessageView(
        icon: LucideIcons.lock,
        title: 'Your role has no access yet',
        message:
            'No part of the portal is assigned to your role. '
            'Ask an administrator who manages roles to give you access.',
      );
    }
    return AdminMessageView(
      icon: LucideIcons.lock,
      title: 'You do not have access to this page',
      message:
          'Your role does not include it. '
          'Ask an administrator who manages roles to give you access.',
      action: DmstButton.secondary(
        label: 'Go to home page',
        size: DmstButtonSize.md,
        onPressed: () => context.go(home),
      ),
    );
  }
}
