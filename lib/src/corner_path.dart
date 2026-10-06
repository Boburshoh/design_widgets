import 'dart:math' as math;
import 'dart:ui';

import 'corner_radius.dart';

/// The outline of [rect] with [radius] corners, smoothed by [smoothing] percent (`0`–`100`).
Path buildCornerPath(Rect rect, CornerRadius radius, int smoothing) {
  final double s = (smoothing / 100).clamp(0.0, 1.0);
  if (s == 0 || radius.isZero) {
    return Path()..addRRect(radius.toRRect(rect));
  }

  final double w = rect.width;
  final double h = rect.height;
  final _Corner tl = _Corner(radius.topLeft, radius.topRight, radius.bottomLeft, w, h, s);
  final _Corner tr = _Corner(radius.topRight, radius.topLeft, radius.bottomRight, w, h, s);
  final _Corner br = _Corner(radius.bottomRight, radius.bottomLeft, radius.topRight, w, h, s);
  final _Corner bl = _Corner(radius.bottomLeft, radius.bottomRight, radius.topLeft, w, h, s);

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
  factory _Corner(
    double r,
    double neighbourAlongWidth,
    double neighbourAlongHeight,
    double width,
    double height,
    double smoothing,
  ) {
    if (r <= 0) return const _Corner._sharp();

    final double alongWidth = _share(r, neighbourAlongWidth, width);
    final double alongHeight = _share(r, neighbourAlongHeight, height);
    final double budget = math.min(alongWidth, alongHeight);
    final double radius = math.min(r, budget);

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

  static double _share(double r, double neighbour, double edge) =>
      r + neighbour > 0 ? edge * r / (r + neighbour) : edge;

  static double _rad(double degrees) => degrees * math.pi / 180;
}
