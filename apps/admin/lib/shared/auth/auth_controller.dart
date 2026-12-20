import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Session state of the portal.
sealed class AuthState {
  const AuthState();
}

/// Reading stored tokens and loading the profile (splash).
class AuthRestoring extends AuthState {
  /// Creates the state.
  const AuthRestoring();
}

/// Tokens exist but the server could not be reached; the splash offers a
/// retry and the session is kept.
class AuthRestoreFailed extends AuthState {
  /// Creates the state.
  const AuthRestoreFailed(this.error);

  /// Why the profile could not be loaded.
  final ApiException error;
}

/// No session.
class AuthSignedOut extends AuthState {
  /// Creates the state. [notice] is shown on the sign-in screen (for example
  /// after the session ended).
  const AuthSignedOut({this.notice});

  /// Optional message for the sign-in screen.
  final String? notice;
}

/// Signed in as [admin].
class AuthSignedIn extends AuthState {
  /// Creates the state.
  const AuthSignedIn(this.admin);

  /// The signed-in administrator.
  final AdminUser admin;
}

/// Owns the session: restore on launch, sign in, sign out.
class AuthController extends Notifier<AuthState> {
  AdminAuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final ApiClient api = ref.watch(apiClientProvider);
    api.onSessionExpired = () {
      if (state is AuthSignedIn) {
        state = const AuthSignedOut(
          notice: 'Your session has ended. Sign in again to continue.',
        );
      }
    };
    Future<void>.microtask(restore);
    return const AuthRestoring();
  }

  /// Restores the session from stored tokens (`GET /admin/me`; the API
  /// client refreshes an expired access token on its own).
  Future<void> restore() async {
    state = const AuthRestoring();
    try {
      if (!await _repo.hasSession()) {
        state = const AuthSignedOut();
        return;
      }
      state = AuthSignedIn(await _repo.me());
    } on ApiException catch (e) {
      if (e.isConnectivity) {
        state = AuthRestoreFailed(e);
      } else {
        await ref.read(tokenStoreProvider).clear();
        state = AuthSignedOut(
          notice: e.isUnauthorized
              ? 'Your session has ended. Sign in again to continue.'
              : e.message,
        );
      }
    }
  }

  /// Signs in. Throws [ApiException] so the form can show the reason.
  Future<void> signIn({required String email, required String password}) async {
    final AdminUser admin = await _repo.login(email: email, password: password);
    state = AuthSignedIn(admin);
  }

  /// Signs out on the server (best effort) and locally.
  Future<void> signOut() async {
    await _repo.logout();
    state = const AuthSignedOut();
  }

  /// Reloads the profile, e.g. after the administrator's role was edited.
  Future<void> reloadProfile() async {
    if (state is! AuthSignedIn) return;
    try {
      state = AuthSignedIn(await _repo.me());
    } on ApiException {
      // Keep the current profile; the next request reports the problem.
    }
  }
}

/// Session state.
final NotifierProvider<AuthController, AuthState> authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// The signed-in administrator, or null.
final Provider<AdminUser?> currentAdminProvider = Provider<AdminUser?>((
  Ref ref,
) {
  final AuthState s = ref.watch(authControllerProvider);
  return s is AuthSignedIn ? s.admin : null;
});
