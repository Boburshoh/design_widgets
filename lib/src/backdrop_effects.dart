import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderBox;

import 'backdrop_painter.dart';
import 'blur_quality.dart';
import 'corner_radius.dart';
import 'effect.dart';
import 'glass_drawing.dart';
import 'paints.dart' show paintBackgroundBlur;
import 'pixel_grid.dart' show screenPixelOf;
import 'shape_geometry.dart';

/// The glass settings and the box that draws them along a shape's outline.
typedef BackdropGlass = ({Glass effect, ShapeGeometry geometry, RenderBox owner});

final ui.Paint _glassMaskPaint = ui.Paint()..color = const ui.Color(0xFFFFFFFF);

/// Paints blur using [below] and then glass using [glassBelow] when supplied.
/// The blur's output follows [outline] within [box] and can sample a separate [blurSampleBounds].
/// The glass uses its own geometry for the bevel.
void paintBackdrop(
  ui.Canvas canvas,
  BackdropPainter below, {
  required ui.Rect box,
  required ui.Path Function() outline,
  required BlurPass pass,
  BackgroundBlur? blur,
  ui.Rect? blurSampleBounds,
  BackdropGlass? glass,
  BackdropPainter? glassBelow,
  GlassHeightMapCache? glassMaps,
}) {
  if (blur != null) {
    paintBackgroundBlur(canvas, blur, box, outline(), below, pass: pass, sampleBounds: blurSampleBounds);
  }
  if (glass case (:final effect, :final geometry, :final owner)) {
    final RoundedBoxGeometry? rounded = geometry.roundedBox;
    final ui.Path? coverage = rounded == null ? geometry.closedOutline : null;
    if (rounded == null && coverage == null) return;
    final (:radius, :smoothing) = rounded?.glassCorners ?? (radius: CornerRadius.zero, smoothing: 0);
    paintGlass(
      canvas,
      effect,
      box: box,
      cornerRadius: radius,
      cornerSmoothing: smoothing,
      below: glassBelow ?? below,
      pixel: screenPixelOf(owner),
      transform: owner.getTransformTo(null),
      clip: rounded?.glassClip,
      paintCoverage: coverage == null ? null : (ui.Canvas mask) => mask.drawPath(coverage, _glassMaskPaint),
      coverageBounds: coverage?.getBounds(),
      heightMaps: glassMaps,
    );
  }
}
