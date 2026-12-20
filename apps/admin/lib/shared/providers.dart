import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';

/// Preferences instance, loaded in `main()` and injected with an override.
final Provider<SharedPreferences> sharedPreferencesProvider =
    Provider<SharedPreferences>(
      (Ref ref) => throw UnimplementedError(
        'sharedPreferencesProvider must be overridden in main().',
      ),
    );

/// Where the admin session tokens are kept (localStorage on the web).
final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>(
  (Ref ref) => SharedPrefsTokenStore(namespace: 'dmst.admin'),
);

/// The API client every repository and screen uses.
///
/// Paths are relative to `/api/v1`: `ref.read(apiClientProvider).get('/admin/…')`.
final Provider<ApiClient> apiClientProvider = Provider<ApiClient>(
  (Ref ref) => ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenStore: ref.watch(tokenStoreProvider),
  ),
);

/// Admin sign-in, refresh, sign-out, profile and password endpoints.
final Provider<AdminAuthRepository> authRepositoryProvider =
    Provider<AdminAuthRepository>(
      (Ref ref) => AdminAuthRepository(ref.watch(apiClientProvider)),
    );
