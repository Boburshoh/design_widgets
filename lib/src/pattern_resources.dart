import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'design_shaders.dart';
import 'fill.dart';
import 'layer_wrapper.dart';
import 'offscreen_picture.dart';
import 'paint_version.dart';
import 'pixel_grid.dart';
import 'render_work_counts.dart';
import 'shader_uniforms.dart';

part 'pattern_tiles.dart';

/// The pattern source slots for [fills], in paint order.
Iterable<PatternFill> patternFills(Iterable<Fill> fills) {
  final Set<PatternFill> seen = Set<PatternFill>.identity();
  return fills.whereType<PatternFill>().where(seen.add);
}

/// The offscreen render children for [fills].
List<Widget> patternChildren(Iterable<Fill> fills) => <Widget>[
  for (final PatternFill fill in patternFills(fills)) _PatternSource(child: fill.source),
];

/// The mounted tile sources in the order of the host's paint slots.
Iterable<RenderPatternSource> patternRenderChildren(RenderBox? first, RenderBox? Function(RenderBox) after) sync* {
  for (RenderBox? child = first; child != null; child = after(child)) {
    if (child is RenderPatternSource) yield child;
  }
}

/// Whether a paint list can reuse drawing commands and the source slots for those commands.
bool drawingFillsEqual(List<Fill>? before, List<Fill>? after) {
  if (identical(before, after)) return true;
  if (before == null || after == null || before.length != after.length) return false;
  for (final (int i, Fill paint) in before.indexed) {
    if (!identical(paint, after[i]) && (paint is PatternFill || paint != after[i])) return false;
  }
  return true;
}

final class _PatternSource extends SingleChildRenderObjectWidget {
  const _PatternSource({required super.child});

  @override
  RenderPatternSource createRenderObject(BuildContext context) => RenderPatternSource();
}

/// Makes the host's pattern resources available while its paint commands are built.
final class PatternPaints {
  /// The resources of the host whose paint commands are being built.
  static PatternPaints? current;

  final Map<PatternFill, RenderPatternSource> _sources = Map<PatternFill, RenderPatternSource>.identity();
  ({ui.Rect? fill, ui.Rect? stroke}) _textInk = (fill: null, stroke: null);

  /// The unrounded ink box of the shaped text painted by the current fill.
  ui.Rect? get textFillInk => _textInk.fill;

  /// The unrounded ink box of the text's uncut stroke band.
  ui.Rect? get textStrokeInk => _textInk.stroke;

  /// Paint commands take the ink of the styled range for a fill and of the whole text for a stroke.
  T withTextInk<T>(T Function() draw, {ui.Rect? fill, ui.Rect? stroke}) {
    final before = _textInk;
    _textInk = (fill: fill, stroke: stroke);
    try {
      return draw();
    } finally {
      _textInk = before;
    }
  }

  /// Makes these resources available while [draw] builds paint commands for a host with mounted sources.
  T within<T>(T Function() draw, {required bool mounted}) {
    if (!mounted) {
      _sources.clear();
      return draw();
    }
    final PatternPaints? before = current;
    current = this;
    try {
      return draw();
    } finally {
      current = before;
    }
  }

  /// Prepares the sources and reports whether previously built commands need new tiles.
  bool prepare(PaintingContext context, double pixel, Iterable<Fill> fills, Iterable<RenderPatternSource> children) {
    final Map<PatternFill, RenderPatternSource> next = Map<PatternFill, RenderPatternSource>.identity();
    final Iterator<RenderPatternSource> sources = children.iterator;
    bool changed = false;
    for (final PatternFill fill in patternFills(fills)) {
      if (!sources.moveNext()) break;
      final RenderPatternSource source = next[fill] = sources.current;
      if (source._prepare(context, fill, 1 / pixel) || !identical(_sources[fill], source)) changed = true;
    }
    if (next.length != _sources.length) changed = true;
    _sources
      ..clear()
      ..addAll(next);
    return changed;
  }

  /// Applies the placed pattern and its opacity to [paint].
  void paint(
    PatternFill fill,
    ui.Rect box,
    ui.Paint paint, {
    required double pixel,
    bool pointSamples = false,
    bool clampInk = false,
  }) {
    final RenderPatternSource? source = _sources[fill];
    final bool text = _textInk.fill != null || _textInk.stroke != null;
    final ui.Shader? shader = source?._shaderFor(
      fill.alignment,
      box,
      pixel,
      clampInk: clampInk || text,
      pointSamples: pointSamples,
    );
    if (shader == null) return;
    paint
      ..shader = shader
      ..color = ui.Color.fromARGB((fill.opacity * 255 / 100).round(), 255, 255, 255);
  }
}

/// A mounted source which paints into the host's offscreen pattern tile.
final class RenderPatternSource extends RenderProxyBox implements KeepsLayerPictures {
  final LayerHandle<OffsetLayer> _recording = LayerHandle<OffsetLayer>();
  final OffscreenRefresh _watch = OffscreenRefresh();
  List<Object?>? _layers;
  _PatternPicture? _picture;
  _PatternTile? _tile;
  ((ui.Offset, ui.Rect?, double, ui.FragmentProgram?, bool), ui.Shader)? _shader;
  bool _dirty = true;
  bool _snapshotDirty = false;
  ui.Rect? _captureBounds;
  double? _density;

  @override
  void markNeedsPaint() {
    _dirty = true;
    super.markNeedsPaint();
  }

  @override
  bool layerPaintsAlone() {
    markNeedsPaint();
    return true;
  }

  bool _prepare(PaintingContext context, PatternFill fill, double density) {
    if (fill.opacity == 0) return false;
    final RenderBox? source = child;
    if (source == null || source.size.isEmpty) return _clear();
    final ui.Rect nominal = _sourceBox(source, ink: false);
    if (nominal.isEmpty || !nominal.isFinite) return _clear();
    final ui.Rect ink = _sourceBox(source, ink: true).expandToInclude(nominal);
    if (!ink.isFinite) return _clear();
    final double cellDensity = _PatternTile.cellDensity(fill, nominal.size, density, ink.longestSide);
    // An enlarged cell needs at least its output pixels from the source drawing.
    final double captureDensity = math.max(
      cellDensity,
      math.min(cellDensity * fill.scale / 100, 4096 / ink.longestSide),
    );
    final ui.Rect bounds = _pixelBounds(ink, captureDensity);
    final bool anotherGrid = _density != captureDensity || _captureBounds != bounds || _picture?.size != nominal.size;
    if (_dirty || anotherGrid) {
      _record(context, bounds);
    }
    final bool watchesLayers = holdsUntoldBoundary(source);
    final List<Object?>? layers = watchesLayers ? _layerContents(_recording.layer!).toList() : null;
    _watch.update(watchesLayers, _checkAfterPaint);
    if (_picture == null || _dirty || _snapshotDirty || anotherGrid || !listEquals(_layers, layers)) {
      _snapshot(bounds, nominal, captureDensity, layers);
      _replaceTile(fill, cellDensity);
      return true;
    }
    if (!_tile!.matches(fill, cellDensity)) {
      _replaceTile(fill, cellDensity);
      return true;
    }
    return false;
  }

  void _record(PaintingContext context, ui.Rect bounds) {
    final OffsetLayer layer = _recording.layer ??= OffsetLayer()..attach(this);
    layer.removeAllChildren();
    recordOffscreenLayer(layer, context, bounds, (PaintingContext capture) => capture.paintChild(this, ui.Offset.zero));
  }

  void _snapshot(ui.Rect bounds, ui.Rect nominal, double density, List<Object?>? layers) {
    final ui.Image image = takeOffscreenPicture(() => _recording.layer!.toImageSync(bounds, pixelRatio: density));
    _picture?.image.dispose();
    _picture = (image: image, ink: bounds.shift(-nominal.topLeft), size: nominal.size);
    _layers = layers;
    _density = density;
    _captureBounds = bounds;
    _dirty = false;
    _snapshotDirty = false;
    assert(countRenderWork((RenderWorkCounts counts) => counts.patternTiles++));
  }

  void _replaceTile(PatternFill fill, double density) {
    final _PatternTile next = _PatternTile(fill, _picture!, density);
    _tile?.dispose();
    _tile = next;
    _shader = null;
  }

  ui.Shader? _shaderFor(
    Alignment alignment,
    ui.Rect box,
    double pixel, {
    required bool clampInk,
    required bool pointSamples,
  }) {
    final _PatternTile? tile = _tile;
    if (tile == null || box.isEmpty) return null;
    final ui.Offset origin = alignment.inscribe(tile.tileSize, box).topLeft;
    final bool fine = tile.isOversampled(pixel);
    final ui.FragmentProgram? program = !pointSamples && (fine || clampInk) ? patternProgram : null;
    final ui.Rect? ink = clampInk ? box : null;
    final key = (origin, ink, pixel, program, pointSamples);
    if (_shader case (final last, final ui.Shader shader) when key == last) return shader;
    // A fill or stroke paint plan can still use the shader from the previous placement.
    final ui.Shader shader = program == null
        ? tile.shader(origin, pointSamples: pointSamples)
        : tile.sampledShader(program, origin, ink, pixel, fine: fine);
    _shader = (key, shader);
    return shader;
  }

  void _checkAfterPaint() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final OffsetLayer? layer = _recording.layer;
      if (!attached || layer == null || _layers == null) return;
      // A nested repaint boundary can update its recorded layer without marking this box.
      // Request a new tile only when that layer's recorded content has changed.
      final List<Object?> contents = _layerContents(layer).toList();
      if (!listEquals(_layers, contents)) {
        _layers = contents;
        _snapshotDirty = true;
        parent?.markNeedsPaint();
      }
      _watch.update(true, _checkAfterPaint);
    });
  }

  bool _clear() {
    final bool changed = _picture != null;
    _watch.cancel();
    final OffsetLayer? recording = _recording.layer;
    recording?.detach();
    _recording.layer = null;
    _picture?.image.dispose();
    _picture = null;
    _tile?.dispose();
    _tile = null;
    _shader = null;
    _layers = null;
    _dirty = true;
    _snapshotDirty = false;
    return changed;
  }

  @override
  void detach() {
    _clear();
    super.detach();
  }
}

ui.Rect _sourceBox(RenderBox source, {required bool ink}) {
  if (source case RenderTransform(child: final RenderBox child)) {
    return MatrixUtils.transformRect(child.getTransformTo(source), _sourceBox(child, ink: ink));
  }
  if (source case LayerWrapper(child: final RenderBox child, blocksPassThrough: false)) {
    return _sourceBox(child, ink: ink);
  }
  return ink ? source.paintBounds : ui.Offset.zero & source.size;
}

ui.Rect _pixelBounds(ui.Rect ink, double density) => ui.Rect.fromLTRB(
  (ink.left * density).floor() / density,
  (ink.top * density).floor() / density,
  (ink.right * density).ceil() / density,
  (ink.bottom * density).ceil() / density,
);

Iterable<Object?> _layerContents(Layer layer) sync* {
  yield layer;
  switch (layer) {
    case PictureLayer(:final picture):
      yield picture;
    case OpacityLayer(:final alpha, :final offset):
      yield alpha;
      yield offset;
    case TransformLayer(:final transform, :final offset):
      if (transform != null) yield* transform.storage;
      yield offset;
    case OffsetLayer(:final offset):
      yield offset;
  }
  if (layer is ContainerLayer) {
    for (Layer? child = layer.firstChild; child != null; child = child.nextSibling) {
      yield* _layerContents(child);
    }
  }
}
