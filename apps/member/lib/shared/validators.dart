/// Form validation shared by the account screens.
abstract final class Validators {
  /// Shortest password accepted.
  static const int passwordMinLength = 8;

  static final RegExp _mobile = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final RegExp _digit = RegExp(r'\d');
  static final RegExp _upper = RegExp(r'[A-Z]');

  /// A non-empty value.
  static String? Function(String?) required(String message) {
    return (String? value) =>
        (value == null || value.trim().isEmpty) ? message : null;
  }

  static final RegExp _name = RegExp(r"^[\p{L}\p{M} .'-]+$", unicode: true);
  static final RegExp _aadhaar = RegExp(r'^\d{12}$');
  static final RegExp _pin = RegExp(r'^[1-9]\d{5}$');

  /// A person's name, as the server accepts it (letters in any script,
  /// spaces, dots, apostrophes and hyphens; 2–120 characters).
  static String? name(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter the name';
    if (v.length < 2) return 'Enter at least 2 characters';
    if (v.length > 120) return 'Use at most 120 characters';
    return _name.hasMatch(v)
        ? null
        : 'Use letters, spaces, dots and hyphens only';
  }

  /// An optional name: empty is fine, otherwise as [name].
  static String? optionalName(String? value) =>
      (value == null || value.trim().isEmpty) ? null : name(value);

  /// An optional 12-digit Aadhaar number (spaces allowed).
  static String? aadhaar(String? value) {
    final String v = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return null;
    if (!_aadhaar.hasMatch(v)) return 'Enter the 12-digit Aadhaar number';
    return verhoeffValid(v) ? null : 'This is not a valid Aadhaar number';
  }

  /// An optional 6-digit PIN code.
  static String? pincode(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    return _pin.hasMatch(v) ? null : 'Enter a valid 6-digit PIN code';
  }

  /// An optional mobile number.
  static String? optionalMobile(String? value) =>
      (value == null || value.trim().isEmpty) ? null : mobile(value);

  /// An optional email address.
  static String? optionalEmail(String? value) =>
      (value == null || value.trim().isEmpty) ? null : email(value);

  /// Aadhaar check digit (Verhoeff), as UIDAI issues them.
  static bool verhoeffValid(String digits) {
    const List<List<int>> d = <List<int>>[
      <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
      <int>[1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
      <int>[2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
      <int>[3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
      <int>[4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
      <int>[5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
      <int>[6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
      <int>[7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
      <int>[8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
      <int>[9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
    ];
    const List<List<int>> p = <List<int>>[
      <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
      <int>[1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
      <int>[5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
      <int>[8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
      <int>[9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
      <int>[4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
      <int>[2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
      <int>[7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
    ];
    int c = 0;
    final List<int> rev = digits.split('').reversed.map(int.parse).toList();
    for (int i = 0; i < rev.length; i++) {
      c = d[c][p[i % 8][rev[i]]];
    }
    return c == 0;
  }

  /// A 10-digit Indian mobile number.
  static String? mobile(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your mobile number';
    return _mobile.hasMatch(v) ? null : 'Enter a valid 10-digit mobile number';
  }

  /// An email address.
  static String? email(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address';
    return _email.hasMatch(v) ? null : 'Enter a valid email address';
  }

  /// Whether [value] has at least [passwordMinLength] characters.
  static bool hasMinLength(String value) => value.length >= passwordMinLength;

  /// Whether [value] contains a digit.
  static bool hasNumber(String value) => _digit.hasMatch(value);

  /// Whether [value] contains an uppercase letter.
  static bool hasUppercase(String value) => _upper.hasMatch(value);

  /// A new password that meets all three rules.
  static String? newPassword(String? value) {
    final String v = value ?? '';
    if (v.isEmpty) return 'Enter a password';
    return hasMinLength(v) && hasNumber(v) && hasUppercase(v)
        ? null
        : 'Password does not meet the rules below';
  }

  /// A repeat of [password].
  static String? Function(String?) confirmPassword(String Function() password) {
    return (String? value) {
      if (value == null || value.isEmpty) return 'Re-enter the password';
      return value == password() ? null : 'Passwords do not match';
    };
  }

  /// A six-digit one-time password.
  static String? otp(String? value) {
    return RegExp(r'^\d{6}$').hasMatch(value ?? '')
        ? null
        : 'Enter the 6-digit OTP';
  }
}
