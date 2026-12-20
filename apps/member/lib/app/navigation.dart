import 'package:flutter/material.dart';

import '../features/auth/sign_in_page.dart';
import '../features/home/home_shell.dart';

/// The app's root navigator, so session expiry can return to sign-in from
/// anywhere.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Route<void> _fade(Widget page) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 350),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
      FadeTransition(opacity: animation, child: child),
);

/// Replaces the whole stack with [page].
void resetTo(Widget page) {
  rootNavigatorKey.currentState?.pushAndRemoveUntil(_fade(page), (_) => false);
}

/// Opens the signed-in area.
void goHome() => resetTo(const HomeShell());

/// Returns to sign-in, e.g. after signing out.
void goSignIn() => resetTo(const SignInPage());
