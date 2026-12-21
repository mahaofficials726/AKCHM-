import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/brand.dart';
import '../../shared/i18n.dart';
import '../../shared/widgets/form_widgets.dart';
import '../../shared/widgets/state_views.dart';
import 'home_tab.dart';

/// Home-page announcements as a swipeable row of banner cards: the photo on
/// the left; on the right, over a cream panel with a curved gold edge, the
/// title in a maroon pill, the date and place, the first lines of the text, a
/// gold ornament and a "View Details" button. Dots show the position.
class AnnouncementCarousel extends StatefulWidget {
  /// Creates the carousel.
  const AnnouncementCarousel({
    super.key,
    required this.items,
    required this.onOpen,
  });

  /// Published announcements, pinned first.
  final List<HomeAnnouncement> items;

  /// Opens one announcement in full.
  final ValueChanged<HomeAnnouncement> onOpen;

  @override
  State<AnnouncementCarousel> createState() => _AnnouncementCarouselState();
}

class _AnnouncementCarouselState extends State<AnnouncementCarousel> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_controller.hasClients || widget.items.length < 2) {
        return;
      }
      _controller.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void didUpdateWidget(covariant AnnouncementCarousel old) {
    super.didUpdateWidget(old);
    if (_index >= widget.items.length && widget.items.isNotEmpty) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<HomeAnnouncement> items = widget.items;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // The card keeps the design's proportions (about 2 : 1), within limits.
        final double height = (box.maxWidth * 0.5).clamp(176.0, 300.0);
        return Column(
          children: <Widget>[
            SizedBox(
              height: height,
              child: PageView.builder(
                controller: _controller,
                itemCount: items.length,
                onPageChanged: (int i) {
                  setState(() => _index = i);
                  _restart();
                },
                itemBuilder: (_, int i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: AnnouncementBanner(
                    item: items[i],
                    onOpen: () => widget.onOpen(items[i]),
                  ),
                ),
              ),
            ),
            if (items.length > 1) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < items.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _restart();
                        _controller.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeInOut,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _index
                                ? Brand.maroon
                                : const Color(0xFFEBD3B0),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One announcement card in the banner design.
class AnnouncementBanner extends StatelessWidget {
  /// Creates the card.
  const AnnouncementBanner({
    super.key,
    required this.item,
    required this.onOpen,
  });

  /// The announcement.
  final HomeAnnouncement item;

  /// Opens it in full.
  final VoidCallback onOpen;

  static const Color _goldLight = Color(0xFFF6D58A);
  static const Color _goldDeep = Color(0xFFC8902E);

  @override
  Widget build(BuildContext context) {
    final DateTime? when = item.eventDate ?? item.publishedAt?.toLocal();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double h = box.maxHeight;
        // Sizes follow the card width so the layout holds from 320 dp phones
        // to tablets.
        final double k = (w / 480).clamp(0.68, 1.25);
        final double split = w * 0.46; // where the photo ends
        final Widget artwork = DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
            ),
          ),
          child: Center(
            child: Icon(
              Icons.campaign_rounded,
              size: 56 * k,
              color: Brand.gold,
            ),
          ),
        );
        return Semantics(
          button: true,
          label: item.title,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: const Color(0xFFFFF8EC),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x267E030D),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFFE9C27A),
                    width: 1.4,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    // Photo (the whole left part, slightly under the panel).
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: split + h * 0.18,
                      child: NetImage(url: item.imageUrl, fallback: artwork),
                    ),
                    if (item.pinned)
                      Positioned(left: 10, top: 10, child: _PinnedTag(k: k)),
                    if (item.imageUrls.length > 1)
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: _Count(item.imageUrls.length),
                      ),
                    // Cream panel with a curved, gold-edged left side.
                    Positioned.fill(
                      child: CustomPaint(painter: _PanelPainter(split: split)),
                    ),
                    Positioned(
                      left: split + h * 0.16,
                      right: 12 * k,
                      top: 0,
                      bottom: 0,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _Pill(
                            text: item.title,
                            fontSize: 17 * k,
                            maroonEdge: false,
                          ),
                          if (when != null || item.location != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (when != null) ...<Widget>[
                                    Icon(
                                      Icons.calendar_month_rounded,
                                      size: 19 * k,
                                      color: Brand.maroon,
                                    ),
                                    SizedBox(width: 5 * k),
                                    Text(
                                      DateField.format(when),
                                      style: TextStyle(
                                        fontSize: 15 * k,
                                        fontWeight: FontWeight.w800,
                                        color: Brand.ink,
                                      ),
                                    ),
                                  ],
                                  if (when != null && item.location != null)
                                    Container(
                                      width: 1.4,
                                      height: 18 * k,
                                      margin: EdgeInsets.symmetric(
                                        horizontal: 9 * k,
                                      ),
                                      color: Brand.ink.withValues(alpha: 0.55),
                                    ),
                                  if (item.location != null) ...<Widget>[
                                    Icon(
                                      Icons.location_on_rounded,
                                      size: 19 * k,
                                      color: Brand.maroon,
                                    ),
                                    SizedBox(width: 3 * k),
                                    Text(
                                      item.location!,
                                      style: TextStyle(
                                        fontSize: 15 * k,
                                        fontWeight: FontWeight.w800,
                                        color: Brand.ink,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          if (item.body.trim().isNotEmpty)
                            Text(
                              item.body.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamilyFallback: Brand.serifFallback,
                                fontStyle: FontStyle.italic,
                                fontSize: 14.5 * k,
                                height: 1.3,
                                color: Brand.maroon,
                              ),
                            ),
                          _Ornament(width: 150 * k),
                          _Button(
                            label: t(context, 'View Details'),
                            fontSize: 16 * k,
                            onTap: onOpen,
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
      },
    );
  }
}

/// Paints the cream panel whose left edge bows into the photo, with a gold
/// edge line.
class _PanelPainter extends CustomPainter {
  const _PanelPainter({required this.split});

  final double split;

  Path _edge(Size s) {
    final double bulge = s.height * 0.16;
    return Path()
      ..moveTo(split + bulge, 0)
      ..quadraticBezierTo(split - bulge, s.height / 2, split + bulge, s.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Path panel = Path.from(_edge(size))
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      panel,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFFAF1), Color(0xFFFBEBD0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      _edge(size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AnnouncementBanner._goldLight,
            AnnouncementBanner._goldDeep,
            AnnouncementBanner._goldLight,
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.split != split;
}

/// Maroon pill with a thin gold edge (the title).
class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.fontSize,
    required this.maroonEdge,
  });

  final String text;
  final double fontSize;
  final bool maroonEdge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.95,
        vertical: fontSize * 0.32,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Brand.maroonBright, Brand.maroonDeep],
        ),
        border: Border.all(color: const Color(0xFFE9C27A), width: 1.2),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          height: 1.15,
        ),
      ),
    );
  }
}

/// Gold line — diamond — gold line.
class _Ornament extends StatelessWidget {
  const _Ornament({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    Widget line(bool left) => Expanded(
      child: Container(
        height: 1.4,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: left
                ? const <Color>[Color(0x00C8902E), Color(0xFFC8902E)]
                : const <Color>[Color(0xFFC8902E), Color(0x00C8902E)],
          ),
        ),
      ),
    );
    return SizedBox(
      width: width,
      child: Row(
        children: <Widget>[
          line(true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                width: 7,
                height: 7,
                color: const Color(0xFFD9A441),
              ),
            ),
          ),
          line(false),
        ],
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.fontSize,
    required this.onTap,
  });

  final String label;
  final double fontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: fontSize * 1.3,
            vertical: fontSize * 0.5,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF8E0A15), Brand.maroonDeep],
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x404C0301),
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(width: fontSize * 0.45),
              Icon(
                Icons.arrow_forward_rounded,
                size: fontSize * 1.1,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinnedTag extends StatelessWidget {
  const _PinnedTag({required this.k});

  final double k;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 3 * k),
      decoration: BoxDecoration(
        color: Brand.creamSelected,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.gold, width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.push_pin_rounded, size: 12 * k, color: Brand.maroon),
          SizedBox(width: 3 * k),
          Text(
            t(context, 'Pinned'),
            style: TextStyle(
              fontSize: 11.5 * k,
              fontWeight: FontWeight.w800,
              color: Brand.maroon,
            ),
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xB3000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.photo_library_outlined,
            size: 12,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
