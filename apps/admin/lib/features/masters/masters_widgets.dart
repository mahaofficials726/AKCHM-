import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';

/// Banner telling an administrator the screen is view-only for their role.
class MastersReadOnlyNotice extends StatelessWidget {
  /// Creates the notice. [what] completes "Your role can view … but not
  /// change them."
  const MastersReadOnlyNotice(this.what, {super.key});

  /// What can be viewed, lower case plural ("locations").
  final String what;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: DmstSpacing.md),
    child: DmstBanner(
      icon: LucideIcons.lock,
      message:
          'Your role can view $what but not change them. Ask an '
          'administrator who manages roles if you need to.',
    ),
  );
}

/// Bar shown while a settings screen has unsaved edits: what is pending,
/// "Discard changes" and "Save changes".
class UnsavedChangesBar extends StatelessWidget {
  /// Creates the bar.
  const UnsavedChangesBar({
    super.key,
    required this.count,
    required this.saving,
    required this.onSave,
    required this.onDiscard,
  });

  /// Number of pending edits; the bar says "No unsaved changes" at zero.
  final int count;

  /// True while the save request is in flight.
  final bool saving;

  /// Saves the edits.
  final VoidCallback onSave;

  /// Drops the edits.
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool dirty = count > 0;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DmstSpacing.md,
        vertical: DmstSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: dirty ? t.warningSoft : t.surface,
        borderRadius: DmstRadius.brMd,
        border: Border.all(color: dirty ? t.warning : t.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: DmstSpacing.md,
        runSpacing: DmstSpacing.xs,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              !dirty
                  ? 'No unsaved changes'
                  : count == 1
                  ? '1 unsaved change'
                  : '$count unsaved changes',
              style: DmstTypography.bodyStrong.copyWith(
                color: dirty ? t.onSoft(t.warning) : t.textSecondary,
              ),
            ),
          ),
          Wrap(
            spacing: DmstSpacing.xs,
            runSpacing: DmstSpacing.xs,
            children: <Widget>[
              DmstButton.text(
                label: 'Discard changes',
                onPressed: dirty && !saving ? onDiscard : null,
              ),
              DmstButton(
                label: 'Save changes',
                size: DmstButtonSize.md,
                loading: saving,
                onPressed: dirty ? onSave : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small "Active"/"Archived" style chip from a flag.
class ActiveChip extends StatelessWidget {
  /// Creates the chip.
  const ActiveChip(this.active, {super.key, this.offLabel = 'Inactive'});

  /// The flag.
  final bool active;

  /// Wording of the off state ("Archived", "Inactive").
  final String offLabel;

  @override
  Widget build(BuildContext context) => active
      ? const DmstStatusChip('ACTIVE')
      : DmstStatusChip('INACTIVE', label: offLabel);
}
