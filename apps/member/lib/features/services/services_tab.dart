import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/language.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/notices.dart';
import '../../shared/widgets/app_ui.dart';
import '../../shared/widgets/state_views.dart';
import 'service_detail_page.dart';

/// A service card, as the admin publishes it (`/public/services`).
class CommunityService {
  /// Creates a service.
  const CommunityService({
    required this.slug,
    required this.title,
    required this.description,
    this.iconName,
    this.imageUrl,
    this.category,
  });

  /// Parses one item of `/public/services`.
  factory CommunityService.fromJson(Map<String, dynamic> j) => CommunityService(
    slug: Json.string(j, 'slug'),
    title: Json.string(j, 'title'),
    description: Json.string(j, 'shortDescription'),
    iconName: Json.stringOrNull(j, 'icon'),
    imageUrl: reachableFileUrl(Json.stringOrNull(j, 'imageUrl')),
    category: Json.map(j, 'category') == null
        ? null
        : Json.stringOrNull(Json.map(j, 'category')!, 'name'),
  );

  /// URL key of the service's detail page.
  final String slug;

  /// Name.
  final String title;

  /// Short description.
  final String description;

  /// Icon name set in the admin panel (e.g. `school`).
  final String? iconName;

  /// Image uploaded in the admin panel.
  final String? imageUrl;

  /// Category name.
  final String? category;

  /// Icon for [iconName], else guessed from the title and category.
  IconData get icon => serviceIcon(iconName, '$title ${category ?? ''}');

  /// Accent colour of [icon].
  Color get iconColor =>
      icon == Icons.savings_rounded ? Brand.primaryBright : Brand.primary;
}

const Map<String, IconData> _iconNames = <String, IconData>{
  'school': Icons.school_rounded,
  'education': Icons.school_rounded,
  'menu_book': Icons.menu_book_rounded,
  'local_hospital': Icons.monitor_heart_rounded,
  'health': Icons.monitor_heart_rounded,
  'medical_services': Icons.medical_services_rounded,
  'favorite': Icons.favorite_rounded,
  'work': Icons.work_rounded,
  'business_center': Icons.work_rounded,
  'store': Icons.savings_rounded,
  'storefront': Icons.savings_rounded,
  'savings': Icons.savings_rounded,
  'volunteer_activism': Icons.volunteer_activism_rounded,
  'groups': Icons.groups_rounded,
  'diversity_3': Icons.groups_rounded,
  'people': Icons.groups_rounded,
  'family_restroom': Icons.family_restroom_rounded,
  'favorite_border': Icons.favorite_border_rounded,
  'celebration': Icons.celebration_rounded,
  'home': Icons.home_rounded,
  'gavel': Icons.gavel_rounded,
  'elderly': Icons.elderly_rounded,
};

/// The icon for an admin icon name, or one guessed from [hint].
IconData serviceIcon(String? name, String hint) {
  final IconData? named = _iconNames[(name ?? '').trim().toLowerCase()];
  if (named != null) return named;
  final String h = hint.toLowerCase();
  if (h.contains('educat') || h.contains('scholar')) {
    return Icons.school_rounded;
  }
  if (h.contains('health') || h.contains('medical')) {
    return Icons.monitor_heart_rounded;
  }
  if (h.contains('self') || h.contains('business')) {
    return Icons.savings_rounded;
  }
  if (h.contains('employ') || h.contains('job')) return Icons.work_rounded;
  if (h.contains('marriage')) return Icons.favorite_rounded;
  if (h.contains('welfare')) return Icons.volunteer_activism_rounded;
  return Icons.groups_rounded;
}

/// Published services from the admin panel (`/public/services`).
///
/// Fails when the server cannot be reached, so the page can offer "Retry";
/// an empty list means the admin has not published any service yet.
final FutureProvider<List<CommunityService>> servicesProvider =
    FutureProvider<List<CommunityService>>((Ref ref) async {
      final Map<String, dynamic> j = await ref
          .read(apiClientProvider)
          .getMap('/public/services${contentLang(ref)}', auth: false);
      return Json.list(j, 'items', CommunityService.fromJson);
    });

/// "Our Services": heading and the admin-managed services, with loading,
/// empty and error states.
class ServicesTab extends ConsumerWidget {
  /// Creates the tab.
  const ServicesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CommunityService>> async = ref.watch(
      servicesProvider,
    );
    final List<CommunityService>? services = async.valueOrNull;
    final double width = MediaQuery.sizeOf(context).width;
    final int columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    final SliverGridDelegate grid = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: 232,
    );
    return RefreshIndicator(
      color: Brand.primary,
      onRefresh: () async {
        ref.invalidate(servicesProvider);
        // The error, if any, is shown by the page itself.
        await ref
            .read(servicesProvider.future)
            .catchError((Object _) => const <CommunityService>[]);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Ui.page, 10, Ui.page, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t(context, 'Our Services'),
                    style: Ui.heading.copyWith(fontSize: 26),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(context, 'Social Services for Our Community'),
                    style: Ui.body.copyWith(color: Brand.inkMuted),
                  ),
                ],
              ),
            ),
          ),
          if (services == null && async.hasError)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: ErrorState(
                  message: errorText(async.error!),
                  onRetry: () => ref.invalidate(servicesProvider),
                ),
              ),
            )
          else if (services == null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Ui.page, 0, Ui.page, 24),
              sliver: SliverGrid.builder(
                gridDelegate: grid,
                itemCount: 6,
                itemBuilder: (_, _) => const Skeleton(radius: Ui.radius),
              ),
            )
          else if (services.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: EmptyState(
                  icon: Icons.volunteer_activism_outlined,
                  title: 'No services yet',
                  message:
                      'Services will appear here as soon as they are published.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Ui.page, 0, Ui.page, 28),
              sliver: SliverGrid.builder(
                gridDelegate: grid,
                itemCount: services.length,
                itemBuilder: (BuildContext context, int i) => Reveal(
                  delay: Duration(milliseconds: 40 * (i < 8 ? i : 8)),
                  child: _ServiceCard(
                    service: services[i],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ServiceDetailPage(service: services[i]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Service card: the admin's image (or the service icon on a tinted panel),
/// the category, the name and a short description.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final CommunityService service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget iconPanel = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Brand.tint, Brand.tintStrong],
        ),
      ),
      child: Center(
        child: Icon(service.icon, size: 42, color: service.iconColor),
      ),
    );
    return Semantics(
      button: true,
      label: t(context, service.title),
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 92,
              child: NetImage(url: service.imageUrl, fallback: iconPanel),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (service.category != null) ...<Widget>[
                      Text(
                        t(context, service.category!).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w800,
                          color: Brand.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    Text(
                      t(context, service.title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Ui.title.copyWith(fontSize: 15.5, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        t(context, service.description),
                        maxLines: 3,
                        overflow: TextOverflow.fade,
                        style: Ui.caption.copyWith(fontSize: 12.5),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            t(context, 'View Details'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Brand.primary,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Brand.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
