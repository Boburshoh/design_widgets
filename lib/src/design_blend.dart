import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'awaited_resource.dart';
import 'blend_drawing.dart';
import 'design_shaders.dart';
import 'pixel_grid.dart' show DrawsAtViewPixels, viewPixelRatioOf;

/// [child] mixed with [backdrop], drawn beneath it, by [blendMode]: any mode, [LayerBlendMode.plusDarker] and
/// [LayerBlendMode.softLight] among them, which no canvas blend mode draws.
///
/// Both are laid out at this widget's size, from its top-left, [backdrop] first. For those two modes, what both draw
/// over [area] (this widget's box unless given) is drawn into images at the screen's scale and mixed by a shader;
/// [backdrop] is drawn as it is everywhere else. Until the shaders have loaded ([DesignShaders.load], which
/// `DesignWidgets.load` calls), they draw [child] as [LayerBlendMode.normal].
final class DesignBlend extends MultiChildRenderObjectWidget {
  /// Mixes [child] with [backdrop] by [blendMode].
  DesignBlend({super.key, required this.blendMode, required Widget backdrop, required Widget child, this.area})
    : super(children: <Widget>[backdrop, child]);

  /// How [children]'s second mixes with its first.
  final LayerBlendMode blendMode;

  /// Where the child draws, from this widget's top-left: its box, and as far as its stroke and shadows reach.
  final Rect? area;

  @override
  RenderDesignBlend createRenderObject(BuildContext context) =>
      RenderDesignBlend(blendMode: blendMode, area: area)
        ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderDesignBlend renderObject) {
    renderObject
      ..blendMode = blendMode
      ..area = area
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Key>('key', key, defaultValue: null));
    properties.add(EnumProperty<LayerBlendMode>('blendMode', blendMode));
    properties.add(DiagnosticsProperty<Widget>('backdrop', children[0]));
    properties.add(DiagnosticsProperty<Widget>('child', children[1]));
    properties.add(DiagnosticsProperty<Rect>('area', area, defaultValue: null));
  }
}

final class _BlendParentData extends ContainerBoxParentData<RenderBox> {}

/// Paints its first child, then its second mixed with it by a [LayerBlendMode].
final class RenderDesignBlend extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BlendParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BlendParentData>,
        AwaitsDesignResources,
        DrawsAtViewPixels {
  /// Creates a render object that mixes by [blendMode] over [area].
  RenderDesignBlend({required this._blendMode, this._area});

  /// How the second child mixes with the first.
  LayerBlendMode get blendMode => _blendMode;
  LayerBlendMode _blendMode;
  set blendMode(LayerBlendMode value) {
    if (_blendMode == value) return;
    _blendMode = value;
    markNeedsPaint();
  }

  /// Where the second child draws, from the top-left; the box when null.
  Rect? get area => _area;
  Rect? _area;
  set area(Rect? value) {
    if (_area == value) return;
    _area = value;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BlendParentData) child.parentData = _BlendParentData();
  }

  @override
  void performLayout() {
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      child.layout(constraints, parentUsesSize: true);
    }
    size = constraints.constrain(firstChild?.size ?? Size.zero);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => paintAwaiting(context, offset, _paint);

  void _paint(PaintingContext context, Offset offset) {
    final RenderBox? backdrop = firstChild, layer = lastChild;
    if (backdrop == null || layer == null || identical(backdrop, layer)) return defaultPaint(context, offset);
    final ui.BlendMode? mode = _blendMode.canvasBlendMode;
    final ui.FragmentProgram? program = mode == null ? blendProgram : null;
    if (program == null) {
      context.paintChild(backdrop, offset);
      if (mode == null) return context.paintChild(layer, offset);
      final ui.Canvas canvas = context.canvas;
      canvas.saveLayer(null, ui.Paint()..blendMode = mode);
      context.paintChild(layer, offset);
      canvas.restore();
      return;
    }
    final DrawingSoFar drawn = DrawingSoFar(context, paintBounds.shift(offset));
    drawn.paintChild(backdrop, offset);
    paintDesignMixed(
      drawn,
      offset,
      program: program,
      blendMode: _blendMode,
      area: _area ?? Offset.zero & size,
      devicePixelRatio: viewPixelRatioOf(this),
      above: (PaintingContext c, Offset o) => c.paintChild(layer, o),
    );
    drawn.drawOnScreen();
  }
}
