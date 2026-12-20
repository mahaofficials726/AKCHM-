/// Turns a backend enum value into words: `CORRECTION_REQUESTED` →
/// "Correction requested", `NEW_FAMILY` → "New family", `inProgress` →
/// "In progress". Known values with a better wording come from
/// [EnumLabels.known]. Null or empty gives "—".
String enumLabel(String? value) {
  if (value == null || value.trim().isEmpty) return '—';
  final String? known = EnumLabels.known[value];
  if (known != null) return known;
  final String spaced = value
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (Match m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'[_\-.]+'), ' ')
      .trim()
      .toLowerCase();
  if (spaced.isEmpty) return '—';
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// Wording for enum values whose plain conversion would read badly, shared
/// by both apps so a status reads the same for members and officers.
abstract final class EnumLabels {
  /// Value → label overrides.
  static const Map<String, String> known = <String, String>{
    'NEW_FAMILY': 'New family',
    'EXISTING_FAMILY': 'Added to family',
    'APP': 'Member app',
    'ADMIN': 'Administrator',
    'UNVERIFIED': 'Not verified',
    'SMS': 'SMS',
    'IN_APP': 'In-app',
  };
}

/// Semantic tone of a status, for choosing a chip colour. Status must still
/// be shown as text.
enum StatusTone {
  /// Approved, verified, completed, active, published.
  success,

  /// Pending, correction requested, in progress.
  warning,

  /// Rejected, failed, disabled.
  danger,

  /// Submitted, informational.
  info,

  /// Draft, not started, archived.
  neutral,
}

/// Maps a backend status value to its [StatusTone].
StatusTone statusTone(String? status) {
  switch (status) {
    case 'APPROVED':
    case 'VERIFIED':
    case 'COMPLETED':
    case 'ACTIVE':
    case 'PUBLISHED':
    case 'RESOLVED':
    case 'SENT':
    case 'DELIVERED':
      return StatusTone.success;
    case 'CORRECTION_REQUESTED':
    case 'IN_PROGRESS':
    case 'PENDING':
    case 'QUEUED':
    case 'UNVERIFIED':
      return StatusTone.warning;
    case 'REJECTED':
    case 'FAILED':
    case 'DISABLED':
      return StatusTone.danger;
    case 'SUBMITTED':
    case 'OPEN':
      return StatusTone.info;
    default:
      return StatusTone.neutral;
  }
}
