import 'dart:async';

import 'package:dmst_core/dmst_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/api.dart';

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

/// A published announcement from the admin CMS (with an optional image).
class HomeAnnouncement {
  const HomeAnnouncement({
    required this.title,
    required this.body,
    this.imageUrl,
  });
  factory HomeAnnouncement.fromJson(Map<String, dynamic> j) => HomeAnnouncement(
    title: Json.string(j, 'title'),
    body: Json.string(j, 'body'),
    imageUrl: reachableFileUrl(Json.stringOrNull(j, 'imageUrl')),
  );
  final String title;
  final String body;
  final String? imageUrl;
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
      slides: slides.isEmpty
          ? fallbackSlides
          : slides.take(2).toList(growable: false),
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

  /// Live announcements, pinned first; shown as a sliding strip.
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

/// Premium home page: hero slider over the Vidhana Soudha artwork, then
/// About Us, Vision and Mission feature cards, then announcements.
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
        ref.invalidate(homeContentProvider);
        await ref.read(homeContentProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        children: <Widget>[
          _SlideStrip(slides: content.slides),
          const SizedBox(height: 14),
          _AboutCard(body: content.aboutBody, imageUrl: content.aboutImageUrl),
          if (content.announcements.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _AnnouncementSlider(items: content.announcements),
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 12),
          _HeadedCard(
            title: content.visionTitle,
            body: content.visionBody,
            imageUrl: content.visionImageUrl,
            imageOnLeft: false,
          ),
          const SizedBox(height: 12),
          _HeadedCard(
            title: content.missionTitle,
            body: content.missionBody,
            imageUrl: content.missionImageUrl,
            imageOnLeft: true,
          ),
        ],
      ),
    );
  }
}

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
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_controller.hasClients || widget.slides.length < 2) return;
      _controller.animateToPage(
        (_index + 1) % widget.slides.length,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      AspectRatio(
        aspectRatio: 16 / 8.5,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.slides.length,
          onPageChanged: (int i) => setState(() => _index = i),
          itemBuilder: (_, int i) => _SlideCard(slide: widget.slides[i]),
        ),
      ),
      const SizedBox(height: 8),
      _Dots(count: widget.slides.length, index: _index),
    ],
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: <Widget>[
      for (int i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: i == index ? 20 : 7,
          height: 7,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: i == index ? Brand.maroon : Brand.gold,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
    ],
  );
}

/// Hero slide: admin image (or the Vidhana Soudha artwork) with the title
/// and text on a maroon fade, framed in gold.
class _SlideCard extends StatelessWidget {
  const _SlideCard({required this.slide});
  final HomeSlide slide;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 2),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Brand.gold, width: 2),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
      ),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x337E030D),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (slide.imageUrl != null)
          Image.network(
            slide.imageUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Image(
              image: Brand.footer,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          )
        else
          const Image(
            image: Brand.footer,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[
                Color(0xF04C0301),
                Color(0x994C0301),
                Color(0x104C0301),
              ],
              stops: <double>[0, 0.55, 1],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                t(context, slide.title),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamilyFallback: Brand.serifFallback,
                  fontSize: 22,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: Brand.gold,
                  shadows: <Shadow>[
                    Shadow(color: Color(0x80000000), blurRadius: 4),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 2,
                margin: const EdgeInsets.symmetric(vertical: 8),
                color: Brand.gold,
              ),
              Flexible(
                child: Text(
                  t(context, slide.body),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.3,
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

const BoxDecoration _whiteCard = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(18)),
  border: Border.fromBorderSide(
    BorderSide(color: Color(0xFFE9C98A), width: 1.2),
  ),
  boxShadow: <BoxShadow>[
    BoxShadow(color: Color(0x1A7E030D), blurRadius: 10, offset: Offset(0, 3)),
  ],
);

const TextStyle _cardTitle = TextStyle(
  fontFamilyFallback: Brand.serifFallback,
  fontSize: 23,
  fontWeight: FontWeight.w800,
  color: Brand.maroon,
);

const TextStyle _cardBody = TextStyle(
  fontSize: 14,
  height: 1.4,
  color: Brand.ink,
);

/// The admin's picture for a home card; the Vidhana Soudha artwork until
/// one is uploaded.
class _CardImage extends StatelessWidget {
  const _CardImage(this.url);
  final String? url;
  @override
  Widget build(BuildContext context) {
    const Widget fallback = Image(image: Brand.footer, fit: BoxFit.cover);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: url == null
          ? fallback
          : Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

/// About Us: picture on the left; serif title, gold rule and text on the right.
class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.body, required this.imageUrl});
  final String body;
  final String? imageUrl;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: _whiteCard,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            flex: 5,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 120),
              child: _CardImage(imageUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 7,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(t(context, 'About Us'), style: _cardTitle),
                  Container(
                    width: 44,
                    height: 2,
                    margin: const EdgeInsets.only(top: 3, bottom: 7),
                    color: Brand.gold,
                  ),
                  Text(t(context, body), style: _cardBody),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Our Vision / Our Mission: centred serif heading on top; below it the
/// text beside a picture.
class _HeadedCard extends StatelessWidget {
  const _HeadedCard({
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.imageOnLeft,
  });
  final String title;
  final String body;
  final String? imageUrl;
  final bool imageOnLeft;

  @override
  Widget build(BuildContext context) {
    final Widget image = Expanded(
      flex: 5,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 92),
        child: _CardImage(imageUrl),
      ),
    );
    final Widget text = Expanded(
      flex: 7,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(t(context, body), style: _cardBody),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: _whiteCard,
      child: Column(
        children: <Widget>[
          Text(
            t(context, title),
            textAlign: TextAlign.center,
            style: _cardTitle,
          ),
          Container(
            width: 44,
            height: 2,
            margin: const EdgeInsets.only(top: 3, bottom: 10),
            color: Brand.gold,
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: imageOnLeft
                  ? <Widget>[image, const SizedBox(width: 12), text]
                  : <Widget>[text, const SizedBox(width: 12), image],
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin-managed announcements as auto-sliding image cards.
class _AnnouncementSlider extends StatefulWidget {
  const _AnnouncementSlider({required this.items});
  final List<HomeAnnouncement> items;
  @override
  State<_AnnouncementSlider> createState() => _AnnouncementSliderState();
}

class _AnnouncementSliderState extends State<_AnnouncementSlider> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients || widget.items.length < 2) return;
      _controller.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _open(HomeAnnouncement a) {
    showDialog<void>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        backgroundColor: Brand.cream,
        clipBehavior: Clip.antiAlias,
        contentPadding: EdgeInsets.zero,
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (a.imageUrl != null)
                Image.network(
                  a.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                child: Text(
                  a.title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Brand.maroon,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                child: Text(
                  a.body,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    color: Brand.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(
              t(context, 'Close'),
              style: const TextStyle(color: Brand.maroon),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      const Padding(
        padding: EdgeInsets.only(left: 4, bottom: 8),
        child: Row(
          children: <Widget>[
            Icon(Icons.campaign_rounded, color: Brand.maroon),
            SizedBox(width: 8),
            Text(
              'Announcements',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Brand.maroon,
              ),
            ),
          ],
        ),
      ),
      AspectRatio(
        aspectRatio: 16 / 9,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.items.length,
          onPageChanged: (int i) => setState(() => _index = i),
          itemBuilder: (_, int i) {
            final HomeAnnouncement a = widget.items[i];
            return GestureDetector(
              onTap: () => _open(a),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Brand.gold, width: 1.5),
                  gradient: const LinearGradient(
                    colors: <Color>[Brand.maroonBright, Brand.maroon],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (a.imageUrl != null)
                      Image.network(
                        a.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: <double>[0.45, 1],
                          colors: <Color>[Color(0x00000000), Color(0xCC2B0003)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            a.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Brand.gold,
                            ),
                          ),
                          if (a.imageUrl == null || a.body.isNotEmpty)
                            Text(
                              a.body,
                              maxLines: a.imageUrl == null ? 4 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      if (widget.items.length > 1) ...<Widget>[
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < widget.items.length; i++)
              Container(
                width: i == _index ? 20 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: i == _index ? Brand.maroon : Brand.gold,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
          ],
        ),
      ],
    ],
  );
}
