import 'dart:math' as math;
import 'dart:ui';

import 'corner_radius.dart';

/// The outline of [rect] with [radius] corners, smoothed by [smoothing] percent (`0`–`100`).
Path cornerPath(Rect rect, CornerRadius radius, int smoothing) {
  final double s = (smoothing / 100).clamp(0.0, 1.0);
  if (s == 0 || radius.isZero) {
    return Path()..addRRect(radius.toRRect(rect));
  }

  final (tl, tr, br, bl) = _corners(rect, radius, s);

  final Path path = Path()..moveTo(rect.left, rect.top + tl.p);
  _corner(path, rect.topLeft, const Offset(0, 1), const Offset(1, 0), tl);
  path.lineTo(rect.right - tr.p, rect.top);
  _corner(path, rect.topRight, const Offset(-1, 0), const Offset(0, 1), tr);
  path.lineTo(rect.right, rect.bottom - br.p);
  _corner(path, rect.bottomRight, const Offset(0, -1), const Offset(-1, 0), br);
  path.lineTo(rect.left + bl.p, rect.bottom);
  _corner(path, rect.bottomLeft, const Offset(1, 0), const Offset(0, -1), bl);
  return path..close();
}

/// [e1] and [e2] are unit vectors pointing away from [corner] along each edge.
void _corner(Path path, Offset corner, Offset e1, Offset e2, _Corner k) {
  if (k.radius == 0) {
    path.lineTo(corner.dx, corner.dy);
    return;
  }
  Offset at(double s1, double s2) => Offset(corner.dx + e1.dx * s1 + e2.dx * s2, corner.dy + e1.dy * s1 + e2.dy * s2);

  final double q = k.p - k.a - k.b - k.c;
  final Offset c1 = at(k.p - k.a, 0);
  final Offset c2 = at(k.p - k.a - k.b, 0);
  final Offset arcStart = at(q, k.d);
  path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, arcStart.dx, arcStart.dy);

  final Offset arcEnd = at(k.d, q);
  path.arcToPoint(arcEnd, radius: .circular(k.radius));

  final Offset c3 = at(0, k.p - k.a - k.b);
  final Offset c4 = at(0, k.p - k.a);
  final Offset end = at(0, k.p);
  path.cubicTo(c3.dx, c3.dy, c4.dx, c4.dy, end.dx, end.dy);
}

/// [p] is the corner's spread along each edge; [a]–[d] place the cubic control points.
final class _Corner {
  factory _Corner(double radius, double budget, double smoothing) {
    if (radius <= 0) return const _Corner._sharp();

    double p = (1 + smoothing) * radius;
    double s = smoothing;
    if (p > budget) {
      s = (budget / radius - 1).clamp(0.0, 1.0);
      p = budget;
    }

    final double arcDegrees = 90 * (1 - s);
    final double arc = math.sin(_rad(arcDegrees / 2)) * radius * math.sqrt2;
    final double alpha = (90 - arcDegrees) / 2;
    final double beta = 45 * s;
    final double c = radius * math.tan(_rad(beta / 2)) * math.cos(_rad(alpha));
    final double d = c * math.tan(_rad(alpha));
    final double b = (p - arc - c - d) / 3;
    return _Corner._(p: p, a: 2 * b, b: b, c: c, d: d, radius: radius);
  }

  const _Corner._({
    required this.p,
    required this.a,
    required this.b,
    required this.c,
    required this.d,
    required this.radius,
  });

  const _Corner._sharp() : p = 0, a = 0, b = 0, c = 0, d = 0, radius = 0;

  final double p;
  final double a;
  final double b;
  final double c;
  final double d;
  final double radius;

  static double _rad(double degrees) => degrees * math.pi / 180;
}

(_Corner, _Corner, _Corner, _Corner) _corners(Rect rect, CornerRadius radius, double smoothing) {
  final (:CornerRadius fit, :CornerRadius budget) = cornerRadiiWithBudget(rect, radius);
  return (
    _Corner(fit.topLeft, budget.topLeft, smoothing),
    _Corner(fit.topRight, budget.topRight, smoothing),
    _Corner(fit.bottomRight, budget.bottomRight, smoothing),
    _Corner(fit.bottomLeft, budget.bottomLeft, smoothing),
  );
}

/// The outline of [rect] in the pieces a stroke's dashes are laid along: each side and each corner its own piece, in
/// turn anticlockwise from the top-left corner down the left side. A smoothed corner is three, its curve, arc and
/// curve. Pieces of no length are left out.
List<Path> cornerOutlinePieces(Rect rect, CornerRadius radius, int smoothing) => <Path>[
  for (final OutlineSidePiece piece in cornerOutlineSides(rect, radius, smoothing)) piece.path,
];

/// One of the four sides of a rectangle.
enum RectangleSide {
  /// Its top side.
  top,

  /// Its right side.
  right,

  /// Its bottom side.
  bottom,

  /// Its left side.
  left,
}

/// A piece of a rectangle's outline with the sides it lies on: one for a side's line, two for a corner's piece.
typedef OutlineSidePiece = ({Path path, List<RectangleSide> sides});

/// A piece of an outline shorter than this has no length, and is left out.
const double _noLength = 1e-9;

/// [cornerOutlinePieces] with the sides each lies on; a corner's pieces lie on the two sides it joins.
List<OutlineSidePiece> cornerOutlineSides(Rect rect, CornerRadius radius, int smoothing) {
  final double s = (smoothing / 100).clamp(0.0, 1.0);
  final (tl, tr, br, bl) = _corners(rect, radius, s);
  final List<OutlineSidePiece> pieces = <OutlineSidePiece>[];
  void line(Offset from, Offset to, RectangleSide side) {
    if ((to - from).distance <= _noLength) return;
    pieces.add((
      path: Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      sides: <RectangleSide>[side],
    ));
  }

  void corner(Offset at, Offset e1, Offset e2, _Corner k, List<RectangleSide> sides) {
    if (k.radius == 0) return;
    for (final Path part in _cornerParts(at, e1, e2, k)) {
      pieces.add((path: part, sides: sides));
    }
  }

  line(Offset(rect.left, rect.top + tl.p), Offset(rect.left, rect.bottom - bl.p), .left);
  corner(rect.bottomLeft, const Offset(0, -1), const Offset(1, 0), bl, const <RectangleSide>[.left, .bottom]);
  line(Offset(rect.left + bl.p, rect.bottom), Offset(rect.right - br.p, rect.bottom), .bottom);
  corner(rect.bottomRight, const Offset(-1, 0), const Offset(0, -1), br, const <RectangleSide>[.bottom, .right]);
  line(Offset(rect.right, rect.bottom - br.p), Offset(rect.right, rect.top + tr.p), .right);
  corner(rect.topRight, const Offset(0, 1), const Offset(-1, 0), tr, const <RectangleSide>[.right, .top]);
  line(Offset(rect.right - tr.p, rect.top), Offset(rect.left + tl.p, rect.top), .top);
  corner(rect.topLeft, const Offset(1, 0), const Offset(0, 1), tl, const <RectangleSide>[.top, .left]);
  return pieces;
}

/// A corner's curve, arc and curve, from along [e1] to along [e2], turning anticlockwise; the curves of an unsmoothed
/// corner have no length and are left out.
List<Path> _cornerParts(Offset corner, Offset e1, Offset e2, _Corner k) {
  Offset at(double s1, double s2) => Offset(corner.dx + e1.dx * s1 + e2.dx * s2, corner.dy + e1.dy * s1 + e2.dy * s2);
  final double q = k.p - k.a - k.b - k.c;
  final Offset start = at(k.p, 0);
  final Offset arcStart = at(q, k.d);
  final Offset arcEnd = at(k.d, q);
  final Offset end = at(0, k.p);
  final List<Path> parts = <Path>[];
  if ((arcStart - start).distance > _noLength) {
    final Offset c1 = at(k.p - k.a, 0);
    final Offset c2 = at(k.p - k.a - k.b, 0);
    parts.add(
      Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, arcStart.dx, arcStart.dy),
    );
  }
  parts.add(
    Path()
      ..moveTo(arcStart.dx, arcStart.dy)
      ..arcToPoint(arcEnd, radius: .circular(k.radius), clockwise: false),
  );
  if ((end - arcEnd).distance > _noLength) {
    final Offset c3 = at(0, k.p - k.a - k.b);
    final Offset c4 = at(0, k.p - k.a);
    parts.add(
      Path()
        ..moveTo(arcEnd.dx, arcEnd.dy)
        ..cubicTo(c3.dx, c3.dy, c4.dx, c4.dy, end.dx, end.dy),
    );
  }
  return parts;
}
