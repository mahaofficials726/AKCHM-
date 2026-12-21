import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/app_ui.dart';
import '../../shared/widgets/form_widgets.dart';
import '../../shared/widgets/state_views.dart';
import 'announcement_carousel.dart';
import 'home_shell.dart';

/// A single hero slide returned by `/public/home`.
class HomeSlide {
  const HomeSlide({required this.title, required this.body, this.imageUrl});

  factory HomeSlide.fromJson(Map<String, dynamic> j) => HomeSlide(
    title: Json.string(j, 'title'),
    body: Json.string(j, 'body'),
    imageUrl: reachableFileUrl(Json.stringOrNull(j, 'imageUrl')),
  );

  final String title;
  final String body;
  final String? imageUrl;
}

/// A published announcement from the admin CMS.
class HomeAnnouncement {
  const HomeAnnouncement({
    this.id = '',
    required this.title,
    required this.body,
    this.imageUrl,
    this.imageUrls = const <String>[],
    this.eventDate,
    this.location,
    this.pinned = false,
    this.publishedAt,
  });

  factory HomeAnnouncement.fromJson(Map<String, dynamic> j) {
    // `imageUrls` holds up to three images; older servers send `imageUrl`.
    final List<String> urls = <String>[
      for (final Object? u
          in j['imageUrls'] is List
              ? j['imageUrls'] as List
              : const <Object?>[])
        if (u is String && u.isNotEmpty) ?reachableFileUrl(u),
    ];
    final String? single = reachableFileUrl(Json.stringOrNull(j, 'imageUrl'));
    if (urls.isEmpty && single != null) urls.add(single);
    return HomeAnnouncement(
      id: Json.string(j, 'id'),
      title: Json.string(j, 'title'),
      body: Json.string(j, 'body'),
      imageUrl: urls.isEmpty ? null : urls.first,
      imageUrls: urls,
      eventDate: Json.date(j, 'eventDate'),
      location: (Json.stringOrNull(j, 'location') ?? '').trim().isEmpty
          ? null
          : Json.stringOrNull(j, 'location')!.trim(),
      pinned: Json.boolean(j, 'pinned'),
      publishedAt: Json.date(j, 'publishedAt'),
    );
  }

  final String id;
  final String title;
  final String body;

  /// First image, shown as the thumbnail.
  final String? imageUrl;

  /// Every image of the announcement (up to three).
  final List<String> imageUrls;

  /// Day of the event, when the admin set one.
  final DateTime? eventDate;

  /// Where it takes place, when the admin set it.
  final String? location;
  final bool pinned;
  final DateTime? publishedAt;
}

const List<HomeSlide> fallbackSlides = <HomeSlide>[
  HomeSlide(
    title: 'Unity · Welfare · Progress',
    body:
        'Bringing our communities together through unity, education, social welfare and community development.',
  ),
  HomeSlide(
    title: 'Together for a stronger community',
    body:
        'Accessible services, equal opportunities and support for all our people.',
  ),
];

const String _aboutText =
    'An organization bringing our communities together through unity, education, social welfare and community development.';
const String _visionText =
    'To build an educated, united and empowered community rooted in cultural values and equal opportunities.';
const String _missionText =
    'To provide accessible community services, promote welfare and education, and create opportunities for all our people.';

class HomeContent {
  const HomeContent({
    required this.slides,
    this.announcements = const <HomeAnnouncement>[],
    this.aboutBody = _aboutText,
    this.aboutImageUrl,
    this.visionTitle = 'Our Vision',
    this.visionBody = _visionText,
    this.visionImageUrl,
    this.missionTitle = 'Our Mission',
    this.missionBody = _missionText,
    this.missionImageUrl,
    this.loadFailed = false,
  });

  factory HomeContent.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> c = Json.map(j, 'content') ?? j;
    final List<HomeSlide> slides = Json.list(
      c,
      'slides',
      (Map<String, dynamic> x) => HomeSlide.fromJson(x),
    );
    final Map<String, dynamic> about =
        Json.map(c, 'about') ?? <String, dynamic>{};
    final Map<String, dynamic> vision =
        Json.map(c, 'vision') ?? <String, dynamic>{};
    final Map<String, dynamic> mission =
        Json.map(c, 'mission') ?? <String, dynamic>{};
    String text(Map<String, dynamic> m, String k, String fallback) {
      final String v = (Json.stringOrNull(m, k) ?? '').trim();
      return v.isEmpty ? fallback : v;
    }

    return HomeContent(
      slides: slides.isEmpty ? fallbackSlides : slides,
      announcements: Json.list(
        j,
        'announcements',
        (Map<String, dynamic> x) => HomeAnnouncement.fromJson(x),
      ),
      // The About block is read from every shape the CMS has used:
      // `aboutPreview` / `aboutImageUrl`, or an `about` object.
      aboutBody: text(
        c,
        'aboutPreview',
        text(about, 'body', text(about, 'description', _aboutText)),
      ),
      aboutImageUrl: reachableFileUrl(
        Json.stringOrNull(c, 'aboutImageUrl') ??
            Json.stringOrNull(about, 'imageUrl'),
      ),
      visionTitle: text(vision, 'title', 'Our Vision'),
      visionBody: text(vision, 'body', _visionText),
      visionImageUrl: reachableFileUrl(Json.stringOrNull(vision, 'imageUrl')),
      missionTitle: text(mission, 'title', 'Our Mission'),
      missionBody: text(mission, 'body', _missionText),
      missionImageUrl: reachableFileUrl(Json.stringOrNull(mission, 'imageUrl')),
    );
  }

  final List<HomeSlide> slides;

  /// Live published announcements, pinned first then newest.
  final List<HomeAnnouncement> announcements;

  final String aboutBody;
  final String? aboutImageUrl;
  final String visionTitle;
  final String visionBody;
  final String? visionImageUrl;
  final String missionTitle;
  final String missionBody;
  final String? missionImageUrl;

  /// True when the server could not be reached and the built-in text is
  /// shown instead of the admin's content.
  final bool loadFailed;
}

final FutureProvider<HomeContent> homeContentProvider =
    FutureProvider<HomeContent>((Ref ref) async {
      try {
        return HomeContent.fromJson(
          await ref.read(apiClientProvider).getMap('/public/home', auth: false),
        );
      } on Object {
        return const HomeContent(slides: fallbackSlides, loadFailed: true);
      }
    });

final FutureProvider<List<HomeAnnouncement>> allAnnouncementsProvider =
    FutureProvider<List<HomeAnnouncement>>((Ref ref) async {
      final Map<String, dynamic> data = await ref
          .read(apiClientProvider)
          .getMap('/public/announcements?page=1&pageSize=50', auth: false);
      return Json.list(
        data,
        'items',
        (Map<String, dynamic> x) => HomeAnnouncement.fromJson(x),
      );
    });

// ───────────────────────────── HomeTab ─────────────────────────────

/// Home page, top to bottom:
/// 1. Organization header (in HomeShell)
/// 2. Image slider
/// 3. Quick actions
/// 4. About Us
/// 5. Announcements
/// 6. Our Vision
/// 7. Our Mission
/// 8. Bottom navigation (in HomeShell)
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<HomeContent> async = ref.watch(homeContentProvider);
    final HomeContent? content = async.valueOrNull;
    return RefreshIndicator(
      color: Brand.maroon,
      onRefresh: () async {
        ref
          ..invalidate(brandLogoUrlProvider)
          ..invalidate(homeContentProvider)
          ..invalidate(allAnnouncementsProvider);
        await Future.wait<Object?>(<Future<Object?>>[
          ref.read(brandLogoUrlProvider.future),
          ref.read(homeContentProvider.future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Ui.page, 8, Ui.page, 28),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: content == null
                  ? const _HomeSkeleton()
                  : _HomeBody(
                      content: content,
                      onRetry: () => ref.invalidate(homeContentProvider),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.content, required this.onRetry});

  final HomeContent content;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    const Duration step = Duration(milliseconds: 60);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (content.loadFailed) ...<Widget>[
          NoticeBar(
            message: 'You are offline. Showing saved content.',
            actionLabel: 'Retry',
            onAction: onRetry,
          ),
          const SizedBox(height: 12),
        ],
        Reveal(child: _SlideStrip(slides: content.slides)),
        const SizedBox(height: Ui.section),
        Reveal(
          delay: step * 2,
          child: _AboutSection(
            body: content.aboutBody,
            imageUrl: content.aboutImageUrl,
          ),
        ),
        const SizedBox(height: Ui.section),
        Reveal(
          delay: step * 3,
          child: _AnnouncementsSection(items: content.announcements),
        ),
        const SizedBox(height: Ui.section),
        Reveal(
          delay: step * 4,
          child: _VisionMissionCard(
            title: content.visionTitle,
            body: content.visionBody,
            imageUrl: content.visionImageUrl,
            fallback: _VisionMissionCard.visionArt,
          ),
        ),
        const SizedBox(height: Ui.section),
        Reveal(
          delay: step * 5,
          child: _VisionMissionCard(
            title: content.missionTitle,
            body: content.missionBody,
            imageUrl: content.missionImageUrl,
            fallback: _VisionMissionCard.missionArt,
          ),
        ),
      ],
    );
  }
}

/// Placeholder layout while the first load is in progress.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const AspectRatio(
          aspectRatio: 16 / 9,
          child: Skeleton(radius: Ui.radius),
        ),
        const SizedBox(height: Ui.section),
        const Align(
          alignment: Alignment.centerLeft,
          child: Skeleton(width: 140, height: 22),
        ),
        const SizedBox(height: Ui.headingGap),
        const Skeleton(height: 132, radius: Ui.radius),
        const SizedBox(height: Ui.section),
        const Align(
          alignment: Alignment.centerLeft,
          child: Skeleton(width: 170, height: 22),
        ),
        const SizedBox(height: Ui.headingGap),
        const Skeleton(height: 210, radius: Ui.radius),
      ],
    );
  }
}

// ───────────────────────────── 2. Image slider ─────────────────────────────

class _SlideStrip extends StatefulWidget {
  const _SlideStrip({required this.slides});

  final List<HomeSlide> slides;

  @override
  State<_SlideStrip> createState() => _SlideStripState();
}

class _SlideStripState extends State<_SlideStrip> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant _SlideStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.slides.length && widget.slides.isNotEmpty) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_controller.hasClients || widget.slides.length < 2) return;
      _animateTo((_index + 1) % widget.slides.length);
    });
  }

  void _animateTo(int target) {
    if (!_controller.hasClients) return;
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  void _step(int delta) {
    if (widget.slides.length < 2) return;
    final int target =
        (_index + delta + widget.slides.length) % widget.slides.length;
    _startTimer();
    _animateTo(target);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool hasMultiple = widget.slides.length > 1;
    // A slide with an uploaded photo and a caption needs a little more
    // height, so the caption bar does not squeeze the photo.
    final bool anyCaptionedImage = widget.slides.any(
      (HomeSlide s) => s.title.trim().isNotEmpty || s.body.trim().isNotEmpty,
    );
    return Column(
      children: <Widget>[
        AspectRatio(
          aspectRatio: anyCaptionedImage ? 16 / 10.6 : 16 / 8.8,
          child: Stack(
            children: <Widget>[
              PageView.builder(
                controller: _controller,
                itemCount: widget.slides.length,
                onPageChanged: (int i) {
                  setState(() => _index = i);
                  _startTimer();
                },
                itemBuilder: (_, int i) => _SlideCard(slide: widget.slides[i]),
              ),
              if (hasMultiple) ...<Widget>[
                Positioned(
                  left: 10,
                  top: 0,
                  bottom: anyCaptionedImage ? 54 : 0,
                  child: Center(
                    child: _SliderArrow(
                      icon: Icons.chevron_left_rounded,
                      tooltip: t(context, 'Previous slide'),
                      onTap: () => _step(-1),
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 0,
                  bottom: anyCaptionedImage ? 54 : 0,
                  child: Center(
                    child: _SliderArrow(
                      icon: Icons.chevron_right_rounded,
                      tooltip: t(context, 'Next slide'),
                      onTap: () => _step(1),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (hasMultiple) ...<Widget>[
          const SizedBox(height: 12),
          _Dots(
            count: widget.slides.length,
            index: _index,
            onTap: (int i) {
              _startTimer();
              _animateTo(i);
            },
          ),
        ],
      ],
    );
  }
}

class _SliderArrow extends StatelessWidget {
  const _SliderArrow({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xE6FFFFFF),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: const Color(0x55000000),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, color: Brand.maroon, size: 22),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index, required this.onTap});

  final int count;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: <Widget>[
      for (int i = 0; i < count; i++)
        GestureDetector(
          onTap: () => onTap(i),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOut,
              width: i == index ? 22 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == index ? Brand.maroon : const Color(0xFFE6C89A),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
          ),
        ),
    ],
  );
}

/// One slide.
///
/// Uploaded photos are shown in their original colours with no overlay; a
/// caption, when present, sits in a bar below the photo. Slides without a
/// photo show the title over the Vidhana Soudha artwork.
class _SlideCard extends StatelessWidget {
  const _SlideCard({required this.slide});

  final HomeSlide slide;

  @override
  Widget build(BuildContext context) {
    final bool hasTitle = slide.title.trim().isNotEmpty;
    final bool hasBody = slide.body.trim().isNotEmpty;
    final bool hasCaption = hasTitle || hasBody;
    const Widget artwork = Image(
      image: Brand.footer,
      fit: BoxFit.cover,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.high,
    );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1),
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: Ui.radius,
        boxShadow: Ui.shadow,
      ),
      foregroundDecoration: const BoxDecoration(
        borderRadius: Ui.radius,
        border: Border.fromBorderSide(
          BorderSide(color: Color(0x66F1AF35), width: 1.2),
        ),
      ),
      // Every slide shows its picture in full colour (the admin's photo, else
      // the Vidhana Soudha artwork) with no dark overlay; the caption sits in a
      // clean bar below it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: NetImage(url: slide.imageUrl, fallback: artwork),
          ),
          if (hasCaption)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (hasTitle)
                    Text(
                      t(context, slide.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Ui.heading.copyWith(fontSize: 15.5),
                    ),
                  if (hasBody) ...<Widget>[
                    if (hasTitle) const SizedBox(height: 2),
                    Text(
                      t(context, slide.body),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Ui.caption.copyWith(color: Brand.ink),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── 4. About Us ─────────────────────────────

/// Heading above a card with the admin's About image beside its text.
class _AboutSection extends StatelessWidget {
  const _AboutSection({required this.body, required this.imageUrl});

  final String body;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    const Widget artwork = Image(
      image: Brand.footer,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionHeader(title: 'About Us'),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 5,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 124),
                    child: ClipRRect(
                      borderRadius: Ui.radiusSmall,
                      child: NetImage(url: imageUrl, fallback: artwork),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 7,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(t(context, body), style: Ui.body),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── 5. Announcements ─────────────────────────────

void _openAnnouncement(BuildContext context, HomeAnnouncement a) {
  showDialog<void>(
    context: context,
    builder: (BuildContext c) => Dialog(
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      shape: const RoundedRectangleBorder(borderRadius: Ui.radius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (a.imageUrls.isNotEmpty) _Gallery(urls: a.imageUrls),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (a.pinned || a.publishedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (a.pinned) const _PinnedBadge(),
                            if (a.publishedAt != null)
                              _DateLabel(date: a.publishedAt!),
                          ],
                        ),
                      ),
                    Text(a.title, style: Ui.heading.copyWith(height: 1.25)),
                    const SizedBox(height: 10),
                    Text(a.body, style: Ui.body),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(c),
                    style: TextButton.styleFrom(
                      foregroundColor: Brand.maroon,
                      minimumSize: const Size(72, 44),
                    ),
                    child: Text(
                      t(context, 'Close'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void _openAllAnnouncements(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AllAnnouncementsSheet(
      onOpenDetail: (HomeAnnouncement a) => _openAnnouncement(context, a),
    ),
  );
}

class _AnnouncementsSection extends StatelessWidget {
  const _AnnouncementsSection({required this.items});

  final List<HomeAnnouncement> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          title: 'Announcements',
          actionLabel: 'View All',
          onAction: () => _openAllAnnouncements(context),
        ),
        if (items.isEmpty)
          const AppCard(
            padding: EdgeInsets.zero,
            child: EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No announcements yet.',
              message: 'New announcements will appear here.',
            ),
          )
        else
          AnnouncementCarousel(
            items: items,
            onOpen: (HomeAnnouncement a) => _openAnnouncement(context, a),
          ),
      ],
    );
  }
}

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile({required this.item, required this.onTap});

  final HomeAnnouncement item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const Widget placeholder = ColoredBox(
      color: Ui.tint,
      child: Center(
        child: Icon(Icons.campaign_outlined, color: Brand.maroon, size: 28),
      ),
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius: Ui.radiusSmall,
              child: SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    NetImage(url: item.imageUrl, fallback: placeholder),
                    if (item.imageUrls.length > 1)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: _ImageCount(item.imageUrls.length),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (item.pinned)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 5),
                      child: _PinnedBadge(),
                    ),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Ui.title.copyWith(fontSize: 15.5),
                  ),
                  if (item.body.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Ui.body.copyWith(
                        fontSize: 13.5,
                        height: 1.4,
                        color: Brand.inkMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (item.publishedAt != null)
                        _DateLabel(date: item.publishedAt!),
                      Text(
                        '${t(context, 'View Details')} ›',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Brand.maroon,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "3" with a photos icon: how many images an announcement has.
class _ImageCount extends StatelessWidget {
  const _ImageCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xB3000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.photo_library_outlined,
            size: 11,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// The images of an announcement: swipe between them; dots show the place.
class _Gallery extends StatefulWidget {
  const _Gallery({required this.urls});

  final List<String> urls;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Widget broken = ColoredBox(
      color: Ui.tint,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Brand.inkMuted,
          size: 30,
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Ui.tint),
          PageView.builder(
            controller: _controller,
            itemCount: widget.urls.length,
            onPageChanged: (int i) => setState(() => _index = i),
            // The whole picture is shown, never cropped.
            itemBuilder: (_, int i) => NetImage(
              url: widget.urls[i],
              fit: BoxFit.contain,
              fallback: broken,
            ),
          ),
          if (widget.urls.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xCCFFFFFF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _Dots(
                    count: widget.urls.length,
                    index: _index,
                    onTap: (int i) => _controller.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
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

class _PinnedBadge extends StatelessWidget {
  const _PinnedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Brand.creamSelected,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.push_pin_rounded, size: 12, color: Brand.maroon),
          const SizedBox(width: 4),
          Text(
            t(context, 'Pinned'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Brand.maroon,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateLabel extends StatelessWidget {
  const _DateLabel({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(
          Icons.calendar_today_outlined,
          size: 12.5,
          color: Brand.inkMuted,
        ),
        const SizedBox(width: 4),
        Text(DateField.format(date.toLocal()), style: Ui.caption),
      ],
    );
  }
}

class _AllAnnouncementsSheet extends ConsumerWidget {
  const _AllAnnouncementsSheet({required this.onOpenDetail});

  final ValueChanged<HomeAnnouncement> onOpenDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<HomeAnnouncement>> list = ref.watch(
      allAnnouncementsProvider,
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scroll) => Column(
        children: <Widget>[
          Container(
            width: 42,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFD5BFB8),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(t(context, 'Announcements'), style: Ui.heading),
                ),
                IconButton(
                  tooltip: t(context, 'Close'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Brand.maroon),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Ui.hairline),
          Expanded(
            child: list.when(
              skipLoadingOnRefresh: false,
              loading: () => ListView(
                controller: scroll,
                padding: const EdgeInsets.all(Ui.page),
                children: const <Widget>[
                  Skeleton(height: 84, radius: Ui.radiusSmall),
                  SizedBox(height: 12),
                  Skeleton(height: 84, radius: Ui.radiusSmall),
                  SizedBox(height: 12),
                  Skeleton(height: 84, radius: Ui.radiusSmall),
                ],
              ),
              error: (_, _) => Center(
                child: SingleChildScrollView(
                  controller: scroll,
                  child: ErrorState(
                    onRetry: () => ref.invalidate(allAnnouncementsProvider),
                  ),
                ),
              ),
              data: (List<HomeAnnouncement> items) {
                if (items.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      controller: scroll,
                      child: const EmptyState(
                        icon: Icons.campaign_outlined,
                        title: 'No announcements yet.',
                        message: 'New announcements will appear here.',
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(2, 4, 2, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    indent: 14,
                    endIndent: 14,
                    color: Ui.hairline,
                  ),
                  itemBuilder: (_, int i) => _AnnouncementTile(
                    item: items[i],
                    onTap: () => onOpenDetail(items[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────── 6 & 7. Our Vision / Our Mission ─────────────────────

/// Our Vision / Our Mission: the heading above the card; inside it a picture
/// (the admin's image, else the organisation artwork) and the text under a
/// gold ornament, on a soft cream card.
class _VisionMissionCard extends StatelessWidget {
  const _VisionMissionCard({
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.fallback,
  });

  final String title;
  final String body;
  final String? imageUrl;
  final Widget fallback;

  /// Default Vision picture: the Vidhana Soudha artwork.
  static const Widget visionArt = DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
      ),
    ),
    child: Image(
      image: Brand.footer,
      fit: BoxFit.cover,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.high,
    ),
  );

  /// Default Mission picture: the organisation emblem on its own maroon.
  static const Widget missionArt = ColoredBox(
    color: Brand.logoBackground,
    child: Padding(
      padding: EdgeInsets.all(10),
      child: Image(
        image: Brand.logo,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(title: title),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            borderRadius: Ui.radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Colors.white, Color(0xFFFFF6E6)],
            ),
            border: Border.fromBorderSide(BorderSide(color: Color(0xFFEBCB8F))),
            boxShadow: Ui.shadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 16 / 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    NetImage(url: imageUrl, fallback: fallback),
                    // A thin gold line where the picture meets the text.
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        height: 3,
                        width: double.infinity,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[
                                Color(0xFFC8902E),
                                Brand.gold,
                                Color(0xFFC8902E),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  children: <Widget>[
                    const _GoldOrnament(),
                    const SizedBox(height: 12),
                    Text(
                      t(context, body),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamilyFallback: Brand.serifFallback,
                        fontSize: 15.5,
                        height: 1.6,
                        fontStyle: FontStyle.italic,
                        color: Brand.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Gold line — diamond — gold line.
class _GoldOrnament extends StatelessWidget {
  const _GoldOrnament();

  @override
  Widget build(BuildContext context) {
    Widget line(List<Color> c) => Container(
      width: 56,
      height: 1.4,
      decoration: BoxDecoration(gradient: LinearGradient(colors: c)),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        line(const <Color>[Color(0x00C8902E), Color(0xFFC8902E)]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: 7,
              height: 7,
              color: const Color(0xFFD9A441),
            ),
          ),
        ),
        line(const <Color>[Color(0xFFC8902E), Color(0x00C8902E)]),
      ],
    );
  }
}
