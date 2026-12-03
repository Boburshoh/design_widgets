import 'dart:math' as math;
import 'dart:ui';

import 'corner_radius.dart';
import 'sided_outline.dart';
import 'stroke.dart';
import 'stroke_rendering.dart';

/// How far toward its corner each control point of a cubic sits for the cubic to round a quarter turn as an
/// ellipse's arc does.
const double _quarterTurnControl = 0.5522847498307936;

/// [rect]'s edge moved by [by] on each side, the edges of a stroke whose sides differ: a rounded corner
/// moved out stays round and grows by the smaller positive offset. Moved in, it turns elliptical and shrinks
/// in each direction by its side's offset. A sharp corner moved out is square for a miter, cut across for a bevel,
/// and an ellipse for a round join. The ellipse is as wide and tall as its sides' offsets.
Path sidedOutline(
  Rect rect,
  CornerRadius corner,
  SideOffsets by,
  LineJoin join, {
  bool bevel = false,
  bool cubic = false,
}) {
  final Rect r = Rect.fromLTRB(rect.left - by.left, rect.top - by.top, rect.right + by.right, rect.bottom + by.bottom);
  if (r.width <= 0 || r.height <= 0) return Path();
  final LineJoin sharp = bevel ? .bevel : join;
  // Each corner's ellipse, (0, 0) for a point; and whether a sharp one is cut across instead.
  (Radius, bool) cornerOf(double radius, double across, double down) {
    if (radius > 0 && across >= 0 && down >= 0) {
      final double growth = across == 0 || down == 0 ? math.max(across, down) : math.min(across, down);
      return (Radius.circular(radius + growth), false);
    }
    if (radius > 0) return (Radius.elliptical(math.max(radius + across, 0), math.max(radius + down, 0)), false);
    if (across <= 0 || down <= 0 || sharp == .miter) return (Radius.zero, false);
    return (Radius.elliptical(across, down), sharp == .bevel);
  }

  final (Radius tl, bool tlCut) = cornerOf(corner.topLeft, by.left, by.top);
  final (Radius tr, bool trCut) = cornerOf(corner.topRight, by.right, by.top);
  final (Radius br, bool brCut) = cornerOf(corner.bottomRight, by.right, by.bottom);
  final (Radius bl, bool blCut) = cornerOf(corner.bottomLeft, by.left, by.bottom);
  final bool fits =
      tl.x + tr.x <= r.width && bl.x + br.x <= r.width && tl.y + bl.y <= r.height && tr.y + br.y <= r.height;
  if ((!cubic || !fits) && !tlCut && !trCut && !brCut && !blCut) {
    return Path()..addRRect(RRect.fromRectAndCorners(r, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl));
  }
  final Path path = Path()..moveTo(r.left + tl.x, r.top);
  void turn(Offset from, Offset to, Offset corner, Radius radius, bool cut) {
    path.lineTo(from.dx, from.dy);
    if (cut || radius == Radius.zero) {
      path.lineTo(to.dx, to.dy);
    } else if (cubic) {
      final Offset c1 = from + (corner - from) * _quarterTurnControl;
      final Offset c2 = to + (corner - to) * _quarterTurnControl;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    } else {
      path.arcToPoint(to, radius: radius);
    }
  }

  turn(Offset(r.right - tr.x, r.top), Offset(r.right, r.top + tr.y), r.topRight, tr, trCut);
  turn(Offset(r.right, r.bottom - br.y), Offset(r.right - br.x, r.bottom), r.bottomRight, br, brCut);
  turn(Offset(r.left + bl.x, r.bottom), Offset(r.left, r.bottom - bl.y), r.bottomLeft, bl, blCut);
  turn(Offset(r.left, r.top + tl.y), Offset(r.left + tl.x, r.top), r.topLeft, tl, tlCut);
  return path..close();
}

/// The paint box of the stroke before cutting the band to one side of the outline.
Rect uncutStrokeBox(Rect box, Stroke stroke) {
  final StrokeSides weights = stroke.weights;
  final double factor = stroke.position == .center ? 0.5 : 1;
  return Rect.fromLTRB(
    box.left - factor * weights.left,
    box.top - factor * weights.top,
    box.right + factor * weights.right,
    box.bottom + factor * weights.bottom,
  );
}
