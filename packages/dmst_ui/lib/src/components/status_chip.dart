import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'tone.dart';

/// Tone and label a status resolves to. See [DmstStatusChip.describe].
@immutable
class DmstStatusStyle {
  /// Creates a status style.
  const DmstStatusStyle(this.tone, this.label);

  /// Semantic tone.
  final DmstTone tone;

  /// Sentence-case label.
  final String label;
}

/// Status chip: a soft tinted pill with a dot and text. Status is never
/// conveyed by colour alone.
///
/// The default constructor maps a backend status value (any case, with
/// underscores, hyphens or spaces, e.g. `CORRECTION_REQUESTED`) to a tone
/// and a sentence-case label; unknown values render neutral with a
/// humanised label. Use [DmstStatusChip.tone] for a free-form chip.
class DmstStatusChip extends StatelessWidget {
  /// Creates a chip from a backend status value.
  const DmstStatusChip(
    String this.status, {
    super.key,
    this.label,
    this.tone,
    this.icon,
  });

  /// Creates a chip with an explicit [label] and [tone].
  const DmstStatusChip.tone({
    super.key,
    required String this.label,
    required DmstTone this.tone,
    this.icon,
  }) : status = null;

  /// Backend status value; null for [DmstStatusChip.tone].
  final String? status;

  /// Label override.
  final String? label;

  /// Tone override.
  final DmstTone? tone;

  /// Icon shown instead of the dot.
  final IconData? icon;

  static const Map<String, DmstStatusStyle> _known = <String, DmstStatusStyle>{
    'draft': DmstStatusStyle(DmstTone.neutral, 'Draft'),
    'submitted': DmstStatusStyle(DmstTone.info, 'Submitted'),
    'resubmitted': DmstStatusStyle(DmstTone.info, 'Resubmitted'),
    'correction_requested':
        DmstStatusStyle(DmstTone.warning, 'Correction requested'),
    'pending': DmstStatusStyle(DmstTone.warning, 'Pending'),
    'verified': DmstStatusStyle(DmstTone.success, 'Verified'),
    'unverified': DmstStatusStyle(DmstTone.neutral, 'Not verified'),
    'approved': DmstStatusStyle(DmstTone.success, 'Approved'),
    'rejected': DmstStatusStyle(DmstTone.danger, 'Rejected'),
    'active': DmstStatusStyle(DmstTone.success, 'Active'),
    'inactive': DmstStatusStyle(DmstTone.neutral, 'Inactive'),
    'disabled': DmstStatusStyle(DmstTone.neutral, 'Disabled'),
    'not_required': DmstStatusStyle(DmstTone.neutral, 'Not required'),
    'not_started': DmstStatusStyle(DmstTone.neutral, 'Not started'),
    'in_progress': DmstStatusStyle(DmstTone.info, 'In progress'),
    'completed': DmstStatusStyle(DmstTone.success, 'Completed'),
    'done': DmstStatusStyle(DmstTone.success, 'Done'),
    'skipped': DmstStatusStyle(DmstTone.neutral, 'Skipped'),
    'failed': DmstStatusStyle(DmstTone.danger, 'Failed'),
    'published': DmstStatusStyle(DmstTone.success, 'Published'),
    'archived': DmstStatusStyle(DmstTone.neutral, 'Archived'),
    'open': DmstStatusStyle(DmstTone.info, 'Open'),
    'resolved': DmstStatusStyle(DmstTone.success, 'Resolved'),
    'closed': DmstStatusStyle(DmstTone.neutral, 'Closed'),
  };

  /// Resolves a backend [status] value to its tone and sentence-case label.
  static DmstStatusStyle describe(String status) {
    final String key = status
        .trim()
        .replaceAllMapped(
          RegExp('([a-z0-9])([A-Z])'),
          (Match m) => '${m[1]}_${m[2]}',
        )
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\-]+'), '_');
    final DmstStatusStyle? known = _known[key];
    if (known != null) return known;
    final String words = key.replaceAll('_', ' ').trim();
    return DmstStatusStyle(
      DmstTone.neutral,
      words.isEmpty ? 'Unknown' : words[0].toUpperCase() + words.substring(1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final DmstStatusStyle? style = status == null ? null : describe(status!);
    final DmstTone tn = tone ?? style!.tone;
    final String text = label ?? style!.label;
    final Color fg = tn.onSoft(t);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tn.soft(t),
        borderRadius: DmstRadius.brXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null)
            Icon(icon, size: 12, color: fg)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DmstTypography.caption.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
