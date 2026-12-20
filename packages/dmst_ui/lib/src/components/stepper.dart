import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/tokens.dart';
import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'internal/platform.dart';

/// One step of a [DmstStepper].
@immutable
class DmstStep {
  /// Creates a step.
  const DmstStep(this.label, {this.error = false});

  /// Step name ("Family details").
  final String label;

  /// Marks the step as needing attention.
  final bool error;
}

/// Wizard progress: numbered steps that are complete, current, upcoming or
/// in error.
///
/// Steps before [current] are complete. On narrow widths the labels
/// collapse to "Step 2 of 5" plus the current step name.
class DmstStepper extends StatelessWidget {
  /// Creates a stepper.
  const DmstStepper({
    super.key,
    required this.steps,
    required this.current,
    this.onStepTap,
  });

  /// The steps, in order.
  final List<DmstStep> steps;

  /// Index of the current step (0-based); `steps.length` marks all
  /// complete.
  final int current;

  /// Called with the index of a tapped step; null makes steps inert.
  final ValueChanged<int>? onStepTap;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool compact =
            c.maxWidth.isFinite && c.maxWidth < steps.length * 96;

        Widget circle(int i) {
          final DmstStep s = steps[i];
          final bool done = i < current;
          final bool now = i == current;
          final Color fill = s.error
              ? t.danger
              : (done ? t.royal : (now ? t.surface : t.disabledFill));
          final Color border = s.error
              ? t.danger
              : (done || now ? t.royal : t.border);
          final Color fg = s.error || done
              ? DmstColors.onColor(fill)
              : (now ? t.royal : t.textSecondary);
          Widget dot = Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(color: border, width: now ? 2 : 1),
            ),
            child: s.error
                ? Icon(LucideIcons.circleAlert, size: 16, color: fg)
                : (done
                    ? Icon(LucideIcons.check, size: 16, color: fg)
                    : Text(
                        '${i + 1}',
                        style: DmstTypography.label.copyWith(
                          color: fg,
                          fontFeatures: DmstTypography.monoNum.fontFeatures,
                        ),
                      )),
          );
          if (onStepTap != null) {
            dot = InkWell(
              onTap: () => onStepTap!(i),
              customBorder: const CircleBorder(),
              child: Padding(
                padding: EdgeInsets.all(dmstTouchPlatform ? 10 : 4),
                child: dot,
              ),
            );
          }
          final String state = s.error
              ? 'needs attention'
              : (done ? 'completed' : (now ? 'current step' : 'not started'));
          return Semantics(
            button: onStepTap != null,
            label: 'Step ${i + 1} of ${steps.length}, ${s.label}, $state',
            excludeSemantics: true,
            child: dot,
          );
        }

        Widget line(int leftIndex) => Expanded(
              child: Container(
                height: 2,
                color: leftIndex < current ? t.royal : t.border,
              ),
            );

        if (compact) {
          final int shown = current.clamp(0, steps.length - 1);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  for (int i = 0; i < steps.length; i++) ...<Widget>[
                    if (i > 0) line(i - 1),
                    circle(i),
                  ],
                ],
              ),
              const SizedBox(height: DmstSpacing.xs),
              Text(
                'Step ${shown + 1} of ${steps.length}',
                style:
                    DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
              Text(
                steps[shown].label,
                style: DmstTypography.title3.copyWith(color: t.textPrimary),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < steps.length; i++)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (i == 0) const Spacer() else line(i - 1),
                        circle(i),
                        if (i == steps.length - 1)
                          const Spacer()
                        else
                          line(i),
                      ],
                    ),
                    const SizedBox(height: DmstSpacing.xs),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ExcludeSemantics(
                        child: Text(
                          steps[i].label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DmstTypography.caption.copyWith(
                            fontWeight: i == current
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: steps[i].error
                                ? t.onSoft(t.danger)
                                : (i <= current
                                    ? t.textPrimary
                                    : t.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
