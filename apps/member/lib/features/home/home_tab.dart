import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/api.dart';
import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/form_widgets.dart';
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
    this.pinned = false,
    this.publishedAt,
  });

  factory HomeAnnouncement.fromJson(Map<String, dynamic> j) => HomeAnnouncement(
    id: Json.string(j, 'id'),
    title: Json.string(j, 'title'),
    body: Json.string(j, 'body'),
    imageUrl: reachableFileUrl(Json.stringOrNull(j, 'imageUrl')),
    pinned: Json.boolean(j, 'pinned'),
    publishedAt: Json.date(j, 'publishedAt'),
  );

  final String id;
  final String title;
  final String body;
  final String? imageUrl;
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
  });

  factory HomeContent.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> c = Json.map(j, 'content') ?? j;
    final List<HomeSlide> slides = Json.list(
      c,
      'slides',
      (Map<String, dynamic> x) => HomeSlide.fromJson(x),
    );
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
      aboutBody: text(c, 'aboutPreview', _aboutText),
      aboutImageUrl: reachableFileUrl(Json.stringOrNull(c, 'aboutImageUrl')),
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
}

final FutureProvider<HomeContent> homeContentProvider =
    FutureProvider<HomeContent>((Ref ref) async {
      try {
        return HomeContent.fromJson(
          await ref.read(apiClientProvider).getMap('/public/home', auth: false),
        );
      } on Object {
        return const HomeContent(slides: fallbackSlides);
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

// ───────────────────────────── Shared Tokens ─────────────────────────────

const BorderRadius _cardRadius = BorderRadius.all(Radius.circular(18));

const BoxDecoration _premiumCard = BoxDecoration(
  color: Colors.white,
  borderRadius: _cardRadius,
  border: Border.fromBorderSide(
    BorderSide(color: Color(0xFFE7C787), width: 1.1),
  ),
  boxShadow: <BoxShadow>[
    BoxShadow(
      color: Color(0x147E030D),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ],
);

const TextStyle _sectionHeadingStyle = TextStyle(
  fontFamilyFallback: Brand.serifFallback,
  fontSize: 21,
  fontWeight: FontWeight.w800,
  color: Brand.maroon,
  height: 1.2,
);

const TextStyle _cardBodyStyle = TextStyle(
  fontSize: 14.5,
  height: 1.5,
  color: Brand.ink,
);

// ───────────────────────────── HomeTab ─────────────────────────────

/// Home page preserving approved branding, in the exact required order:
/// 1. Original Organization Header (in HomeShell)
/// 2. Homepage Image Slider
/// 3. About Us (separate heading above card)
/// 4. Announcements (full-width card)
/// 5. Our Vision (separate full-width card)
/// 6. Our Mission (separate full-width card)
/// 7. Bottom Navigation (in HomeShell)
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HomeContent content =
        ref.watch(homeContentProvider).valueOrNull ??
        const HomeContent(slides: fallbackSlides);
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
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // 2. Hero Slider
                  _SlideStrip(slides: content.slides),
                  const SizedBox(height: 18),

                  // 3. About Us (separate heading above preserved card layout)
                  _AboutSection(
                    body: content.aboutBody,
                    imageUrl: content.aboutImageUrl,
                  ),
                  const SizedBox(height: 18),

                  // 4. Announcements (immediately below About Us)
                  _AnnouncementsSection(items: content.announcements),
                  const SizedBox(height: 18),

                  // 5. Our Vision (separate full-width vertical card)
                  _VisionMissionCard(
                    title: content.visionTitle,
                    body: content.visionBody,
                    imageUrl: content.visionImageUrl,
                    icon: Icons.visibility_rounded,
                    illustrationKind: _IllustrationKind.vision,
                  ),
                  const SizedBox(height: 18),

                  // 6. Our Mission (separate full-width vertical card)
                  _VisionMissionCard(
                    title: content.missionTitle,
                    body: content.missionBody,
                    imageUrl: content.missionImageUrl,
                    icon: Icons.flag_rounded,
                    illustrationKind: _IllustrationKind.mission,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── 2. Hero Slider ─────────────────────────────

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
    // If any slide has an uploaded image with caption text, give the viewport
    // a little extra height so the photo stays crisp and un-obscured.
    final bool anyCaptionedImage = widget.slides.any(
      (HomeSlide s) =>
          s.imageUrl != null &&
          (s.title.trim().isNotEmpty || s.body.trim().isNotEmpty),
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
          const SizedBox(height: 10),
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
      color: const Color(0xD9FFFFFF),
      shape: const CircleBorder(
        side: BorderSide(color: Color(0x99E7C787), width: 1),
      ),
      elevation: 2,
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
  const _Dots({
    required this.count,
    required this.index,
    required this.onTap,
  });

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
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? Brand.maroon : const Color(0xFFE6C27D),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Hero slide card.
///
/// Uploaded images render at 100% original color and sharpness with NO faded
/// dark overlay. When caption text accompanies an uploaded image, it sits in
/// a clean bar below the photo. Fallback slides (no uploaded image) show the
/// Vidhana Soudha artwork cleanly framed.
class _SlideCard extends StatelessWidget {
  const _SlideCard({required this.slide});

  final HomeSlide slide;

  @override
  Widget build(BuildContext context) {
    final bool hasImage = slide.imageUrl != null;
    final bool hasTitle = slide.title.trim().isNotEmpty;
    final bool hasBody = slide.body.trim().isNotEmpty;
    final bool hasCaption = hasTitle || hasBody;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: _cardRadius,
        border: Border.all(color: Brand.gold, width: 1.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x227E030D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: hasImage
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: Image.network(
                    slide.imageUrl!,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const Image(
                      image: Brand.footer,
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomCenter,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                if (hasCaption)
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFFBF4),
                      border: Border(
                        top: BorderSide(color: Color(0xFFE7C787), width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (hasTitle)
                          Text(
                            t(context, slide.title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamilyFallback: Brand.serifFallback,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: Brand.maroon,
                              height: 1.2,
                            ),
                          ),
                        if (hasBody) ...<Widget>[
                          if (hasTitle) const SizedBox(height: 2),
                          Text(
                            t(context, slide.body),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: Brand.ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            )
          : Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
                    ),
                  ),
                ),
                const Image(
                  image: Brand.footer,
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomCenter,
                  filterQuality: FilterQuality.high,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: <Color>[
                        Color(0xD94C0301),
                        Color(0x734C0301),
                        Color(0x004C0301),
                      ],
                      stops: <double>[0, 0.52, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 14, 48, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (hasTitle)
                        Text(
                          t(context, slide.title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamilyFallback: Brand.serifFallback,
                            fontSize: 20,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: Brand.gold,
                          ),
                        ),
                      if (hasTitle && hasBody)
                        Container(
                          width: 40,
                          height: 2,
                          margin: const EdgeInsets.symmetric(vertical: 7),
                          color: Brand.gold,
                        ),
                      if (hasBody)
                        Flexible(
                          child: Text(
                            t(context, slide.body),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.32,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

// ───────────────────────────── 3. About Us ─────────────────────────────

/// Preserves the approved About Us design: separate heading above the card,
/// and image-beside-description layout inside the maroon/gold/cream card.
class _AboutSection extends StatelessWidget {
  const _AboutSection({required this.body, required this.imageUrl});

  final String body;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(t(context, 'About Us'), style: _sectionHeadingStyle),
              const SizedBox(height: 4),
              Container(
                width: 44,
                height: 2.5,
                decoration: BoxDecoration(
                  color: Brand.gold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _premiumCard,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 5,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 118),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: imageUrl == null
                          ? const Image(
                              image: Brand.footer,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                            )
                          : Image.network(
                              imageUrl!,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                              errorBuilder: (_, _, _) => const Image(
                                image: Brand.footer,
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 7,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(t(context, body), style: _cardBodyStyle),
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

// ───────────────────────────── 4. Announcements ─────────────────────────────

class _AnnouncementsSection extends StatelessWidget {
  const _AnnouncementsSection({required this.items});

  final List<HomeAnnouncement> items;

  void _openDetail(BuildContext context, HomeAnnouncement a) {
    showDialog<void>(
      context: context,
      builder: (BuildContext c) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        shape: const RoundedRectangleBorder(
          borderRadius: _cardRadius,
          side: BorderSide(color: Color(0xFFE7C787), width: 1.2),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (a.imageUrl != null)
                  Image.network(
                    a.imageUrl!,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (a.pinned || a.publishedAt != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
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
                      Text(
                        a.title,
                        style: const TextStyle(
                          fontFamilyFallback: Brand.serifFallback,
                          fontSize: 19,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: Brand.maroon,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        a.body,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: Brand.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text(
                        t(context, 'Close'),
                        style: const TextStyle(
                          color: Brand.maroon,
                          fontWeight: FontWeight.w700,
                        ),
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

  void _openAll(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AllAnnouncementsSheet(
        onOpenDetail: (HomeAnnouncement a) => _openDetail(context, a),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _premiumCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Clean maroon header bar
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
            decoration: const BoxDecoration(
              color: Brand.maroon,
              border: Border(
                bottom: BorderSide(color: Brand.gold, width: 1.8),
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.campaign_rounded,
                  color: Brand.gold,
                  size: 22,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    t(context, 'Announcements'),
                    style: const TextStyle(
                      fontFamilyFallback: Brand.serifFallback,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _openAll(context),
                  style: TextButton.styleFrom(
                    foregroundColor: Brand.gold,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        t(context, 'View All'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right_rounded, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Body
          Container(
            color: const Color(0xFFFFFDF9),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      t(context, 'No announcements yet.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Brand.inkMuted,
                      ),
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (int i = 0; i < items.length; i++) ...<Widget>[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: Color(0xFFF0E1C6),
                          ),
                        _AnnouncementTile(
                          item: items[i],
                          onTap: () => _openDetail(context, items[i]),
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

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile({required this.item, required this.onTap});

  final HomeAnnouncement item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Crisp thumbnail in original colors (zero faded overlay)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 84,
                height: 84,
                color: const Color(0xFFF9ECDA),
                child: item.imageUrl != null
                    ? Image.network(
                        item.imageUrl!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.campaign_outlined,
                            color: Brand.maroon,
                            size: 30,
                          ),
                        ),
                      )
                    : const Center(
                        child: Icon(
                          Icons.campaign_outlined,
                          color: Brand.maroon,
                          size: 30,
                        ),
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
                      padding: EdgeInsets.only(bottom: 4),
                      child: _PinnedBadge(),
                    ),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      color: Brand.maroon,
                    ),
                  ),
                  if (item.body.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.38,
                        color: Brand.ink,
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
                          fontWeight: FontWeight.w800,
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

class _PinnedBadge extends StatelessWidget {
  const _PinnedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Brand.creamSelected,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.gold, width: 0.9),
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
        Text(
          DateField.format(date.toLocal()),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Brand.inkMuted,
          ),
        ),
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
            padding: const EdgeInsets.fromLTRB(18, 4, 10, 10),
            child: Row(
              children: <Widget>[
                const Icon(Icons.campaign_rounded, color: Brand.maroon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t(context, 'Announcements'),
                    style: _sectionHeadingStyle,
                  ),
                ),
                IconButton(
                  tooltip: t(context, 'Close'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Brand.maroon),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE7C787)),
          Expanded(
            child: list.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Brand.maroon),
              ),
              error: (_, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(t(context, 'Something went wrong. Please try again.')),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.maroon,
                      ),
                      onPressed: () => ref.invalidate(allAnnouncementsProvider),
                      child: Text(t(context, 'Retry')),
                    ),
                  ],
                ),
              ),
              data: (List<HomeAnnouncement> items) {
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      t(context, 'No announcements yet.'),
                      style: const TextStyle(color: Brand.inkMuted),
                    ),
                  );
                }
                return ListView.separated(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    color: Color(0xFFF0E1C6),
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

// ───────────────────── 5 & 6. Our Vision / Our Mission ─────────────────────

enum _IllustrationKind { vision, mission }

/// Separate full-width vertical card for Our Vision and Our Mission.
class _VisionMissionCard extends StatelessWidget {
  const _VisionMissionCard({
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.icon,
    required this.illustrationKind,
  });

  final String title;
  final String body;
  final String? imageUrl;
  final IconData icon;
  final _IllustrationKind illustrationKind;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: _premiumCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Maroon header band with gold accent line
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Brand.maroon,
              border: Border(
                bottom: BorderSide(color: Brand.gold, width: 1.8),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0x28F1AF35),
                    shape: BoxShape.circle,
                    border: Border.all(color: Brand.gold, width: 1),
                  ),
                  child: Icon(icon, color: Brand.gold, size: 19),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    t(context, title),
                    style: const TextStyle(
                      fontFamilyFallback: Brand.serifFallback,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Warm cream / white full-width body
          Container(
            color: const Color(0xFFFFFDF9),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(t(context, body), style: _cardBodyStyle),
                const SizedBox(height: 14),
                if (imageUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, _, _) =>
                            _SectionIllustration(kind: illustrationKind),
                      ),
                    ),
                  )
                else
                  _SectionIllustration(kind: illustrationKind),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Distinct maroon/gold/cream supporting illustration shown when the admin
/// has not uploaded a custom Vision or Mission image.
class _SectionIllustration extends StatelessWidget {
  const _SectionIllustration({required this.kind});

  final _IllustrationKind kind;

  @override
  Widget build(BuildContext context) {
    final bool isVision = kind == _IllustrationKind.vision;
    return Container(
      height: 108,
      decoration: BoxDecoration(
        color: Brand.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7C787), width: 1),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // Subtle concentric ring accents
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Brand.gold.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: isVision ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isVision ? null : BorderRadius.circular(16),
              border: Border.all(color: Brand.gold, width: 1.5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x147E030D),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              isVision ? Icons.wb_sunny_outlined : Icons.track_changes_rounded,
              color: Brand.maroon,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }
}
