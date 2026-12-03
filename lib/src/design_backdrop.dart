import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'blend_drawing.dart' show DrawingSoFar;
import 'pixel_grid.dart' show DrawsAtViewPixels;

/// Hands the background blur of the layer [child] draws what [below] draws, as a frame hands its layers what's
/// drawn before them: for layers that sit in no frame. [below] is drawn too unless [drawsBelow] is false, as when a
/// layer is drawn alone and its background blur still blurs what lies under it.
///
/// The layer is [child] itself, or sits in it inside widgets made for one child, such as [Padding] or [Transform].
/// Inside a [Stack], a [Column] or another widget made for several, it's handed nothing, even when it's the only
/// child.
///
/// Both are laid out at this widget's size, from its top-left, [below] first.
final class DesignBackdrop extends MultiChildRenderObjectWidget {
  /// Hands [child]'s background blur what [below] draws.
  DesignBackdrop({super.key, required Widget below, required Widget child, this.drawsBelow = true})
    : super(children: <Widget>[below, child]);

  /// Whether what's below is drawn as well as blurred.
  final bool drawsBelow;

  @override
  RenderDesignBackdrop createRenderObject(BuildContext context) =>
      RenderDesignBackdrop(drawsBelow: drawsBelow)..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderDesignBackdrop renderObject) => renderObject
    ..drawsBelow = drawsBelow
    ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Key>('key', key, defaultValue: null))
      ..add(DiagnosticsProperty<Widget>('below', children[0]))
      ..add(DiagnosticsProperty<Widget>('child', children[1]))
      ..add(FlagProperty('drawsBelow', value: drawsBelow, ifFalse: 'hiding the backdrop'));
  }
}

final class _BackdropParentData extends ContainerBoxParentData<RenderBox> {}

/// Paints its first child, unless told not to, then its second, whose background blur is handed the first.
final class RenderDesignBackdrop extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BackdropParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BackdropParentData>,
        DrawsAtViewPixels {
  /// Hands the second child's background blur what the first draws, drawing the first too when [drawsBelow].
  RenderDesignBackdrop({required this._drawsBelow});

  /// Whether the first child is drawn as well as handed over.
  bool get drawsBelow => _drawsBelow;
  bool _drawsBelow;
  set drawsBelow(bool value) {
    if (_drawsBelow == value) return;
    _drawsBelow = value;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BackdropParentData) child.parentData = _BackdropParentData();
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
  void paint(PaintingContext context, Offset offset) {
    final RenderBox? below = firstChild, layer = lastChild;
    if (below == null || layer == null || identical(below, layer)) return defaultPaint(context, offset);
    final BackdropEffects omitted = omittedBackdropEffectsIn(context);
    final RenderDesignBackdropped? target = backdroppedIn(layer, omittedEffects: omitted);
    if (target == null) {
      if (_drawsBelow) context.paintChild(below, offset);
      return context.paintChild(layer, offset);
    }
    final Rect bounds = paintBounds.shift(offset);
    final BackdropEffects held = heldBackdropEffects(below, backdropEffectsOf(target).removing(omitted));
    final List<BackdropEffects> scopes = backdropScopesFor(target, omitted, held);
    final Map<BackdropEffects, DrawingSoFar> alternate = <BackdropEffects, DrawingSoFar>{
      for (final BackdropEffects scope in scopes)
        if (scope != .none) scope: DrawingSoFar(context, bounds, omittedEffects: scope)..paintChild(below, offset),
    };
    // Paint what's shown last, after all the drawings that serve only as backdrops.
    final DrawingSoFar drawn = DrawingSoFar(context, bounds)..paintChild(below, offset);
    bool drawnOnScreen = false;
    try {
      paintHandingBackdrop(
        _drawsBelow ? drawn : context,
        offset,
        sources: <BackdropEffects, DrawingSoFar>{
          for (final BackdropEffects scope in scopes) scope: alternate[scope] ?? drawn,
        },
        owner: this,
        target: target,
        paintLayer: (PaintingContext c, Offset o) => c.paintChild(layer, o),
      );
      if (_drawsBelow) {
        drawn.drawOnScreen();
        drawnOnScreen = true;
      }
    } finally {
      for (final DrawingSoFar drawing in alternate.values) {
        drawing.discard();
      }
      if (!drawnOnScreen) drawn.discard();
    }
  }
}
