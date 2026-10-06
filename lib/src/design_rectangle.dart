import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'effect.dart';
import 'fill.dart';
import 'layout.dart';
import 'render_design_rectangle.dart';
import 'stroke.dart';

/// A rectangle with layered fill, stroke and effects.
class DesignRectangle extends LeafRenderObjectWidget {
  /// Creates a rectangle painted from [fill], [stroke] and [effects].
  const DesignRectangle({
    super.key,
    this.layout = const ShapeLayout(),
    this.appearance = const ShapeAppearance(),
    this.fill = const <Fill>[],
    this.stroke,
    this.effects = const <ShapeEffect>[],
  });

  /// Without a width or height, that side takes the parent's size.
  final ShapeLayout layout;

  /// The opacity and the corners.
  final ShapeAppearance appearance;

  /// The fill layers, topmost first.
  final List<Fill> fill;

  /// The stroke, or `null` for none.
  final Stroke? stroke;

  /// The drop and inner shadows, topmost first like [fill]. Inner shadows fall on the fill; the stroke paints over
  /// them.
  final List<ShapeEffect> effects;

  @override
  RenderDesignRectangle createRenderObject(BuildContext context) =>
      RenderDesignRectangle(layoutSpec: layout, appearance: appearance, fill: fill, stroke: stroke, effects: effects);

  @override
  void updateRenderObject(BuildContext context, RenderDesignRectangle renderObject) {
    renderObject
      ..layoutSpec = layout
      ..appearance = appearance
      ..fill = fill
      ..stroke = stroke
      ..effects = effects;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<ShapeLayout>('layout', layout));
    properties.add(DiagnosticsProperty<ShapeAppearance>('appearance', appearance));
    properties.add(IterableProperty<Fill>('fill', fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', stroke, defaultValue: null));
    properties.add(IterableProperty<ShapeEffect>('effects', effects));
  }
}
