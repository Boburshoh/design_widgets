import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'backdrop_paint_scope.dart';
import 'effect_drawing.dart';
import 'offscreen_picture.dart';
import 'pixel_grid.dart';

/// Draws an already captured child at an offset.
typedef CapturedPaint = void Function(ui.Canvas canvas, Offset offset);

/// Supplies [paint] with a pixel-aligned snapshot of [child].
void paintCaptured(
  PaintingContext context,
  RenderBox child,
  Offset offset,
  Rect bounds, {
  required double pixel,
  bool refine = false,
  required void Function(ui.Canvas canvas, CapturedPaint draw) paint,
}) {
  final PixelGrid? grid = PixelGrid.over(context.canvas, bounds, pixel: pixel);
  if (grid == null) return context.paintChild(child, offset);
  final PixelGrid source = refine ? grid.refined(2) : grid;
  final ui.Image image = source.capture(ContextDrawing(context, (PaintingContext c) => c.paintChild(child, offset)));
  try {
    paint(context.canvas, (ui.Canvas canvas, Offset at) {
      final Offset shift = at - offset;
      canvas
        ..save()
        ..translate(shift.dx, shift.dy);
      source.put(canvas, image, ui.Paint());
      canvas.restore();
    });
  } finally {
    image.dispose();
  }
}

/// Requests a repaint while a child with its own layers is captured.
mixin RefreshesCapture on RenderProxyBox {
  final OffscreenRefresh _captureRefresh = OffscreenRefresh();

  /// Updates whether this paint is capturing a child's layers.
  void refreshCapture(PaintingContext context, bool capture) {
    if (omittedBackdropEffectsIn(context) != .none) return;
    _captureRefresh.update(capture, markNeedsPaint);
  }

  @override
  void detach() {
    _captureRefresh.cancel();
    super.detach();
  }
}
