import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'appearance.dart';
import 'blur_quality.dart';
import 'design_shape.dart';
import 'effect.dart';
import 'fill.dart';
import 'rectangle_geometry.dart';
import 'render_design_rectangle.dart';
import 'shape_geometry.dart';
import 'stroke.dart';

/// A rectangle with layered fill, stroke and effects.
final class DesignRectangle extends DesignShape<RenderDesignRectangle> {
  /// Creates a rectangle painted from [fill], [stroke] and [effects].
  const DesignRectangle({
    super.key,
    super.width,
    super.height,
    this.appearance = const ShapeAppearance(),
    super.fill = const <Fill>[],
    super.stroke,
    super.effects = const <ShapeEffect>[],
  });

  /// The opacity and the corners.
  @override
  final ShapeAppearance appearance;

  @override
  ShapeGeometry geometryIn(Rect box) => RectangleGeometry.fromAppearance(box, appearance);

  @override
  @protected
  RenderDesignRectangle createShape(
    double? width,
    double? height,
    List<Fill> fill,
    Stroke? stroke,
    List<ShapeEffect> effects,
    BlurQuality blurs,
  ) => RenderDesignRectangle(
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
  void updateShape(RenderDesignRectangle renderObject) => renderObject.appearance = appearance;

  @override
  @protected
  void debugShapeProperties(DiagnosticPropertiesBuilder properties) {
    properties.add(DiagnosticsProperty<ShapeAppearance>('appearance', appearance));
  }
}
