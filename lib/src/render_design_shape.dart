import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'awaited_resource.dart';
import 'backdrop_effects.dart';
import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'blend_drawing.dart' show designBlendOf;
import 'blur_quality.dart';
import 'effect.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'glass_drawing.dart' show GlassHeightMapCache, heightMapGlassReach;
import 'image_resources.dart';
import 'layer_wrapper.dart';
import 'paint_version.dart';
import 'paints.dart';
import 'pattern_resources.dart';
import 'pixel_grid.dart' show DrawsAtViewPixels, screenPixelOf;
import 'render_work_counts.dart';
import 'shape_geometry.dart';
import 'shape_paint_plan.dart';
import 'stroke.dart';
import 'stroke_painting.dart' show FilledBand, strokeReach;
import 'stroke_rendering.dart';
import 'texture_drawing.dart' show textureOriginOf;

ui.Rect _strokeBlurBounds(ui.Rect box, double weight) {
  final ui.Rect grown = box.inflate(weight * 2);
  return ui.Rect.fromLTRB(grown.left, grown.top, grown.right, grown.bottom + 1);
}

final class _PatternParentData extends ContainerBoxParentData<RenderBox> {}

/// Whether a shape's values allow no drawing, including its shadows and blurs. Pictures count by fill opacity.
/// An open outline's paint plan leaves out what the outline cannot draw.
bool shapePaintsNothing(List<Fill> fill, Stroke? stroke, {required bool glass, required double opacity}) =>
    opacity == 0 || !fill.any((Fill f) => f.shows) && !(stroke?.shows ?? false) && !glass;

/// Paints a shape's fill, stroke and effects along the outline supplied by [geometryIn].
abstract base class RenderDesignShape<A extends Appearance> extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        AwaitsDesignResources,
        DrawsDesignBackdrop,
        DrawsAtViewPixels,
        KeepsPaintVersion
    implements RenderDesignBlended, RenderDesignGlazed, HasKnownPaintBounds, SelectsBlurSources {
  /// Draws [fill], [stroke] and [effects] along the outline its subclass gives, as the kind of layer [effectLayer].
  RenderDesignShape({
    this._width,
    this._height,
    required this._appearance,
    required this._fill,
    required this._stroke,
    required this._effects,
    required this.effectLayer,
    this._blurDrawing = .screen,
  }) : assert(_width == null || _width >= 0, 'width must be >= 0'),
       assert(_height == null || _height >= 0, 'height must be >= 0');

  /// Its shape at its size, kept until the shape or the size changes.
  ShapeGeometry? _geometry;
  Size? _laidOutSize;
  GlassHeightMapCache? _glassMaps;

  /// The shapes, kept while only the fill changes.
  ShapePaintPlan? _plan;

  /// The fill drawn over [_plan]'s shapes, and whether it hides the drop shadows beneath it: at the layer's opacity,
  /// and as it's drawn over what's below it, which fades with the layer.
  ShapeFills? _fills;
  ShapeFills? _fillsOverBackdrop;

  late final ImagePaints _images = ImagePaints(forgetAwaitedResource);
  final PatternPaints _patterns = PatternPaints();

  Iterable<RenderPatternSource> get _patternChildren => patternRenderChildren(firstChild, childAfter);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PatternParentData) {
      child.parentData = _PatternParentData();
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}

  /// Supplies the widget's local image configuration.
  @internal
  set imageConfiguration(ImageConfiguration value) {
    if (_images.configure(value)) _invalidatePlan();
  }

  /// Whether a fill is already available to draw.
  @internal
  bool get hasShowingFill => _images.within(() => _fill.any(showsForPaint), observes: false);

  void _keepImages() {
    if (_images.holdsPictures) _images.keep(<Fill>[..._fill, ...?_stroke?.fill]);
  }

  void _forgetFills() {
    _fills = null;
    _fillsOverBackdrop = null;
  }

  /// How long a screen pixel is here when a paint, dash pattern or effect uses it.
  double _pixel = 1;

  /// How the shadows and blurs are drawn here, as the plan was made for.
  BlurPass _pass = .screen;

  /// The shape's opacity, blend mode and geometry settings.
  A get appearance => _appearance;
  A _appearance;
  set appearance(A value) {
    final A previous = _appearance;
    if (previous == value) return;
    final bool sameShape = value.copyWith(opacity: previous.opacity, blendMode: previous.blendMode) == previous;
    _appearance = value;
    if (sameShape) {
      _lookChanged();
    } else {
      shapeChanged();
    }
  }

  /// Which kind of layer it is, so which of its effects it draws.
  @protected
  final EffectLayer effectLayer;

  /// The geometry of its shape in [box].
  @protected
  ShapeGeometry geometryIn(ui.Rect box);

  /// Invalidates the shape and its paint plan after a geometry setting outside [appearance] changes.
  @protected
  void shapeChanged() {
    _geometry = null;
    _glassMaps?.forget();
    _invalidatePlan();
  }

  void _lookChanged() {
    _forgetFills();
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// How the shadows and blurs are drawn.
  BlurQuality get blurDrawing => _blurDrawing;
  BlurQuality _blurDrawing;
  set blurDrawing(BlurQuality value) {
    if (_blurDrawing == value) return;
    _blurDrawing = value;
    markNeedsPaint();
  }

  /// The fixed width, or `null` to take the parent's width.
  double? get width => _width;
  double? _width;
  set width(double? value) {
    assert(value == null || value >= 0, 'width must be >= 0');
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  /// The fixed height, or `null` to take the parent's height.
  double? get height => _height;
  double? _height;
  set height(double? value) {
    assert(value == null || value >= 0, 'height must be >= 0');
    if (_height == value) return;
    _height = value;
    markNeedsLayout();
  }

  /// The fill layers, topmost first.
  List<Fill> get fill => _fill;
  List<Fill> _fill;
  set fill(List<Fill> value) {
    if (drawingFillsEqual(_fill, value)) return;
    _fill = value;
    _keepImages();
    _forgetFills();
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  @override
  LayerBlendMode? get designBlendMode =>
      designBlendOf(appearance.blendMode, fill: _fill, stroke: _stroke, effects: _effects.isNotEmpty);

  /// Its box, and as far past it as its stroke and effects reach.
  @override
  Rect get paintBounds => (Offset.zero & size).inflate(strokeReach(_stroke) + _effectPlan.reach());

  /// The stroke, or `null` for none.
  Stroke? get stroke => _stroke;
  Stroke? _stroke;
  set stroke(Stroke? value) {
    if (_stroke == value && drawingFillsEqual(_stroke?.fill, value?.fill)) return;
    bool visiblePicture(Fill fill) => fill.shows && isPicturePaint(fill);
    final bool pictureStroke = _stroke?.fill.any(visiblePicture) == true || value?.fill.any(visiblePicture) == true;
    _stroke = value;
    _keepImages();
    // A stroke whose paints alone changed keeps the plan's bands, its shadows and the fill's paints.
    final ShapePaintPlan? repainted = value == null || pictureStroke ? null : _plan?.withStrokePaints(value);
    if (repainted == null) return _invalidatePlan();
    _plan = repainted;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// The drop and inner shadows, the layer and background blurs, the noises and the glass, topmost first.
  List<ShapeEffect> get effects => _effects;
  List<ShapeEffect> _effects;
  set effects(List<ShapeEffect> value) {
    if (listEquals(_effects, value)) return;
    _effects = value;
    _effectPlan = EffectPlan(value, layer: effectLayer);
    if (_glass == null) _glassMaps?.forget();
    _invalidatePlan();
  }

  /// What [effects] draw, sorted.
  late EffectPlan<ShapeEffect> _effectPlan = EffectPlan(_effects, layer: effectLayer);

  void _invalidatePlan() {
    _plan = null;
    _forgetFills();
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// A hot reload may have changed how any of it is made: its geometry, its plans and its sorted effects are made
  /// again.
  @override
  void reassemble() {
    _effectPlan = EffectPlan(_effects, layer: effectLayer);
    shapeChanged();
    super.reassemble();
  }

  bool get _paintsNothing {
    final Stroke? stroke = _stroke;
    return appearance.opacity == 0 ||
        !_fill.any(showsForPaint) &&
            !(stroke != null && stroke.shows && stroke.fill.any(showsForPaint)) &&
            _glass == null;
  }

  BackgroundBlur? get _backgroundBlur => _effectPlan.backgroundBlur;

  Glass? get _glass => _effectPlan.glass;

  /// A glass and a background blur are cut to the shape's closed outline or its stroke surface.
  @override
  @protected
  Glass? get backdropGlass => _glass;

  @override
  @internal
  bool get drawsBackgroundBlur =>
      _backgroundBlur != null &&
      _images.within(() => !_paintsNothing, observes: false) &&
      _hasBackdropCoverage(backgroundBlur: true);

  @override
  bool get drawsGlass =>
      _glass != null && _images.within(() => !_paintsNothing, observes: false) && _hasBackdropCoverage();

  @override
  bool get usesNearestBlurSource {
    final Size? laidOut = _laidOutSize;
    return _blurDrawing == .export &&
        _backgroundBlur != null &&
        laidOut != null &&
        _geometryFor(laidOut).roundedBox != null;
  }

  @override
  Rect? get blurSourceIntersection {
    final Size? laidOut = _laidOutSize;
    if (laidOut == null || _backgroundBlur == null) return null;
    final ShapeGeometry geometry = _geometryFor(laidOut);
    return geometry is StrokeSurfaceGeometry ? _strokeSurface(geometry)?.box : null;
  }

  @override
  double get backdropReach {
    final Glass? glass = _glass;
    final Size? laidOut = _laidOutSize;
    if (laidOut == null || glass == null && _backgroundBlur == null) return super.backdropReach;
    final ShapeGeometry geometry = _geometryFor(laidOut);
    final double reach = glass != null && geometry.roundedBox == null
        ? heightMapGlassReach(glass, screenPixelOf(this), laidOut)
        : super.backdropReach;
    if (_backgroundBlur == null) return reach;
    if (geometry is! StrokeSurfaceGeometry) {
      return usesNearestBlurSource ? math.max(reach, 2 * screenPixelOf(this)) : reach;
    }
    final Rect? band = _strokeSurface(geometry)?.box;
    if (band == null) return reach;
    return <double>[
      reach,
      -band.left,
      -band.top,
      band.right - laidOut.width,
      band.bottom - laidOut.height,
      _stroke!.weight * 2 + 1,
    ].reduce(math.max);
  }

  // A frame can update its compositing requirements during layout, when it cannot read a descendant's size.
  bool _hasBackdropCoverage({bool backgroundBlur = false}) {
    final Size? laidOut = _laidOutSize;
    if (laidOut == null) return false;
    final ShapeGeometry geometry = _geometryFor(laidOut);
    if (geometry is StrokeSurfaceGeometry) return _strokeSurface(geometry) != null;
    return (!backgroundBlur || hasShowingFill) && geometry.closedOutline != null;
  }

  StrokeSurface? _strokeSurface(ShapeGeometry geometry) {
    final Stroke? stroke = _stroke;
    if (stroke == null || !stroke.shows) return null;
    return switch (geometry.openBand(stroke)) {
      final FilledBand band => StrokeSurface(band),
      _ => null,
    };
  }

  /// As a [Container] is hit: with any fill, stroke or shadow, even one that shows nothing. A blur alone isn't.
  bool get _hitsNothing => _fill.isEmpty && _stroke == null && _effectPlan.blursAlone;

  @override
  double computeMinIntrinsicWidth(double height) => _width ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _width ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _height ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _height ?? 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sizeFor(constraints);

  @override
  void performLayout() {
    for (final RenderPatternSource child in _patternChildren) {
      child.layout(const BoxConstraints());
    }
    final Size next = _sizeFor(constraints);
    if (next != _laidOutSize) _images.forgetGeometry();
    size = _laidOutSize = next;
  }

  /// Its width and height, else the parent's, within [constraints].
  Size _sizeFor(BoxConstraints constraints) =>
      constraints.tighten(width: _width, height: _height).constrain(_fallbackSize(constraints));

  Size _fallbackSize(BoxConstraints constraints) => Size(
    _width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : 0),
    _height ?? (constraints.hasBoundedHeight ? constraints.maxHeight : 0),
  );

  /// Hits only inside a closed shape, never on an outside stroke or shadow; an open one within half its stroke's
  /// weight of its outline.
  @override
  bool hitTestSelf(Offset position) {
    if (_hitsNothing) return false;
    final ShapeGeometry geometry = _currentGeometry();
    if (geometry.closedOutline != null && geometry.contains(position)) return true;
    final Stroke? stroke = _stroke;
    if (stroke == null || geometry.openOutline == null) return false;
    final StrokeSides? sides = stroke.sides;
    final double weight = sides != null && sides.even ? sides.top : stroke.weight;
    return geometry.nearOutline(position, weight / 2);
  }

  ShapeGeometry _currentGeometry() => _geometryFor(size);

  ShapeGeometry _geometryFor(Size size) {
    final ShapeGeometry? geometry = _geometry;
    if (geometry != null && geometry.box.size == size) return geometry;
    _glassMaps?.forget();
    assert(countRenderWork((RenderWorkCounts counts) => counts.shapeGeometries++));
    return _geometry = geometryIn(Offset.zero & size);
  }

  ShapePaintPlan _currentPlan() {
    final ShapePaintPlan? plan = _plan;
    if (plan != null && plan.geometry.box.size == size) return plan;
    _forgetFills();
    return _plan = readAwaiting<ShapePaintPlan>(
      () => ShapePaintPlan(
        geometry: _currentGeometry(),
        stroke: _stroke,
        effects: _effectPlan,
        pixel: _pixel,
        pass: _pass,
      ),
    );
  }

  @override
  void arrivedForPaint() {
    _images.discardReplaced();
    _plan = null;
    _forgetFills();
    super.arrivedForPaint();
    if (_images.holdsPictures) {
      markNeedsCompositingBitsUpdate();
      mixingMayHaveChanged();
    }
  }

  @override
  void detach() {
    _glassMaps?.forget();
    if (_images.holdsPictures) {
      _plan = null;
      _forgetFills();
      _images.clear();
    }
    super.detach();
  }

  @override
  void dispose() {
    _glassMaps?.forget();
    _images.clear();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      _images.within(() => _patterns.within(() => paintAwaiting(context, offset, _paint), mounted: firstChild != null));

  void _paint(PaintingContext context, Offset offset) {
    mixingPainted();
    if (_paintsNothing) return;
    if ((_fill.any(isVisibleImage) || _stroke?.fill.any(isVisibleImage) == true) && _images.sampleAt(this)) {
      _plan = null;
    }
    final bool pixelBound =
        firstChild != null ||
        seamed(_fill) ||
        seamed(_stroke?.fill ?? const <Fill>[]) ||
        (_stroke?.drawnSettings.dashes.isNotEmpty ?? false) ||
        _effectPlan.samplesScreenPixels;
    final double pixel = pixelBound ? screenPixelOf(this) : 1;
    final BlurPass pass = BlurPass.at(this, _blurDrawing);
    if (firstChild != null &&
        _patterns.prepare(context, pixel, _fill.followedBy(_stroke?.fill ?? const <Fill>[]), _patternChildren)) {
      _plan = null;
      _forgetFills();
    }
    if (pixel != _pixel || pass != _pass) {
      _pixel = pixel;
      _pass = pass;
      _plan = null;
    }
    final LayerBlendMode blendMode = appearance.blendMode;
    final double opacity = appearance.opacity / 100;
    final ShapePaintPlan plan = _currentPlan();
    // A layer that mixes with what's below carries its opacity into the mix; others fade their one paint when they can.
    final bool mixes = (blendMode.canvasBlendMode ?? .srcOver) != .srcOver;
    final BackdropEffects effects = backdropEffects.removing(omittedBackdropEffectsIn(context));
    final LayerBackdrops? below = effects == .none ? null : handedBackdrops;
    // What's below fades with the layer, so the layer can't fade its one paint alone.
    final ShapeFills fills = below != null
        ? _fillsOverBackdrop ??= plan.fillsFor(_fill)
        : _fills ??= plan.fillsFor(_fill, opacity: mixes ? 1 : opacity);
    final ui.Canvas canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    // Fades and blends as one layer; a single plain paint needs no layer.
    // A normal layer keeps its paints' and shadows' own blend modes inside it.
    final bool layered = drawsAsLayer(
      blendMode,
      opacity,
      keepsBlends: blendMode == .normal && ownsBlends(_fill, _stroke, _effectPlan),
      fadesItself: fills.faded,
    );
    if (layered) canvas.saveLayer(plan.bounds, layerPaint(blendMode, opacity));
    final bool joinsGlass =
        below != null &&
        effects.keeping(.glass) != .none &&
        plan.joinsOutsideStrokeToGlass &&
        fills.commands.isNotEmpty &&
        _fill.every((Fill fill) => fill.blendMode == .normal);
    if (joinsGlass) canvas.saveLayer(plan.bounds, ui.Paint());
    final void Function(ui.Canvas)? strokeBackdrop =
        below == null || !plan.canJoinStrokeBackdrop || effects.keeping(.backgroundBlur) == .none
        ? null
        : _strokeBackdrop(plan.geometry, pass, below.blur);
    if (below != null) {
      if (fills.picture != null) canvas.saveLayer(plan.bounds, ui.Paint());
      _paintBackdrop(canvas, plan.geometry, pass, below, effects, strokeBlurJoined: strokeBackdrop != null);
      if (fills.picture != null) {
        fills.picture!.cut(canvas, .dstIn);
        canvas.restore();
      }
    }
    plan.paint(
      canvas,
      fills,
      joinedBackdrop: joinsGlass,
      strokeBackdrop: strokeBackdrop,
      textureOrigin: () => textureOriginOf(this, ui.Offset.zero),
    );
    if (joinsGlass) canvas.restore();
    if (layered) canvas.restore();
    canvas.restore();
  }

  void Function(ui.Canvas)? _strokeBackdrop(ShapeGeometry geometry, BlurPass pass, BackdropPainter below) {
    final StrokeSurface? stroke = _strokeSurface(geometry);
    final BackgroundBlur? blur = _backgroundBlur;
    if (stroke == null || blur == null) return null;
    final ui.Rect output = stroke.box.inflate(_pixel);
    final ui.Rect samples = _strokeBlurBounds(geometry.box, _stroke!.weight);
    return (ui.Canvas canvas) {
      paintBackgroundBlur(canvas, blur, output, ui.Path()..addRect(output), below, pass: pass, sampleBounds: samples);
    };
  }

  void _paintBackdrop(
    ui.Canvas canvas,
    ShapeGeometry geometry,
    BlurPass pass,
    LayerBackdrops below,
    BackdropEffects effects, {
    required bool strokeBlurJoined,
  }) {
    final bool takesStroke = geometry is StrokeSurfaceGeometry;
    final ShapeGeometry? shape = takesStroke ? _strokeSurface(geometry) : geometry;
    if (shape == null) return;
    final ui.Rect? samples = takesStroke
        ? _strokeBlurBounds(geometry.box, _stroke!.weight)
        : shape.roundedBox == null
        ? null
        : shape.box;
    final Glass? glass = effects.keeping(.glass) == .none ? null : _glass;
    final BackgroundBlur? blur = strokeBlurJoined || effects.keeping(.backgroundBlur) == .none ? null : _backgroundBlur;
    paintBackdrop(
      canvas,
      below.blur,
      box: shape.box,
      outline: () => shape.closedOutline!,
      pass: pass,
      blur: blur,
      blurSampleBounds: samples,
      glass: glass == null ? null : (effect: glass, geometry: shape, owner: this),
      glassBelow: below.omitting(.glass),
      glassMaps: glass != null && shape.roundedBox == null ? _glassMaps ??= GlassHeightMapCache() : null,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('width', _width, defaultValue: null));
    properties.add(DoubleProperty('height', _height, defaultValue: null));
    properties.add(DiagnosticsProperty<Appearance>('appearance', appearance));
    properties.add(IterableProperty<Fill>('fill', _fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', _stroke, defaultValue: null));
    properties.add(IterableProperty<ShapeEffect>('effects', _effects));
  }
}
