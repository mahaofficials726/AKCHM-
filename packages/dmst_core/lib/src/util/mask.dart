/// Display helpers for contact and identity numbers.
///
/// The API masks these itself unless the administrator holds
/// `registrations.viewContact` (mobile `••••••1234`, email `ab•••@x.com`,
/// Aadhaar `XXXX XXXX 1234`). These helpers format whatever arrives and can
/// mask a full value on the client when a screen needs to hide it.
abstract final class DmstMask {
  static const String _dot = '•';

  /// True when [value] is already masked by the server.
  static bool isMasked(String? value) =>
      value != null && (value.contains(_dot) || value.contains('X'));

  /// `9876543210` → `••••••3210`. Already-masked or short values pass through.
  static String mobile(String? value) {
    if (value == null || value.isEmpty) return '—';
    if (isMasked(value)) return value;
    final String digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return value;
    return '${_dot * 6}${digits.substring(digits.length - 4)}';
  }

  /// Formats a mobile number for display: full numbers as `+91 98765 43210`,
  /// masked values unchanged.
  static String mobileDisplay(String? value) {
    if (value == null || value.isEmpty) return '—';
    if (isMasked(value)) return value;
    String digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
    if (digits.length != 10) return value;
    return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
  }

  /// `lakshmi@example.com` → `la•••••@example.com`.
  static String email(String? value) {
    if (value == null || value.isEmpty) return '—';
    if (isMasked(value) || !value.contains('@')) return value;
    final int at = value.indexOf('@');
    final String user = value.substring(0, at);
    final String head = user.length <= 2 ? user : user.substring(0, 2);
    final int hidden = user.length - 2 < 1 ? 1 : user.length - 2;
    return '$head${_dot * hidden}${value.substring(at)}';
  }

  /// Aadhaar is only ever stored as its last four digits:
  /// `1234` (or a full number) → `XXXX XXXX 1234`.
  static String aadhaar(String? value) {
    if (value == null || value.isEmpty) return '—';
    if (value.contains('X')) return value;
    final String digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return value;
    return 'XXXX XXXX ${digits.substring(digits.length - 4)}';
  }
}
