import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show protected;

import 'appearance.dart';
import 'rectangle_geometry.dart';
import 'render_design_shape.dart';
import 'shape_geometry.dart';

/// Paints a rectangle's fill, stroke and effects, its corners rounded and smoothed by its appearance.
final class RenderDesignRectangle extends RenderDesignShape<ShapeAppearance> {
  /// Draws a rectangle of [width] by [height], or its parent's size where one is null.
  RenderDesignRectangle({
    super.width,
    super.height,
    required super.appearance,
    required super.fill,
    required super.stroke,
    required super.effects,
    super.blurDrawing,
  }) : super(effectLayer: .rectangle);

  @override
  @protected
  ShapeGeometry geometryIn(ui.Rect box) => RectangleGeometry.fromAppearance(box, appearance);
}
