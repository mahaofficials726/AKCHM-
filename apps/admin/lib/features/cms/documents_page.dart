import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';
import 'cms_models.dart';
import 'cms_repository.dart';
import 'cms_widgets.dart';
import 'document_schema.dart';

/// Branding and documents — `/cms/documents`. The four pieces of app
/// content that exist exactly once: organisation details, branding, home
/// screen and footer.
class DocumentsPage extends ConsumerWidget {
  /// Creates the page.
  const DocumentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool branding = can(ref, Perms.cmsBranding);
    final bool edit = can(ref, Perms.cmsEdit);
    return AdminPage(
      title: 'Branding and documents',
      subtitle:
          'Changes are saved as a draft. Members see them after you publish.',
      maxWidth: 1100,
      child: AsyncValueView<List<CmsDocumentSummary>>(
        value: ref.watch(cmsDocumentsProvider),
        what: 'the documents',
        onRetry: () => ref.invalidate(cmsDocumentsProvider),
        data: (List<CmsDocumentSummary> all) {
          final List<CmsDocumentSummary> docs = all
              .where((CmsDocumentSummary d) => cmsDocSchemas.containsKey(d.key))
              .toList();
          if (docs.isEmpty) {
            return const AdminPanel(
              child: AdminEmptyView(
                title: 'No documents to show',
                message:
                    'Organisation details, branding, home screen and footer appear here.',
              ),
            );
          }
          return AdminPanel(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < docs.length; i++)
                  _DocumentRow(
                    doc: docs[i],
                    schema: cmsDocSchemas[docs[i].key]!,
                    viewOnly:
                        !edit || (docs[i].key == 'branding' && !branding),
                    last: i == docs.length - 1,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.doc,
    required this.schema,
    required this.viewOnly,
    required this.last,
  });

  final CmsDocumentSummary doc;
  final DocSchema schema;
  final bool viewOnly;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final bool published = doc.publishedVersion > 0;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => context.go('/cms/documents/${doc.key}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            border: last ? null : Border(bottom: BorderSide(color: t.border)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 24,
                  runSpacing: 10,
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            schema.title,
                            style: DmstTypography.title3.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            schema.summary,
                            style: DmstTypography.body.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            DmstStatusChip(published ? 'PUBLISHED' : 'DRAFT'),
                            if (published && doc.hasUnpublishedChanges)
                              const CmsUnpublishedChip(),
                            if (viewOnly)
                              const DmstStatusChip.tone(
                                label: 'View only',
                                tone: DmstTone.neutral,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          published
                              ? 'Version ${doc.publishedVersion}, published ${DmstFormat.dateTime(doc.publishedAt)}'
                              : 'Not published yet',
                          style: DmstTypography.caption.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(LucideIcons.chevronRight, size: 18, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
