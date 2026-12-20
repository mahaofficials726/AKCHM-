import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shared.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'template_edit_dialog.dart';

/// Templates — `/notifications/templates`. The six fixed messages the
/// system sends; each opens an editor with one section per channel.
class NotificationTemplatesPage extends ConsumerWidget {
  /// Creates the page.
  const NotificationTemplatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<NotificationTemplate>> templates = ref.watch(
      notificationTemplatesProvider,
    );
    final bool canEdit = can(ref, Perms.notificationsTemplates);
    return AdminPage(
      title: 'Templates',
      subtitle: canEdit
          ? 'The messages sent to members by SMS, email and app notification. '
                'Open one to change its wording.'
          : 'The messages sent to members. Your role can read them but not '
                'change them.',
      maxWidth: 1100,
      child: AsyncValueView<List<NotificationTemplate>>(
        value: templates,
        what: 'the templates',
        onRetry: () => ref.invalidate(notificationTemplatesProvider),
        data: (List<NotificationTemplate> items) {
          if (items.isEmpty) {
            return const AdminEmptyView(
              icon: LucideIcons.messageSquareText,
              title: 'No templates are set up',
              message:
                  'Message templates are created when the system is '
                  'installed. Ask an administrator to run the setup again.',
            );
          }
          final DmstTokens t = context.dmst;
          return AdminPanel(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < items.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 1, thickness: 1, color: t.border),
                  _TemplateRow(
                    template: items[i],
                    onOpen: () async {
                      final bool saved = await showTemplateEditor(
                        context,
                        items[i],
                        canEdit: canEdit,
                      );
                      if (!saved || !context.mounted) return;
                      ref.invalidate(notificationTemplatesProvider);
                      showAdminMessage(context, 'Template saved');
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({required this.template, required this.onOpen});

  final NotificationTemplate template;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<NotificationChannel> on = template.enabledChannels;
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 10,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    template.name,
                    style: DmstTypography.title3.copyWith(color: t.textPrimary),
                  ),
                  if (template.description != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        template.description!,
                        style: DmstTypography.body.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Last changed ${DmstFormat.dateTime(template.updatedAt)}',
                      style: DmstTypography.caption.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                if (on.isEmpty)
                  const DmstStatusChip.tone(
                    label: 'Not sent on any channel',
                    tone: DmstTone.neutral,
                  )
                else
                  for (final NotificationChannel c in on)
                    DmstStatusChip.tone(
                      label: '${c.label} on',
                      tone: DmstTone.success,
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
