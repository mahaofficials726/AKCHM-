/// Null-tolerant readers for hand-written `fromJson` factories.
abstract final class Json {
  /// String value; [fallback] when missing.
  static String string(Map<String, dynamic> j, String key, [String fallback = '']) {
    final Object? v = j[key];
    return v == null ? fallback : v.toString();
  }

  /// String value or null (blank strings become null).
  static String? stringOrNull(Map<String, dynamic> j, String key) {
    final Object? v = j[key];
    if (v == null) return null;
    final String s = v.toString();
    return s.isEmpty ? null : s;
  }

  /// Integer value; accepts numbers and numeric strings.
  static int integer(Map<String, dynamic> j, String key, [int fallback = 0]) =>
      intOrNull(j, key) ?? fallback;

  /// Integer value or null.
  static int? intOrNull(Map<String, dynamic> j, String key) {
    final Object? v = j[key];
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  /// Double value; accepts numbers and numeric strings.
  static double number(Map<String, dynamic> j, String key, [double fallback = 0]) {
    final Object? v = j[key];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? fallback;
    return fallback;
  }

  /// Boolean value; accepts `true`/`false` and `"true"`/`"false"`.
  static bool boolean(Map<String, dynamic> j, String key, [bool fallback = false]) {
    final Object? v = j[key];
    if (v is bool) return v;
    if (v is String) return v == 'true';
    return fallback;
  }

  /// ISO date-time value, or null.
  static DateTime? date(Map<String, dynamic> j, String key) {
    final Object? v = j[key];
    if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
    return null;
  }

  /// Nested object, or null.
  static Map<String, dynamic>? map(Map<String, dynamic> j, String key) {
    final Object? v = j[key];
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  /// List of nested objects parsed with [fromJson]; empty when missing.
  static List<T> list<T>(
    Map<String, dynamic> j,
    String key,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final Object? v = j[key];
    if (v is! List) return <T>[];
    return v
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> e) => fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  /// List of strings; empty when missing.
  static List<String> strings(Map<String, dynamic> j, String key) {
    final Object? v = j[key];
    if (v is! List) return <String>[];
    return v.map((dynamic e) => e.toString()).toList(growable: false);
  }
}
