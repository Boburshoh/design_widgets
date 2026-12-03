import 'dart:math' as math;
import 'dart:ui';

import 'appearance.dart';
import 'ellipse_arc.dart';
import 'shape_geometry.dart';
import 'stroke.dart';
import 'stroke_dashes.dart';
import 'stroke_profile_band.dart' show profiledContours;

const double _turn = math.pi * 2;
const double _epsilon = 1e-7;

/// The closed outline of an ellipse, arc or ring.
final class EllipseGeometry extends ShapeGeometry implements StrokeOutlineGeometry {
  /// Fits [arc] and its corners into [box].
  EllipseGeometry(super.box, this._arc, VectorAppearance appearance)
    : _radius = appearance.cornerRadius,
      _smoothing = appearance.cornerSmoothing / 100;

  final EllipseArc _arc;
  final double _radius;
  final double _smoothing;

  double get _sweep => _arc.sweep * (math.pi / 50);
  bool get _whole => _arc.sweep.abs() >= 100 - 1e-5;

  late final List<List<_Edge>> _contours = _buildContours(box, _radius);

  @override
  late final List<Path> fillRegions = _contours.isEmpty ? const <Path>[] : <Path>[_pathOf(_contours)];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[
    for (final Path outline in fillRegions) ShapeContour(path: outline, closed: true),
  ];

  @override
  List<Offset> get outlineVertices => <Offset>[
    if (!_whole && _radius == 0)
      for (final List<_Edge> contour in _contours)
        for (final _Edge edge in contour)
          if (edge.straight) ...<Offset>[edge.from, edge.to],
  ];

  @override
  List<List<Path>> dashPieces({required bool closed}) => <List<Path>>[
    if (closed)
      for (final List<_Edge> contour in _contours)
        <Path>[
          for (final _Edge edge in contour.reversed)
            if (edge.length > _epsilon) edge.reversed.dashPath,
        ],
  ];

  @override
  Path widthBand(Stroke stroke, {required bool closed}) => closed
      ? profiledContours(_contours.map(_profileContour), stroke, firstOnly: true, reverseClosingMiterSlope: true)
      : Path();

  @override
  Path outlineAt(double distance) {
    if (distance == 0 || box.isEmpty) return closedOutline ?? Path();
    return _pathOf(_buildContours(box.inflate(distance), math.max(0, _radius + distance)));
  }

  @override
  Path strokeOutlineAt(double distance) {
    final Path? path = closedOutline;
    if (path == null || distance == 0) return path ?? Path();
    if (path.getBounds().inflate(distance).isEmpty) return Path();
    final double side = _whole || _sweep > 0 ? -distance : distance;
    final Path outer = _parallelContour(_contours.first, side);
    if (_contours.length == 1) return outer;
    if (distance >= box.shortestSide * _arc.ratio / 200) return outer;
    final Path inner = _parallelContour(_contours.last, side);
    return Path.combine(.difference, outer, inner);
  }

  List<List<_Edge>> _buildContours(Rect box, double radius) {
    final double ratio = _arc.ratio / 100;
    if (box.isEmpty || ratio == 1 || _sweep == 0) return const <List<_Edge>>[];
    if (_whole) return _fullContours(box, ratio);
    final double from = _arc.start.remainder(360) * (math.pi / 180);
    final double end = from + _sweep;
    final int pieces = _arcPieces(_sweep.abs());
    final List<_Edge> outer = _ellipseEdges(box, from, _sweep, pieces);
    final List<_Edge> inner = ratio == 0
        ? const <_Edge>[]
        : _ellipseEdges(
            Rect.fromCenter(center: box.center, width: box.width * ratio, height: box.height * ratio),
            end,
            -_sweep,
            pieces,
          );
    final List<_Edge> edges = <_Edge>[
      ...outer,
      _Edge.line(outer.last.to, inner.firstOrNull?.from ?? box.center),
      ...inner,
      _Edge.line(inner.lastOrNull?.to ?? box.center, outer.first.from),
    ];
    return <List<_Edge>>[radius == 0 ? edges : _rounded(edges, radius, _smoothing)];
  }
}

List<List<_Edge>> _fullContours(Rect box, double ratio) => <List<_Edge>>[
  _ellipseEdges(box, 0, _turn, 4),
  if (ratio > 0 && ratio < 1)
    _ellipseEdges(
      Rect.fromCenter(center: box.center, width: box.width * ratio, height: box.height * ratio),
      math.pi,
      -_turn,
      4,
    ),
];

int _arcPieces(double sweep) {
  int count = 1;
  while (sweep >= count * math.pi / 4) {
    count *= 2;
  }
  return count;
}

List<_Edge> _ellipseEdges(Rect box, double start, double span, int count) {
  final Offset radius = box.bottomRight - box.center;
  final double step = span / count;
  final double h = _handle(step);
  double onAxis(double value) => value.abs() < 1e-15 ? 0 : value;
  Offset point(double angle) =>
      box.center + Offset(radius.dx * onAxis(math.cos(angle)), radius.dy * onAxis(math.sin(angle)));
  Offset handle(double angle) => Offset(-radius.dx * onAxis(math.sin(angle)), radius.dy * onAxis(math.cos(angle))) * h;
  final List<_Edge> result = <_Edge>[];
  for (int i = 0; i < count; i++) {
    final double a = start + i * step, b = a + step;
    final Offset from = point(a), to = point(b);
    result.add(_Edge(from, from + handle(a), to - handle(b), to));
  }
  return result;
}

Path _pathOf(List<List<_Edge>> contours) {
  final Path path = Path();
  for (final List<_Edge> edges in contours) {
    path.moveTo(edges.first.from.dx, edges.first.from.dy);
    for (final _Edge edge in edges) {
      edge.appendTo(path);
    }
    path.close();
  }
  return path;
}

Path _parallelContour(List<_Edge> contour, double distance) {
  final List<_Edge> edges = contour.where((edge) => edge.length > _epsilon).toList();
  final Path path = Path();
  if (edges.isEmpty) return path;
  Offset parallel(_Edge edge, double t) => edge.pointAt(t) + _normal(edge.directionAt(t)) * distance;
  final Offset start = parallel(edges.first, 0);
  path.moveTo(start.dx, start.dy);
  for (int i = 0; i < edges.length; i++) {
    final _Edge edge = edges[i], next = edges[(i + 1) % edges.length];
    final Offset from = parallel(edge, 0), to = parallel(edge, 1);
    _appendParallel(path, (double t) => parallel(edge, t), 0, 1, from, to, 0);
    final Offset after = parallel(next, 0), u = edge.directionAt(1), v = next.directionAt(0);
    final double cross = _cross(u, v);
    if (cross.abs() > _epsilon) {
      final Offset miter = to + u * (_cross(after - to, v) / cross);
      if ((miter - edge.to).distance <= 4 * distance.abs()) path.lineTo(miter.dx, miter.dy);
    }
    path.lineTo(after.dx, after.dy);
  }
  return path..close();
}

void _appendParallel(
  Path path,
  Offset Function(double) offsetAt,
  double from,
  double to,
  Offset a,
  Offset b,
  int depth,
) {
  final double middle = (from + to) / 2;
  final Offset point = offsetAt(middle);
  if (depth >= 12 || (point - (a + b) / 2).distanceSquared < 0.000025) {
    path.lineTo(b.dx, b.dy);
    return;
  }
  _appendParallel(path, offsetAt, from, middle, a, point, depth + 1);
  _appendParallel(path, offsetAt, middle, to, point, b, depth + 1);
}

ProfileContour _profileContour(List<_Edge> edges) {
  final List<Offset> points = <Offset>[];
  final List<bool> curved = <bool>[];
  for (final _Edge edge in edges) {
    if (edge.length <= _epsilon) continue;
    final int steps = edge.straight ? 1 : math.max(8, (edge.length * 3).ceil());
    for (int i = 0; i < steps; i++) {
      points.add(edge.pointAt(i / steps));
      curved.add(!edge.straight);
    }
  }
  return (points: points, curved: curved, closed: true);
}

List<_Edge> _rounded(List<_Edge> edges, double radius, double smoothing) {
  final int count = edges.length;
  final List<double> turns = <double>[
    for (int i = 0; i < count; i++) _angle(edges[(i + count - 1) % count].directionAt(1), edges[i].directionAt(0)),
  ];
  final List<double> factors = turns
      .map((double angle) => angle.abs() < _epsilon ? 0.0 : math.tan(angle.abs() / 2))
      .toList();
  final List<_Corner> corners = <_Corner>[
    for (int i = 0; i < count; i++)
      _Corner.fit(
        angle: turns[i],
        factor: factors[i],
        before: edges[(i + count - 1) % count],
        after: edges[i],
        beforeFactor: factors[(i + count - 1) % count],
        afterFactor: factors[(i + 1) % count],
        radius: radius,
        smoothing: smoothing,
      ),
  ];
  final List<_Edge> result = <_Edge>[];
  for (int i = 0; i < count; i++) {
    final _Corner from = corners[i], to = corners[(i + 1) % count];
    result
      ..addAll(from.rounding)
      ..add(edges[i].slice(from.afterAt, to.beforeAt));
  }
  return result;
}

final class _Corner {
  _Corner(this.beforeAt, this.afterAt, this.rounding);

  factory _Corner.fit({
    required double angle,
    required double factor,
    required _Edge before,
    required _Edge after,
    required double beforeFactor,
    required double afterFactor,
    required double radius,
    required double smoothing,
  }) {
    if (factor == 0) return _Corner(1, 0, const <_Edge>[]);
    final double budget = math.min(
      before.length * (factor / (factor + beforeFactor)),
      after.length * (factor / (factor + afterFactor)),
    );
    final double trim = math.min(budget, radius * factor);
    if (trim < _epsilon) return _Corner(1, 0, const <_Edge>[]);
    final double spread = math.min(budget, trim * (1 + smoothing));
    final double beforeAt = before.parameterAt(before.length - spread);
    final double afterAt = after.parameterAt(spread);
    final Offset a = before.pointAt(beforeAt), b = after.pointAt(afterAt);
    final Offset u = before.directionAt(beforeAt), v = after.directionAt(afterAt);
    final double r = trim / factor;
    final double s = spread / trim - 1;
    return _Corner(beforeAt, afterAt, <_Edge>[
      if (s < _epsilon) _Edge.tangent(a, u, b, v, r * _handle(angle.abs())) else ..._smooth(a, u, b, v, r, angle, s),
    ]);
  }

  final double beforeAt;
  final double afterAt;
  final List<_Edge> rounding;
}

List<_Edge> _smooth(Offset a, Offset u, Offset b, Offset v, double radius, double angle, double smoothing) {
  final double cross = _cross(u, v);
  if (cross.abs() < _epsilon) return <_Edge>[_Edge.tangent(a, u, b, v, radius * _handle(angle.abs()))];
  final double signedRadius = radius * angle.sign;
  final Offset aCenter = a + _normal(u) * signedRadius;
  final Offset bCenter = b + _normal(v) * signedRadius;
  final Offset center = aCenter + u * (_cross(bCenter - aCenter, v) / cross);
  final double turn = _angle(u, v) * smoothing / 2;
  final Offset p = _rotate(u, turn), q = _rotate(v, -turn);
  final Offset start = center - _normal(p) * signedRadius;
  final Offset end = center - _normal(q) * signedRadius;
  final double transition = radius * math.tan(turn.abs() / 2);
  final Offset c2 = start - p * transition, c3 = end + q * transition;
  return <_Edge>[
    _Edge(a, a + (c2 - a) * (2 / 3), c2, start),
    _Edge.tangent(start, p, end, q, radius * _handle(angle.abs() * (1 - smoothing))),
    _Edge(end, c3, b + (c3 - b) * (2 / 3), b),
  ];
}

double _handle(double angle) => (4 / 3) * math.tan(angle / 4);
double _cross(Offset u, Offset v) => u.dx * v.dy - u.dy * v.dx;
double _angle(Offset u, Offset v) => math.atan2(_cross(u, v), u.dx * v.dx + u.dy * v.dy);
Offset _normal(Offset u) => Offset(-u.dy, u.dx);
Offset _rotate(Offset u, double angle) => u * math.cos(angle) + _normal(u) * math.sin(angle);

/// A line or cubic with the same endpoints used for filling, stroking and rounding.
final class _Edge {
  _Edge(this.from, this.c1, this.c2, this.to) : straight = false;
  _Edge.line(this.from, this.to) : c1 = from, c2 = to, straight = true;
  _Edge.tangent(Offset from, Offset u, Offset to, Offset v, double handle)
    : this(from, from + u * handle, to - v * handle, to);

  final Offset from;
  final Offset c1;
  final Offset c2;
  final Offset to;
  final bool straight;

  late final double length = straight ? (to - from).distance : _lengthTo(1);

  _Edge get reversed => straight ? _Edge.line(to, from) : _Edge(to, c2, c1, from);

  Path get dashPath {
    final Path path = Path()..moveTo(from.dx, from.dy);
    if (straight) {
      appendTo(path);
    } else {
      // Shorter cubics let the path measurer place dashes by distance on eccentric curves.
      const int slices = 16;
      for (int i = 0; i < slices; i++) {
        slice(i / slices, (i + 1) / slices).appendTo(path);
      }
    }
    return path;
  }

  void appendTo(Path path) {
    if (straight) {
      path.lineTo(to.dx, to.dy);
    } else {
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
    }
  }

  Offset pointAt(double t) {
    if (t == 0) return from;
    if (t == 1) return to;
    final double s = 1 - t;
    return straight
        ? from + (to - from) * t
        : from * (s * s * s) + c1 * (3 * s * s * t) + c2 * (3 * s * t * t) + to * (t * t * t);
  }

  Offset _derivative(double t) {
    if (straight) return to - from;
    final double s = 1 - t;
    return (c1 - from) * (3 * s * s) + (c2 - c1) * (6 * t * s) + (to - c2) * (3 * t * t);
  }

  Offset directionAt(double t) {
    final Offset at = _derivative(t);
    return at.distance == 0 ? Offset.zero : at / at.distance;
  }

  _Edge slice(double a, double b) {
    if (a == 0 && b == 1) return this;
    final Offset start = pointAt(a), end = pointAt(b);
    if (straight || b <= a) return _Edge.line(start, end);
    final double scale = (b - a) / 3;
    return _Edge(start, start + _derivative(a) * scale, end - _derivative(b) * scale, end);
  }

  double parameterAt(double distance) {
    if (distance <= 0) return 0;
    if (distance >= length) return 1;
    if (straight) return distance / length;
    double low = 0, high = 1;
    for (int i = 0; i < 32; i++) {
      final double t = (low + high) / 2;
      if (_lengthTo(t) < distance) {
        low = t;
      } else {
        high = t;
      }
    }
    return (low + high) / 2;
  }

  // Eight-point Gauss-Legendre integration of the cubic's speed.
  double _lengthTo(double t) {
    const List<(double, double)> quadrature = <(double, double)>[
      (0.1834346424956498, 0.3626837833783620),
      (0.5255324099163290, 0.3137066458778873),
      (0.7966664774136267, 0.2223810344533745),
      (0.9602898564975363, 0.1012285362903763),
    ];
    final double half = t / 2;
    double total = 0;
    for (final (double point, double weight) in quadrature) {
      total += weight * (_derivative(half * (1 - point)).distance + _derivative(half * (1 + point)).distance);
    }
    return half * total;
  }
}
