import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'dashboard_charts.dart';
import 'dashboard_models.dart';
import 'dashboard_repository.dart';

/// Dashboard — `/dashboard`. The officer's work queue first, then the
/// registration trend, where members are, and recent activity.
class DashboardPage extends ConsumerWidget {
  /// Creates the page.
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DashboardData> value = ref.watch(dashboardProvider);
    return AdminPage(
      title: 'Dashboard',
      actions: <Widget>[
        DmstIconButton(
          icon: LucideIcons.refreshCw,
          tooltip: 'Refresh the dashboard',
          bordered: true,
          onPressed: value.isLoading
              ? null
              : () {
                  ref.invalidate(dashboardProvider);
                  ref.invalidate(alertsProvider);
                },
        ),
      ],
      child: AsyncValueView<DashboardData>(
        value: value,
        what: 'the dashboard',
        loadingLabel: 'Loading the dashboard',
        onRetry: () => ref.invalidate(dashboardProvider),
        data: (DashboardData d) => _Body(data: d, refreshing: value.isLoading),
      ),
    );
  }
}

class _QueueTile {
  const _QueueTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.tone,
    required this.subText,
    required this.path,
  });

  final String label;
  final int count;
  final IconData icon;
  final DmstTone tone;
  final String subText;
  final String path;
}

class _Body extends ConsumerWidget {
  const _Body({required this.data, required this.refreshing});

  final DashboardData data;
  final bool refreshing;

  /// The queue tiles this administrator may open. A tile without a screen
  /// behind it is left out.
  List<_QueueTile> _tiles(WidgetRef ref) {
    final AdminAlerts p = data.pending;
    final bool approvals = can(ref, Perms.approvalsView);
    final bool registrations = can(ref, Perms.registrationsView);
    String? queue(String name) => approvals
        ? '/approvals?queue=$name'
        : (registrations ? '/registrations?queue=$name' : null);
    final String? review = queue('pending');
    final String? verified = queue('verified');
    final String? contact = queue('contact');
    final String? correction = queue('correction');
    return <_QueueTile>[
      if (review != null)
        _QueueTile(
          label: 'Ready for review',
          count: p.review,
          icon: LucideIcons.clipboardCheck,
          tone: DmstTone.info,
          subText: 'Submitted, mobile verified',
          path: review,
        ),
      if (verified != null)
        _QueueTile(
          label: 'Awaiting approval',
          count: p.verified,
          icon: LucideIcons.badgeCheck,
          tone: DmstTone.success,
          subText: 'Verified, final decision due',
          path: verified,
        ),
      if (contact != null)
        _QueueTile(
          label: 'Mobile not verified',
          count: p.contact,
          icon: LucideIcons.phoneOff,
          tone: DmstTone.warning,
          subText: 'Cannot be reviewed yet',
          path: contact,
        ),
      if (correction != null)
        _QueueTile(
          label: 'Corrections due',
          count: p.correction,
          icon: LucideIcons.undo2,
          tone: DmstTone.warning,
          subText: 'Sent back to the member',
          path: correction,
        ),
      if (can(ref, Perms.onboardingView))
        _QueueTile(
          label: 'Onboarding pending',
          count: p.onboardingPending,
          icon: LucideIcons.userCheck,
          tone: DmstTone.info,
          subText: 'Approved, not yet onboarded',
          path: '/onboardings',
        ),
      if (can(ref, Perms.notificationsView))
        _QueueTile(
          label: 'Open support requests',
          count: p.openTickets,
          icon: LucideIcons.lifeBuoy,
          tone: DmstTone.danger,
          subText: 'Open or in progress',
          path: '/notifications/support',
        ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DmstTokens t = context.dmst;
    final DashboardData d = data;
    final ListQuery filters = ref.watch(dashboardFiltersProvider);
    void setFilters(Map<String, Object?> values) {
      ListQuery q = ref.read(dashboardFiltersProvider);
      values.forEach((String k, Object? v) => q = q.withFilter(k, v));
      ref.read(dashboardFiltersProvider.notifier).state = q;
    }

    final List<_QueueTile> tiles = _tiles(ref);
    final bool canRegistrations = can(ref, Perms.registrationsView);
    final bool canApprovals = can(ref, Perms.approvalsView);
    final String range = d.from != null && d.to != null
        ? '${DmstFormat.date(d.from)} to ${DmstFormat.date(d.to)}'
        : 'the selected period';

    Widget heading(String title, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(bottom: DmstSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: DmstTypography.title2.copyWith(color: t.textPrimary),
            ),
          ),
          ?trailing,
        ],
      ),
    );

    final Widget trend = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading('Registrations submitted'),
          Text(
            d.growth.length > 92 ? 'Per month, $range' : 'Per day, $range',
            style: DmstTypography.caption.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: DmstSpacing.md),
          Wrap(
            spacing: DmstSpacing.xxl,
            runSpacing: DmstSpacing.sm,
            children: <Widget>[
              _Figure('Today', d.kpi('todayRegistrations')),
              _Figure('This month', d.kpi('monthlyRegistrations')),
              _Figure('Awaiting a decision', d.kpi('pendingApprovals')),
              _Figure('Approved', d.kpi('approvedRegistrations')),
              _Figure('Rejected', d.kpi('rejectedRegistrations')),
            ],
          ),
          const SizedBox(height: DmstSpacing.lg),
          RegistrationsTrendChart(points: d.growth),
        ],
      ),
    );

    final Widget places = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading('Active members'),
          Wrap(
            spacing: DmstSpacing.xxl,
            runSpacing: DmstSpacing.sm,
            children: <Widget>[
              _Figure('Members', d.kpi('totalMembers')),
              _Figure('Families', d.kpi('totalFamilies')),
              _Figure('Onboarded', d.kpi('onboardingCompleted')),
            ],
          ),
          const SizedBox(height: DmstSpacing.lg),
          Text(
            'By district',
            style: DmstTypography.label.copyWith(color: t.textSecondary),
          ),
          PlaceBars(
            items: d.byDistrict,
            emptyText: 'No approved members in this selection yet.',
            onTap: canRegistrations
                ? (PlaceCount p) => context.go(
                    '/registrations?status=APPROVED&districtId=${Uri.encodeQueryComponent(p.id)}',
                  )
                : null,
          ),
          const SizedBox(height: DmstSpacing.md),
          Text(
            'By taluk',
            style: DmstTypography.label.copyWith(color: t.textSecondary),
          ),
          PlaceBars(
            items: d.byTaluk,
            emptyText: 'No approved members in this selection yet.',
          ),
        ],
      ),
    );

    final Widget latest = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading(
            'Latest registrations',
            trailing: canRegistrations
                ? DmstButton.text(
                    label: 'See all registrations',
                    size: DmstButtonSize.sm,
                    onPressed: () => context.go('/registrations'),
                  )
                : null,
          ),
          if (d.latestRegistrations.isEmpty)
            _Quiet('No registrations in this selection yet.')
          else
            for (final LatestRegistration r in d.latestRegistrations)
              _ActivityRow(
                title: r.memberName,
                detail: <String>[r.regNo, ?r.location].join(', '),
                when: r.submittedAt,
                trailing: DmstStatusChip(r.status),
                onTap: canRegistrations
                    ? () => context.go('/registrations/${r.id}')
                    : null,
              ),
        ],
      ),
    );

    final Widget decisions = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading('Latest decisions'),
          if (d.latestApprovalActivity.isEmpty)
            _Quiet('No registration has been verified or decided yet.')
          else
            for (final ApprovalActivity a in d.latestApprovalActivity)
              _ActivityRow(
                title: a.memberName,
                detail: <String>[
                  a.regNo,
                  if (a.by != null) 'by ${a.by}',
                ].join(', '),
                note: a.reason,
                when: a.at,
                trailing: DmstStatusChip(a.action),
                onTap: canApprovals
                    ? () => context.go('/approvals/${a.registrationId}')
                    : (canRegistrations
                          ? () =>
                                context.go('/registrations/${a.registrationId}')
                          : null),
              ),
        ],
      ),
    );

    final bool canAudit = can(ref, Perms.auditView);
    final Widget activity = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading(
            'Recent administrator activity',
            trailing: canAudit
                ? DmstButton.text(
                    label: 'See audit logs',
                    size: DmstButtonSize.sm,
                    onPressed: () => context.go('/audit'),
                  )
                : null,
          ),
          if (d.recentAdminActivity.isEmpty)
            _Quiet('Sign-ins, changes and decisions appear here.')
          else
            for (final AdminActivity a in d.recentAdminActivity)
              _ActivityRow(
                title: a.summary,
                detail: a.actor ?? 'System',
                when: a.at,
                onTap: canAudit ? () => context.go('/audit/${a.id}') : null,
              ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (tiles.isNotEmpty) ...<Widget>[
          heading('Waiting for action'),
          _TileGrid(tiles: tiles),
          const SizedBox(height: DmstSpacing.xl),
        ],
        AdminListToolbar(
          onClear: filters.hasCriteria
              ? () => ref.read(dashboardFiltersProvider.notifier).state =
                    const ListQuery()
              : null,
          filters: <Widget>[
            ...adminLocationFilters(ref, filters, setFilters),
            AdminDateFilter(
              label: 'From',
              value: filters.filter('from') as DateTime?,
              lastDate: filters.filter('to') as DateTime?,
              onChanged: (DateTime? v) =>
                  setFilters(<String, Object?>{'from': v}),
            ),
            AdminDateFilter(
              label: 'To',
              value: filters.filter('to') as DateTime?,
              firstDate: filters.filter('from') as DateTime?,
              onChanged: (DateTime? v) =>
                  setFilters(<String, Object?>{'to': v}),
            ),
            if (refreshing) const DmstSpinner(size: 18),
          ],
        ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            if (c.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  trend,
                  const SizedBox(height: DmstSpacing.md),
                  places,
                  const SizedBox(height: DmstSpacing.md),
                  latest,
                  const SizedBox(height: DmstSpacing.md),
                  decisions,
                  const SizedBox(height: DmstSpacing.md),
                  activity,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      trend,
                      const SizedBox(height: DmstSpacing.md),
                      latest,
                      const SizedBox(height: DmstSpacing.md),
                      decisions,
                    ],
                  ),
                ),
                const SizedBox(width: DmstSpacing.lg),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      places,
                      const SizedBox(height: DmstSpacing.md),
                      activity,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<_QueueTile> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      const double gap = DmstSpacing.md;
      final int columns = c.maxWidth >= 1000
          ? 3
          : (c.maxWidth >= 560 ? 2 : 1);
      final double width = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: <Widget>[
          for (final _QueueTile q in tiles)
            SizedBox(
              width: width,
              child: DmstStatCard(
                label: q.label,
                value: DmstFormat.number(q.count),
                icon: q.icon,
                tone: q.count == 0 ? DmstTone.neutral : q.tone,
                subText: q.count == 0 ? 'Nothing waiting' : q.subText,
                onTap: () => context.go(q.path),
              ),
            ),
        ],
      );
    },
  );
}

/// A quiet number with its label; not a tile, because it is not a queue.
class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          DmstFormat.number(value),
          style: DmstTypography.title1.copyWith(
            color: t.textPrimary,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: DmstTypography.caption.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: DmstSpacing.sm),
    child: Text(
      text,
      style: DmstTypography.body.copyWith(color: context.dmst.textSecondary),
    ),
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.title,
    required this.detail,
    required this.when,
    this.note,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String detail;
  final String? note;
  final DateTime? when;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DmstTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                Text(
                  '$detail, ${DmstFormat.relative(when)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DmstTypography.caption.copyWith(
                    color: t.textSecondary,
                  ),
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      note!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: DmstSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: onTap == null
          ? row
          : InkWell(onTap: onTap, child: row),
    );
  }
}
