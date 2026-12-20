/// Build-time configuration (`--dart-define`).
abstract final class AppConfig {
  static const String _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Backend origin without `/api/v1`, e.g. `http://192.168.1.20:4000`.
  ///
  /// Defaults to the live backend. Development builds can override this with
  /// `--dart-define=API_BASE_URL=http://<computer-ip>:4100`.
  static String get apiBaseUrl {
    if (_apiBaseUrl.isNotEmpty) return _apiBaseUrl;
    return 'https://dmts.vkcgoldikshu.com';
  }
}
