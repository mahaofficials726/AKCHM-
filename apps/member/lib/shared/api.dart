import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/config.dart';

/// Where the member's session tokens are kept on the device.
final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>(
  (Ref ref) => SharedPrefsTokenStore(namespace: 'dmst.member'),
);

/// HTTP client for the member API (`/api/v1/...`).
final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  return ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenStore: ref.watch(tokenStoreProvider),
    refreshPath: '/member/auth/refresh',
  );
});

/// A backend file URL (`.../files/<id>/<name>`) rewritten to the host this
/// app talks to.
///
/// The backend builds file URLs from its own `PUBLIC_BASE_URL`, which in
/// development is `http://localhost:4000`; a phone or the Android emulator
/// cannot open that, so the image never loads. Other URLs are returned as is.
String? reachableFileUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  final Uri? file = Uri.tryParse(url);
  final Uri? api = Uri.tryParse(AppConfig.apiBaseUrl);
  if (file == null ||
      api == null ||
      !(file.path.startsWith('/files/') ||
          file.path.startsWith('/api/v1/files/'))) {
    return url;
  }
  return file
      .replace(
        scheme: api.scheme,
        host: api.host,
        port: api.hasPort ? api.port : null,
      )
      .toString();
}

/// Device details sent with sign-in so the member can recognise the session.
Map<String, String> deviceInfo() => <String, String>{
  'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
  'deviceName': 'Community Service Portal app',
};

/// The development one-time code the backend echoes when it runs with
/// `OTP_DEV_ECHO=true` (never in production), or null.
String? devOtpCode(Object? response) {
  if (response is! Map) return null;
  final Object? otp =
      response['otp'] ??
      (response['details'] is Map ? (response['details'] as Map)['otp'] : null);
  if (otp is Map && otp['devCode'] != null) return '${otp['devCode']}';
  return null;
}
