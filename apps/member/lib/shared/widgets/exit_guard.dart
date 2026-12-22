import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../i18n.dart';

/// On a root screen, the back button asks "Are you sure you want to exit?"
/// before closing the app.
///
/// [onBack] runs first; when it returns true it handled the press (e.g. went
/// back to the Home tab) and the app stays open without asking.
class ExitGuard extends StatelessWidget {
  /// Wraps [child].
  const ExitGuard({super.key, required this.child, this.onBack});

  /// The root screen.
  final Widget child;

  /// Handles the press before the question, when it can.
  final bool Function()? onBack;

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) async {
        if (didPop) return;
        if (onBack?.call() ?? false) return;
        if (await confirmExit(context)) await SystemNavigator.pop();
      },
      child: child,
    );
  }
}

/// Asks whether to leave the app; true to exit.
Future<bool> confirmExit(BuildContext context) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: Text(t(context, 'Exit app?')),
      content: Text(t(context, 'Are you sure you want to exit?')),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t(context, 'Cancel')),
        ),
        FilledButton(
          key: const ValueKey<String>('confirmExit'),
          style: FilledButton.styleFrom(backgroundColor: Brand.primary),
          onPressed: () => Navigator.pop(context, true),
          child: Text(t(context, 'Exit')),
        ),
      ],
    ),
  );
  return ok ?? false;
}
