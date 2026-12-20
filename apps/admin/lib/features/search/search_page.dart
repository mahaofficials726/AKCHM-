import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shared.dart';

/// Shortest search text the API accepts.
const int searchMinLength = 2;

/// A registration found by the global search.
class SearchRegistration {
  /// Creates a hit.
  const SearchRegistration({
    required this.id,
    required this.regNo,
    required this.memberName,
    required this.status,
    this.memberCode,
  });

  /// Parses the API object.
  factory SearchRegistration.fromJson(Map<String, dynamic> j) =>
      SearchRegistration(
        id: Json.string(j, 'id'),
        regNo: Json.string(j, 'regNo'),
        memberName: Json.string(j, 'memberName'),
        memberCode: Json.stringOrNull(j, 'memberCode'),
        status: Json.string(j, 'status'),
      );

  /// Registration record id.
  final String id;

  /// Registration ID.
  final String regNo;

  /// Applicant.
  final String memberName;

  /// Member ID.
  final String? memberCode;

  /// Review status.
  final String status;
}

/// A family found by the global search.
class SearchFamily {
  /// Creates a hit.
  const SearchFamily({required this.familyCode, this.location});

  /// Parses the API object.
  factory SearchFamily.fromJson(Map<String, dynamic> j) => SearchFamily(
    familyCode: Json.string(j, 'familyCode'),
    location: Json.stringOrNull(j, 'location'),
  );

  /// Family ID.
  final String familyCode;

  /// "Hunsur, Mysuru".
  final String? location;
}

/// `GET /admin/search?q=`: up to 6 registrations and 4 families.
class SearchResults {
  /// Creates the results.
  const SearchResults({
    this.registrations = const <SearchRegistration>[],
    this.families = const <SearchFamily>[],
  });

  /// Parses the API response.
  factory SearchResults.fromJson(Map<String, dynamic> j) => SearchResults(
    registrations: Json.list(j, 'registrations', SearchRegistration.fromJson),
    families: Json.list(j, 'families', SearchFamily.fromJson),
  );

  /// Matching registrations (by Registration ID, name or Member ID).
  final List<SearchRegistration> registrations;

  /// Matching families (by Family ID).
  final List<SearchFamily> families;

  /// Nothing matched.
  bool get isEmpty => registrations.isEmpty && families.isEmpty;
}

/// Global search results for a query of at least [searchMinLength] characters.
final AutoDisposeFutureProviderFamily<SearchResults, String> searchProvider =
    FutureProvider.autoDispose.family<SearchResults, String>(
      (Ref ref, String q) async => SearchResults.fromJson(
        await ref
            .watch(apiClientProvider)
            .getMap('/admin/search', query: <String, dynamic>{'q': q}),
      ),
    );

/// Search results — `/search?q=`. The top bar navigates here.
class SearchPage extends ConsumerWidget {
  /// Creates the page.
  const SearchPage({super.key, this.query});

  /// The `q` query parameter (null when absent).
  final String? query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String q = (query ?? '').trim();
    final Widget body;
    if (q.isEmpty) {
      body = const AdminEmptyView(
        icon: LucideIcons.search,
        title: 'Search registrations and families',
        message:
            'Type a name, Registration ID, Member ID or Family ID in the '
            'search box at the top of the page.',
      );
    } else if (q.length < searchMinLength) {
      body = const AdminEmptyView(
        icon: LucideIcons.search,
        title: 'Type at least $searchMinLength characters',
        message: 'One character matches too many records to be useful.',
      );
    } else if (q.length > 100) {
      body = const AdminEmptyView(
        icon: LucideIcons.search,
        title: 'That search text is too long',
        message: 'Search with a name or an ID of up to 100 characters.',
      );
    } else {
      body = AsyncValueView<SearchResults>(
        value: ref.watch(searchProvider(q)),
        what: 'the search results',
        loadingLabel: 'Searching',
        onRetry: () => ref.invalidate(searchProvider(q)),
        data: (SearchResults r) => _Results(query: q, results: r),
      );
    }
    return AdminPage(
      title: q.isEmpty ? 'Search' : 'Results for "$q"',
      maxWidth: 960,
      child: body,
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.query, required this.results});

  final String query;
  final SearchResults results;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final String listUrl = Uri(
      path: '/registrations',
      queryParameters: <String, String>{'q': query},
    ).toString();
    if (results.isEmpty) {
      return AdminEmptyView(
        icon: LucideIcons.searchX,
        title: 'Nothing matches "$query"',
        message:
            'Check the spelling, or search by Registration ID, Member ID or '
            'Family ID. Mobile numbers can be searched in the registrations '
            'list.',
        action: DmstButton.secondary(
          label: 'Search in all registrations',
          size: DmstButtonSize.md,
          onPressed: () => context.go(listUrl),
        ),
      );
    }

    Widget group(String title, List<Widget> rows, {Widget? footer}) =>
        AdminPanel(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: DmstTypography.title2.copyWith(color: t.textPrimary),
              ),
              const SizedBox(height: DmstSpacing.xs),
              ...rows,
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Align(alignment: Alignment.centerLeft, child: footer),
                ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (results.registrations.isNotEmpty)
          group(
            results.registrations.length == 1
                ? '1 registration'
                : '${results.registrations.length} registrations',
            <Widget>[
              for (final SearchRegistration r in results.registrations)
                _ResultRow(
                  icon: LucideIcons.clipboardList,
                  title: r.memberName,
                  detail: <String>[r.regNo, ?r.memberCode].join(', '),
                  trailing: DmstStatusChip(r.status),
                  semanticLabel: 'Open registration ${r.regNo}',
                  onTap: () => context.go('/registrations/${r.id}'),
                ),
            ],
            // The search returns at most six; the list has them all.
            footer: results.registrations.length >= 6
                ? DmstButton.text(
                    label: 'See every match in all registrations',
                    size: DmstButtonSize.sm,
                    onPressed: () => context.go(listUrl),
                  )
                : null,
          ),
        if (results.registrations.isNotEmpty && results.families.isNotEmpty)
          const SizedBox(height: DmstSpacing.md),
        if (results.families.isNotEmpty)
          group(
            results.families.length == 1
                ? '1 family'
                : '${results.families.length} families',
            <Widget>[
              for (final SearchFamily f in results.families)
                _ResultRow(
                  icon: LucideIcons.users,
                  title: f.familyCode,
                  detail: f.location ?? 'Location not recorded',
                  semanticLabel: 'Open family ${f.familyCode}',
                  onTap: () => context.go(
                    '/families/${Uri.encodeComponent(f.familyCode)}',
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.semanticLabel,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: t.textSecondary),
                const SizedBox(width: DmstSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DmstTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DmstTypography.caption.copyWith(
                          color: t.textSecondary,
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
          ),
        ),
      ),
    );
  }
}
