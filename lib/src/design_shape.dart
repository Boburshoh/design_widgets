import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'blur_quality.dart';
import 'effect.dart';
import 'fill.dart';
import 'pattern_resources.dart';
import 'render_design_shape.dart';
import 'shape_geometry.dart';
import 'stroke.dart';

/// The geometry and paints a shape widget supplies before layout.
abstract interface class ShapeWidget implements Widget {
  /// The shape's appearance.
  Appearance get appearance;

  /// The fill layers, topmost first.
  List<Fill> get fill;

  /// The stroke, or `null` for none.
  Stroke? get stroke;

  /// The effects, topmost first. Inner shadows fall on the fill beneath the stroke.
  List<ShapeEffect> get effects;

  /// Builds the shape's geometry in [box].
  ShapeGeometry geometryIn(Rect box);
}

/// The layout and paint shared by shape widgets.
abstract base class DesignShape<T extends RenderDesignShape<Appearance>> extends MultiChildRenderObjectWidget
    implements ShapeWidget {
  /// Creates a shape widget with the given dimensions and paints.
  const DesignShape({super.key, this.width, this.height, required this.fill, this.stroke, required this.effects})
    : assert(width == null || width >= 0, 'width must be >= 0'),
      assert(height == null || height >= 0, 'height must be >= 0');

  /// The fixed width in logical pixels, or `null` to take the parent's width.
  final double? width;

  /// The fixed height in logical pixels, or `null` to take the parent's height.
  final double? height;

  /// The fill layers, topmost first.
  @override
  final List<Fill> fill;

  @override
  List<Widget> get children => patternChildren(fill.followedBy(stroke?.fill ?? const <Fill>[]));

  /// The stroke, or `null` for none.
  @override
  final Stroke? stroke;

  /// The effects, topmost first. Inner shadows fall on the fill beneath the stroke.
  @override
  final List<ShapeEffect> effects;

  /// Creates the kind's render object with its initial size, paints and blur quality.
  @protected
  T createShape(
    double? width,
    double? height,
    List<Fill> fill,
    Stroke? stroke,
    List<ShapeEffect> effects,
    BlurQuality blurs,
  );

  /// Updates the properties owned by the kind.
  @protected
  void updateShape(T renderObject);

  /// Adds diagnostics for the properties owned by the kind.
  @protected
  void debugShapeProperties(DiagnosticPropertiesBuilder properties);

  @override
  T createRenderObject(BuildContext context) =>
      createShape(width, height, fill, stroke, effects, DesignBlurQuality.blursOf(context))
        ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context)
        ..imageConfiguration = createLocalImageConfiguration(context);

  @override
  void updateRenderObject(BuildContext context, T renderObject) {
    updateShape(renderObject);
    renderObject
      ..imageConfiguration = createLocalImageConfiguration(context)
      ..width = width
      ..height = height
      ..fill = fill
      ..stroke = stroke
      ..effects = effects
      ..blurDrawing = DesignBlurQuality.blursOf(context)
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Key>('key', key, defaultValue: null));
    properties.add(DoubleProperty('width', width, defaultValue: null));
    properties.add(DoubleProperty('height', height, defaultValue: null));
    debugShapeProperties(properties);
    properties.add(IterableProperty<Fill>('fill', fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', stroke, defaultValue: null));
    properties.add(IterableProperty<ShapeEffect>('effects', effects));
  }
}
