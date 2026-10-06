import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'corner_path.dart';
import 'corner_radius.dart';
import 'effect.dart';
import 'fill.dart';
import 'layout.dart';
import 'paints.dart';
import 'stroke.dart';

/// Paints fill, stroke and effects.
class RenderDesignRectangle extends RenderBox {
  /// Creates a render object with the given configuration.
  RenderDesignRectangle({
    required this._layoutSpec,
    required this._appearance,
    required this._fill,
    required this._stroke,
    required this._effects,
  });

  /// The shapes, kept while only the fill changes.
  _PaintPlan? _plan;

  /// The fill drawn over [_plan]'s shapes, and whether it hides the drop shadows beneath it.
  _Fills? _fills;

  /// The widget's `layout`, renamed because [RenderObject.layout] is taken.
  ShapeLayout get layoutSpec => _layoutSpec;
  ShapeLayout _layoutSpec;
  set layoutSpec(ShapeLayout value) {
    if (_layoutSpec == value) return;
    _layoutSpec = value;
    markNeedsLayout();
  }

  /// The opacity and the corners.
  ShapeAppearance get appearance => _appearance;
  ShapeAppearance _appearance;
  set appearance(ShapeAppearance value) {
    if (_appearance == value) return;
    final bool sameShape =
        value.cornerRadius == _appearance.cornerRadius && value.cornerSmoothing == _appearance.cornerSmoothing;
    _appearance = value;
    if (!sameShape) return _invalidatePlan();
    // Only the opacity or the blend: the shapes stay, so they redraw without rebuilding them.
    _fills = null;
    markNeedsPaint();
  }

  /// The fill layers, topmost first.
  List<Fill> get fill => _fill;
  List<Fill> _fill;
  set fill(List<Fill> value) {
    if (listEquals(_fill, value)) return;
    _fill = value;
    _fills = null;
    markNeedsPaint();
  }

  /// The stroke, or `null` for none.
  Stroke? get stroke => _stroke;
  Stroke? _stroke;
  set stroke(Stroke? value) {
    if (_stroke == value) return;
    _stroke = value;
    _invalidatePlan();
  }

  /// The drop and inner shadows, and the layer blurs.
  List<ShapeEffect> get effects => _effects;
  List<ShapeEffect> _effects;
  set effects(List<ShapeEffect> value) {
    if (listEquals(_effects, value)) return;
    _effects = value;
    _invalidatePlan();
  }

  void _invalidatePlan() {
    _plan = null;
    _fills = null;
    markNeedsPaint();
  }

  /// A blur alone has nothing to blur.
  bool get _paintsNothing => _fill.isEmpty && _stroke == null && _effects.every((ShapeEffect e) => e is LayerBlur);

  @override
  double computeMinIntrinsicWidth(double height) => _layoutSpec.width ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _layoutSpec.width ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _layoutSpec.height ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _layoutSpec.height ?? 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sizeFor(constraints);

  @override
  void performLayout() => size = _sizeFor(constraints);

  /// Its width and height, else the parent's, within [constraints].
  Size _sizeFor(BoxConstraints constraints) =>
      constraints.tighten(width: _layoutSpec.width, height: _layoutSpec.height).constrain(_fallbackSize(constraints));

  Size _fallbackSize(BoxConstraints constraints) => Size(
    _layoutSpec.width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : 0),
    _layoutSpec.height ?? (constraints.hasBoundedHeight ? constraints.maxHeight : 0),
  );

  /// Hits only inside the shape, never on an outside stroke or shadow.
  @override
  bool hitTestSelf(Offset position) => !_paintsNothing && _currentPlan().contains(position);

  _PaintPlan _currentPlan() {
    final _PaintPlan? plan = _plan;
    if (plan != null && plan.size == size) return plan;
    _fills = null;
    return _plan = _PaintPlan(size: size, appearance: _appearance, stroke: _stroke, effects: _effects);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final double opacity = _appearance.opacity / 100;
    if (_paintsNothing || opacity == 0) return;
    final _PaintPlan plan = _currentPlan();
    // A layer that mixes with what's below carries its opacity into the mix; others fade their one paint when they can.
    final ui.BlendMode mix = _appearance.blendMode.canvasBlendMode;
    final bool mixes = mix != ui.BlendMode.srcOver;
    final _Fills fills = _fills ??= plan.fillsFor(_fill, opacity: mixes ? 1 : opacity);
    final ui.Canvas canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    // Fades and blends as one layer; a single plain paint needs no layer.
    final bool layered = mixes || (opacity < 1 && !fills.faded);
    if (layered) canvas.saveLayer(plan.bounds, fadePaint(opacity)..blendMode = mix);
    plan.paint(canvas, fills);
    if (layered) canvas.restore();
    canvas.restore();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<ShapeLayout>('layout', _layoutSpec));
    properties.add(DiagnosticsProperty<ShapeAppearance>('appearance', _appearance));
    properties.add(IterableProperty<Fill>('fill', _fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', _stroke, defaultValue: null));
    properties.add(IterableProperty<ShapeEffect>('effects', _effects));
  }
}

/// The shapes a rectangle paints at one size: its fill's outline, its shadows and its stroke band, and the blurs
/// over them all.
final class _PaintPlan {
  factory _PaintPlan({
    required Size size,
    required ShapeAppearance appearance,
    required Stroke? stroke,
    required List<ShapeEffect> effects,
  }) {
    final CornerRadius corner = appearance.cornerRadius;
    final int smoothing = appearance.cornerSmoothing;
    final ui.Rect rect = ui.Offset.zero & size;
    final ui.Path shape = buildCornerPath(rect, corner, smoothing);

    // The outer edge, including an outside stroke; effects are measured from it.
    final double outset = stroke?.outset ?? 0;
    final ui.Rect silhouetteRect = rect.inflate(outset);
    final ui.Path silhouette = outset == 0 ? shape : buildCornerPath(silhouetteRect, corner.expand(outset), smoothing);

    final (List<_DrawCommand> dropShadows, double dropReach) = _dropShadowsOf(effects, rect, corner, smoothing, outset);
    final ui.Rect bounds = silhouetteRect.inflate(dropReach + 1);
    final List<LayerBlur> blurs = layerBlursOf(effects);
    double blurReach = 0;
    for (final LayerBlur blur in blurs) {
      blurReach += effectReach(blur);
    }
    return _PaintPlan._(
      size: size,
      stroke: stroke,
      bounds: bounds.inflate(blurReach),
      blurs: blurs,
      rect: rect,
      outset: outset,
      shape: shape,
      fillShape: _fillOutline(rect, corner, smoothing, shape, stroke),
      dropShadows: dropShadows,
      knockOut: dropShadows.isEmpty ? null : _outside(silhouette, bounds),
      strokes: _strokeBands(rect, corner, smoothing, stroke),
      innerShadows: _innerShadowsOf(effects, silhouette, silhouetteRect, corner, smoothing, outset),
      innerShadowClip: silhouette,
    );
  }

  _PaintPlan._({
    required this.size,
    required this._stroke,
    required this.bounds,
    required this._blurs,
    required this._rect,
    required this._outset,
    required this._shape,
    required this._fillShape,
    required this._dropShadows,
    required this._knockOut,
    required this._strokes,
    required this._innerShadows,
    required this._innerShadowClip,
  });

  final Size size;
  final Stroke? _stroke;

  /// Everything the plan paints lies within it, blurred and all.
  final ui.Rect bounds;

  /// Topmost first; each blurs everything below it, and the one below it.
  final List<LayerBlur> _blurs;

  final ui.Rect _rect;
  final double _outset;
  final ui.Path _shape;
  final ui.Path _fillShape;
  final List<_DrawCommand> _dropShadows;

  /// Everything around the layer: drop shadows are clipped to it, so a see-through layer doesn't show its own.
  final ui.Path? _knockOut;
  final List<_DrawCommand> _strokes;
  final List<_DrawCommand> _innerShadows;
  final ui.Path _innerShadowClip;

  /// Under an opaque stroke, the fill ends at the stroke's centre line so no fringe shows past it.
  static ui.Path _fillOutline(ui.Rect rect, CornerRadius corner, int smoothing, ui.Path shape, Stroke? stroke) {
    final double fillOffset = stroke == null || !_coversEdge(stroke) ? 0 : stroke.outset - stroke.weight / 2;
    final ui.Rect fillRect = rect.inflate(fillOffset);
    return fillOffset == 0 || fillRect.isEmpty
        ? shape
        : buildCornerPath(fillRect, corner.expand(fillOffset), smoothing);
  }

  /// The drop shadows, the last painting first, and how far past the outer edge they reach.
  static (List<_DrawCommand>, double) _dropShadowsOf(
    List<ShapeEffect> effects,
    ui.Rect rect,
    CornerRadius corner,
    int smoothing,
    double outset,
  ) {
    final List<_DrawCommand> commands = <_DrawCommand>[];
    double reach = 0;
    // Topmost first, so the last paints first.
    for (final ShapeEffect effect in effects.reversed) {
      if (effect is! DropShadow) continue;
      final double grow = outset + effect.spread;
      final ui.Path path = buildCornerPath(
        rect.inflate(grow).shift(effect.position.toOffset()),
        corner.expand(grow),
        smoothing,
      );
      commands.add(_PathCommand(path, shadowPaint(effect)));
      reach = math.max(reach, effectReach(effect, spread: effect.spread));
    }
    return (commands, reach);
  }

  /// The stroke's band, one per paint, the last painting first.
  static List<_DrawCommand> _strokeBands(ui.Rect rect, CornerRadius corner, int smoothing, Stroke? stroke) {
    if (stroke == null || stroke.weight == 0) return const <_DrawCommand>[];
    final double inner = stroke.outset - stroke.weight;
    return <_DrawCommand>[
      for (final Fill layer in stroke.fill.reversed)
        _band(rect, corner, smoothing, stroke.outset, inner, paintFor(layer, rect)),
    ];
  }

  /// The inner shadows, the last painting first: each the outside of its hole, clipped to the silhouette.
  static List<_DrawCommand> _innerShadowsOf(
    List<ShapeEffect> effects,
    ui.Path silhouette,
    ui.Rect silhouetteRect,
    CornerRadius corner,
    int smoothing,
    double outset,
  ) => <_DrawCommand>[
    for (final ShapeEffect effect in effects.reversed)
      if (effect is InnerShadow)
        _PathCommand(_innerShadow(effect, silhouette, silhouetteRect, corner, smoothing, outset), shadowPaint(effect)),
  ];

  static ui.Path _innerShadow(
    InnerShadow effect,
    ui.Path silhouette,
    ui.Rect silhouetteRect,
    CornerRadius corner,
    int smoothing,
    double outset,
  ) {
    final ui.Rect holeRect = silhouetteRect.deflate(effect.spread).shift(effect.position.toOffset());
    // Spread past the middle leaves no hole: the whole silhouette is in shadow.
    if (holeRect.width <= 0 || holeRect.height <= 0) return silhouette;
    final ui.Path hole = buildCornerPath(holeRect, corner.expand(outset - effect.spread), smoothing);
    return _outside(hole, silhouetteRect.inflate(effectReach(effect, spread: effect.spread) + 1));
  }

  bool contains(ui.Offset position) => _shape.contains(position);

  /// [fill] over these shapes, topmost first, in a layer of [opacity].
  _Fills fillsFor(List<Fill> fill, {double opacity = 1}) {
    // An opaque layer covers its drop shadows anyway, and a clip is costly to draw.
    final bool opaque = fill.any(isOpaque) && (_outset == 0 || _coversEdge(_stroke!));
    // A single paint fades as the layer does: its alpha times the opacity.
    final bool faded =
        opacity < 1 && fill.length == 1 && _strokes.isEmpty && _dropShadows.isEmpty && _innerShadows.isEmpty;
    return _Fills(
      <_DrawCommand>[
        for (final Fill layer in fill.reversed)
          _PathCommand(_fillShape, faded ? _fade(paintFor(layer, _rect), opacity) : paintFor(layer, _rect)),
      ],
      opaque ? null : _knockOut,
      faded: faded,
    );
  }

  static ui.Paint _fade(ui.Paint paint, double opacity) =>
      paint..color = paint.color.withValues(alpha: paint.color.a * opacity);

  /// Drop shadows, the fill, inner shadows, then the stroke over them: a shadow darkens the fill, never the stroke.
  /// Then all of it blurred.
  void paint(ui.Canvas canvas, _Fills fills) {
    if (_blurs.isEmpty) return _paintLayers(canvas, fills);
    paintLayerBlurred(canvas, _blurs, _rect, bounds, () => _paintLayers(canvas, fills));
  }

  void _paintLayers(ui.Canvas canvas, _Fills fills) {
    _drawAll(canvas, _dropShadows, clip: fills.shadowClip);
    _drawAll(canvas, fills.commands);
    _drawAll(canvas, _innerShadows, clip: _innerShadowClip);
    _drawAll(canvas, _strokes);
  }

  static void _drawAll(ui.Canvas canvas, List<_DrawCommand> commands, {ui.Path? clip}) {
    if (commands.isEmpty) return;
    if (clip != null) {
      canvas.save();
      canvas.clipPath(clip);
    }
    for (final _DrawCommand command in commands) {
      command.draw(canvas);
    }
    if (clip != null) canvas.restore();
  }

  /// The ring between [rect]'s outline moved out by [outer] and by [inner], so each edge keeps its own radius.
  static _DrawCommand _band(
    ui.Rect rect,
    CornerRadius corner,
    int smoothing,
    double outer,
    double inner,
    ui.Paint paint,
  ) {
    if (smoothing != 0) {
      // Smoothed: the shape's own outline stroked, so both edges stay parallel to it.
      final ui.Path shape = buildCornerPath(rect, corner, smoothing);
      final bool straddles = outer > 0 && inner < 0;
      paint
        ..style = .stroke
        ..strokeWidth = straddles ? outer - inner : 2 * (outer - inner);
      final ui.Path? clip = straddles ? null : (outer == 0 ? shape : _outside(shape, rect.inflate(outer + 1)));
      return _PathCommand(shape, paint, clip: clip);
    }
    final ui.Rect outerRect = rect.inflate(outer);
    final ui.Rect innerRect = rect.inflate(inner);
    if (corner.isZero && !innerRect.isEmpty) {
      // Sharp corners: one outline along the band's middle, as Flutter draws a border.
      paint
        ..style = .stroke
        ..strokeWidth = outer - inner;
      return _RectCommand(rect.inflate((outer + inner) / 2), paint);
    }
    final CornerRadius outerRadius = _offset(corner, outer);
    // Too thick for a hole: the band fills the whole outer shape.
    if (innerRect.isEmpty) return _PathCommand(buildCornerPath(outerRect, outerRadius, 0), paint);
    // Drawn as Flutter draws a border, pixel for pixel.
    return _RingCommand(outerRadius.toRRect(outerRect), _offset(corner, inner).toRRect(innerRect), paint);
  }

  /// [corner] for an outline moved out by [by]; sharp corners stay sharp, as a miter join keeps them.
  static CornerRadius _offset(CornerRadius corner, double by) =>
      corner.map((double r) => r == 0 ? 0 : math.max(r + by, 0));

  static bool _coversEdge(Stroke stroke) => stroke.fill.any(isOpaque);

  static ui.Path _outside(ui.Path path, ui.Rect bounds) => ui.Path()
    ..fillType = .evenOdd
    ..addRect(bounds)
    ..addPath(path, .zero);
}

/// The fill's draw commands, the first entry topmost so painting last, and the clip its drop shadows need.
final class _Fills {
  const _Fills(this.commands, this.shadowClip, {this.faded = false});

  final List<_DrawCommand> commands;
  final ui.Path? shadowClip;

  /// Whether the layer's opacity is already in its one paint.
  final bool faded;
}

/// One shape drawn with one paint, within [clip] when there is one.
sealed class _DrawCommand {
  const _DrawCommand(this.paint, {this.clip});

  final ui.Paint paint;
  final ui.Path? clip;

  void draw(ui.Canvas canvas) {
    final ui.Path? clip = this.clip;
    if (clip == null) return _drawShape(canvas);
    canvas
      ..save()
      ..clipPath(clip);
    _drawShape(canvas);
    canvas.restore();
  }

  void _drawShape(ui.Canvas canvas);
}

final class _PathCommand extends _DrawCommand {
  const _PathCommand(this.path, super.paint, {super.clip});

  final ui.Path path;

  @override
  void _drawShape(ui.Canvas canvas) => canvas.drawPath(path, paint);
}

final class _RectCommand extends _DrawCommand {
  const _RectCommand(this.rect, super.paint);

  final ui.Rect rect;

  @override
  void _drawShape(ui.Canvas canvas) => canvas.drawRect(rect, paint);
}

/// The ring between two rounded rects, as Flutter draws a rounded border.
final class _RingCommand extends _DrawCommand {
  const _RingCommand(this.outer, this.inner, super.paint);

  final ui.RRect outer;
  final ui.RRect inner;

  @override
  void _drawShape(ui.Canvas canvas) => canvas.drawDRRect(outer, inner, paint);
}
