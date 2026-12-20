/// Build-time configuration (`--dart-define`).
abstract final class AppConfig {
  /// Backend origin, e.g. `http://localhost:4000` (no `/api/v1`).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4000',
  );
}
