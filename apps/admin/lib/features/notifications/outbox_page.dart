import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

/// Outbox — `/notifications/outbox`. Every text message, email and app
/// notification the system produced, newest first.
class OutboxPage extends ConsumerWidget {
  /// Creates the page.
  const OutboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PagedListState<OutboxMessage> state = ref.watch(outboxListProvider);
    final PagedListController<OutboxMessage> list = ref.read(
      outboxListProvider.notifier,
    );

    return AdminPage(
      title: 'Outbox',
      subtitle: 'Messages sent to members and applicants, newest first.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminListToolbar(
            onClear: state.query.hasCriteria ? list.clearFilters : null,
            filters: <Widget>[
              AdminFilterDropdown<String>(
                allLabel: 'All channels',
                value: state.query.filter('channel') as String?,
                options: <AdminFilterOption<String>>[
                  for (final NotificationChannel c
                      in NotificationChannel.values)
                    AdminFilterOption<String>(c.name, c.label),
                ],
                onChanged: (String? v) => list.setFilter('channel', v),
              ),
              AdminFilterDropdown<String>(
                allLabel: 'Sent and failed',
                value: state.query.filter('status') as String?,
                options: const <AdminFilterOption<String>>[
                  AdminFilterOption<String>('SENT', 'Sent'),
                  AdminFilterOption<String>('FAILED', 'Failed'),
                ],
                onChanged: (String? v) => list.setFilter('status', v),
              ),
            ],
          ),
          AdminPagedTable<OutboxMessage>(
            state: state,
            controller: list,
            what: 'the outbox',
            emptyTitle: 'No messages sent yet',
            emptyMessage:
                'Codes, confirmations, decisions and welcome messages appear '
                'here as they are sent.',
            filteredEmptyTitle: 'No messages match these filters',
            minWidth: 940,
            onRowTap: (OutboxMessage m) => showOutboxMessage(context, m),
            columns: <AdminColumn<OutboxMessage>>[
              AdminColumn<OutboxMessage>.text(
                label: 'Sent',
                width: 180,
                value: (OutboxMessage m) => DmstFormat.dateTime(m.createdAt),
              ),
              AdminColumn<OutboxMessage>.text(
                label: 'Channel',
                width: 150,
                value: (OutboxMessage m) => channelLabel(m.channel),
              ),
              AdminColumn<OutboxMessage>(
                label: 'To',
                flex: 2,
                cell: (BuildContext context, OutboxMessage m) =>
                    AdminCellText(m.recipientLabel, strong: true),
              ),
              AdminColumn<OutboxMessage>.text(
                label: 'Message',
                flex: 2,
                value: (OutboxMessage m) => m.templateLabel,
              ),
              AdminColumn<OutboxMessage>(
                label: 'Status',
                width: 120,
                cell: (BuildContext context, OutboxMessage m) =>
                    OutboxStatusChip(m.status),
              ),
              AdminColumn<OutboxMessage>(
                label: 'Reason for failure',
                flex: 3,
                cell: (BuildContext context, OutboxMessage m) =>
                    AdminCellText(m.error, muted: m.error == null),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Delivery status as text plus colour.
class OutboxStatusChip extends StatelessWidget {
  /// Creates the chip for `SENT` or `FAILED`.
  const OutboxStatusChip(this.status, {super.key});

  /// Outbox status.
  final String status;

  @override
  Widget build(BuildContext context) => switch (status) {
    'SENT' => const DmstStatusChip.tone(label: 'Sent', tone: DmstTone.success),
    'FAILED' => const DmstStatusChip.tone(
      label: 'Failed',
      tone: DmstTone.danger,
    ),
    _ => DmstStatusChip(status),
  };
}

/// Opens the full message.
Future<void> showOutboxMessage(BuildContext context, OutboxMessage m) =>
    showDmstDialog<void>(
      context: context,
      builder: (BuildContext context) => _OutboxMessageDialog(message: m),
    );

class _OutboxMessageDialog extends StatelessWidget {
  const _OutboxMessageDialog({required this.message});

  final OutboxMessage message;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final OutboxMessage m = message;
    final bool push =
        NotificationChannel.of(m.channel) == NotificationChannel.push;
    return DmstDialog(
      title: m.templateKey == null ? 'Message' : m.templateLabel,
      maxWidth: 620,
      showClose: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (m.status == 'FAILED') ...<Widget>[
            DmstBanner(
              tone: DmstTone.danger,
              title: 'This message was not delivered',
              message: m.error ?? 'The delivery service gave no reason.',
            ),
            const SizedBox(height: 12),
          ],
          AdminDetailRow.widget(
            'Status',
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutboxStatusChip(m.status),
            ),
          ),
          AdminDetailRow('Sent', DmstFormat.dateTime(m.createdAt)),
          AdminDetailRow('Channel', channelLabel(m.channel)),
          AdminDetailRow('To', m.recipientLabel),
          if (m.subject != null)
            AdminDetailRow(push ? 'Title' : 'Subject', m.subject),
          AdminDetailRow('Sent through', m.provider),
          const SizedBox(height: 12),
          Text(
            'Message text',
            style: DmstTypography.label.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.isDark ? t.surfaceRaised : t.background,
              borderRadius: DmstRadius.brMd,
              border: Border.all(color: t.border),
            ),
            child: SelectableText(
              m.body,
              style: DmstTypography.body.copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
