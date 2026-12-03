import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';

/// A frame that keeps pictures made from what its layers paint: told when a layer below it that the framework
/// paints on its own, as a repaint boundary, is to paint again, of which the framework says nothing above it.
abstract interface class KeepsLayerPictures {
  /// Told that a layer somewhere below paints again on its own. Answers whether this draws again for it, having
  /// such a picture: the frames above then hear of it from this one.
  bool layerPaintsAlone();
}

/// A render object that numbers the times it's marked for painting: a frame that kept a picture of what this
/// painted knows by [paintVersion] that the picture still holds.
///
/// The framework marks a parent whenever a child is marked, up to the first repaint boundary, so the number of a
/// layer changes with anything under it. Where one of these is itself a repaint boundary, it tells those above.
mixin KeepsPaintVersion on RenderObject {
  /// A number that is another one after each time this, or anything it holds, was marked for painting.
  @internal
  int get paintVersion => _paintVersion;
  int _paintVersion = 0;

  @override
  void markNeedsPaint() {
    _paintVersion++;
    super.markNeedsPaint();
    if (isRepaintBoundary) _tellAbove();
  }

  // A repaint boundary whose layer alone changes, as a fade's opacity, isn't painted again, and looks otherwise.
  @override
  void markNeedsCompositedLayerUpdate() {
    _paintVersion++;
    super.markNeedsCompositedLayerUpdate();
    _tellAbove();
  }

  /// Gives this another number without marking it: for a box the framework doesn't reach, between a frame and the
  /// frame above that paints its layers one by one and so leaves it marked.
  @internal
  void paintsOtherwise() => _paintVersion++;

  /// The framework goes no further up from a repaint boundary: those above that number their paints do, to the
  /// first frame that draws again for it.
  void _tellAbove() {
    for (RenderObject? above = parent; above != null; above = above.parent) {
      if (above case final KeepsPaintVersion versioned) versioned._paintVersion++;
      if (above case final KeepsLayerPictures frame when frame.layerPaintsAlone()) return;
    }
  }
}

/// The number [layer] has, or null for a render object that keeps none: one of an app's own, whose paints can't be
/// told apart.
int? paintVersionOf(RenderObject layer) => switch (layer) {
  final KeepsPaintVersion versioned => versioned.paintVersion,
  _ => null,
};

/// Whether something under [layer], or [layer] itself, is a repaint boundary that keeps no [KeepsPaintVersion]: it
/// paints again without anything above it being told.
bool holdsUntoldBoundary(RenderObject layer) {
  if (layer.isRepaintBoundary && layer is! KeepsPaintVersion) return true;
  bool found = false;
  layer.visitChildren((RenderObject child) => found = found || holdsUntoldBoundary(child));
  return found;
}
