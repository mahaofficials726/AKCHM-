import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_widgets.dart';

/// Family details — `/families/:code`.
class FamilyDetailPage extends ConsumerWidget {
  /// Creates the page for the family [code].
  const FamilyDetailPage({super.key, required this.code});

  /// Family ID.
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<FamilyDetail> value = ref.watch(
      familyDetailProvider(code),
    );
    final FamilyDetail? f = value.valueOrNull;
    final String? headName = f?.head?.fullName;
    return AdminPage(
      title: headName == null ? 'Family details' : 'Family of $headName',
      titleTrailing: f == null
          ? null
          : DmstIdBadge(id: f.familyCode, label: 'Family ID'),
      maxWidth: 1240,
      actions: <Widget>[
        if (f != null && can(ref, Perms.registrationsCreate))
          DmstButton(
            label: 'Add member',
            icon: LucideIcons.userPlus,
            size: DmstButtonSize.md,
            onPressed: () => context.go(
              '/registrations/new?family=${Uri.encodeQueryComponent(f.familyCode)}',
            ),
          ),
      ],
      child: RegRecordView<FamilyDetail>(
        value: value,
        what: 'this family',
        onRetry: () => ref.invalidate(familyDetailProvider(code)),
        missingTitle: 'This family does not exist',
        backLabel: 'Go to families',
        backPath: '/families',
        data: (FamilyDetail f) => _Body(family: f),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.family});

  final FamilyDetail family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final FamilyDetail f = family;
    final MemberDto? head = f.head;
    final bool canOnboarding = can(ref, Perms.onboardingView);
    final int approved = f.countWithStatus('APPROVED');
    final int waiting =
        f.countWithStatus('SUBMITTED') + f.countWithStatus('VERIFIED');
    final int correction = f.countWithStatus('CORRECTION_REQUESTED');
    final int rejected = f.countWithStatus('REJECTED');

    final Widget members = AdminPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              f.members.length == 1
                  ? '1 member'
                  : '${f.members.length} members',
              style: DmstTypography.title2.copyWith(color: t.textPrimary),
            ),
          ),
          if (f.members.isEmpty)
            const AdminEmptyView(
              title: 'No members recorded',
              message: 'Members appear here once they are registered.',
            )
          else
            SizedBox(
              height: 49.0 + 60.0 * f.members.length,
              child: DmstDataTable<MemberDto>(
                bordered: false,
                rowHeight: 60,
                rows: f.members,
                rowId: (MemberDto m) => m.memberCode,
                onRowTap: (MemberDto m) =>
                    context.go('/members/${Uri.encodeComponent(m.memberCode)}'),
                columns: <DmstColumn<MemberDto>>[
                  DmstColumn<MemberDto>.text(
                    label: 'Sl No',
                    width: 72,
                    numeric: true,
                    text: (MemberDto m) => m.serialNo?.toString(),
                  ),
                  DmstColumn<MemberDto>(
                    label: 'Member',
                    flex: 3,
                    minWidth: 190,
                    cell: (BuildContext context, MemberDto m) => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        AdminCellText(m.fullName, strong: true),
                        AdminCellText(
                          m.isHead
                              ? 'Head of family'
                              : (m.text('relationship') ?? 'Member'),
                          muted: true,
                        ),
                      ],
                    ),
                  ),
                  DmstColumn<MemberDto>(
                    label: 'Member ID',
                    width: 230,
                    cell: (BuildContext context, MemberDto m) =>
                        DmstIdBadge(id: m.memberCode, label: 'Member ID'),
                  ),
                  DmstColumn<MemberDto>.text(
                    label: 'Age',
                    width: 80,
                    numeric: true,
                    text: (MemberDto m) => m.ageYears?.toString(),
                  ),
                  DmstColumn<MemberDto>.text(
                    label: 'Mobile number',
                    width: 160,
                    text: (MemberDto m) => m.mobile == null
                        ? null
                        : DmstMask.mobileDisplay(m.mobile),
                  ),
                  DmstColumn<MemberDto>(
                    label: 'Registration',
                    minWidth: 200,
                    flex: 2,
                    cell: (BuildContext context, MemberDto m) =>
                        m.registrationStatus == null
                        ? const AdminCellText(null)
                        : DmstStatusChip(m.registrationStatus!),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    final Widget summary = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const RegSectionTitle('Status'),
          AdminDetailRow('Approved members', DmstFormat.number(approved)),
          AdminDetailRow('Awaiting a decision', DmstFormat.number(waiting)),
          AdminDetailRow('Sent back for correction', '$correction'),
          AdminDetailRow('Rejected', DmstFormat.number(rejected)),
          AdminDetailRow('Registered', DmstFormat.dateTime(f.createdAt)),
          if (canOnboarding && approved > 0)
            Padding(
              padding: const EdgeInsets.only(top: DmstSpacing.xs),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstLink(
                  'Open family onboarding',
                  onTap: () => context.go(
                    '/onboardings/families/${Uri.encodeComponent(f.familyCode)}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final Widget headPanel = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const RegSectionTitle('Head of family'),
          if (head == null)
            Text(
              'No head of family is recorded.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          else ...<Widget>[
            AdminDetailRow.widget(
              'Name',
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstLink(
                  head.fullName,
                  onTap: () => context.go(
                    '/members/${Uri.encodeComponent(head.memberCode)}',
                  ),
                ),
              ),
            ),
            AdminDetailRow(
              'Mobile number',
              head.mobile == null ? null : DmstMask.mobileDisplay(head.mobile),
            ),
            AdminDetailRow('Email address', head.email),
          ],
        ],
      ),
    );

    final Widget accounts = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const RegSectionTitle('Member app accounts'),
          if (f.accounts.isEmpty)
            Text(
              'No member app account is linked to this family. An account '
              'is created during onboarding.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          else
            for (final FamilyAccount a in f.accounts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      a.name,
                      style: DmstTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    Text(
                      <String>[
                        if (a.role != null) enumLabel(a.role),
                        if (a.mobile != null) DmstMask.mobileDisplay(a.mobile),
                      ].join(', '),
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );

    return RegTwoColumn(
      main: <Widget>[
        members,
        AddressPanel(
          location: f.location,
          title: 'Present place (family address)',
        ),
      ],
      side: <Widget>[summary, headPanel, accounts],
    );
  }
}
