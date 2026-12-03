import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'backdrop_paint_scope.dart';
import 'effect_drawing.dart';
import 'offscreen_picture.dart';
import 'render_work_counts.dart';

/// The whole pixels a canvas lands its drawing of some bounds on, for drawing it away from the canvas by shaders and
/// putting it back unresampled: the canvas's own pixels, or finer where a drawing's pixels are, and coarser for a blur
/// past the shader's reach.
final class PixelGrid {
  PixelGrid._(this.toCanvas, this.toPixels, this.pixels, this.scale, this.unit, this._phase);

  final ui.Offset _phase;

  /// The grid over [bounds] on [canvas], for a drawing whose pixels are [pixel] long in [canvas]'s units, blurred
  /// by a blur whose taps end [cut] away in those units; null when it covers no pixel. [unit] overrides its density.
  /// [phase] offsets the sample grid in its own pixels.
  /// [transform] includes transforms held by compositing layers rather than by the recording canvas.
  static PixelGrid? over(
    ui.Canvas canvas,
    ui.Rect bounds, {
    required double pixel,
    double cut = 0,
    double? unit,
    ui.Offset phase = ui.Offset.zero,
    Matrix4? transform,
  }) {
    final Matrix4 toCanvas = transform?.clone() ?? Matrix4.fromFloat64List(canvas.getTransform());
    final List<double> m = toCanvas.storage;
    final double canvasScale = math.sqrt((m[0] * m[5] - m[1] * m[4]).abs());
    if (!(canvasScale > 0) || bounds.isEmpty) return null;
    final double fine = unit == null ? math.max(1, 1 / (pixel * canvasScale)) : unit / canvasScale;
    final double reach = cut * canvasScale * fine;
    final double scale = fine * (reach > blurReach ? blurReach / reach : 1);
    final ui.Rect area = MatrixUtils.transformRect(toCanvas, bounds);
    final ui.Rect pixels = ui.Rect.fromLTRB(
      (area.left * scale + phase.dx).floorToDouble(),
      (area.top * scale + phase.dy).floorToDouble(),
      (area.right * scale + phase.dx).ceilToDouble(),
      (area.bottom * scale + phase.dy).ceilToDouble(),
    );
    if (pixels.width < 1 || pixels.height < 1) return null;
    final Matrix4 toPixels = Matrix4.translationValues(phase.dx - pixels.left, phase.dy - pixels.top, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..multiply(toCanvas);
    return PixelGrid._(toCanvas, toPixels, pixels, scale, canvasScale * scale, phase);
  }

  /// The canvas's transform as the grid was laid.
  final Matrix4 toCanvas;

  /// From the canvas's units to the grid's pixels, the first at the origin.
  final Matrix4 toPixels;

  /// The grid's pixels, in the canvas's device coordinates times [scale].
  final ui.Rect pixels;

  /// The grid's pixels per device unit of the canvas.
  final double scale;

  /// The grid's pixels per unit of the canvas's own coordinates.
  final double unit;

  /// How many pixels across.
  int get width => pixels.width.toInt();

  /// How many pixels down.
  int get height => pixels.height.toInt();

  /// A finer grid over the same device-pixel bounds.
  PixelGrid refined(double factor) {
    final Matrix4 finer = Matrix4.diagonal3Values(factor, factor, 1)..multiply(toPixels);
    return PixelGrid._(
      toCanvas,
      finer,
      ui.Rect.fromLTRB(pixels.left * factor, pixels.top * factor, pixels.right * factor, pixels.bottom * factor),
      scale * factor,
      unit * factor,
      _phase * factor,
    );
  }

  /// What [drawing] paints as an image of the grid, shifted by [shift] source pixels for a canvas drawing.
  ui.Image capture(EffectDrawing drawing, {ui.Offset shift = ui.Offset.zero}) => captureDrawing(
    drawing,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    transform: toPixels,
    shift: shift,
  );

  /// Draws the result of averaging sixteen coverage samples per output pixel.
  void paintWithCoverageSamples(CanvasDrawing drawing, ui.BlendMode blend) {
    final PixelGrid half = refined(2);
    final ui.Image samples = half.refined(2).capture(drawing);
    try {
      final ui.Image resolved = half._halfSize(samples);
      try {
        put(drawing.canvas, resolved, ui.Paint()..blendMode = blend);
      } finally {
        resolved.dispose();
      }
    } finally {
      samples.dispose();
    }
  }

  ui.Image _halfSize(ui.Image samples) {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      samples,
      ui.Rect.fromLTWH(0, 0, samples.width.toDouble(), samples.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = .low,
    );
    final ui.Picture picture = recorder.endRecording();
    try {
      return takeOffscreenPicture(() => picture.toImageSync(width, height));
    } finally {
      picture.dispose();
    }
  }

  /// An image of the grid that [shader] paints, pixel by pixel from its origin.
  ui.Image shade(ui.Shader shader) => shadePixels(shader, width, height);

  /// Puts [image], an image of the grid, back down on [canvas] where its pixels lie, through [paint].
  void put(ui.Canvas canvas, ui.Image image, ui.Paint paint) {
    final Matrix4 fromCanvas = Matrix4.tryInvert(toCanvas) ?? Matrix4.identity();
    canvas
      ..save()
      ..transform(fromCanvas.storage)
      ..drawImageRect(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromLTRB(
          (pixels.left - _phase.dx) / scale,
          (pixels.top - _phase.dy) / scale,
          (pixels.right - _phase.dx) / scale,
          (pixels.bottom - _phase.dy) / scale,
        ),
        // Read between pixels wherever the canvas is later drawn turned; unturned, each lands on its own.
        paint..filterQuality = .low,
      )
      ..restore();
  }
}

/// Captures [drawing] over [bounds] after applying [transform] in the capture.
/// A composited capture can rasterize those bounds at [scale] pixels per unit.
ui.Image captureDrawing(
  EffectDrawing drawing,
  ui.Rect bounds, {
  Matrix4? transform,
  double scale = 1,
  ui.Offset shift = ui.Offset.zero,
}) {
  switch (drawing) {
    case CanvasDrawing(:final draw):
      assert(transform != null && scale == 1 && bounds.topLeft == ui.Offset.zero);
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas offscreen = ui.Canvas(recorder)
        ..translate(shift.dx, shift.dy)
        ..transform(transform!.storage);
      draw(offscreen);
      final ui.Picture picture = recorder.endRecording();
      try {
        return takeOffscreenPicture(() => picture.toImageSync(bounds.width.toInt(), bounds.height.toInt()));
      } finally {
        picture.dispose();
      }
    case ContextDrawing(:final context, :final draw):
      assert(shift == ui.Offset.zero);
      final LayerHandle<OffsetLayer> holder = LayerHandle<OffsetLayer>(OffsetLayer());
      try {
        recordOffscreenLayer(holder.layer!, context, bounds, draw, transform: transform);
        return takeOffscreenPicture(() => holder.layer!.toImageSync(bounds, pixelRatio: scale));
      } finally {
        holder.layer = null;
      }
  }
}

/// Records into an offscreen [layer] using the layer effects of [context].
void recordOffscreenLayer(
  OffsetLayer layer,
  PaintingContext context,
  ui.Rect bounds,
  void Function(PaintingContext) draw, {
  Matrix4? transform,
}) {
  final _CaptureContext capture = _CaptureContext(
    layer,
    bounds,
    omittedBackdropEffectsIn(context),
    paintedThroughIn(context),
  );
  try {
    if (transform == null) {
      draw(capture);
    } else {
      capture.pushTransform(true, ui.Offset.zero, transform, (PaintingContext c, ui.Offset _) => draw(c));
    }
  } finally {
    capture.finish();
  }
}

/// Captures [shader] drawn over [width] by [height] pixels.
ui.Image shadePixels(ui.Shader shader, int width, int height) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawRect(ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), ui.Paint()..shader = shader);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = takeOffscreenPicture(() => picture.toImageSync(width, height));
  picture.dispose();
  return image;
}

/// The farthest tap from the middle the blur shader takes, in pixels.
const double blurReach = 255;

/// A painting context of its own, for capturing what a layer and its children paint.
final class _CaptureContext extends PaintingContext with BackdropPaintScope {
  _CaptureContext(super.containerLayer, super.estimatedBounds, this.omittedEffects, this.paintedThrough);

  @override
  final BackdropEffects omittedEffects;

  @override
  final Set<RenderObject> paintedThrough;

  void finish() => stopRecordingIfNeeded();
}

/// Device pixels per logical pixel of the render object's view.
double viewPixelRatioOf(RenderObject object) => switch (object.owner?.rootNode) {
  final RenderView view => view.configuration.devicePixelRatio,
  _ => 1,
};

/// A render object that draws at the pixels of its view, and so draws again when the view's pixel ratio changes.
mixin DrawsAtViewPixels on RenderObject {
  /// The pixel ratio its widget reads from `MediaQuery`, or null where there is none. It is only a signal: when it
  /// changes, this draws again, at the ratio of its own view, which is the one it always draws at.
  double? get reportedPixelRatio => _reportedPixelRatio;
  double? _reportedPixelRatio;
  set reportedPixelRatio(double? value) {
    if (_reportedPixelRatio == value) return;
    _reportedPixelRatio = value;
    markNeedsPaint();
  }
}

/// How long a pixel of the screen is in [object]'s units, through every transform up to the view's pixel ratio.
double screenPixelOf(RenderObject object) {
  final Float64List m = screenTransformOf(object).storage;
  final double ratio = viewPixelRatioOf(object);
  final double scale = math.sqrt((m[0] * m[5] - m[1] * m[4]).abs()) * ratio;
  return scale > 0 && scale.isFinite ? 1 / scale : 1;
}

/// The transform from an object's local coordinates to the view's logical pixels.
Matrix4 screenTransformOf(RenderObject object) {
  assert(countRenderWork((RenderWorkCounts counts) => counts.rootWalks++));
  return object.getTransformTo(null);
}
