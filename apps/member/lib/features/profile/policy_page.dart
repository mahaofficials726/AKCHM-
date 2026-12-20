import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/tab_header.dart';
import 'profile_repository.dart';

/// Shows a published policy (Terms & Conditions, Privacy Policy) from the
/// admin CMS.
class PolicyPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const PolicyPage({super.key, required this.keyword, required this.title});

  /// Word to find the policy by (in its slug or title).
  final String keyword;

  /// Title shown while loading or when not found.
  final String title;

  @override
  ConsumerState<PolicyPage> createState() => _PolicyPageState();
}

class _PolicyPageState extends ConsumerState<PolicyPage> {
  late Future<PolicyDoc?> _doc = ref
      .read(profileRepositoryProvider)
      .policy(widget.keyword);

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: widget.title,
      child: FutureBuilder<PolicyDoc?>(
        future: _doc,
        builder: (BuildContext context, AsyncSnapshot<PolicyDoc?> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: Brand.maroon),
            );
          }
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _doc = ref
                      .read(profileRepositoryProvider)
                      .policy(widget.keyword),
                ),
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
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Brand.maroon,
                  ),
                ),
                const SizedBox(height: 12),
                DmstMarkdown(doc.content, selectable: true),
              ],
            ),
          );
        },
      ),
    );
  }
}
