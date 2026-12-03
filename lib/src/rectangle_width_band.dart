import 'dart:math' as math;
import 'dart:ui';

import 'corner_radius.dart';
import 'rectangle_corner_path.dart' show OutlineSidePiece, cornerOutlineSides;
import 'stroke.dart' show Stroke;
import 'stroke_profile_band.dart' show variableWidthBand;
import 'stroke_rendering.dart';

/// [stroke]'s band along [rect]'s outline when it has a width profile: clockwise from where the top-left corner meets
/// the top side, centered on the outline whatever the stroke's side; an inside or outside stroke is then cut to that
/// side, showing half the band.
Path rectangleWidthBand(Rect rect, CornerRadius corner, int smoothing, Stroke stroke) {
  final List<Offset> points = <Offset>[];
  final List<bool> curved = <bool>[];
  // The pieces run anticlockwise from the top-left corner down the left side.
  for (final OutlineSidePiece piece in cornerOutlineSides(rect, corner, smoothing)) {
    final bool line = piece.sides.length == 1;
    for (final PathMetric metric in piece.path.computeMetrics()) {
      final int steps = line ? 1 : math.max(8, metric.length.ceil());
      for (int k = 0; k < steps; k++) {
        points.add(metric.getTangentForOffset(metric.length * k / steps)!.position);
        curved.add(!line);
      }
    }
  }
  if (points.isEmpty) return Path();
  // Clockwise: each run's flag moves to the point it now starts from.
  final List<Offset> clockwise = points.reversed.toList();
  final List<bool> runs = <bool>[
    for (int k = 0; k < points.length; k++) curved[(points.length - 2 - k) % points.length],
  ];
  final Offset start = clockwise.reduce((Offset a, Offset b) {
    double score(Offset p) => (p.dy - rect.top).abs() * 1e6 + p.dx;
    return score(b) < score(a) ? b : a;
  });
  final int at = clockwise.indexOf(start);
  return variableWidthBand(
    contour: <Offset>[...clockwise.sublist(at), ...clockwise.sublist(0, at)],
    curved: <bool>[...runs.sublist(at), ...runs.sublist(0, at)],
    points: stroke.drawnSettings.widthProfile.points,
    weight: stroke.weight,
    join: stroke.drawnSettings.join,
    miterLimit: stroke.drawnSettings.miterLimit,
  );
}
