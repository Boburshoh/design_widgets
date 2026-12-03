import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'line_cap.dart';
import 'shape_geometry.dart' show ShapeContour;
import 'stroke.dart';
import 'stroke_dashes.dart';
import 'stroke_painting.dart';
import 'stroke_rendering.dart';
import 'stroke_width_profile.dart';

/// Builds the stroked band and cap geometry in the line's coordinate system.
FilledBand? lineBand(Rect box, ShapeContour contour, Stroke stroke) {
  final double weight = stroke.weight;
  final LineCap firstCap = contour.startPoint, lastCap = contour.endPoint;
  if (box.width == weight && firstCap == lastCap && firstCap != .none && firstCap != .triangleArrow) return null;
  final double middle = box.top - weight / 2;
  final double firstAnchor = box.left + _inset(firstCap, weight);
  final double lastAnchor = box.right - _inset(lastCap, weight);
  final bool crosses = firstAnchor > lastAnchor;
  final double start = crosses ? _shortBodyStart(firstAnchor, box.left, firstCap, weight) : firstAnchor;
  final double end = crosses ? -_shortBodyStart(-lastAnchor, -box.right, lastCap, weight) : lastAnchor;
  final double direction = end < start ? -1 : 1;
  final BasicStrokeSettings settings = stroke.drawnSettings;
  final Path path = Path();
  final Rect body = Rect.fromLTRB(math.min(start, end), middle - weight / 2, math.max(start, end), middle + weight / 2);
  Rect bounds = body;
  void add(Path cap, Rect clip) {
    path.addPath(cap, Offset.zero);
    bounds = bounds.expandToInclude(clip);
  }

  if (stroke.profiled) {
    final StrokeWidthCurve curve = StrokeWidthCurve(settings.widthProfile.points, weight);
    path.addPath(_profile(start, end, middle, curve), Offset.zero);
    bounds = path.getBounds();
    for (final (double anchor, double pointsIn, double t, LineCap cap) in <(double, double, double, LineCap)>[
      (start, direction, 0, contour.startPoint),
      (end, -direction, 1, contour.endPoint),
    ]) {
      if (cap != .round && cap != .square) continue;
      final (double halfWidth, _) = curve.at(t);
      if (halfWidth <= 0) continue;
      final (Path outline, Rect capBounds) = _capAt(cap, anchor, middle, pointsIn, halfWidth * 2);
      add(outline, capBounds);
    }
    return FilledBand(path, paintBounds: bounds);
  }

  final Path axis = Path()
    ..moveTo(start, middle)
    ..lineTo(end, middle);
  final List<List<DashPart>>? runs = dashRuns(<Path>[axis], settings.dashes, closed: false);
  if (runs == null) {
    _body(path, body);
  } else {
    final DashCap dash = settings.dashCap;
    final LineCap cap = switch (dash) {
      .none when contour.startPoint == contour.endPoint => switch (contour.startPoint) {
        .round || .square => contour.startPoint,
        _ => .none,
      },
      .none => .none,
      .round => .round,
      .square => .square,
    };
    for (final List<DashPart> run in runs) {
      final DashPart part = run.single;
      final double a = start + part.from * direction;
      final double b = start + part.to * direction;
      _body(path, Rect.fromLTRB(math.min(a, b), body.top, math.max(a, b), body.bottom));
      if (part.from > 0) {
        final (Path outline, Rect capBounds) = _capAt(cap, a, middle, direction, weight);
        add(outline, capBounds);
      }
      if (part.to < part.metric.length) {
        final (Path outline, Rect capBounds) = _capAt(cap, b, middle, -direction, weight);
        add(outline, capBounds);
      }
    }
  }
  // A reversed triangle's wide face stays at the half-weight inset when the body changes direction.
  final double firstHead = direction < 0 && firstCap == .reversedTriangle ? start - 4.5 * weight : firstAnchor;
  final double lastHead = direction < 0 && lastCap == .reversedTriangle ? end + 4.5 * weight : lastAnchor;
  final (Path first, Rect firstBounds) = _capAt(firstCap, firstHead, middle, direction, weight);
  final (Path last, Rect lastBounds) = _capAt(lastCap, lastHead, middle, -direction, weight);
  add(first, firstBounds);
  add(last, lastBounds);
  return FilledBand(path, paintBounds: bounds);
}

void _body(Path path, Rect rect) => path
  ..moveTo(rect.left, rect.top)
  ..lineTo(rect.left, rect.bottom)
  ..lineTo(rect.right, rect.bottom)
  ..lineTo(rect.right, rect.top)
  ..close();

double _inset(LineCap cap, double weight) =>
    weight *
    switch (cap) {
      .none => 0,
      .triangleArrow => 4.5,
      .reversedTriangle => 5,
      _ => 0.5,
    };

double _shortBodyStart(double anchor, double endpoint, LineCap cap, double weight) => switch (cap) {
  .triangleArrow => endpoint,
  .reversedTriangle => endpoint + weight / 2,
  _ => anchor,
};

typedef _Cap = (Path, Rect);

_Cap _capAt(LineCap cap, double x, double y, double inward, double weight) {
  final (Path path, Rect bounds) = _outline(cap, weight);
  final Rect placed = Rect.fromLTRB(
    x + (inward > 0 ? bounds.left : -bounds.right),
    y + bounds.top,
    x + (inward > 0 ? bounds.right : -bounds.left),
    y + bounds.bottom,
  );
  if (inward > 0) return (path.shift(Offset(x, y)), placed);
  return (path.transform(Float64List.fromList(<double>[-1, 0, 0, 0, 0, -1, 0, 0, 0, 0, 1, 0, x, y, 0, 1])), placed);
}

_Cap _outline(LineCap cap, double weight) {
  final double r = weight / 2, triangle = 5 * weight / math.sqrt(3);
  final Path path = Path();
  switch (cap) {
    case .none:
      return (path, Rect.zero);
    case .round:
      final Rect circle = Rect.fromCircle(center: Offset.zero, radius: r);
      path
        ..arcTo(circle, -math.pi / 2, -math.pi, true)
        ..close();
      return (path, Rect.fromLTRB(-r, -r, 0, r));
    case .square:
      final Rect bounds = Rect.fromLTRB(-r, -r, 0, r);
      _body(path, bounds);
      return (path, bounds);
    case .lineArrow:
      return _lineArrow(weight);
    case .triangleArrow:
      final double tip = -4.5 * weight;
      path
        ..moveTo(tip, 0)
        ..lineTo(r, triangle)
        ..lineTo(r, -triangle)
        ..close();
      return (path, Rect.fromLTRB(tip, -triangle, r, triangle));
    case .reversedTriangle:
      final double base = -4.5 * weight;
      path
        ..moveTo(base, -triangle)
        ..lineTo(base, triangle)
        ..lineTo(r, r)
        ..lineTo(r, -r)
        ..close();
      return (path, Rect.fromLTRB(base, -triangle, r, triangle));
    case .circleArrow:
      final Rect circle = Rect.fromCircle(center: Offset.zero, radius: weight * 8 / 3);
      path
        ..arcTo(circle, math.pi, -math.pi, true)
        ..arcTo(circle, 0, -math.pi, false)
        ..close();
      return (path, circle);
    case .diamondArrow:
      path
        ..moveTo(-triangle, 0)
        ..lineTo(0, triangle)
        ..lineTo(triangle, 0)
        ..lineTo(0, -triangle)
        ..close();
      return (path, Rect.fromLTRB(-triangle, -triangle, triangle, triangle));
  }
}

_Cap _lineArrow(double weight) {
  final double r = weight / 2, diagonal = 4.5 * weight / math.sqrt2, corner = r / math.sqrt2;
  final Path outline = Path()
    ..arcTo(Rect.fromCircle(center: Offset.zero, radius: r), 5 * math.pi / 4, -math.pi / 2, true)
    ..lineTo(diagonal - corner, diagonal + corner)
    ..arcTo(Rect.fromCircle(center: Offset(diagonal, diagonal), radius: r), 3 * math.pi / 4, -math.pi, false)
    ..lineTo(r * math.sqrt2, 0)
    ..lineTo(diagonal + corner, -diagonal + corner)
    ..arcTo(Rect.fromCircle(center: Offset(diagonal, -diagonal), radius: r), math.pi / 4, -math.pi, false)
    ..close();
  final double reach = diagonal + r;
  return (outline, Rect.fromLTRB(-r, -reach, reach, reach));
}

Path _profile(double start, double end, double middle, StrokeWidthCurve curve) {
  final double length = end - start;
  final Path path = Path();
  void sides(Iterable<double> positions, double side) {
    final List<double> points = positions.toList();
    final double first = points.first;
    final (double width, _) = curve.at(first);
    path.lineTo(start + length * first, middle + side * width);
    for (int i = 0; i + 1 < points.length; i++) {
      final double a = points[i], b = points[i + 1], step = (b - a) / 3;
      final (double h0, double s0) = curve.at(a);
      final (double h1, double s1) = curve.at(b);
      path.cubicTo(
        start + length * (a + step),
        middle + side * (h0 + s0 * step),
        start + length * (b - step),
        middle + side * (h1 - s1 * step),
        start + length * b,
        middle + side * h1,
      );
    }
  }

  path.moveTo(start, middle - curve.at(0).$1);
  sides(curve.knots, 1);
  sides(curve.knots.reversed, -1);
  return path..close();
}
