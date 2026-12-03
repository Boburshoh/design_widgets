import 'package:flutter/rendering.dart';

/// A layer whose paint bounds cover its drawing, including anything it paints outside its layout box.
abstract interface class HasKnownPaintBounds {
  /// The bounds of the drawing in the layer's own coordinates.
  Rect get paintBounds;
}

/// A layer wrapper that forwards box measurement to its child.
abstract interface class LayerWrapper {
  /// The wrapped layer.
  RenderBox? get child;

  /// Whether this wrapper keeps drawing of its child together.
  bool get blocksPassThrough;
}

/// A box as big as the layer it wraps, standing in for it where a parent asks.
mixin WrapsLayer on RenderProxyBox {
  /// Where this wrapper can paint when its child is known to paint within [childBounds].
  Rect boundsWithChild(Rect childBounds) => (Offset.zero & size).expandToInclude(childBounds);

  /// The layer may draw past the box: a tap out there is still the layer's to take.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => size.contains(position)
      ? super.hitTest(result, position: position)
      : child?.hitTest(result, position: position) ?? false;

  /// The layer's own answer, null when it has no baseline: a proxy box otherwise takes that for an answer missing.
  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      child?.getDryBaseline(constraints, baseline);
}

/// Visits [start] and the boxes reached through its layer wrappers.
///
/// By default a wrapper that draws ends the walk. With [throughForeign], the walk can cross a
/// [RenderObjectWithChildMixin].
Iterable<RenderObject> walkLayerWrappers(
  RenderObject start, {
  bool throughDrawing = false,
  bool throughForeign = false,
  bool upward = false,
}) sync* {
  bool crosses(LayerWrapper wrapper) => throughDrawing || !wrapper.blocksPassThrough;

  for (RenderObject? box = start; box != null;) {
    yield box;
    if (upward) {
      if (box != start &&
          !switch (box) {
            final LayerWrapper wrapper => crosses(wrapper),
            _ => false,
          }) {
        return;
      }
      box = box.parent;
    } else {
      box = switch (box) {
        final LayerWrapper wrapper => crosses(wrapper) ? wrapper.child : null,
        _ when throughForeign => onlyChildOf(box),
        _ => null,
      };
    }
  }
}

/// Returns the child of [box] if it uses the single-child render object protocol.
RenderObject? onlyChildOf(RenderObject box) => box is RenderObjectWithChildMixin<RenderObject> ? box.child : null;
