import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/links.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/brand_button.dart';
import '../../shared/widgets/tab_header.dart';
import 'profile_repository.dart';

/// Shows a published page (Terms & Conditions, Privacy Policy, ...) that the
/// office manages under App Content → Profile pages.
class PolicyPage extends ConsumerStatefulWidget {
  /// Creates the page, found by [slug] or else by [keyword].
  const PolicyPage({
    super.key,
    this.keyword = '',
    this.slug,
    required this.title,
  }) : assert(slug != null || keyword != '');

  /// Word to find the page by (in its slug or title).
  final String keyword;

  /// The page's exact address, when known (from the Profile list).
  final String? slug;

  /// Title shown while loading or when not found.
  final String title;

  @override
  ConsumerState<PolicyPage> createState() => _PolicyPageState();
}

class _PolicyPageState extends ConsumerState<PolicyPage> {
  late Future<PolicyDoc?> _doc = _load();

  Future<PolicyDoc?> _load() {
    final ProfileRepository repo = ref.read(profileRepositoryProvider);
    return widget.slug != null
        ? repo.page(widget.slug!)
        : repo.policy(widget.keyword);
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: widget.title,
      child: FutureBuilder<PolicyDoc?>(
        future: _doc,
        builder: (BuildContext context, AsyncSnapshot<PolicyDoc?> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(color: Brand.primary),
            );
          }
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _doc = _load()),
                child: Text(
                  '${t(context, errorText(snap.error!))}\n${t(context, 'Tap to retry.')}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final PolicyDoc? doc = snap.data;
          if (doc == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  t(context, 'This document has not been published yet.'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  t(context, doc.title),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Brand.primary,
                  ),
                ),
                const SizedBox(height: 12),
                if (doc.content.trim().isNotEmpty)
                  DmstMarkdown(doc.content, selectable: true),
                if (doc.linkUrl != null) ...<Widget>[
                  const SizedBox(height: 16),
                  BrandButton(
                    label: t(context, 'Open link'),
                    onPressed: () => openExternalLink(context, doc.linkUrl!),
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
