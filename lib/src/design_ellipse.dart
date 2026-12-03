import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'appearance.dart';
import 'blur_quality.dart';
import 'design_shape.dart';
import 'effect.dart';
import 'effect_plan.dart';
import 'ellipse_arc.dart';
import 'ellipse_geometry.dart';
import 'fill.dart';
import 'render_design_shape.dart';
import 'shape_geometry.dart';
import 'stroke.dart';

/// A full ellipse, arc or ring with layered fill, stroke and effects.
final class DesignEllipse extends DesignShape<RenderDesignEllipse> {
  /// Creates an ellipse painted from [fill], [stroke] and [effects].
  const DesignEllipse({
    super.key,
    super.width,
    super.height,
    this.appearance = const VectorAppearance(),
    this.arc = const EllipseArc(),
    super.fill = const <Fill>[],
    super.stroke,
    super.effects = const <ShapeEffect>[],
  });

  /// The layer's opacity, blend mode and rounding of the arc's ends.
  @override
  final VectorAppearance appearance;

  /// The portion of the ellipse to draw and the size of its opening.
  final EllipseArc arc;

  @override
  ShapeGeometry geometryIn(Rect box) => EllipseGeometry(box, arc, appearance);

  @override
  @protected
  RenderDesignEllipse createShape(
    double? width,
    double? height,
    List<Fill> fill,
    Stroke? stroke,
    List<ShapeEffect> effects,
    BlurQuality blurs,
  ) => RenderDesignEllipse(
    arc,
    width: width,
    height: height,
    appearance: appearance,
    fill: fill,
    stroke: stroke,
    effects: effects,
    blurDrawing: blurs,
  );

  @override
  @protected
  void updateShape(RenderDesignEllipse renderObject) => renderObject
    ..appearance = appearance
    ..arc = arc;

  @override
  @protected
  void debugShapeProperties(DiagnosticPropertiesBuilder properties) {
    properties
      ..add(DiagnosticsProperty<VectorAppearance>('appearance', appearance))
      ..add(DiagnosticsProperty<EllipseArc>('arc', arc));
  }
}

/// Paints an ellipse's fill, stroke and effects along its arc.
final class RenderDesignEllipse extends RenderDesignShape<VectorAppearance> {
  /// Draws [arc] in the ellipse's box.
  RenderDesignEllipse(
    this._arc, {
    super.width,
    super.height,
    required super.appearance,
    required super.fill,
    required super.stroke,
    required super.effects,
    super.blurDrawing,
  }) : super(
         effectLayer: const EffectLayer(
           'DesignEllipse',
           'ellipse',
           backgroundBlur: true,
           noise: true,
           glass: true,
           texture: true,
         ),
       );

  /// The portion of the ellipse to draw and the size of its opening.
  EllipseArc get arc => _arc;
  EllipseArc _arc;
  set arc(EllipseArc value) {
    if (_arc == value) return;
    _arc = value;
    shapeChanged();
  }

  @override
  @protected
  ShapeGeometry geometryIn(Rect box) => EllipseGeometry(box, _arc, appearance);
}
