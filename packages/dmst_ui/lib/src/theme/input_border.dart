import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../tokens/spacing.dart';

/// Outline input border that can paint a soft focus ring outside the field.
class DmstInputBorder extends OutlineInputBorder {
  /// Creates a border; a transparent [ringColor] paints no ring.
  const DmstInputBorder({
    super.borderSide,
    super.borderRadius = DmstRadius.brMd,
    this.ringColor = const Color(0x00000000),
    this.ringWidth = 3,
  });

  /// Colour of the focus halo.
  final Color ringColor;

  /// Thickness of the focus halo.
  final double ringWidth;

  @override
  DmstInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
    Color? ringColor,
    double? ringWidth,
  }) =>
      DmstInputBorder(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
        ringColor: ringColor ?? this.ringColor,
        ringWidth: ringWidth ?? this.ringWidth,
      );

  @override
  DmstInputBorder scale(double t) => DmstInputBorder(
        borderSide: borderSide.scale(t),
        borderRadius: borderRadius * t,
        ringColor: ringColor,
        ringWidth: ringWidth * t,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is OutlineInputBorder) {
      final Color fromRing =
          a is DmstInputBorder ? a.ringColor : ringColor.withValues(alpha: 0);
      return DmstInputBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        ringColor: Color.lerp(fromRing, ringColor, t)!,
        ringWidth: lerpDouble(
          a is DmstInputBorder ? a.ringWidth : ringWidth,
          ringWidth,
          t,
        )!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is OutlineInputBorder) {
      final Color toRing =
          b is DmstInputBorder ? b.ringColor : ringColor.withValues(alpha: 0);
      return DmstInputBorder(
        borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        ringColor: Color.lerp(ringColor, toRing, t)!,
        ringWidth: lerpDouble(
          ringWidth,
          b is DmstInputBorder ? b.ringWidth : ringWidth,
          t,
        )!,
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (ringColor.a > 0 && ringWidth > 0) {
      final RRect outer = borderRadius
          .toRRect(rect)
          .inflate(ringWidth / 2 + borderSide.width / 2);
      canvas.drawRRect(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth
          ..color = ringColor,
      );
    }
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DmstInputBorder &&
      other.borderSide == borderSide &&
      other.borderRadius == borderRadius &&
      other.ringColor == ringColor &&
      other.ringWidth == ringWidth;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius, ringColor, ringWidth);
}
