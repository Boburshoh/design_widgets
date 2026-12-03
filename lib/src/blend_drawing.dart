import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'backdrop_paint_scope.dart';
import 'effect_drawing.dart';
import 'fill.dart';
import 'offscreen_picture.dart';
import 'pixel_grid.dart' show captureDrawing;
import 'shader_uniforms.dart';
import 'stroke.dart';

/// What [above] draws over [area] (from [offset]) mixed with what [drawn] holds there by [blendMode], a mode the
/// canvas has none of, through [program]'s shader at the screen's scale; the mixed image takes the place of what
/// [drawn] holds over [area].
void paintDesignMixed(
  DrawingSoFar drawn,
  Offset offset, {
  required ui.FragmentProgram program,
  required LayerBlendMode blendMode,
  required Rect area,
  required double devicePixelRatio,
  required void Function(PaintingContext context, Offset offset) above,
}) {
  final (Rect bounds, double scale)? pixels = drawn.pixelsOver(area.shift(offset), devicePixelRatio);
  if (pixels == null) return;
  final Rect bounds = pixels.$1;
  final double scale = pixels.$2;
  final ui.Image belowImage = drawn.imageOver(bounds, scale);
  final ui.Image aboveImage = captureDrawing(
    ContextDrawing(drawn, (PaintingContext context) => above(context, offset)),
    bounds,
    scale: scale,
  );
  final int width = belowImage.width, height = belowImage.height;
  final ui.FragmentShader shader = program.fragmentShader();
  ShaderUniforms<BlendUniform>(shader)
    ..setVec2(.size, width.toDouble(), height.toDouble())
    ..setFloat(.mode, blendMode == .plusDarker ? 0 : 1);
  shader
    ..setImageSampler(0, belowImage)
    ..setImageSampler(1, aboveImage);
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), ui.Paint()..shader = shader);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image mixed = takeOffscreenPicture(() => picture.toImageSync(width, height));
  // The mixed image holds what's below too, so it takes the place of what's there.
  drawn.canvas
    ..save()
    ..clipRect(bounds)
    ..drawImageRect(
      mixed,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      bounds,
      ui.Paint()..blendMode = .src,
    )
    ..restore();
  picture.dispose();
  shader.dispose();
  belowImage.dispose();
  aboveImage.dispose();
  mixed.dispose();
}

/// Paints into a layer of its own, away from the screen, keeping everything drawn in it so far: read back as an image
/// over any part of it ([imageOver]) while more is drawn, then drawn on the screen once, in its place and turn
/// ([drawOnScreen]). What reads what's below a layer this way paints each thing once.
final class DrawingSoFar extends PaintingContext with BackdropPaintScope {
  /// Paints away from [screen], where it's drawn in the end; [estimatedBounds] is where it may draw.
  DrawingSoFar(
    PaintingContext screen,
    Rect estimatedBounds, {
    BackdropEffects omittedEffects = .none,
    bool separatesBackdropSources = false,
  }) : this._(
         screen,
         LayerHandle<OffsetLayer>(OffsetLayer()),
         estimatedBounds,
         omittedBackdropEffectsIn(screen).adding(omittedEffects),
         separatesBackdropSources,
       );

  DrawingSoFar._(this._screen, this._kept, Rect estimatedBounds, this.omittedEffects, this.separatesBackdropSources)
    : paintedThrough = Set<RenderObject>.identity()..addAll(paintedThroughIn(_screen)),
      super(_kept.layer!, estimatedBounds);

  @override
  final BackdropEffects omittedEffects;

  /// Added to for the time a layer behind such a boundary is painted with what's below it handed over.
  @override
  final Set<RenderObject> paintedThrough;

  final PaintingContext _screen;
  final LayerHandle<OffsetLayer> _kept;

  /// Whether later backdrop readers limit the source layers by their bounds.
  final bool separatesBackdropSources;
  final Map<Layer, Rect> _sourceBounds = <Layer, Rect>{};

  /// Records the paint bounds of the layers drawn by [paint].
  void recordBackdropSource(Rect? bounds, VoidCallback paint) {
    if (!separatesBackdropSources || bounds == null) return paint();
    final Layer? before = lastLayer;
    paint();
    for (final Layer layer in layersAfter(before)) {
      _sourceBounds[layer] = bounds;
    }
  }

  /// The screen's whole device pixels over [local] and its device pixels per unit, by the screen's own transform, as
  /// [devicePixelsOver] gives them; null when it covers none.
  (Rect, double)? pixelsOver(Rect local, double devicePixelRatio) =>
      devicePixelsOver(_screen.canvas, local, devicePixelRatio);

  /// Captures the drawing at [scale] pixels per unit, optionally selecting sources that overlap [intersecting].
  ui.Image imageOver(Rect bounds, double scale, {Rect? intersecting}) {
    stopRecordingIfNeeded();
    final OffsetLayer root = _kept.layer!;
    if (intersecting == null || _sourceBounds.isEmpty) {
      return takeOffscreenPicture(() => root.toImageSync(bounds, pixelRatio: scale));
    }
    final List<Layer> layers = layersAfter(null);
    final List<LayerHandle<Layer>> handles = <LayerHandle<Layer>>[
      for (final Layer layer in layers) LayerHandle<Layer>(layer),
    ];
    try {
      root.removeAllChildren();
      for (final Layer layer in layers) {
        if (_sourceBounds[layer]?.overlaps(intersecting) ?? true) root.append(layer);
      }
      return takeOffscreenPicture(() => root.toImageSync(bounds, pixelRatio: scale));
    } finally {
      root.removeAllChildren();
      for (int i = 0; i < layers.length; i++) {
        root.append(layers[i]);
        handles[i].layer = null;
      }
    }
  }

  /// The last layer it has drawn into so far; null with nothing drawn yet.
  Layer? get lastLayer {
    stopRecordingIfNeeded();
    return _kept.layer!.lastChild;
  }

  /// The layers it has drawn into since [layer] was its last, all of them for null: what was painted meanwhile,
  /// which can be put back as it is ([PaintingContext.addLayer]) where it would be painted the same again.
  List<Layer> layersAfter(Layer? layer) {
    stopRecordingIfNeeded();
    return <Layer>[
      for (
        Layer? next = layer == null ? _kept.layer!.firstChild : layer.nextSibling;
        next != null;
        next = next.nextSibling
      )
        next,
    ];
  }

  /// Draws all it holds on the screen, as if painted there: its pictures onto the screen's canvas, any layer of its
  /// own (a repaint boundary's, a clip's) added to the screen's; then it's done.
  void drawOnScreen() {
    stopRecordingIfNeeded();
    final OffsetLayer layer = _kept.layer!;
    for (Layer? child = layer.firstChild; child != null;) {
      final Layer? next = child.nextSibling;
      if (child is PictureLayer) {
        if (child.picture case final ui.Picture picture) _screen.canvas.drawPicture(picture);
      } else {
        // Held while it moves, so that leaving this layer doesn't dispose of it.
        final LayerHandle<Layer> moving = LayerHandle<Layer>(child);
        child.remove();
        _screen.addLayer(child);
        moving.layer = null;
      }
      child = next;
    }
    _kept.layer = null;
  }

  /// Done without being drawn on the screen.
  void discard() {
    stopRecordingIfNeeded();
    _kept.layer = null;
  }
}

/// The whole device pixels over [local] on [canvas], in its coordinates, and its device pixels per unit; null when it
/// covers none. An image of them lands on them unresampled.
(Rect, double)? devicePixelsOver(ui.Canvas canvas, Rect local, double devicePixelRatio) {
  final Matrix4 transform = Matrix4.fromFloat64List(canvas.getTransform());
  final double scale = transform.getMaxScaleOnAxis() * devicePixelRatio;
  final Rect pixels = wholePixelsOver(transform, local, devicePixelRatio);
  if (pixels.isEmpty) return null;
  final Matrix4 back = Matrix4.tryInvert(transform) ?? Matrix4.identity();
  final Rect bounds = MatrixUtils.transformRect(
    back,
    Rect.fromLTRB(
      pixels.left / devicePixelRatio,
      pixels.top / devicePixelRatio,
      pixels.right / devicePixelRatio,
      pixels.bottom / devicePixelRatio,
    ),
  );
  return (bounds, scale);
}

/// The device-pixel bounds of [local] after [transform], rounded out to cover every touched pixel.
Rect wholePixelsOver(Matrix4 transform, Rect local, double devicePixelRatio) {
  final Rect device = MatrixUtils.transformRect(transform, local);
  return Rect.fromLTRB(
    (device.left * devicePixelRatio).floorToDouble(),
    (device.top * devicePixelRatio).floorToDouble(),
    (device.right * devicePixelRatio).ceilToDouble(),
    (device.bottom * devicePixelRatio).ceilToDouble(),
  );
}

/// The blend mode only a shader draws a layer with: [blendMode] when the canvas has none of it, or, while it passes
/// through, its one fill's, which then mixes with what's below as the layer's own would; null for none.
LayerBlendMode? designBlendOf(
  LayerBlendMode blendMode, {
  required List<Fill> fill,
  required Stroke? stroke,
  required bool effects,
}) {
  if (blendMode.canvasBlendMode == null) return blendMode;
  if (blendMode != .passThrough || fill.length != 1 || stroke != null || effects) return null;
  return fill.single.blendMode.canvasBlendMode == null ? fill.single.blendMode.layer : null;
}
