import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Access + refresh token pair issued by the backend.
@immutable
class AuthTokens {
  /// Creates a token pair.
  const AuthTokens({required this.accessToken, required this.refreshToken});

  /// Parses `{accessToken, refreshToken}` from a login/refresh response.
  factory AuthTokens.fromJson(Map<String, dynamic> json) => AuthTokens(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
      );

  /// Short-lived JWT sent as `Authorization: Bearer`.
  final String accessToken;

  /// Opaque, rotating refresh token.
  final String refreshToken;

  @override
  bool operator ==(Object other) =>
      other is AuthTokens &&
      other.accessToken == accessToken &&
      other.refreshToken == refreshToken;

  @override
  int get hashCode => Object.hash(accessToken, refreshToken);
}

/// Where the session tokens live between requests and app launches.
abstract class TokenStore {
  /// Reads the stored tokens, or null when signed out.
  Future<AuthTokens?> read();

  /// Stores [tokens].
  Future<void> write(AuthTokens tokens);

  /// Removes the tokens.
  Future<void> clear();
}

/// In-memory store (tests, or sessions that must not persist).
class MemoryTokenStore implements TokenStore {
  /// Creates a store, optionally pre-filled.
  MemoryTokenStore([this._tokens]);

  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> read() async => _tokens;

  @override
  Future<void> write(AuthTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}

/// Persists tokens with `shared_preferences` (localStorage on the web), so a
/// browser reload keeps the session.
///
/// [namespace] separates the admin and member sessions.
class SharedPrefsTokenStore implements TokenStore {
  /// Creates a persistent store.
  SharedPrefsTokenStore({this.namespace = 'dmst.admin'});

  /// Key prefix.
  final String namespace;

  AuthTokens? _cache;
  bool _loaded = false;

  String get _accessKey => '$namespace.accessToken';
  String get _refreshKey => '$namespace.refreshToken';

  @override
  Future<AuthTokens?> read() async {
    if (_loaded) return _cache;
    final SharedPreferences p = await SharedPreferences.getInstance();
    final String? a = p.getString(_accessKey);
    final String? r = p.getString(_refreshKey);
    _cache = (a != null && r != null)
        ? AuthTokens(accessToken: a, refreshToken: r)
        : null;
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> write(AuthTokens tokens) async {
    _cache = tokens;
    _loaded = true;
    final SharedPreferences p = await SharedPreferences.getInstance();
    await p.setString(_accessKey, tokens.accessToken);
    await p.setString(_refreshKey, tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    final SharedPreferences p = await SharedPreferences.getInstance();
    await p.remove(_accessKey);
    await p.remove(_refreshKey);
  }
}
