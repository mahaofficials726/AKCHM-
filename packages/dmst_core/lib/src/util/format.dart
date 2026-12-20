/// Date, time and number formatting used across the DMST apps.
///
/// All display helpers render in India Standard Time (UTC+5:30) regardless of
/// the device time zone, and accept a [DateTime], an ISO-8601 string (as the
/// API sends) or null (rendered as [empty]).
abstract final class DmstFormat {
  /// Placeholder for missing values.
  static const String empty = '—';

  static const Duration _ist = Duration(hours: 5, minutes: 30);

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Parses an API value to a [DateTime]; null when missing or invalid.
  static DateTime? parse(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      if (value.trim().isEmpty) return null;
      return DateTime.tryParse(value.trim());
    }
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    return null;
  }

  /// The wall-clock time in IST, as a UTC-flagged [DateTime] whose fields
  /// (year … minute) read as Indian time.
  static DateTime? toIst(Object? value) {
    final DateTime? d = parse(value);
    return d?.toUtc().add(_ist);
  }

  /// True for date-only strings (`2026-12-12`), which have no time zone and
  /// must not be shifted.
  static bool _isDateOnly(Object? value) =>
      value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value.trim());

  /// `12 Dec 2026`.
  static String date(Object? value) {
    if (_isDateOnly(value)) {
      final DateTime d = DateTime.parse((value! as String).trim());
      return '${d.day} ${_months[d.month - 1]} ${d.year}';
    }
    final DateTime? d = toIst(value);
    if (d == null) return empty;
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  /// `4:30 PM`.
  static String time(Object? value) {
    final DateTime? d = toIst(value);
    if (d == null) return empty;
    final int h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final String m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// `12 Dec 2026, 4:30 PM`.
  static String dateTime(Object? value) {
    if (_isDateOnly(value)) return date(value);
    if (toIst(value) == null) return empty;
    return '${date(value)}, ${time(value)}';
  }

  /// `12 Dec` (same year as [now]) or `12 Dec 2025`.
  static String shortDate(Object? value, {DateTime? now}) {
    final DateTime? d = toIst(value);
    if (d == null) return empty;
    final DateTime n = toIst(now ?? DateTime.now())!;
    return d.year == n.year
        ? '${d.day} ${_months[d.month - 1]}'
        : '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  /// "Just now", "5 min ago", "3 hr ago", "Yesterday", "4 days ago", then the
  /// full date.
  static String relative(Object? value, {DateTime? now}) {
    final DateTime? d = parse(value);
    if (d == null) return empty;
    final Duration diff = (now ?? DateTime.now()).toUtc().difference(d.toUtc());
    if (diff.isNegative) return dateTime(value);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return date(value);
  }

  /// `yyyy-MM-dd` for API date filters (`from`, `to`, `dateOfBirth`), using
  /// the calendar fields of [value] as given.
  static String apiDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Whole years between [dateOfBirth] and [now]; null when unknown.
  static int? age(Object? dateOfBirth, {DateTime? now}) {
    final DateTime? d = parse(dateOfBirth);
    if (d == null) return null;
    final DateTime n = now ?? DateTime.now();
    int years = n.year - d.year;
    if (n.month < d.month || (n.month == d.month && n.day < d.day)) years--;
    return years < 0 ? null : years;
  }

  /// Indian digit grouping: `1234567` → `12,34,567`.
  static String number(num? value) {
    if (value == null) return empty;
    final bool negative = value < 0;
    final String whole = value.abs().truncate().toString();
    String out;
    if (whole.length <= 3) {
      out = whole;
    } else {
      final String last3 = whole.substring(whole.length - 3);
      String rest = whole.substring(0, whole.length - 3);
      final List<String> groups = <String>[];
      while (rest.length > 2) {
        groups.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) groups.insert(0, rest);
      out = '${groups.join(',')},$last3';
    }
    return negative ? '-$out' : out;
  }

  /// `1.2 MB`, `340 KB`, `12 B`.
  static String fileSize(int? bytes) {
    if (bytes == null) return empty;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// [value] trimmed, or [empty] when null/blank.
  static String text(Object? value) {
    final String s = value?.toString().trim() ?? '';
    return s.isEmpty ? empty : s;
  }
}
