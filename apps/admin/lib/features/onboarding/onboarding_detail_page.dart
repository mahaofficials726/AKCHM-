import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'onboarding_models.dart';
import 'onboarding_repository.dart';

/// Member onboarding — `/onboardings/:memberId`. The checklist in the main
/// column; the member, their sign-ins and the family in the side column.
class OnboardingDetailPage extends ConsumerStatefulWidget {
  /// Creates the page for the member [memberId].
  const OnboardingDetailPage({super.key, required this.memberId});

  /// Route value `memberId` (the member record id, not the Member ID code).
  final String memberId;

  @override
  ConsumerState<OnboardingDetailPage> createState() =>
      _OnboardingDetailPageState();
}

class _OnboardingDetailPageState extends ConsumerState<OnboardingDetailPage> {
  /// The record returned by the latest action; newer than the provider's.
  OnboardingDetail? _latest;

  /// What is being saved: a checklist key, `welcome` or `account`.
  String? _busy;

  @override
  void didUpdateWidget(OnboardingDetailPage old) {
    super.didUpdateWidget(old);
    if (old.memberId != widget.memberId) {
      _latest = null;
      _busy = null;
    }
  }

  OnboardingRepository get _repo => ref.read(onboardingRepositoryProvider);

  void _reload() {
    setState(() => _latest = null);
    ref.invalidate(onboardingDetailProvider(widget.memberId));
  }

  /// Runs one action, shows its toast and keeps the returned record.
  Future<void> _run(
    String busyKey,
    Future<OnboardingDetail> Function() action,
    String Function(OnboardingDetail result) toast,
  ) async {
    if (_busy != null) return;
    final String memberId = widget.memberId;
    setState(() => _busy = busyKey);
    try {
      final OnboardingDetail result = await action();
      ref.invalidate(alertsProvider);
      if (!mounted || memberId != widget.memberId) return;
      setState(() => _latest = result);
      showAdminMessage(context, toast(result));
    } on ApiException catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _setItem(
    OnboardingDetail d,
    OnboardingItem item,
    String status,
  ) async {
    String? note;
    if (status == 'FAILED' || status == 'SKIPPED') {
      final bool failed = status == 'FAILED';
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: failed
            ? 'Mark "${item.label}" as failed for ${d.fullName}?'
            : 'Skip "${item.label}" for ${d.fullName}?',
        message: failed
            ? 'The onboarding of ${d.memberCode} shows as failed until this '
                  'step is done or skipped.'
            : 'A skipped step counts as finished. Use it when the step does '
                  'not apply to this member.',
        confirmLabel: failed ? 'Mark as failed' : 'Skip step',
        destructive: failed,
        requireReason: true,
        reasonLabel: 'Note',
        reasonHint: failed
            ? 'What went wrong and what happens next'
            : 'Why this step is not needed',
        reasonMinLength: 3,
        reasonMaxLength: 500,
      );
      if (!r.confirmed) return;
      note = r.reason;
    }
    await _run(
      item.key,
      () => _repo.setItem(d.memberId, item.key, status: status, note: note),
      (_) => switch (status) {
        'DONE' => '"${item.label}" marked as done',
        'FAILED' => '"${item.label}" marked as failed',
        'SKIPPED' => '"${item.label}" skipped',
        _ => '"${item.label}" reset to pending',
      },
    );
  }

  Future<void> _sendWelcome(OnboardingDetail d) async {
    final bool again = d.welcomeSent;
    if (again) {
      final DmstConfirmResult r = await confirmDmst(
        context,
        title: 'Resend the welcome message to ${d.fullName}?',
        message:
            'The message with Member ID ${d.memberCode} goes again to the '
            'member\'s sign-in and every family sign-in.',
        confirmLabel: 'Resend welcome message',
      );
      if (!r.confirmed) return;
    }
    await _run(
      'welcome',
      () => _repo.sendWelcome(d.memberId),
      (_) => again ? 'Welcome message resent' : 'Welcome message sent',
    );
  }

  Future<void> _createAccess(OnboardingDetail d) async {
    final DmstConfirmResult r = await confirmDmst(
      context,
      title: 'Create app access for ${d.fullName}?',
      message:
          'A sign-in is created on the member\'s mobile number '
          '${DmstMask.mobileDisplay(d.mobile)}. If a sign-in already uses that '
          'number it is linked to this family instead. The member sets a '
          'password with "Forgot password" in the app.',
      confirmLabel: 'Create app access',
    );
    if (!r.confirmed) return;
    await _run(
      'account',
      () => _repo.createAccess(d.memberId),
      (OnboardingDetail result) => result.message ?? 'App access created',
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<OnboardingDetail?> loaded = ref.watch(
      onboardingDetailProvider(widget.memberId),
    );
    final OnboardingDetail? latest = _latest;
    final AsyncValue<OnboardingDetail?> value = latest == null
        ? loaded
        : AsyncValue<OnboardingDetail?>.data(latest);
    final OnboardingDetail? d = value.valueOrNull;
    final bool manage = can(ref, Perms.onboardingManage);

    return AdminPage(
      title: d == null ? 'Member onboarding' : d.fullName,
      subtitle: d == null
          ? null
          : '${d.settled} of ${d.items.length} onboarding steps finished.',
      titleTrailing: d == null ? null : DmstStatusChip(d.status),
      maxWidth: 1200,
      child: AsyncValueView<OnboardingDetail?>(
        value: value,
        what: 'this onboarding',
        loadingLabel: 'Loading onboarding',
        onRetry: _reload,
        data: (OnboardingDetail? d) {
          if (d == null) {
            return AdminEmptyView(
              icon: LucideIcons.fileSearch,
              title: 'This member does not exist',
              message:
                  'The link may be incomplete. Open the member again from the '
                  'onboarding list.',
              action: DmstButton.secondary(
                label: 'Go to onboardings',
                size: DmstButtonSize.md,
                onPressed: () => context.go('/onboardings'),
              ),
            );
          }
          final Widget main = _Checklist(
            detail: d,
            manage: manage,
            busy: _busy,
            onSet: (OnboardingItem item, String status) =>
                _setItem(d, item, status),
          );
          final Widget side = _Side(
            detail: d,
            manage: manage,
            busy: _busy,
            onWelcome: () => _sendWelcome(d),
            onCreateAccess: () => _createAccess(d),
          );
          return LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) =>
                c.maxWidth < 860
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      main,
                      const SizedBox(height: DmstSpacing.md),
                      side,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 5, child: main),
                      const SizedBox(width: DmstSpacing.lg),
                      Expanded(flex: 3, child: side),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

// ───── Checklist ─────

class _Checklist extends StatelessWidget {
  const _Checklist({
    required this.detail,
    required this.manage,
    required this.busy,
    required this.onSet,
  });

  final OnboardingDetail detail;
  final bool manage;
  final String? busy;
  final void Function(OnboardingItem item, String status) onSet;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool notApproved =
        detail.approvedAt == null && detail.status == 'NOT_STARTED';
    return AdminPanel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Onboarding checklist',
            style: DmstTypography.title2.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: DmstSpacing.xxs),
          Text(
            'Steps 1, 3, 4 and 5 complete on their own when the member does '
            'them. A step marked failed or skipped by an officer stays that '
            'way until it is changed here.',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
          if (!manage) ...<Widget>[
            const SizedBox(height: DmstSpacing.sm),
            const AdminInlineError(
              'You can view this onboarding but not change it. Updating '
              'steps, sending the welcome message and creating app access '
              'need the "Manage onboarding" permission.',
              info: true,
            ),
          ],
          if (notApproved) ...<Widget>[
            const SizedBox(height: DmstSpacing.sm),
            const AdminInlineError(
              'This member is not approved yet. Onboarding starts once the '
              'registration is approved.',
              info: true,
            ),
          ],
          const SizedBox(height: DmstSpacing.xs),
          for (int i = 0; i < detail.items.length; i++)
            _StepRow(
              number: i + 1,
              item: detail.items[i],
              last: i == detail.items.length - 1,
              manage: manage && !notApproved,
              saving: busy == detail.items[i].key,
              enabled: busy == null,
              onSet: (String status) => onSet(detail.items[i], status),
            ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.item,
    required this.last,
    required this.manage,
    required this.saving,
    required this.enabled,
    required this.onSet,
  });

  final int number;
  final OnboardingItem item;
  final bool last;
  final bool manage;
  final bool saving;
  final bool enabled;
  final ValueChanged<String> onSet;

  String get _hint {
    for (final (String k, String _, String hint) in onboardingSteps) {
      if (k == item.key) return hint;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final (Color fill, Color ink, IconData? icon) = switch (item.status) {
      'DONE' => (t.successSoft, t.success, LucideIcons.check),
      'FAILED' => (t.dangerSoft, t.danger, LucideIcons.x),
      'SKIPPED' => (t.neutralSoft, t.neutral, LucideIcons.minus),
      _ => (t.surface, t.textSecondary, null),
    };
    final String? when = item.status == 'DONE' && item.completedAt != null
        ? 'Completed on ${DmstFormat.dateTime(item.completedAt)}'
        : item.status != 'PENDING' && item.updatedAt != null
        ? 'Updated on ${DmstFormat.dateTime(item.updatedAt)}'
        : null;

    final Widget marker = Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: icon == null ? t.border : fill),
      ),
      child: icon == null
          ? Text('$number', style: DmstTypography.label.copyWith(color: ink))
          : Icon(icon, size: 16, color: ink),
    );

    return Semantics(
      container: true,
      label: 'Step $number, ${item.label}, ${enumLabel(item.status)}',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: DmstSpacing.md),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: t.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            marker,
            const SizedBox(width: DmstSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Wrap(
                    spacing: DmstSpacing.sm,
                    runSpacing: DmstSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '$number. ${item.label}',
                        style: DmstTypography.title3.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      DmstStatusChip(item.status),
                    ],
                  ),
                  const SizedBox(height: DmstSpacing.xxs),
                  Text(
                    _hint,
                    style: DmstTypography.body.copyWith(color: t.textSecondary),
                  ),
                  if (item.note != null) ...<Widget>[
                    const SizedBox(height: DmstSpacing.xs),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: DmstSpacing.sm,
                        vertical: DmstSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: t.isDark ? t.surfaceRaised : t.background,
                        borderRadius: DmstRadius.brSm,
                      ),
                      child: SelectableText(
                        'Note: ${item.note}',
                        style: DmstTypography.body.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                  ],
                  if (when != null) ...<Widget>[
                    const SizedBox(height: DmstSpacing.xs),
                    Text(
                      when,
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (manage) ...<Widget>[
              const SizedBox(width: DmstSpacing.xs),
              saving
                  ? const Padding(
                      padding: EdgeInsets.all(DmstSpacing.xs),
                      child: DmstSpinner(size: 20, semanticLabel: 'Saving'),
                    )
                  : DmstMenuButton<String>(
                      tooltip: 'Update step $number, ${item.label}',
                      enabled: enabled,
                      items: <DmstMenuItem<String>>[
                        if (item.status != 'DONE')
                          const DmstMenuItem<String>(
                            value: 'DONE',
                            label: 'Mark as done',
                            icon: LucideIcons.check,
                          ),
                        if (item.status != 'SKIPPED')
                          const DmstMenuItem<String>(
                            value: 'SKIPPED',
                            label: 'Skip step',
                            icon: LucideIcons.minus,
                          ),
                        if (item.status != 'PENDING')
                          const DmstMenuItem<String>(
                            value: 'PENDING',
                            label: 'Reset to pending',
                            icon: LucideIcons.rotateCcw,
                          ),
                        if (item.status != 'FAILED')
                          const DmstMenuItem<String>(
                            value: 'FAILED',
                            label: 'Mark as failed',
                            icon: LucideIcons.x,
                            destructive: true,
                            dividerBefore: true,
                          ),
                      ],
                      onSelected: onSet,
                    ),
            ],
          ],
        ),
      ),
    );
  }
}

// ───── Side column ─────

class _Side extends StatelessWidget {
  const _Side({
    required this.detail,
    required this.manage,
    required this.busy,
    required this.onWelcome,
    required this.onCreateAccess,
  });

  final OnboardingDetail detail;
  final bool manage;
  final String? busy;
  final VoidCallback onWelcome;
  final VoidCallback onCreateAccess;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final OnboardingDetail d = detail;
    final bool approved = !(d.approvedAt == null && d.status == 'NOT_STARTED');
    final String? noAccessReason = d.hasOwnAccount
        ? 'This member already has their own sign-in.'
        : d.mobile == null
        ? 'Add a mobile number to the member record first.'
        : null;
    final String? noWelcomeReason = d.accounts.isEmpty && d.mobile == null
        ? 'This member has no sign-in and no mobile number. Create app '
              'access first.'
        : null;
    final List<OnboardingFamilyMember> others = d.familyProgress
        .where((OnboardingFamilyMember m) => m.memberId != d.memberId)
        .toList();

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: DmstSpacing.xs),
      child: Text(
        text,
        style: DmstTypography.title3.copyWith(color: t.textPrimary),
      ),
    );
    Widget reason(String text) => Padding(
      padding: const EdgeInsets.only(top: DmstSpacing.xxs),
      child: Text(
        text,
        style: DmstTypography.caption.copyWith(color: t.textSecondary),
      ),
    );

    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (manage && approved) ...<Widget>[
            d.welcomeSent
                ? DmstButton.secondary(
                    label: 'Resend welcome message',
                    size: DmstButtonSize.md,
                    icon: LucideIcons.send,
                    fullWidth: true,
                    loading: busy == 'welcome',
                    onPressed: busy != null || noWelcomeReason != null
                        ? null
                        : onWelcome,
                  )
                : DmstButton(
                    label: 'Send welcome message',
                    size: DmstButtonSize.md,
                    icon: LucideIcons.send,
                    fullWidth: true,
                    loading: busy == 'welcome',
                    onPressed: busy != null || noWelcomeReason != null
                        ? null
                        : onWelcome,
                  ),
            if (noWelcomeReason != null) reason(noWelcomeReason),
            const SizedBox(height: DmstSpacing.xs),
            DmstButton.secondary(
              label: 'Create app access',
              size: DmstButtonSize.md,
              icon: LucideIcons.userPlus,
              fullWidth: true,
              loading: busy == 'account',
              onPressed: busy != null || noAccessReason != null
                  ? null
                  : onCreateAccess,
            ),
            if (noAccessReason != null) reason(noAccessReason),
            const SizedBox(height: DmstSpacing.md),
            Divider(height: 1, color: t.border),
            const SizedBox(height: DmstSpacing.md),
          ],
          heading('Member'),
          AdminDetailRow.widget(
            'Member ID',
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstIdBadge(id: d.memberCode, label: 'Member ID'),
            ),
          ),
          AdminDetailRow.widget(
            'Family ID',
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstIdBadge(id: d.familyCode, label: 'Family ID'),
            ),
          ),
          AdminDetailRow.widget(
            'Onboarding',
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstStatusChip(d.status),
            ),
          ),
          AdminDetailRow('Approved on', DmstFormat.dateTime(d.approvedAt)),
          AdminDetailRow('Mobile number', DmstMask.mobileDisplay(d.mobile)),
          if (d.email != null) AdminDetailRow('Email', d.email),
          AdminDetailRow('Location', d.location),
          const SizedBox(height: DmstSpacing.xs),
          Wrap(
            spacing: DmstSpacing.md,
            runSpacing: DmstSpacing.xs,
            children: <Widget>[
              DmstLink(
                'Open family onboarding',
                onTap: () =>
                    context.go('/onboardings/families/${d.familyCode}'),
              ),
              if (d.registrationId != null)
                Can(
                  Perms.registrationsView,
                  child: DmstLink(
                    'Open registration',
                    onTap: () =>
                        context.go('/registrations/${d.registrationId}'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: DmstSpacing.md),
          Divider(height: 1, color: t.border),
          const SizedBox(height: DmstSpacing.md),
          heading('App sign-ins'),
          if (d.accounts.isEmpty)
            Text(
              manage
                  ? 'Nobody can see this member in the app yet. Create app '
                        'access to give the member a sign-in.'
                  : 'Nobody can see this member in the app yet.',
              style: DmstTypography.body.copyWith(color: t.textSecondary),
            )
          else
            for (final OnboardingAccount a in d.accounts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      a.name,
                      style: DmstTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    Text(
                      a.accessLabel,
                      style: DmstTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    SelectableText(
                      DmstMask.mobileDisplay(a.mobile),
                      style: DmstTypography.body.copyWith(color: t.textPrimary),
                    ),
                    Text(
                      a.lastLoginAt == null
                          ? 'Has not signed in yet'
                          : 'Last signed in on '
                                '${DmstFormat.dateTime(a.lastLoginAt)}',
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          if (others.isNotEmpty) ...<Widget>[
            const SizedBox(height: DmstSpacing.md),
            Divider(height: 1, color: t.border),
            const SizedBox(height: DmstSpacing.md),
            heading('Others in this family'),
            for (final OnboardingFamilyMember m in others)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: DmstSpacing.xxs),
                child: Wrap(
                  spacing: DmstSpacing.xs,
                  runSpacing: DmstSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    DmstLink(
                      m.isHead ? '${m.fullName} (head)' : m.fullName,
                      onTap: () => context.go('/onboardings/${m.memberId}'),
                    ),
                    DmstStatusChip(m.status),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
