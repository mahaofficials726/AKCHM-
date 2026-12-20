import '../api/api_client.dart';
import '../api/api_exception.dart';
import 'admin_user.dart';
import 'token_store.dart';

/// Admin session endpoints (`/api/v1/admin/auth/*`, `/admin/me`).
class AdminAuthRepository {
  /// Creates the repository on top of [api].
  AdminAuthRepository(this.api);

  /// API client (its token store holds the session).
  final ApiClient api;

  /// True when tokens are stored (a session may be restorable).
  Future<bool> hasSession() async => (await api.tokenStore.read()) != null;

  /// `POST /admin/auth/login` with email + password. Stores the tokens.
  ///
  /// Throws [ApiException] with code `INVALID_CREDENTIALS` (401),
  /// `ACCOUNT_DISABLED` (403), `VALIDATION_FAILED` (422, with field errors
  /// for `email` / `password`) or `RATE_LIMITED` (429).
  Future<AdminUser> login({required String email, required String password}) async {
    final dynamic data = await api.post(
      '/admin/auth/login',
      auth: false,
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );
    return _accept(data);
  }

  /// `POST /admin/auth/refresh`. Rotates and stores the tokens.
  Future<AdminUser> refresh() async =>
      AdminUser.fromJson(Map<String, dynamic>.from(
        (await api.refreshSession())['admin'] as Map,
      ));

  /// `GET /admin/me`.
  Future<AdminUser> me() async => AdminUser.fromJson(await api.getMap('/admin/me'));

  /// `POST /admin/auth/logout`, then clears the tokens. Never throws: the
  /// local session is always removed.
  Future<void> logout() async {
    try {
      if (await hasSession()) await api.post('/admin/auth/logout');
    } on ApiException {
      // Signing out locally is what matters.
    } finally {
      await api.tokenStore.clear();
    }
  }

  /// `POST /admin/me/change-password`. Other sessions are signed out by the
  /// server. A wrong current password comes back as a 400 with
  /// `fieldErrors['currentPassword']`.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await api.post(
      '/admin/me/change-password',
      body: <String, dynamic>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  Future<AdminUser> _accept(dynamic data) async {
    try {
      final Map<String, dynamic> map = Map<String, dynamic>.from(data as Map);
      await api.tokenStore.write(AuthTokens.fromJson(map));
      return AdminUser.fromJson(Map<String, dynamic>.from(map['admin'] as Map));
    } on Object catch (e) {
      throw ApiException.from(e);
    }
  }
}
