import 'dart:math' as math;
import 'dart:ui';

import 'stroke.dart' show LineJoin, Stroke;
import 'stroke_dashes.dart' show ProfileContour;
import 'stroke_rendering.dart';
import 'stroke_width_profile.dart';

/// One stretch of a closed outline: a straight side, or a short chord of a curve.
final class _Run {
  _Run(this.from, this.to, {required this.curved});

  final Offset from;
  final Offset to;

  /// A chord of a curve: its ends meet the next and last smoothly.
  final bool curved;

  double get length => (to - from).distance;
  Offset get direction => (to - from) / length;
}

/// The band of a stroke whose width follows [points] along the outline [contour], [closed] unless it's open: the
/// outline's start the profile's 0, its end 1, sides offset by the half width on each side, a straight end across each
/// end of the band, the inner side of a sharp corner joined straight and its outer side by [join] (a miter where the
/// two sides' tangents meet, unless past [miterLimit]; a round join's controls 0.5657 of the half width along them),
/// and the corner where a closed outline closes filled the same way.
///
/// [contour] is listed clockwise as points, an open one from its start to its end; [curved] marks the runs that are
/// chords of a curve, the run from each point to the next.
Path variableWidthBand({
  required List<Offset> contour,
  required List<bool> curved,
  required List<StrokeWidthPoint> points,
  required double weight,
  required LineJoin join,
  required double miterLimit,
  bool closed = true,
}) => _variableWidthBand(
  contour: contour,
  curved: curved,
  points: points,
  weight: weight,
  join: join,
  miterLimit: miterLimit,
  closed: closed,
  strips: false,
);

Path _variableWidthBand({
  required List<Offset> contour,
  required List<bool> curved,
  required List<StrokeWidthPoint> points,
  required double weight,
  required LineJoin join,
  required double miterLimit,
  required bool closed,
  required bool strips,
  bool reverseClosingMiterSlope = false,
}) {
  final List<_Run> runs = <_Run>[
    for (int i = 0; i < (closed ? contour.length : contour.length - 1); i++)
      if ((contour[(i + 1) % contour.length] - contour[i]).distance > _noLength)
        _Run(contour[i], contour[(i + 1) % contour.length], curved: curved[i]),
  ];
  final Path band = Path();
  if (runs.isEmpty) return band;
  final double total = runs.fold(0, (double sum, _Run r) => sum + r.length);
  final StrokeWidthCurve curve = StrokeWidthCurve(points, weight);
  final List<double> starts = <double>[];
  double along = 0;
  for (final _Run r in runs) {
    starts.add(along / total);
    along += r.length;
  }

  final _ProfileBand drawing = _ProfileBand(
    band,
    runs,
    starts,
    total,
    curve,
    join,
    miterLimit,
    closed,
    reverseClosingMiterSlope,
  );
  if (strips) {
    drawing.appendStrips();
  } else {
    drawing.appendBoundary();
  }
  return band;
}

final class _ProfileBand {
  _ProfileBand(
    this.band,
    this.runs,
    this.starts,
    this.total,
    this.curve,
    this.join,
    this.miterLimit,
    this.closed,
    this.reverseClosingMiterSlope,
  );

  final Path band;
  final List<_Run> runs;
  final List<double> starts;
  final double total;
  final StrokeWidthCurve curve;
  final LineJoin join;
  final double miterLimit;
  final bool closed;
  final bool reverseClosingMiterSlope;

  Offset normal(Offset d) => Offset(-d.dy, d.dx);
  // The side's point at t on run [i], [side] +1 the clockwise outline's inside, -1 its outside.
  Offset point(int i, double t, double side) {
    final _Run r = runs[i];
    final double u = (t - starts[i]) * total;
    return r.from + r.direction * u + normal(r.direction) * (side * curve.at(t).$1);
  }

  Offset tangent(int i, double t, double side, {double slope = 1}) =>
      runs[i].direction * total + normal(runs[i].direction) * (side * curve.at(t).$2 * slope);

  double endOf(int i) => i == runs.length - 1 ? 1 : starts[i + 1];

  // One run's side from t0 to t1 (either way), cubic pieces split at the profile's points.
  void side(int i, double side, {required bool forward}) {
    final double a = starts[i];
    final double b = endOf(i);
    final List<double> cuts = <double>[
      a,
      for (final double k in curve.knots)
        if (k > a && k < b) k,
      b,
    ];
    final List<double> ts = forward ? cuts : cuts.reversed.toList();
    for (int k = 0; k < ts.length - 1; k++) {
      final double t0 = ts[k];
      final double t1 = ts[k + 1];
      final Offset p1 = point(i, t1, side);
      if (runs[i].curved) {
        band.lineTo(p1.dx, p1.dy);
        continue;
      }
      final Offset c0 = point(i, t0, side) + tangent(i, t0, side) * ((t1 - t0) / 3);
      final Offset c1 = p1 - tangent(i, t1, side) * ((t1 - t0) / 3);
      band.cubicTo(c0.dx, c0.dy, c1.dx, c1.dy, p1.dx, p1.dy);
    }
  }

  // Whether the outline turns at the end of run [i] so that [side] is the corner's outer side.
  bool sharp(int i) => !(runs[i].curved && runs[(i + 1) % runs.length].curved) && _turn(runs, i).abs() > _sharpTurn;
  bool outerOn(int i, double side) => _turn(runs, i) * side < 0;

  // Turns the corner after run [i] onto run [j] on [side], from run i's end to run j's start, or back.
  void corner(int i, int j, double side, {required bool forward}) {
    final double t = endOf(i) == 1 && j == 0 ? 1 : endOf(i);
    final (int fromRun, double fromT, int toRun, double toT) = forward ? (i, t, j, starts[j]) : (j, starts[j], i, t);
    final Offset from = point(fromRun, fromT, side);
    final Offset to = point(toRun, toT, side);
    if (sharp(i) && outerOn(i, side)) {
      final double slope = reverseClosingMiterSlope && j == 0 && join == .miter ? -1 : 1;
      final Offset dFrom = tangent(fromRun, fromT, side, slope: slope);
      final Offset dTo = tangent(toRun, toT, side, slope: slope);
      switch (join) {
        case .miter:
          final Offset? tip = _meet(from, dFrom, to, dTo);
          final double angle = math.acos(
            (runs[i].direction.dx * runs[j].direction.dx + runs[i].direction.dy * runs[j].direction.dy).clamp(
              -1.0,
              1.0,
            ),
          );
          if (tip != null && 1 / math.sin((math.pi - angle) / 2) <= miterLimit) {
            band.lineTo(tip.dx, tip.dy);
          }
        case .round:
          final double way = forward ? 1 : -1;
          final Offset c0 =
              from + dFrom / dFrom.distance * (way * _roundControl * (from - point(fromRun, fromT, 0)).distance);
          final Offset c1 = to - dTo / dTo.distance * (way * _roundControl * (to - point(toRun, toT, 0)).distance);
          band.cubicTo(c0.dx, c0.dy, c1.dx, c1.dy, to.dx, to.dy);
          return;
        case .bevel:
          break;
      }
    }
    band.lineTo(to.dx, to.dy);
  }

  // A continuous boundary retains its sides and closing corner as separate contours.
  void appendBoundary() {
    final int last = runs.length - 1;
    final Offset startOut = point(0, 0, -1);
    final Offset startIn = point(0, 0, 1);
    band
      ..moveTo(startOut.dx, startOut.dy)
      ..lineTo(startIn.dx, startIn.dy);
    for (int i = 0; i <= last; i++) {
      side(i, 1, forward: true);
      if (i < last) corner(i, i + 1, 1, forward: true);
    }
    final Offset endOut = point(last, 1, -1);
    band.lineTo(endOut.dx, endOut.dy);
    for (int i = last; i >= 0; i--) {
      side(i, -1, forward: false);
      if (i > 0) corner(i - 1, i, -1, forward: false);
    }
    band.close();
    if (!closed) return;
    final double outer = sharp(last) && outerOn(last, 1) ? 1 : -1;
    final Offset aIn = point(0, 0, -outer);
    final Offset aOut = point(0, 0, outer);
    final Offset bOut = point(last, 1, outer);
    final Offset bIn = point(last, 1, -outer);
    band
      ..moveTo(aIn.dx, aIn.dy)
      ..lineTo(aOut.dx, aOut.dy);
    corner(last, 0, outer, forward: false);
    band
      ..lineTo(bOut.dx, bOut.dy)
      ..lineTo(bIn.dx, bIn.dy)
      ..close();
  }

  // Each run is a simple strip with the same winding. Its outer join fills only the gap between adjacent strips.
  void appendStrips() {
    final int last = runs.length - 1;
    for (int i = 0; i <= last; i++) {
      final Offset startOut = point(i, starts[i], -1);
      final Offset startIn = point(i, starts[i], 1);
      band
        ..moveTo(startOut.dx, startOut.dy)
        ..lineTo(startIn.dx, startIn.dy);
      side(i, 1, forward: true);
      final Offset endOut = point(i, endOf(i), -1);
      band.lineTo(endOut.dx, endOut.dy);
      side(i, -1, forward: false);
      band.close();
      if (i == last && !closed) continue;
      final double turn = _turn(runs, i);
      if (turn.abs() < _noTurn) continue;
      final int j = (i + 1) % runs.length;
      final double outer = turn > 0 ? -1 : 1;
      final bool forward = outer > 0;
      final Offset vertex = runs[i].to;
      final Offset from = forward ? point(i, endOf(i), outer) : point(j, starts[j], outer);
      band
        ..moveTo(vertex.dx, vertex.dy)
        ..lineTo(from.dx, from.dy);
      corner(i, j, outer, forward: forward);
      band.close();
    }
  }
}

/// The centered band of [stroke] along every contour of [contours], each restarting its profile at that contour's
/// first point and keeping its direction. The caller cuts an inside or outside stroke to its side of the outline.
/// Overlapping bands form one shape, so transparent paints do not build up where contours meet.
Path profiledPath(Iterable<ProfileContour> contours, Stroke stroke) =>
    profiledContours(contours, stroke, firstOnly: false);

/// Unites the bands of [contours], applying the profile to only the first valid contour when [firstOnly] is set.
///
/// [reverseClosingMiterSlope] reads the width gradient back across the closed contour's mitered seam.
Path profiledContours(
  Iterable<ProfileContour> contours,
  Stroke stroke, {
  required bool firstOnly,
  bool reverseClosingMiterSlope = false,
}) {
  Path? band;
  int index = 0;
  for (final ProfileContour contour in contours) {
    if (contour.points.length < 2) continue;
    final Path own = _variableWidthBand(
      contour: contour.points,
      curved: contour.curved,
      points: firstOnly && index++ > 0 ? const <StrokeWidthPoint>[] : stroke.drawnSettings.widthProfile.points,
      weight: stroke.weight,
      join: stroke.drawnSettings.join,
      miterLimit: stroke.drawnSettings.miterLimit,
      closed: contour.closed,
      strips: true,
      reverseClosingMiterSlope: reverseClosingMiterSlope,
    );
    // Resolve each band's winding before another contour can overlap or cancel it, including a lone band.
    final Path simple = Path.combine(PathOperation.union, own, Path());
    band = uniteProfileBands(band, simple);
  }
  return band ?? Path();
}

/// Disjoint bands cannot cancel one another's winding and need no path operation.
Path uniteProfileBands(Path? band, Path own) {
  if (band == null) return own;
  if (!band.getBounds().overlaps(own.getBounds())) return Path.from(band)..addPath(own, Offset.zero);
  return Path.combine(PathOperation.union, band, own);
}

/// How far along each end's direction a round join's cubic puts its control point, in the band's half widths there.
const double _roundControl = 0.565685424949238;

/// A turn sharper than 5° is a corner.
const double _sharpTurn = 0.0871557427476582;

/// Two points of a contour nearer than this are one: the run between them has no length.
const double _noLength = 1e-9;

/// Two directions whose cross product is smaller than this lie along one line: they don't turn and never meet.
const double _noTurn = 1e-12;

/// How far the outline turns from run [i] to the next: positive clockwise.
double _turn(List<_Run> runs, int i) {
  final Offset a = runs[i].direction;
  final Offset b = runs[(i + 1) % runs.length].direction;
  return a.dx * b.dy - a.dy * b.dx;
}

/// Where the line through [p] along [d] meets the line through [q] along [e]; null when they're parallel.
Offset? _meet(Offset p, Offset d, Offset q, Offset e) {
  final double denominator = d.dx * e.dy - d.dy * e.dx;
  if (denominator.abs() < _noTurn) return null;
  final double s = ((q.dx - p.dx) * e.dy - (q.dy - p.dy) * e.dx) / denominator;
  return p + d * s;
}
