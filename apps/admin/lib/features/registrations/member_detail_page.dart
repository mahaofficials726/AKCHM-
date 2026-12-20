import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_widgets.dart';

/// Member details — `/members/:code`.
class MemberDetailPage extends ConsumerWidget {
  /// Creates the page for the member [code].
  const MemberDetailPage({super.key, required this.code});

  /// Member ID.
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<MemberDto> value = ref.watch(memberDetailProvider(code));
    final MemberDto? m = value.valueOrNull;
    return AdminPage(
      title: m == null ? 'Member details' : m.fullName,
      titleTrailing: m == null
          ? null
          : DmstIdBadge(id: m.memberCode, label: 'Member ID'),
      maxWidth: 1240,
      actions: <Widget>[
        if (m?.registrationId != null)
          DmstButton(
            label: 'Open registration',
            size: DmstButtonSize.md,
            onPressed: () => context.go('/registrations/${m!.registrationId}'),
          ),
      ],
      child: RegRecordView<MemberDto>(
        value: value,
        what: 'this member',
        onRetry: () => ref.invalidate(memberDetailProvider(code)),
        missingTitle: 'This member does not exist',
        backLabel: 'Go to families',
        backPath: '/families',
        data: (MemberDto m) => _Body(member: m),
      ),
    );
  }
}

String _lifecycleText(MemberDto m) => switch (m.lifecycle) {
  'ACTIVE' => 'Approved member of the family.',
  'PENDING' => 'The registration has not been decided yet.',
  'REJECTED' => 'The registration was rejected. Not counted in the family.',
  'INACTIVE' => 'No longer an active member.',
  _ => 'Membership: ${enumLabel(m.lifecycle)}.',
};

class _Body extends ConsumerWidget {
  const _Body({required this.member});

  final MemberDto member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final MemberDto m = member;
    final bool viewContact = can(ref, Perms.registrationsViewContact);
    final bool canOnboarding = can(ref, Perms.onboardingView);

    final Widget status = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstStatusChip(
            m.lifecycle ?? 'PENDING',
            label: m.lifecycle == 'PENDING' ? 'Awaiting decision' : null,
          ),
          const SizedBox(height: DmstSpacing.xs),
          Text(
            _lifecycleText(m),
            style: DmstTypography.body.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: DmstSpacing.md),
          DmstDescriptionList(
            columns: 1,
            items: <DmstKeyValue>[
              DmstKeyValue(
                label: 'Member ID',
                child: DmstIdBadge(id: m.memberCode, label: 'Member ID'),
              ),
              if (m.familyCode != null)
                DmstKeyValue(
                  label: 'Family ID',
                  child: DmstIdBadge(id: m.familyCode!, label: 'Family ID'),
                ),
              DmstKeyValue(
                label: 'Place in family',
                value: m.isHead
                    ? 'Head of family'
                    : (m.text('relationship') ?? 'Member'),
              ),
            ],
          ),
          if (m.familyCode != null) ...<Widget>[
            const SizedBox(height: DmstSpacing.xs),
            DmstLink(
              'Open family',
              onTap: () =>
                  context.go('/families/${Uri.encodeComponent(m.familyCode!)}'),
            ),
          ],
        ],
      ),
    );

    final Widget checks = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const RegSectionTitle('Checks'),
          if (m.registrationStatus != null)
            AdminDetailRow.widget(
              'Registration',
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstStatusChip(m.registrationStatus!),
              ),
            ),
          AdminDetailRow.widget(
            'Mobile number',
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstStatusChip(m.contactVerification ?? 'UNVERIFIED'),
            ),
          ),
          if (m.identityVerification != null &&
              m.identityVerification != 'NOT_REQUIRED')
            AdminDetailRow.widget(
              'Identity',
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstStatusChip(m.identityVerification!),
              ),
            ),
          if (m.lifecycle == 'ACTIVE') ...<Widget>[
            AdminDetailRow.widget(
              'Onboarding',
              child: Align(
                alignment: Alignment.centerLeft,
                child: DmstStatusChip(m.onboardingStatus ?? 'NOT_STARTED'),
              ),
            ),
            if (canOnboarding)
              Padding(
                padding: const EdgeInsets.only(top: DmstSpacing.xs),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DmstLink(
                    'Open onboarding',
                    onTap: () => context.go('/onboardings/${m.id}'),
                  ),
                ),
              ),
          ],
          AdminDetailRow(
            'Member app account',
            m.isAccountHolder ? 'Holds the family account' : 'No own account',
          ),
          AdminDetailRow('Recorded', DmstFormat.dateTime(m.createdAt)),
        ],
      ),
    );

    return RegTwoColumn(
      main: <Widget>[
        MemberDetailsPanel(member: m, canViewContact: viewContact),
      ],
      side: <Widget>[status, checks],
    );
  }
}
