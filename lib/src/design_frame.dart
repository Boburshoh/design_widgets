/// @docImport 'frame_child.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'auto_layout.dart';
import 'content_effects.dart';
import 'corner_radius.dart';
import 'design_rectangle.dart';
import 'effect.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'frame_backdrop.dart';
import 'frame_parent_data.dart';
import 'grid_layout.dart';
import 'layer_composite.dart';
import 'layout_constraints.dart';
import 'paints.dart' show FillRendering, isPicturePaint;
import 'rectangle_geometry.dart' show FrameCorners;
import 'render_design_frame.dart';
import 'stroke.dart';

/// A frame: a box of its own size with fills, strokes, effects and corners, holding [children] at their places, cut to
/// its box when it clips content.
///
/// Its fills and their shadows go under its layers, its strokes over them. A frame without fills casts its shadows
/// from what's drawn inside it, as a group does; a layer blur blurs it all. Drawn at another size than its [width]
/// and [height], each child outside the flow keeps its place by its [LayoutConstraints].
final class DesignFrame extends StatelessWidget {
  /// Creates a frame holding [children], each usually a [FrameChild].
  const DesignFrame({
    super.key,
    this.width,
    this.height,
    this.appearance = const ShapeAppearance(),
    this.fill = const <Fill>[],
    this.stroke,
    this.effects = const <ShapeEffect>[],
    this.clipContent = true,
    this.autoLayout,
    this.gridLayout,
    this.children = const <Widget>[],
  }) : assert(autoLayout == null || gridLayout == null, 'a frame has an auto layout or a grid, not both'),
       assert(width == null || width >= 0, 'width must be >= 0'),
       assert(height == null || height >= 0, 'height must be >= 0'),
       assert(width != null || autoLayout != null || gridLayout != null, 'width is required on a fixed side'),
       assert(height != null || autoLayout != null || gridLayout != null, 'height is required on a fixed side');

  /// The frame's width in logical pixels.
  ///
  /// Required on a fixed side. On a side the frame hugs it is two things, and nothing else: the frame's width where
  /// its layers give it none (no layer in the flow, one that isn't a text filling a row along, every layer of a
  /// column stretched with no width of its own, a grid column that isn't fixed and holds no layer), 0 when left
  /// out; and the width its layers outside the flow were placed against, which is the width it hugs to when left
  /// out. A frame is drawn at the size it's laid out at, whatever was given.
  final double? width;

  /// The frame's height in logical pixels.
  ///
  /// Required on a fixed side. On a side the frame hugs, the same two things as [width], down.
  final double? height;

  /// Its opacity, corners and blend mode.
  final ShapeAppearance appearance;

  /// Its fills, topmost first.
  final List<Fill> fill;

  /// Its strokes, drawn over its layers.
  final Stroke? stroke;

  /// Its shadows and blurs.
  final List<ShapeEffect> effects;

  /// Clip content: whether its layers are cut to its box, along its corners.
  final bool clipContent;

  /// How it lines up its layers and sizes itself around them; null to leave each at its place.
  final AutoLayout? autoLayout;

  /// How it sets its layers in rows and columns; null for none.
  final GridLayout? gridLayout;

  /// Its layers, bottom first.
  final List<Widget> children;

  /// How far its own stroke takes room inside it from its layers: all of an inside one; a centered or outside one none.
  double get _strokeInside => switch (stroke) {
    final Stroke s when s.position == .inside => s.weight,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    assert(
      width != null || (autoLayout?.horizontalResizing ?? gridLayout?.horizontalResizing) == .hugContents,
      'width is required on a fixed side',
    );
    assert(
      height != null || (autoLayout?.verticalResizing ?? gridLayout?.verticalResizing) == .hugContents,
      'height is required on a fixed side',
    );
    final bool filled = fill.any((Fill layer) => layer.shows);
    final FrameCorners corners = (radius: appearance.cornerRadius, smoothing: appearance.cornerSmoothing);
    final ShapeAppearance box = ShapeAppearance(cornerRadius: corners.radius, cornerSmoothing: corners.smoothing);
    final EffectPlan<ShapeEffect> plan = EffectPlan(effects, layer: .frame);
    Widget drawn = _FrameBody(
      width: width,
      height: height,
      autoLayout: autoLayout,
      gridLayout: gridLayout,
      strokeInside: _strokeInside,
      clipContent: clipContent,
      corners: corners,
      children: <Widget>[
        if (filled)
          _FrameSlot(
            role: .background,
            // A filled frame casts its shadows from its fills.
            child: DesignRectangle(appearance: box, fill: fill, effects: plan.shadowEffects),
          ),
        ...children,
        if (stroke != null)
          _FrameSlot(
            role: .outline,
            child: DesignRectangle(appearance: box, stroke: stroke),
          ),
      ],
    );
    if (plan.backgroundBlur != null || plan.glass != null) {
      final bool picture = filled && fill.every((Fill layer) => isPicturePaint(layer) || !layer.shows);
      drawn = FrameBackdrop(
        blur: plan.backgroundBlur,
        glass: plan.glass,
        corners: corners,
        filled: filled,
        picture: picture,
        child: drawn,
      );
    }
    return _composited(
      drawn,
      appearance: appearance,
      effects: plan,
      // An unfilled frame's shadows are cast from its layers, as a group's are.
      castsShadows: !filled,
      // An unfilled frame doesn't show its layers' shadows within its own box.
      knockOut: filled ? null : corners,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Key>('key', key, defaultValue: null))
      ..add(DoubleProperty('width', width, defaultValue: null))
      ..add(DoubleProperty('height', height, defaultValue: null))
      ..add(DiagnosticsProperty<ShapeAppearance>('appearance', appearance))
      ..add(IterableProperty<Fill>('fill', fill))
      ..add(DiagnosticsProperty<Stroke>('stroke', stroke, defaultValue: null))
      ..add(IterableProperty<ShapeEffect>('effects', effects))
      ..add(FlagProperty('clipContent', value: clipContent, ifFalse: 'not clipping'))
      ..add(DiagnosticsProperty<AutoLayout>('autoLayout', autoLayout, defaultValue: null))
      ..add(DiagnosticsProperty<GridLayout>('gridLayout', gridLayout, defaultValue: null))
      ..add(IterableProperty<Widget>('children', children, defaultValue: const <Widget>[]));
  }
}

/// [drawn], what a frame or group draws, with [effects] cast from it all: shadows taken from whatever it draws, unless
/// not [castsShadows], without a spread, hidden within its box of [knockOut]'s corners where given; then faded and
/// mixed with what's below by [appearance].
Widget _composited(
  Widget drawn, {
  required Appearance appearance,
  required EffectPlan<ShapeEffect> effects,
  bool castsShadows = true,
  FrameCorners? knockOut,
}) {
  if (castsShadows && effects.casts || effects.filters.isNotEmpty) {
    drawn = ContentEffects(effects: effects, castsShadows: castsShadows, knockOut: knockOut, child: drawn);
  }
  return LayerComposite(opacity: appearance.opacity, blendMode: appearance.blendMode, child: drawn);
}

/// A group: its layers drawn together, with no fills, strokes or clip of its own; its shadows cast from all of them as
/// one, then faded and mixed with what's below as one.
///
/// Each child, usually a [FrameChild], is placed by its `x` and `y` from the group's top-left, not from the group's
/// parent. Drawn at another size than its [width] and [height], the group scales its layers.
final class DesignGroup extends StatelessWidget {
  /// Creates a group holding [children].
  const DesignGroup({
    super.key,
    required this.width,
    required this.height,
    this.appearance = const GroupAppearance(),
    this.effects = const <ShapeEffect>[],
    this.children = const <Widget>[],
  }) : assert(width >= 0, 'width must be >= 0'),
       assert(height >= 0, 'height must be >= 0');

  /// The group's width in logical pixels, usually the width of its layers' bounds.
  final double width;

  /// The group's height in logical pixels, usually the height of its layers' bounds.
  final double height;

  /// Its opacity and blend mode.
  final GroupAppearance appearance;

  /// Its shadows, cast from all its layers together, and its blurs.
  final List<ShapeEffect> effects;

  /// Its layers, bottom first.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _composited(
    _FrameBody(width: width, height: height, scalesLayers: true, children: children),
    appearance: appearance,
    effects: EffectPlan(effects, layer: .group),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Key>('key', key, defaultValue: null))
      ..add(DoubleProperty('width', width))
      ..add(DoubleProperty('height', height))
      ..add(DiagnosticsProperty<GroupAppearance>('appearance', appearance))
      ..add(IterableProperty<ShapeEffect>('effects', effects))
      ..add(IterableProperty<Widget>('children', children, defaultValue: const <Widget>[]));
  }
}

/// A frame's fills or strokes, drawn at the frame's size.
final class _FrameSlot extends ParentDataWidget<FrameParentData> {
  const _FrameSlot({required this.role, required super.child});

  final FrameChildRole role;

  @override
  void applyParentData(RenderObject renderObject) {
    final FrameParentData data = renderObject.parentData! as FrameParentData;
    if (data.role == role) return;
    data.role = role;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => DesignFrame;
}

final class _FrameBody extends MultiChildRenderObjectWidget {
  const _FrameBody({
    required this.width,
    required this.height,
    this.autoLayout,
    this.gridLayout,
    this.strokeInside = 0,
    this.clipContent = false,
    this.corners = (radius: CornerRadius.zero, smoothing: 0),
    this.scalesLayers = false,
    super.children,
  });

  final double? width;
  final double? height;
  final AutoLayout? autoLayout;
  final GridLayout? gridLayout;
  final double strokeInside;
  final bool clipContent;
  final FrameCorners corners;
  final bool scalesLayers;

  @override
  RenderDesignFrame createRenderObject(BuildContext context) => RenderDesignFrame(
    designWidth: width,
    designHeight: height,
    autoLayout: autoLayout,
    gridLayout: gridLayout,
    strokeInside: strokeInside,
    clipContent: clipContent,
    cornerRadius: corners.radius,
    cornerSmoothing: corners.smoothing,
    scalesLayers: scalesLayers,
  )..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderDesignFrame renderObject) {
    renderObject
      ..designWidth = width
      ..designHeight = height
      ..autoLayout = autoLayout
      ..gridLayout = gridLayout
      ..strokeInside = strokeInside
      ..clipContent = clipContent
      ..cornerRadius = corners.radius
      ..cornerSmoothing = corners.smoothing
      ..scalesLayers = scalesLayers
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
  }
}
