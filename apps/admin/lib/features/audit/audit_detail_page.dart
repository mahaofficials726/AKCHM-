import 'dart:convert';

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'audit_models.dart';
import 'audit_repository.dart';

/// Audit entry — `/audit/:id`. Reference implementation of a detail screen:
/// a `FutureProvider.family`, [AsyncValueView] for loading and errors, and a
/// main column with a narrower side column.
class AuditDetailPage extends ConsumerWidget {
  /// Creates the page for the entry [id].
  const AuditDetailPage({super.key, required this.id});

  /// Audit entry id.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AuditEntry?> entry = ref.watch(auditEntryProvider(id));
    return AdminPage(
      title: 'Audit entry',
      maxWidth: 1100,
      child: AsyncValueView<AuditEntry?>(
        value: entry,
        what: 'this audit entry',
        onRetry: () => ref.invalidate(auditEntryProvider(id)),
        data: (AuditEntry? e) => e == null
            ? AdminEmptyView(
                icon: LucideIcons.fileSearch,
                title: 'This audit entry does not exist',
                message:
                    'The link may be incomplete. Open the entry again from the audit logs.',
                action: DmstButton.secondary(
                  label: 'Go to audit logs',
                  size: DmstButtonSize.md,
                  onPressed: () => context.go('/audit'),
                ),
              )
            : _AuditEntryView(entry: e),
      ),
    );
  }
}

class _AuditEntryView extends StatelessWidget {
  const _AuditEntryView({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final Widget main = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SelectableText(
            entry.summary,
            style: DmstTypography.title2.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            '${entry.actionLabel} on ${DmstFormat.dateTime(entry.createdAt)}',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
          if (entry.before != null) ...<Widget>[
            const SizedBox(height: 20),
            _JsonBlock(title: 'Before the change', value: entry.before),
          ],
          if (entry.after != null) ...<Widget>[
            const SizedBox(height: 20),
            _JsonBlock(
              title: entry.before == null ? 'Details' : 'After the change',
              value: entry.after,
            ),
          ],
        ],
      ),
    );
    final Widget side = AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AdminDetailRow('Done by', entry.actorName),
          AdminDetailRow('Account type', enumLabel(entry.actorType)),
          AdminDetailRow('Record', entry.recordLabel),
          AdminDetailRow('Record ID', entry.entityId),
          AdminDetailRow('IP address', entry.ip),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) => c.maxWidth < 860
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[main, const SizedBox(height: 16), side],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 5, child: main),
                const SizedBox(width: 20),
                Expanded(flex: 3, child: side),
              ],
            ),
    );
  }
}

class _JsonBlock extends StatelessWidget {
  const _JsonBlock({required this.title, required this.value});

  final String title;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(title, style: DmstTypography.label.copyWith(color: t.textPrimary)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.isDark ? t.surfaceRaised : t.background,
            borderRadius: DmstRadius.brMd,
            border: Border.all(color: t.border),
          ),
          child: SelectableText(
            const JsonEncoder.withIndent('  ').convert(value),
            style: DmstTypography.caption.copyWith(
              color: t.textPrimary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
