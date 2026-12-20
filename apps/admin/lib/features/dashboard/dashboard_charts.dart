import 'dart:math' as math;

import 'package:dmst_core/dmst_core.dart';
import 'package:dmst_ui/dmst_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'dashboard_models.dart';

class _Bucket {
  const _Bucket(this.label, this.shortLabel, this.value);

  /// "12 Dec 2026" or "Dec 2026".
  final String label;

  /// Axis label: "12 Dec" or "Dec 2026".
  final String shortLabel;
  final int value;
}

String _fullDate(DateTime d) => DmstFormat.date(DmstFormat.apiDate(d));

String _withoutYear(String date) {
  final int i = date.lastIndexOf(' ');
  return i < 0 ? date : date.substring(0, i);
}

String _withoutDay(String date) {
  final int i = date.indexOf(' ');
  return i < 0 ? date : date.substring(i + 1);
}

/// One bar per day; long ranges (over 92 days) are summed per month so the
/// bars stay readable.
List<_Bucket> _buckets(List<GrowthPoint> points) {
  if (points.length <= 92) {
    return <_Bucket>[
      for (final GrowthPoint p in points)
        _Bucket(_fullDate(p.date), _withoutYear(_fullDate(p.date)), p.count),
    ];
  }
  final List<_Bucket> out = <_Bucket>[];
  int? year;
  int? month;
  int sum = 0;
  DateTime? first;
  void flush() {
    if (first == null) return;
    final String label = _withoutDay(_fullDate(first));
    out.add(_Bucket(label, label, sum));
  }

  for (final GrowthPoint p in points) {
    if (p.date.year != year || p.date.month != month) {
      flush();
      year = p.date.year;
      month = p.date.month;
      first = p.date;
      sum = 0;
    }
    sum += p.count;
  }
  flush();
  return out;
}

int _niceMax(int max) {
  // The axis shows 0, half and the top value, so the top is twice a round step.
  for (final int step in const <int>[2, 5, 10, 25, 50, 100, 250, 500, 1000]) {
    if (max <= step * 2) return step * 2;
  }
  return (max / 2000).ceil() * 2000;
}

/// Registrations submitted over time: one series, one axis, bars from a
/// zero baseline. Hover or tap a bar for its exact value.
class RegistrationsTrendChart extends StatefulWidget {
  /// Creates the chart.
  const RegistrationsTrendChart({super.key, required this.points});

  /// Registrations per day, zero-filled.
  final List<GrowthPoint> points;

  @override
  State<RegistrationsTrendChart> createState() =>
      _RegistrationsTrendChartState();
}

class _RegistrationsTrendChartState extends State<RegistrationsTrendChart> {
  static const double _left = 36;
  static const double _bottom = 24;
  static const double _top = 8;
  int? _hover;

  void _point(Offset local, double width, int n) {
    final double slot = (width - _left) / n;
    final int i = ((local.dx - _left) / slot).floor();
    final int? next = i < 0 || i >= n ? null : i;
    if (next != _hover) setState(() => _hover = next);
  }

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    final List<_Bucket> buckets = _buckets(widget.points);
    final int total = buckets.fold(0, (int a, _Bucket b) => a + b.value);
    if (buckets.isEmpty || total == 0) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'No registrations were submitted in this period.',
            style: DmstTypography.body.copyWith(color: t.textSecondary),
          ),
        ),
      );
    }
    _Bucket peak = buckets.first;
    for (final _Bucket b in buckets) {
      if (b.value > peak.value) peak = b;
    }
    return Semantics(
      label:
          'Registrations submitted from ${buckets.first.label} to '
          '${buckets.last.label}: $total in total, most on ${peak.label} '
          '(${peak.value}).',
      child: SizedBox(
        height: 220,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) => MouseRegion(
            onHover: (PointerHoverEvent e) =>
                _point(e.localPosition, c.maxWidth, buckets.length),
            onExit: (_) => setState(() => _hover = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (TapDownDetails d) =>
                  _point(d.localPosition, c.maxWidth, buckets.length),
              child: CustomPaint(
                size: Size(c.maxWidth, 220),
                painter: _TrendPainter(
                  buckets: buckets,
                  hover: _hover,
                  tokens: t,
                  left: _left,
                  bottom: _bottom,
                  top: _top,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.buckets,
    required this.hover,
    required this.tokens,
    required this.left,
    required this.bottom,
    required this.top,
  });

  final List<_Bucket> buckets;
  final int? hover;
  final DmstTokens tokens;
  final double left;
  final double bottom;
  final double top;

  TextPainter _text(String s, TextStyle style) => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final DmstTokens t = tokens;
    final TextStyle axis = DmstTypography.caption.copyWith(
      color: t.textSecondary,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final double plotH = size.height - bottom - top;
    final double plotW = size.width - left;
    final int n = buckets.length;
    final int maxV = _niceMax(
      buckets.fold(0, (int a, _Bucket b) => math.max(a, b.value)),
    );

    // Recessive grid: three hairlines with their values.
    final Paint grid = Paint()
      ..color = t.border
      ..strokeWidth = 1;
    for (final int v in <int>[0, maxV ~/ 2, maxV]) {
      final double y = top + plotH - plotH * v / maxV;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      final TextPainter tp = _text('$v', axis);
      tp.paint(canvas, Offset(left - 8 - tp.width, y - tp.height / 2));
    }

    // Bars.
    final double slot = plotW / n;
    final double barW = math.max(2, math.min(24, slot - 2));
    final double radius = math.min(4, barW / 2);
    for (int i = 0; i < n; i++) {
      final int v = buckets[i].value;
      if (v == 0) continue;
      final double h = math.max(2, plotH * v / maxV);
      final double x = left + slot * i + (slot - barW) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, top + plotH - h, barW, h),
          topLeft: Radius.circular(radius),
          topRight: Radius.circular(radius),
        ),
        Paint()..color = i == hover ? t.electric : t.royal,
      );
    }

    // X labels: first, middle and last, kept inside the plot.
    final Set<int> ticks = <int>{0, if (n > 2) n ~/ 2, n - 1};
    for (final int i in ticks) {
      final TextPainter tp = _text(buckets[i].shortLabel, axis);
      final double centre = left + slot * i + slot / 2;
      final double x = (centre - tp.width / 2).clamp(
        left,
        math.max(left, size.width - tp.width),
      );
      tp.paint(canvas, Offset(x, size.height - bottom + 6));
    }

    // Hover read-out.
    final int? h = hover;
    if (h != null && h < n) {
      final _Bucket b = buckets[h];
      final TextPainter tp = _text(
        '${b.label}: ${b.value} ${b.value == 1 ? 'registration' : 'registrations'}',
        DmstTypography.caption.copyWith(color: t.textPrimary),
      );
      const double padX = 10;
      const double padY = 6;
      final double w = tp.width + padX * 2;
      final double hgt = tp.height + padY * 2;
      final double centre = left + slot * h + slot / 2;
      final double x = (centre - w / 2).clamp(
        left,
        math.max(left, size.width - w),
      );
      final double barTop = top + plotH - plotH * b.value / maxV;
      final double y = math.max(0, barTop - hgt - 6);
      final RRect box = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, hgt),
        const Radius.circular(DmstRadius.xs),
      );
      canvas.drawRRect(box, Paint()..color = t.surfaceRaised);
      canvas.drawRRect(
        box,
        Paint()
          ..color = t.border
          ..style = PaintingStyle.stroke,
      );
      tp.paint(canvas, Offset(x + padX, y + padY));
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.buckets != buckets || old.hover != hover || old.tokens != tokens;
}

/// Horizontal bars for a ranked breakdown (members by district or taluk).
/// Every row carries its name and value as text; the bar only shows scale.
class PlaceBars extends StatelessWidget {
  /// Creates the list.
  const PlaceBars({
    super.key,
    required this.items,
    required this.emptyText,
    this.onTap,
  });

  /// Rows, largest first.
  final List<PlaceCount> items;

  /// Shown when [items] is empty.
  final String emptyText;

  /// Opens the list behind a row; null makes rows plain text.
  final ValueChanged<PlaceCount>? onTap;

  @override
  Widget build(BuildContext context) {
    final DmstTokens t = context.dmst;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: DmstSpacing.sm),
        child: Text(
          emptyText,
          style: DmstTypography.body.copyWith(color: t.textSecondary),
        ),
      );
    }
    final int max = items.fold(1, (int a, PlaceCount p) => math.max(a, p.count));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final PlaceCount p in items)
          _row(context, p, p.count / max),
      ],
    );
  }

  Widget _row(BuildContext context, PlaceCount p, double share) {
    final DmstTokens t = context.dmst;
    final String name = p.district == null ? p.name : '${p.name}, ${p.district}';
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DmstTypography.body.copyWith(color: t.textPrimary),
            ),
          ),
          const SizedBox(width: DmstSpacing.sm),
          Expanded(
            flex: 5,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: math.max(2, c.maxWidth * share),
                  height: 8,
                  decoration: BoxDecoration(
                    color: t.royal,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              DmstFormat.number(p.count),
              textAlign: TextAlign.end,
              style: DmstTypography.monoNum.copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      label: 'Open approved registrations in ${p.name}',
      child: InkWell(
        borderRadius: DmstRadius.brXs,
        onTap: () => onTap!(p),
        child: row,
      ),
    );
  }
}
