import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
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

  /// URL key; empty for the built-in fallback list.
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
      icon == Icons.savings_rounded ? const Color(0xFFC98A12) : Brand.maroon;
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
  if (h.contains('educat') || h.contains('scholar'))
    return Icons.school_rounded;
  if (h.contains('health') || h.contains('medical'))
    return Icons.monitor_heart_rounded;
  if (h.contains('self') || h.contains('business'))
    return Icons.savings_rounded;
  if (h.contains('employ') || h.contains('job')) return Icons.work_rounded;
  if (h.contains('marriage')) return Icons.favorite_rounded;
  if (h.contains('welfare')) return Icons.volunteer_activism_rounded;
  return Icons.groups_rounded;
}

/// Shown when the server cannot be reached or nothing is published yet.
const List<CommunityService> fallbackServices = <CommunityService>[
  CommunityService(
    slug: '',
    title: 'Education Support',
    description: 'Scholarships, fee assistance and educational guidance',
    iconName: 'school',
  ),
  CommunityService(
    slug: '',
    title: 'Health Support',
    description: 'Medical assistance, health camps and wellness programmes',
    iconName: 'health',
  ),
  CommunityService(
    slug: '',
    title: 'Employment Support',
    description: 'Skill development, job opportunities and career guidance',
    iconName: 'work',
  ),
  CommunityService(
    slug: '',
    title: 'Self-Employment',
    description: 'Support for small businesses and entrepreneurship',
    iconName: 'savings',
  ),
  CommunityService(
    slug: '',
    title: 'Welfare Support',
    description: 'Financial aid and emergency assistance',
    iconName: 'volunteer_activism',
  ),
  CommunityService(
    slug: '',
    title: 'Community Development',
    description: 'Social programmes, community projects and capacity building',
    iconName: 'groups',
  ),
];

/// Published services from the admin panel.
final FutureProvider<List<CommunityService>> servicesProvider =
    FutureProvider<List<CommunityService>>((Ref ref) async {
      try {
        final Map<String, dynamic> j = await ref
            .read(apiClientProvider)
            .getMap('/public/services', auth: false);
        final List<CommunityService> items = Json.list(
          j,
          'items',
          CommunityService.fromJson,
        );
        return items.isEmpty ? fallbackServices : items;
      } on Object {
        return fallbackServices;
      }
    });

/// "Our Services": brand banner, heading and the admin-managed services.
class ServicesTab extends ConsumerWidget {
  /// Creates the tab.
  const ServicesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<CommunityService> services =
        ref.watch(servicesProvider).valueOrNull ?? fallbackServices;
    final int columns = MediaQuery.sizeOf(context).width >= 700 ? 3 : 2;
    return RefreshIndicator(
      color: Brand.maroon,
      onRefresh: () async {
        ref.invalidate(servicesProvider);
        await ref.read(servicesProvider.future);
      },
      child: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: <Widget>[
                  Text(
                    t(context, 'Our Services'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamilyFallback: Brand.serifFallback,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Brand.maroon,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(context, 'Social Services for Our Community'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: Brand.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 198,
              ),
              itemCount: services.length,
              itemBuilder: (BuildContext context, int i) => _ServiceCard(
                service: services[i],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ServiceDetailPage(service: services[i]),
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

/// Mockup card: cream panel with a gold border, a maroon icon ribbon in the
/// top-left corner, the illustration (admin image, else a drawn icon) on the
/// right, a bold title, a short description, a gold arrow button and a
/// maroon swoosh in the bottom-left corner.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final CommunityService service;
  final VoidCallback onTap;

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(14));
  static const Color _gold = Color(0xFFD9A441);
  static const Color _goldDeep = Color(0xFFB8801F);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: _radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFFBF2), Color(0xFFFBEBD2)],
        ),
        border: Border.fromBorderSide(BorderSide(color: _gold, width: 1.4)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x267E030D),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(12.6)),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: <Widget>[
                const Positioned(
                  left: 0,
                  bottom: 0,
                  child: CustomPaint(
                    size: Size(46, 16),
                    painter: _SwooshPainter(),
                  ),
                ),
                Positioned(top: 0, left: 0, child: _ribbon()),
                Positioned(
                  top: 6,
                  right: 8,
                  left: 64,
                  height: 60,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _illustration(),
                  ),
                ),
                Positioned(right: 8, bottom: 8, child: _arrow()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 68, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        t(context, service.title),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E1410),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 30),
                          child: Text(
                            t(context, service.description),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: Brand.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Maroon corner ribbon with the white service icon.
  Widget _ribbon() {
    return Container(
      width: 54,
      height: 50,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFA3121E), Color(0xFF6E020B)],
        ),
        borderRadius: BorderRadius.only(bottomRight: Radius.circular(20)),
        border: Border(
          right: BorderSide(color: _gold, width: 1.2),
          bottom: BorderSide(color: _gold, width: 1.2),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x337E030D),
            blurRadius: 6,
            offset: Offset(1, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(service.icon, color: Colors.white, size: 28),
    );
  }

  /// The admin image, else a drawn icon on a soft gold glow.
  Widget _illustration() {
    final Widget drawn = Container(
      width: 60,
      height: 60,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[Color(0xFFFCE3A8), Color(0x00FCE3A8)],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(service.icon, color: service.iconColor, size: 40),
    );
    if (service.imageUrl == null) return drawn;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        service.imageUrl!,
        width: 84,
        height: 60,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => drawn,
      ),
    );
  }

  /// Gold round "open" button.
  Widget _arrow() {
    return Container(
      width: 26,
      height: 26,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFF6D27A), _goldDeep],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x40B8801F),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: const Icon(
        Icons.arrow_forward_rounded,
        size: 17,
        color: Color(0xFF5A0209),
      ),
    );
  }
}

/// Maroon corner swoosh with a gold edge (bottom-left of the card).
class _SwooshPainter extends CustomPainter {
  const _SwooshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Path curve = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height,
        size.width,
        size.height,
      );
    final Path fill = Path.from(curve)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = const Color(0xFF8E0A15));
    canvas.drawPath(
      curve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFD9A441),
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter oldDelegate) => false;
}
