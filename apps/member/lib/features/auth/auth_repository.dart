import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';

/// The signed-in member's account.
class Account {
  /// Creates an account.
  const Account({
    required this.id,
    required this.displayName,
    required this.mobile,
    this.mobileDisplay,
    this.profileAddress,
    this.email,
    this.mobileVerified = false,
  });

  /// Parses the backend's account object.
  factory Account.fromJson(Map<String, dynamic> j) => Account(
    id: Json.string(j, 'id'),
    displayName: Json.string(j, 'displayName'),
    mobile: Json.string(j, 'mobile'),
    mobileDisplay: Json.stringOrNull(j, 'mobileDisplay'),
    profileAddress: Json.stringOrNull(j, 'profileAddress'),
    email: Json.stringOrNull(j, 'email'),
    mobileVerified: Json.boolean(j, 'mobileVerified'),
  );

  /// Account id.
  final String id;

  /// Name shown in the app.
  final String displayName;

  /// Login mobile number (10 digits).
  final String mobile;

  /// Full number supplied by the backend, when available.
  final String? mobileDisplay;

  /// Optional address saved for this account.
  final String? profileAddress;

  /// Full display number without adding a duplicate country code.
  String get formattedMobile {
    final String displayed = formatMobile(mobileDisplay ?? '');
    return displayed.isNotEmpty ? displayed : formatMobile(mobile);
  }

  /// Optional email.
  final String? email;

  /// Whether the mobile number was confirmed by OTP.
  final bool mobileVerified;
}

/// Formats the account's Indian mobile number consistently for display.
String formatMobile(String value) {
  final String digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits == '91') return '';
  if (digits.length == 12 && digits.startsWith('91')) {
    return '+91 ${digits.substring(2)}';
  }
  if (digits.length == 10) return '+91 $digits';
  if (value.trim().startsWith('+') && digits.isNotEmpty) return '+$digits';
  return value.trim();
}

/// Result of creating an account.
sealed class RegisterResult {
  const RegisterResult();
}

/// The account exists and is signed in.
class Registered extends RegisterResult {
  /// Creates the result.
  const Registered(this.account);

  /// The new account.
  final Account account;
}

/// The mobile number must be confirmed with an OTP first.
class NeedsVerification extends RegisterResult {
  /// Creates the result.
  const NeedsVerification({required this.mobile, this.devCode});

  /// Number the OTP was sent to.
  final String mobile;

  /// Development OTP echoed by a dev server, else null.
  final String? devCode;
}

/// Thrown by sign-in when the account still has to confirm its mobile number.
class AccountNotVerified implements Exception {
  /// Creates the exception.
  const AccountNotVerified({
    required this.mobile,
    this.devCode,
    required this.message,
  });

  /// Number the OTP was sent to.
  final String mobile;

  /// Development OTP, else null.
  final String? devCode;

  /// Server message.
  final String message;
}

/// Member authentication calls (`/api/v1/auth/...`).
class AuthRepository {
  /// Creates the repository.
  AuthRepository(this._api);

  final ApiClient _api;

  Future<Account> _startSession(dynamic data) async {
    final Map<String, dynamic> map = Map<String, dynamic>.from(data as Map);
    await _api.tokenStore.write(AuthTokens.fromJson(map));
    return Account.fromJson(Map<String, dynamic>.from(map['account'] as Map));
  }

  /// Signs in with a mobile number, email or member ID.
  Future<Account> login(String identifier, String password) async {
    try {
      final dynamic data = await _api.post(
        '/member/auth/login',
        auth: false,
        body: <String, dynamic>{
          'identifier': identifier.trim(),
          'password': password,
          'device': deviceInfo(),
        },
      );
      return _startSession(data);
    } on ApiException catch (e) {
      if (e.code == 'ACCOUNT_NOT_VERIFIED') {
        final Map<dynamic, dynamic> d = e.details is Map
            ? e.details! as Map<dynamic, dynamic>
            : const <dynamic, dynamic>{};
        throw AccountNotVerified(
          mobile: '${d['mobile'] ?? ''}',
          devCode: devOtpCode(<String, dynamic>{'otp': d['otp']}),
          message: e.message,
        );
      }
      rethrow;
    }
  }

  /// Creates an account.
  Future<RegisterResult> register({
    required String displayName,
    required String mobile,
    required String email,
    required String password,
  }) async {
    final Map<String, dynamic> data = Map<String, dynamic>.from(
      await _api.post(
            '/member/auth/register',
            auth: false,
            body: <String, dynamic>{
              'displayName': displayName.trim(),
              'mobile': mobile,
              'email': email.trim(),
              'password': password,
              'device': deviceInfo(),
            },
          )
          as Map,
    );
    if (data['requiresVerification'] == true) {
      return NeedsVerification(
        mobile: '${data['mobile']}',
        devCode: devOtpCode(data),
      );
    }
    return Registered(await _startSession(data['session']));
  }

  /// Confirms the mobile number and signs in.
  Future<Account> verifyAccount(String mobile, String code) async {
    return _startSession(
      await _api.post(
        '/member/auth/verify-account',
        auth: false,
        body: <String, dynamic>{
          'mobile': mobile,
          'code': code,
          'device': deviceInfo(),
        },
      ),
    );
  }

  /// Sends another OTP. Returns the development code, if echoed.
  Future<String?> resendOtp(
    String mobile, {
    required bool passwordReset,
  }) async {
    return devOtpCode(
      await _api.post(
        '/member/auth/resend-otp',
        auth: false,
        body: <String, dynamic>{
          'mobile': mobile,
          'purpose': passwordReset ? 'PASSWORD_RESET' : 'ACCOUNT_VERIFY',
        },
      ),
    );
  }

  /// Requests a password-reset OTP to the registered email. Returns the development code, if echoed.
  Future<String?> forgotPassword(String email) async {
    return devOtpCode(
      await _api.post(
        '/member/auth/forgot-password',
        auth: false,
        body: <String, dynamic>{'email': email.trim()},
      ),
    );
  }

  /// Sets a new password with the OTP.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.post(
      '/member/auth/reset-password',
      auth: false,
      body: <String, dynamic>{
        'email': email.trim(),
        'code': code,
        'newPassword': newPassword,
      },
    );
  }

  /// Changes the password of the signed-in member.
  Future<void> changePassword(String current, String next) async {
    await _api.post(
      '/me/change-password',
      body: <String, dynamic>{'currentPassword': current, 'newPassword': next},
    );
  }

  /// Signs out on the server (best effort) and forgets the tokens.
  Future<void> logout() async {
    try {
      if (await _api.tokenStore.read() != null)
        await _api.post('/member/auth/logout');
    } on ApiException {
      // Signing out locally is what matters.
    } finally {
      await _api.tokenStore.clear();
    }
  }

  /// Whether tokens are stored on this device.
  Future<bool> hasSession() async => await _api.tokenStore.read() != null;
}

/// The auth repository.
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>(
      (Ref ref) => AuthRepository(ref.watch(apiClientProvider)),
    );
