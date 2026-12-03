import 'dart:ui' show Path;

import 'stroke.dart';
import 'stroke_rendering.dart';

/// How far an outline lies from a shape's edge on each side, positive outwards.
typedef SideOffsets = ({double top, double right, double bottom, double left});

/// An outline that can move each side by its own stroke weight.
abstract interface class SidedOutline {
  /// Whether smoothing changes how the corners meet an uneven stroke.
  bool get hasSmoothedCorners;

  /// Moves the outline by [by], turning sharp corners by [join] or cutting them across when [bevel] is set.
  Path outlineBySides(SideOffsets by, LineJoin join, {bool bevel = false});
}

/// How far a stroke's outer edge lies out from the shape, side by side.
SideOffsets outerOffsets(Stroke stroke) {
  final StrokeSides w = stroke.weights;
  double out(double weight) => stroke.position.outset(weight);
  return (top: out(w.top), right: out(w.right), bottom: out(w.bottom), left: out(w.left));
}

/// How far a stroke's inner edge lies out from the shape, side by side.
SideOffsets innerOffsets(Stroke stroke) {
  final StrokeSides w = stroke.weights;
  double inner(double weight) => stroke.position.outset(weight) - weight;
  return (top: inner(w.top), right: inner(w.right), bottom: inner(w.bottom), left: inner(w.left));
}

/// Adds [b] to every side of [a].
SideOffsets plus(SideOffsets a, double b) =>
    (top: a.top + b, right: a.right + b, bottom: a.bottom + b, left: a.left + b);
