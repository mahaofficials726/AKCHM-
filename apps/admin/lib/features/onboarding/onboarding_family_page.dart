import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'onboarding_models.dart';
import 'onboarding_repository.dart';

/// Family onboarding — `/onboardings/families/:code`. Every approved member
/// of one family with the state of each checklist step.
class OnboardingFamilyPage extends ConsumerWidget {
  /// Creates the page for the family [code].
  const OnboardingFamilyPage({super.key, required this.code});

  /// Route value `code` (Family ID).
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<OnboardingFamily?> family = ref.watch(
      onboardingFamilyProvider(code),
    );
    final OnboardingFamily? f = family.valueOrNull;
    return AdminPage(
      title: 'Family onboarding',
      subtitle: f == null || f.members.isEmpty
          ? null
          : '${f.completed} of ${f.members.length} approved members have '
                'completed onboarding.',
      titleTrailing: DmstIdBadge(
        id: f?.familyCode ?? code.toUpperCase(),
        label: 'Family ID',
      ),
      actions: <Widget>[
        Can(
          Perms.registrationsView,
          child: DmstButton.secondary(
            label: 'Open family record',
            size: DmstButtonSize.md,
            onPressed: () =>
                context.go('/families/${f?.familyCode ?? code.toUpperCase()}'),
          ),
        ),
      ],
      child: AsyncValueView<OnboardingFamily?>(
        value: family,
        what: 'this family',
        loadingLabel: 'Loading family onboarding',
        onRetry: () => ref.invalidate(onboardingFamilyProvider(code)),
        data: (OnboardingFamily? f) {
          if (f == null) {
            return AdminEmptyView(
              icon: LucideIcons.fileSearch,
              title: 'No family has the ID ${code.toUpperCase()}',
              message:
                  'Check the Family ID, or find the member in the onboarding list.',
              action: DmstButton.secondary(
                label: 'Go to onboardings',
                size: DmstButtonSize.md,
                onPressed: () => context.go('/onboardings'),
              ),
            );
          }
          if (f.members.isEmpty) {
            return AdminPanel(
              child: AdminEmptyView(
                title: 'No approved members in this family yet',
                message:
                    'Onboarding starts when a member\'s registration is approved.',
                action: DmstButton.secondary(
                  label: 'Go to onboardings',
                  size: DmstButtonSize.md,
                  onPressed: () => context.go('/onboardings'),
                ),
              ),
            );
          }
          return _FamilyTable(family: f);
        },
      ),
    );
  }
}

class _FamilyTable extends StatelessWidget {
  const _FamilyTable({required this.family});

  final OnboardingFamily family;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final TextStyle head = DmstTypography.overline.copyWith(
      color: t.textSecondary,
    );
    const EdgeInsets pad = EdgeInsets.symmetric(
      horizontal: DmstSpacing.sm,
      vertical: DmstSpacing.sm,
    );

    Widget cell(Widget child) => Padding(
      padding: pad,
      child: Align(alignment: Alignment.centerLeft, child: child),
    );

    final Table table = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(2.4),
        1: FlexColumnWidth(1.2),
      },
      children: <TableRow>[
        TableRow(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          children: <Widget>[
            cell(Text('MEMBER', style: head)),
            cell(Text('ONBOARDING', style: head)),
            for (int i = 0; i < onboardingSteps.length; i++)
              cell(
                Text(
                  '${i + 1}. ${onboardingSteps[i].$2}'.toUpperCase(),
                  style: head,
                ),
              ),
          ],
        ),
        for (int r = 0; r < family.members.length; r++)
          TableRow(
            decoration: BoxDecoration(
              border: r == family.members.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: t.border)),
            ),
            children: <Widget>[
              cell(_MemberCell(member: family.members[r])),
              cell(DmstStatusChip(family.members[r].status)),
              for (final OnboardingItem item in family.members[r].items)
                cell(DmstStatusChip(item.status)),
            ],
          ),
      ],
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: DmstRadius.brLg,
        border: Border.all(color: t.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: DmstSpacing.xs),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) => c.maxWidth >= 1080
            ? table
            : Scrollbar(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: 1080, child: table),
                ),
              ),
      ),
    );
  }
}

class _MemberCell extends StatelessWidget {
  const _MemberCell({required this.member});

  final OnboardingFamilyMember member;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Tooltip(
          message: 'Open onboarding of ${member.fullName}',
          child: DmstLink(
            member.fullName,
            onTap: () => context.go('/onboardings/${member.memberId}'),
          ),
        ),
        const SizedBox(height: DmstSpacing.xxs),
        Text(
          member.memberCode,
          style: DmstTypography.id.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }
}
