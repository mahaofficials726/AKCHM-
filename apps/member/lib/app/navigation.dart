import 'package:flutter/material.dart';

import '../features/auth/sign_in_page.dart';
import '../features/home/home_shell.dart';
import '../shared/widgets/motion.dart';

/// The app's root navigator, so session expiry can return to sign-in from
/// anywhere.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Route<void> _fade(Widget page) => fadeSlideRoute<void>(page);

/// Replaces the whole stack with [page].
void resetTo(Widget page) {
  rootNavigatorKey.currentState?.pushAndRemoveUntil(_fade(page), (_) => false);
}

/// Opens the signed-in area.
void goHome() => resetTo(const HomeShell());

/// Returns to sign-in, e.g. after signing out.
void goSignIn() => resetTo(const SignInPage());
