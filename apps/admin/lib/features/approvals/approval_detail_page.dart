import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'approval_models.dart';
import 'approval_repository.dart';
import 'review_actions.dart';
import 'review_dialogs.dart';
import 'review_sections.dart';

/// Review registration — `/approvals/:id`. The officer's workspace: what was
/// submitted in the main column; status, workflow and the actions the API
/// offers in the side column.
class ApprovalDetailPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const ApprovalDetailPage({super.key, required this.id});

  /// Route value `id`.
  final String id;

  @override
  ConsumerState<ApprovalDetailPage> createState() => _ApprovalDetailPageState();
}

/// What the last action did, and where to go next.
class _Outcome {
  const _Outcome({required this.message, required this.queue, this.nextId});

  final String message;
  final ApprovalQueue queue;
  final String? nextId;
}

class _ApprovalDetailPageState extends ConsumerState<ApprovalDetailPage> {
  String? _busy;
  _Outcome? _outcome;

  @override
  void didUpdateWidget(ApprovalDetailPage old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _busy = null;
      _outcome = null;
    }
  }

  ApprovalRepository get _repo => ref.read(approvalRepositoryProvider);

  /// Runs one action: shows the record the server returns, names the action
  /// in a toast, refreshes the bell and the queue counts, and — when the
  /// registration left its queue — looks up the next one.
  Future<void> _run(
    ReviewRecord before,
    String action,
    String done,
    Future<ReviewRecord> Function() call,
  ) async {
    if (_busy != null) return;
    final String id = widget.id;
    setState(() => _busy = action);
    try {
      final ReviewRecord after = await call();
      if (!mounted || id != widget.id) return;
      _applied(before, after, done);
    } on ApiException catch (e) {
      if (!mounted) return;
      showApiError(context, e);
      // Someone else may have acted meanwhile: show the current state.
      if (e.isConflict || e.isNotFound) {
        ref.invalidate(reviewRecordProvider(id));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _applied(
    ReviewRecord before,
    ReviewRecord after,
    String done,
  ) async {
    final String id = widget.id;
    ref.read(reviewRecordProvider(id).notifier).show(after);
    ref.invalidate(alertsProvider);
    ref.invalidate(approvalCountsProvider);
    showAdminMessage(context, done);
    final ApprovalQueue from = before.queue;
    if (from == after.queue || !from.isOpen) return;
    String? next;
    try {
      next = await _repo.nextInQueue(from, id);
    } on ApiException {
      next = null;
    }
    if (!mounted || id != widget.id) return;
    setState(
      () => _outcome = _Outcome(message: done, queue: from, nextId: next),
    );
  }

  Future<void> _verify(ReviewRecord r) async {
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Verify registration ${r.named}?',
      message:
          'This records that you checked the details. The registration then '
          'waits for the final decision.',
      confirmLabel: 'Verify registration',
      allowReason: true,
      reasonLabel: 'Note (optional)',
      reasonHint: 'What you checked',
      reasonMaxLength: 1000,
    );
    if (!c.confirmed) return;
    await _run(
      r,
      'verify',
      'Registration verified',
      () => _repo.verify(r.id, note: c.reason),
    );
  }

  Future<void> _approve(ReviewRecord r) async {
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Approve registration ${r.named}?',
      message:
          'The member becomes active, onboarding starts and '
          '${r.submittedByName ?? 'the submitter'} is told. '
          'An approval cannot be undone.',
      confirmLabel: 'Approve registration',
      allowReason: true,
      reasonLabel: 'Note (optional)',
      reasonMaxLength: 1000,
    );
    if (!c.confirmed) return;
    await _run(
      r,
      'approve',
      'Registration approved',
      () => _repo.approve(r.id, note: c.reason),
    );
  }

  Future<void> _reject(ReviewRecord r) async {
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Reject registration ${r.named}?',
      message:
          'The family is told the reason. A rejection cannot be undone; the '
          'applicant would have to register again.',
      confirmLabel: 'Reject registration',
      destructive: true,
      requireReason: true,
      reasonLabel: 'Reason for rejection',
      reasonHint: 'At least 10 characters',
      reasonMinLength: 10,
      reasonMaxLength: 1000,
    );
    if (!c.confirmed) return;
    await _run(
      r,
      'reject',
      'Registration rejected',
      () => _repo.reject(r.id, c.reason!),
    );
  }

  Future<void> _requestCorrection(ReviewRecord r) async {
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Request correction of registration ${r.named}?',
      message:
          'The registration goes back to the family, who see what you write '
          'here, correct it in the app and resubmit.',
      confirmLabel: 'Request correction',
      requireReason: true,
      reasonLabel: 'What needs correcting',
      reasonHint: 'Name the details to correct, at least 10 characters',
      reasonMinLength: 10,
      reasonMaxLength: 1000,
    );
    if (!c.confirmed) return;
    await _run(
      r,
      'correction',
      'Correction requested',
      () => _repo.requestCorrection(r.id, c.reason!),
    );
  }

  Future<void> _addNote(ReviewRecord r) async {
    final DmstConfirmResult c = await confirmDmst(
      context,
      title: 'Add note to registration ${r.regNo}',
      message: 'Notes are seen by officers only, never by the family.',
      confirmLabel: 'Add note',
      requireReason: true,
      reasonLabel: 'Note',
      reasonMaxLength: 2000,
    );
    if (!c.confirmed) return;
    await _run(r, 'note', 'Note added', () => _repo.addNote(r.id, c.reason!));
  }

  Future<void> _identity(ReviewRecord r) async {
    final IdentityOutcome? o = await showIdentityDialog(context, r);
    if (o == null) return;
    await _run(
      r,
      'identity',
      'Identity verification recorded',
      () => _repo.setIdentity(r.id, o.status, o.note),
    );
  }

  Future<void> _verifyMobile(ReviewRecord r) async {
    final ReviewRecord? after = await showVerifyMobileDialog(
      context,
      repository: _repo,
      record: r,
    );
    if (after == null || !mounted) return;
    await _applied(r, after, 'Mobile number verified');
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReviewRecord> value = ref.watch(
      reviewRecordProvider(widget.id),
    );
    final ReviewRecord? r = value.valueOrNull;
    return AdminPage(
      title: r == null ? 'Review registration' : 'Review ${r.regNo}',
      titleTrailing: r == null ? null : DmstStatusChip(r.status),
      subtitle: r == null
          ? null
          : '${r.member.fullName}, submitted on '
                '${DmstFormat.dateTime(r.submittedAt)}',
      maxWidth: 1280,
      child: AsyncValueView<ReviewRecord>(
        value: value,
        what: 'this registration',
        onRetry: () => ref.invalidate(reviewRecordProvider(widget.id)),
        data: _content,
      ),
    );
  }

  Widget _content(ReviewRecord r) {
    final AdminUser? admin = ref.watch(currentAdminProvider);
    final ReviewActions actions = ReviewActions(
      r,
      (String p) => admin?.can(p) ?? false,
    );
    final _Outcome? outcome = _outcome;

    final List<Widget> notices = <Widget>[
      if (outcome != null)
        DmstBanner(
          tone: DmstTone.success,
          title: outcome.message,
          message: outcome.nextId == null
              ? 'Nothing else is waiting in "${outcome.queue.label}".'
              : 'The next registration in "${outcome.queue.label}" is ready.',
          actionLabel: outcome.nextId == null
              ? 'Back to approvals'
              : 'Next in queue',
          onAction: () => context.go(
            outcome.nextId == null
                ? '/approvals?queue=${outcome.queue.key}'
                : '/approvals/${outcome.nextId}',
          ),
          onDismiss: () => setState(() => _outcome = null),
        ),
      if (r.status == 'CORRECTION_REQUESTED' && r.correctionReason != null)
        DmstBanner(
          tone: DmstTone.warning,
          title: 'Sent back for correction',
          message: r.correctionReason!,
        ),
      if (r.status == 'REJECTED' && r.rejectionReason != null)
        DmstBanner(
          tone: DmstTone.danger,
          title: 'Rejected',
          message: r.rejectionReason!,
        ),
      if (r.warnings.isNotEmpty)
        ReviewWarningsPanel(
          warnings: r.warnings,
          canOpenMembers: admin?.can(Perms.registrationsView) ?? false,
        ),
    ];

    final Widget main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ApplicantPanel(record: r),
        const SizedBox(height: 16),
        FamilyPanel(record: r),
        const SizedBox(height: 16),
        NotesPanel(
          notes: r.notes,
          onAdd: actions.note.enabled && _busy == null
              ? () => _addNote(r)
              : null,
        ),
        const SizedBox(height: 16),
        HistoryPanel(history: r.history),
      ],
    );

    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _DecisionPanel(
          record: r,
          actions: actions,
          busy: _busy,
          onVerify: () => _verify(r),
          onApprove: () => _approve(r),
          onReject: () => _reject(r),
          onRequestCorrection: () => _requestCorrection(r),
          onVerifyMobile: () => _verifyMobile(r),
          onIdentity: () => _identity(r),
          onEdit: (admin?.can(Perms.registrationsEdit) ?? false) && !r.isFinal
              ? () => context.go('/registrations/${r.id}/edit')
              : null,
        ),
        const SizedBox(height: 16),
        AdminPanel(
          title: 'Workflow',
          child: WorkflowSteps(record: r),
        ),
        const SizedBox(height: 16),
        _FactsPanel(record: r),
      ],
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool stacked = c.maxWidth < 880;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final Widget n in notices) ...<Widget>[
              n,
              const SizedBox(height: 16),
            ],
            if (stacked) ...<Widget>[
              side,
              const SizedBox(height: 16),
              main,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 5, child: main),
                  const SizedBox(width: 20),
                  Expanded(flex: 3, child: side),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Status and the actions the API offers for it. Each button is shown only
/// with its own permission and only in a status that allows the action; a
/// shown button that cannot be used says why.
class _DecisionPanel extends StatelessWidget {
  const _DecisionPanel({
    required this.record,
    required this.actions,
    required this.busy,
    required this.onVerify,
    required this.onApprove,
    required this.onReject,
    required this.onRequestCorrection,
    required this.onVerifyMobile,
    required this.onIdentity,
    required this.onEdit,
  });

  final ReviewRecord record;
  final ReviewActions actions;
  final String? busy;
  final VoidCallback onVerify;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onRequestCorrection;
  final VoidCallback onVerifyMobile;
  final VoidCallback onIdentity;
  final VoidCallback? onEdit;

  String get _next {
    final ReviewRecord r = record;
    switch (r.status) {
      case 'APPROVED':
        return 'Approved on ${DmstFormat.dateTime(r.decidedAt)}. '
            'No review action remains.';
      case 'REJECTED':
        return 'Rejected on ${DmstFormat.dateTime(r.decidedAt)}. '
            'No review action remains.';
      case 'CORRECTION_REQUESTED':
        return 'Waiting for the family to correct and resubmit. '
            'It can still be rejected.';
    }
    if (r.requireContactVerification && !r.member.contactVerified) {
      return 'Next: verify the mobile number. It is required before '
          'verification and approval.';
    }
    if (r.identityVerificationEnabled && !r.member.identityVerified) {
      return 'Next: record the identity verification. It is required '
          'before approval.';
    }
    return r.status == 'VERIFIED'
        ? 'Verified. Next: approve or reject.'
        : 'Next: check the details, then verify or decide. Verification '
              'before approval is optional.';
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool idle = busy == null;

    // One primary button: the next step in the workflow that is available.
    final String? primary = actions.verify.enabled
        ? 'verify'
        : actions.approve.enabled
        ? 'approve'
        : actions.verifyMobile.enabled && !actions.approve.enabled
        ? 'mobile'
        : null;

    Widget button(
      String key,
      String label,
      ActionGate gate,
      VoidCallback onPressed, {
      DmstButtonVariant variant = DmstButtonVariant.secondary,
    }) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DmstButton(
            label: label,
            variant: primary == key ? DmstButtonVariant.primary : variant,
            size: DmstButtonSize.md,
            fullWidth: true,
            loading: busy == key,
            onPressed: gate.enabled && idle ? onPressed : null,
          ),
          if (gate.blockedReason != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                gate.blockedReason!,
                style: DmstTypography.caption.copyWith(color: t.textSecondary),
              ),
            ),
        ],
      ),
    );

    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              DmstStatusChip(record.status),
              if (!record.isFinal)
                Text(
                  'Waiting ${waitingFor(record.submittedAt)}',
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _next,
            style: DmstTypography.body.copyWith(color: t.textPrimary),
          ),
          if (actions.nothingOffered && !record.isFinal)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Your role can view this registration but not act on it.',
                style: DmstTypography.body.copyWith(color: t.textSecondary),
              ),
            ),
          const SizedBox(height: 6),
          if (actions.verifyMobile.visible)
            button(
              'mobile',
              'Verify mobile number',
              actions.verifyMobile,
              onVerifyMobile,
            ),
          if (actions.identity.visible)
            button(
              'identity',
              'Record identity verification',
              actions.identity,
              onIdentity,
            ),
          if (actions.verify.visible)
            button('verify', 'Verify registration', actions.verify, onVerify),
          if (actions.approve.visible)
            button(
              'approve',
              'Approve registration',
              actions.approve,
              onApprove,
            ),
          if (actions.requestCorrection.visible)
            button(
              'correction',
              'Request correction',
              actions.requestCorrection,
              onRequestCorrection,
            ),
          if (actions.reject.visible)
            button(
              'reject',
              'Reject registration',
              actions.reject,
              onReject,
              variant: DmstButtonVariant.dangerOutline,
            ),
          if (onEdit != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: DmstButton.text(
                label: 'Edit registration',
                icon: LucideIcons.pencil,
                size: DmstButtonSize.md,
                onPressed: idle ? onEdit : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _FactsPanel extends StatelessWidget {
  const _FactsPanel({required this.record});

  final ReviewRecord record;

  @override
  Widget build(BuildContext context) {
    final ReviewRecord r = record;
    return AdminPanel(
      title: 'Registration',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminDetailRow.widget(
            'Registration ID',
            child: Align(
              alignment: Alignment.centerLeft,
              child: DmstIdBadge(id: r.regNo, label: 'Registration ID'),
            ),
          ),
          AdminDetailRow('Type', enumLabel(r.type)),
          AdminDetailRow(
            'Submitted by',
            r.submittedByKind == 'ADMIN'
                ? '${r.submittedByName ?? 'An officer'} (officer)'
                : <String>[
                    r.submittedByName ?? 'Member account',
                    if (r.submittedByMobile != null)
                      DmstMask.mobileDisplay(r.submittedByMobile),
                  ].join(', '),
          ),
          AdminDetailRow('Submitted', DmstFormat.dateTime(r.submittedAt)),
          AdminDetailRow('Last change', DmstFormat.dateTime(r.updatedAt)),
          if (r.decidedAt != null)
            AdminDetailRow('Decided', DmstFormat.dateTime(r.decidedAt)),
        ],
      ),
    );
  }
}
