import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_widgets.dart';

/// Registration details — `/registrations/:id`. Read-only: decisions are
/// taken on the approval review screen (`/approvals/:id`).
class RegistrationDetailPage extends ConsumerWidget {
  /// Creates the page for the registration [id].
  const RegistrationDetailPage({super.key, required this.id});

  /// Registration record id.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<RegistrationDetail> value = ref.watch(
      registrationDetailProvider(id),
    );
    final RegistrationDetail? r = value.valueOrNull;
    final bool open =
        r != null && (r.status == 'SUBMITTED' || r.status == 'VERIFIED');
    final bool canReview = can(ref, Perms.approvalsView);
    final bool canEdit =
        can(ref, Perms.registrationsEdit) &&
        r != null &&
        r.status != 'REJECTED';

    return AdminPage(
      title: r == null ? 'Registration details' : 'Registration ${r.regNo}',
      subtitle: r == null
          ? null
          : '${r.member.fullName}, submitted on '
                '${DmstFormat.dateTime(r.submittedAt)}',
      titleTrailing: r == null ? null : DmstStatusChip(r.status),
      maxWidth: 1240,
      actions: <Widget>[
        if (canEdit)
          DmstButton.secondary(
            label: 'Edit registration',
            icon: LucideIcons.pencil,
            size: DmstButtonSize.md,
            onPressed: () => context.go('/registrations/$id/edit'),
          ),
        if (r != null && canReview)
          open
              ? DmstButton(
                  label: 'Review registration',
                  icon: LucideIcons.badgeCheck,
                  size: DmstButtonSize.md,
                  onPressed: () => context.go('/approvals/$id'),
                )
              : DmstButton.secondary(
                  label: 'Open approval review',
                  size: DmstButtonSize.md,
                  onPressed: () => context.go('/approvals/$id'),
                ),
      ],
      child: RegRecordView<RegistrationDetail>(
        value: value,
        what: 'this registration',
        onRetry: () => ref.invalidate(registrationDetailProvider(id)),
        missingTitle: 'This registration does not exist',
        backLabel: 'Go to all registrations',
        backPath: '/registrations',
        data: (RegistrationDetail r) => _Body(registration: r),
      ),
    );
  }
}

/// What happens next for a registration, in one sentence.
String registrationNextAction(RegistrationDetail r) {
  final bool mobilePending =
      r.requireContactVerification &&
      r.member.contactVerification != 'VERIFIED';
  switch (r.status) {
    case 'SUBMITTED':
      return mobilePending
          ? 'The mobile number must be verified before this registration '
                'can be reviewed.'
          : 'Waiting for an officer to review the details.';
    case 'VERIFIED':
      return mobilePending
          ? 'Details are verified. The mobile number must be verified '
                'before approval.'
          : 'Details are verified. Waiting for the final decision.';
    case 'CORRECTION_REQUESTED':
      return 'Sent back to the member. They correct the details in the app '
          'and submit again.';
    case 'APPROVED':
      return r.member.onboardingStatus == 'COMPLETED'
          ? 'Approved and onboarded. Nothing more to do.'
          : 'Approved. Onboarding of the member is in progress.';
    case 'REJECTED':
      return 'Rejected. This record can no longer be changed.';
    default:
      return 'Status: ${enumLabel(r.status)}.';
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.registration});

  final RegistrationDetail registration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final RegistrationDetail r = registration;
    final MemberDto m = r.member;
    final bool viewContact = can(ref, Perms.registrationsViewContact);
    final bool canOnboarding = can(ref, Perms.onboardingView);
    // Only to name dropdown options in the history; the page works without.
    final RegistrationConfig? config = ref
        .watch(registrationConfigProvider)
        .valueOrNull;

    final List<Widget> main = <Widget>[
      if (r.status == 'CORRECTION_REQUESTED' && r.correctionReason != null)
        DmstBanner(
          tone: DmstTone.warning,
          title: 'Correction requested',
          message: r.correctionReason!,
        ),
      if (r.status == 'REJECTED' && r.rejectionReason != null)
        DmstBanner(
          tone: DmstTone.danger,
          title: 'Reason for rejection',
          message: r.rejectionReason!,
        ),
      for (final RegWarning w in r.warnings)
        DmstBanner(
          tone: DmstTone.warning,
          title: enumLabel(w.code),
          message: w.refs.isEmpty
              ? w.message
              : '${w.message} See ${w.refs.join(', ')}.',
          actionLabel: w.refs.isEmpty ? null : 'Open ${w.refs.first}',
          onAction: w.refs.isEmpty
              ? null
              : () =>
                    context.go('/members/${Uri.encodeComponent(w.refs.first)}'),
        ),
      MemberDetailsPanel(
        member: m,
        canViewContact: viewContact,
        title: 'Applicant',
      ),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RegSectionTitle(
              'Family',
              trailing: r.familyCode == null
                  ? null
                  : DmstButton.text(
                      label: 'Open family',
                      size: DmstButtonSize.sm,
                      onPressed: () => context.go(
                        '/families/${Uri.encodeComponent(r.familyCode!)}',
                      ),
                    ),
            ),
            if (r.familyMembers.isEmpty)
              Text(
                'No other members are recorded for this family.',
                style: DmstTypography.body.copyWith(color: t.textSecondary),
              )
            else
              for (final FamilyMemberSummary f in r.familyMembers)
                FamilyMemberLine(
                  name: f.fullName,
                  memberCode: f.memberCode,
                  isHead: f.isHead,
                  relationship: f.relationship,
                  status: f.registrationStatus,
                  registrationId: f.registrationId,
                  current: f.registrationId == r.id,
                ),
          ],
        ),
      ),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const RegSectionTitle('History'),
            HistoryTimeline(entries: r.history, config: config),
          ],
        ),
      ),
    ];

    final String submittedBy = switch (r.submittedByKind) {
      'ADMIN' => '${r.submittedByName ?? 'An officer'} (officer)',
      'MEMBER_ACCOUNT' =>
        '${r.submittedByName ?? 'Member'} (member app'
            '${r.submittedByMobile == null ? '' : ', ${DmstMask.mobileDisplay(r.submittedByMobile)}'})',
      _ => r.submittedByName ?? DmstFormat.empty,
    };

    final List<Widget> side = <Widget>[
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DmstStatusChip(r.status),
            const SizedBox(height: DmstSpacing.xs),
            Text(
              registrationNextAction(r),
              style: DmstTypography.body.copyWith(color: t.textPrimary),
            ),
            if (r.status == 'APPROVED' && canOnboarding) ...<Widget>[
              const SizedBox(height: DmstSpacing.xs),
              DmstLink(
                'Open onboarding',
                onTap: () => context.go('/onboardings/${m.id}'),
              ),
            ],
            const SizedBox(height: DmstSpacing.md),
            DmstDescriptionList(
              columns: 1,
              items: <DmstKeyValue>[
                DmstKeyValue(
                  label: 'Registration ID',
                  child: DmstIdBadge(id: r.regNo, label: 'Registration ID'),
                ),
                DmstKeyValue(
                  label: 'Member ID',
                  child: DmstIdBadge(id: m.memberCode, label: 'Member ID'),
                ),
                if (r.familyCode != null)
                  DmstKeyValue(
                    label: 'Family ID',
                    child: DmstIdBadge(id: r.familyCode!, label: 'Family ID'),
                  ),
              ],
            ),
          ],
        ),
      ),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const RegSectionTitle('Checks'),
            AdminDetailRow.widget(
              'Mobile number',
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstStatusChip(m.contactVerification ?? 'UNVERIFIED'),
              ),
            ),
            if (r.identityVerificationEnabled ||
                (m.identityVerification != null &&
                    m.identityVerification != 'NOT_REQUIRED'))
              AdminDetailRow.widget(
                'Identity',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DmstStatusChip(m.identityVerification ?? 'PENDING'),
                ),
              ),
            if (r.status == 'APPROVED')
              AdminDetailRow.widget(
                'Onboarding',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DmstStatusChip(m.onboardingStatus ?? 'NOT_STARTED'),
                ),
              ),
            if (!r.canDecide &&
                (r.status == 'SUBMITTED' || r.status == 'VERIFIED'))
              Padding(
                padding: const EdgeInsets.only(top: DmstSpacing.xs),
                child: Text(
                  'You entered this registration, so another officer must '
                  'verify and decide it.',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const RegSectionTitle('Record'),
            AdminDetailRow('Type', enumLabel(r.type)),
            AdminDetailRow('Submitted by', submittedBy),
            AdminDetailRow('Submitted', DmstFormat.dateTime(r.submittedAt)),
            AdminDetailRow('Last updated', DmstFormat.dateTime(r.updatedAt)),
            if (r.decidedAt != null)
              AdminDetailRow(
                r.status == 'REJECTED' ? 'Rejected' : 'Approved',
                DmstFormat.dateTime(r.decidedAt),
              ),
          ],
        ),
      ),
    ];

    return RegTwoColumn(main: main, side: side);
  }
}
