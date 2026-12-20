import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';

/// Semantic tone shared by chips, banners, toasts and badges.
enum DmstTone {
  /// Approved, verified, completed.
  success,

  /// Pending, correction requested.
  warning,

  /// Rejected, errors, destructive actions.
  danger,

  /// Submitted, informational.
  info,

  /// Draft, not started.
  neutral,
}

/// Resolves a [DmstTone] against the active [DmstTokens].
extension DmstToneColors on DmstTone {
  /// The semantic colour.
  Color color(DmstTokens t) => switch (this) {
        DmstTone.success => t.success,
        DmstTone.warning => t.warning,
        DmstTone.danger => t.danger,
        DmstTone.info => t.info,
        DmstTone.neutral => t.neutral,
      };

  /// The soft background tint.
  Color soft(DmstTokens t) => switch (this) {
        DmstTone.success => t.successSoft,
        DmstTone.warning => t.warningSoft,
        DmstTone.danger => t.dangerSoft,
        DmstTone.info => t.infoSoft,
        DmstTone.neutral => t.neutralSoft,
      };

  /// Text-safe colour for use on [soft].
  Color onSoft(DmstTokens t) => t.onSoft(color(t));

  /// Default icon of the tone.
  IconData get icon => switch (this) {
        DmstTone.success => LucideIcons.circleCheck,
        DmstTone.warning => LucideIcons.triangleAlert,
        DmstTone.danger => LucideIcons.circleAlert,
        DmstTone.info => LucideIcons.info,
        DmstTone.neutral => LucideIcons.info,
      };
}
