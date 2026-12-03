import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'blur_quality.dart';
import 'design_shape.dart';
import 'effect.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'line_cap.dart';
import 'line_geometry.dart';
import 'render_design_shape.dart';
import 'shape_geometry.dart';
import 'stroke.dart';
import 'stroke_painting.dart';

/// A zero-height line whose width gives the distance between its endpoints.
final class DesignLine extends DesignShape<RenderDesignLine> {
  /// Creates a line with a stroke, endpoint caps, and effects.
  const DesignLine({
    super.key,
    super.width,
    super.stroke,
    super.fill = const <Fill>[],
    super.effects = const <ShapeEffect>[],
    this.opacity = Appearance.maxOpacity,
    this.blendMode = .passThrough,
    this.startPoint = .none,
    this.endPoint = .none,
  }) : assert(opacity >= 0 && opacity <= Appearance.maxOpacity),
       super(height: 0);

  /// The opacity of the line and its effects in percent.
  final double opacity;

  /// The mode in which the line combines with layers behind it.
  final LayerBlendMode blendMode;

  /// The cap at the start of the line.
  final LineCap startPoint;

  /// The cap at the end of the line.
  final LineCap endPoint;

  @override
  GroupAppearance get appearance => GroupAppearance(opacity: opacity, blendMode: blendMode);

  @override
  ShapeGeometry geometryIn(Rect box) => LineGeometry(box, startPoint, endPoint);

  @override
  @protected
  RenderDesignLine createShape(
    double? width,
    double? height,
    List<Fill> fill,
    Stroke? stroke,
    List<ShapeEffect> effects,
    BlurQuality blurs,
  ) => RenderDesignLine(
    (startPoint, endPoint),
    width: width,
    appearance: appearance,
    fill: fill,
    stroke: stroke,
    effects: effects,
    blurDrawing: blurs,
  );

  @override
  @protected
  void updateShape(RenderDesignLine renderObject) => renderObject
    ..appearance = appearance
    ..endpoints = (startPoint, endPoint);

  @override
  @protected
  void debugShapeProperties(DiagnosticPropertiesBuilder properties) => properties
    ..add(DiagnosticsProperty<GroupAppearance>('appearance', appearance))
    ..add(EnumProperty<LineCap>('startPoint', startPoint))
    ..add(EnumProperty<LineCap>('endPoint', endPoint));
}

/// Paints the stroke of a zero-height line.
final class RenderDesignLine extends RenderDesignShape<GroupAppearance> {
  /// Creates the render object for a line with the given endpoint caps.
  RenderDesignLine(
    this._endpoints, {
    super.width,
    required super.appearance,
    required super.fill,
    required super.stroke,
    required super.effects,
    super.blurDrawing,
  }) : super(
         height: 0,
         effectLayer: const EffectLayer(
           'DesignLine',
           'line',
           backgroundBlur: true,
           noise: true,
           glass: true,
           texture: true,
         ),
       );

  (LineCap, LineCap) _endpoints;

  set endpoints((LineCap, LineCap) value) {
    if (_endpoints == value) return;
    _endpoints = value;
    shapeChanged();
  }

  @override
  @protected
  LineGeometry geometryIn(Rect box) => LineGeometry(box, _endpoints.$1, _endpoints.$2);

  FilledBand? get _band => switch (stroke) {
    final Stroke ink => geometryIn(Offset.zero & size).openBand(ink),
    null => null,
  };

  @override
  Rect get paintBounds {
    final Rect inherited = super.paintBounds;
    final FilledBand? band = _band;
    return band == null ? inherited : inherited.expandToInclude(band.bounds.inflate(-inherited.top));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestSelf(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  bool hitTestSelf(Offset position) => _band?.path.contains(position) ?? false;
}
