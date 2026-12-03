import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'dart_literal.dart';

/// One point of a stroke's width profile: at [position] along the outline (0 its start, 1 its end), the band's half
/// width is [width] times the stroke's weight (0.5 is the stroke's own).
@immutable
final class StrokeWidthPoint {
  /// Creates a width point.
  const StrokeWidthPoint(this.position, this.width) : assert(position >= 0 && position <= 1, 'position must be 0 to 1');

  /// Where along the outline, 0 to 1.
  final double position;

  /// The band's half width there, in stroke widths.
  final double width;

  /// This point with its position, width, or both changed.
  StrokeWidthPoint copyWith({double? position, double? width}) =>
      StrokeWidthPoint(position ?? this.position, width ?? this.width);

  @override
  bool operator ==(Object other) => other is StrokeWidthPoint && other.position == position && other.width == width;

  @override
  int get hashCode => Object.hash(position, width);

  @override
  String toString() => dartConstructor('StrokeWidthPoint', positional: <Object?>[position, width]);
}

/// How a stroke's width varies along the outline, by its [points]: [uniform], one of the named profiles, or a custom
/// one. Without a point at the outline's start or end, the band is the stroke's own width there.
@immutable
final class StrokeWidthProfile {
  /// A profile through [points].
  const StrokeWidthProfile(this.points);

  /// One width all along.
  static const StrokeWidthProfile uniform = StrokeWidthProfile(<StrokeWidthPoint>[]);

  /// Full width at the start, narrowing to nothing at the end.
  static const StrokeWidthProfile wedge = StrokeWidthProfile(<StrokeWidthPoint>[
    StrokeWidthPoint(0, 0.5),
    StrokeWidthPoint(1, 0),
  ]);

  /// Full width at the start, narrowing to 37.5% at the end.
  static const StrokeWidthProfile taper = StrokeWidthProfile(<StrokeWidthPoint>[
    StrokeWidthPoint(0, 0.5),
    StrokeWidthPoint(1, 0.1875),
  ]);

  /// Full width a quarter of the way along, 37.5% at either end.
  static const StrokeWidthProfile quarterTaper = StrokeWidthProfile(<StrokeWidthPoint>[
    StrokeWidthPoint(0, 0.1875),
    StrokeWidthPoint(0.25, 0.5),
    StrokeWidthPoint(1, 0.1875),
  ]);

  /// Full width in the middle, nothing at either end.
  static const StrokeWidthProfile eye = StrokeWidthProfile(<StrokeWidthPoint>[
    StrokeWidthPoint(0, 0),
    StrokeWidthPoint(0.5, 0.5),
    StrokeWidthPoint(1, 0),
  ]);

  /// Full width in the middle, 37.5% at either end.
  static const StrokeWidthProfile mirroredTaper = StrokeWidthProfile(<StrokeWidthPoint>[
    StrokeWidthPoint(0, 0.1875),
    StrokeWidthPoint(0.5, 0.5),
    StrokeWidthPoint(1, 0.1875),
  ]);

  /// Its width points; empty for [uniform].
  final List<StrokeWidthPoint> points;

  /// This profile with the given width points.
  StrokeWidthProfile copyWith({List<StrokeWidthPoint>? points}) => StrokeWidthProfile(points ?? this.points);

  @override
  bool operator ==(Object other) => other is StrokeWidthProfile && listEquals(other.points, points);

  @override
  int get hashCode => Object.hashAll(points);

  @override
  String toString() => switch (this) {
    uniform => 'StrokeWidthProfile.uniform',
    wedge => 'StrokeWidthProfile.wedge',
    taper => 'StrokeWidthProfile.taper',
    quarterTaper => 'StrokeWidthProfile.quarterTaper',
    eye => 'StrokeWidthProfile.eye',
    mirroredTaper => 'StrokeWidthProfile.mirroredTaper',
    _ => dartConstructor('StrokeWidthProfile', positional: <Object?>[points]),
  };
}

/// The half width along an outline from its width points: a piecewise cubic through the points,
/// each point's slope the weighted harmonic mean of the slopes on either side (0 where the band peaks, dips or is
/// flat); an end's slope is its piece's, doubled when the next point's is 0. Missing ends are the stroke's own width.
final class StrokeWidthCurve {
  /// The curve of [points] for a band [weight] wide at the stroke's own width (0.5).
  factory StrokeWidthCurve(List<StrokeWidthPoint> points, double weight) {
    final List<StrokeWidthPoint> sorted = <StrokeWidthPoint>[...points]
      ..sort((StrokeWidthPoint a, StrokeWidthPoint b) => a.position.compareTo(b.position));
    if (sorted.isEmpty || sorted.first.position > 0) sorted.insert(0, const StrokeWidthPoint(0, 0.5));
    if (sorted.last.position < 1) sorted.add(const StrokeWidthPoint(1, 0.5));
    final List<double> t = <double>[for (final StrokeWidthPoint p in sorted) p.position];
    final List<double> h = <double>[for (final StrokeWidthPoint p in sorted) p.width * weight];
    final int n = t.length;
    final List<double> secant = <double>[
      for (int i = 0; i < n - 1; i++) t[i + 1] > t[i] ? (h[i + 1] - h[i]) / (t[i + 1] - t[i]) : 0,
    ];
    final List<double> slope = List<double>.filled(n, 0);
    for (int i = 1; i < n - 1; i++) {
      final double a = secant[i - 1];
      final double b = secant[i];
      final double ha = t[i] - t[i - 1];
      final double hb = t[i + 1] - t[i];
      slope[i] = a * b <= 0 ? 0 : (ha + hb) / (ha / a + hb / b);
    }
    if (n == 2) {
      slope[0] = slope[1] = secant[0];
    } else {
      slope[0] = slope[1] == 0 ? 2 * secant[0] : secant[0];
      slope[n - 1] = slope[n - 2] == 0 ? 2 * secant[n - 2] : secant[n - 2];
    }
    return StrokeWidthCurve._(t, h, slope);
  }

  StrokeWidthCurve._(this.knots, this._h, this._slope);

  /// The points' positions, from 0 to 1.
  final List<double> knots;
  final List<double> _h;
  final List<double> _slope;

  int _piece(double t) {
    for (int i = 0; i < knots.length - 2; i++) {
      if (t < knots[i + 1]) return i;
    }
    return knots.length - 2;
  }

  /// The half width at [t] and its slope along t.
  (double, double) at(double t) {
    final int i = _piece(t);
    final double length = knots[i + 1] - knots[i];
    if (length <= 0) return (_h[i + 1], 0);
    final double s = ((t - knots[i]) / length).clamp(0.0, 1.0);
    final double s2 = s * s;
    final double s3 = s2 * s;
    final double value =
        (2 * s3 - 3 * s2 + 1) * _h[i] +
        (s3 - 2 * s2 + s) * length * _slope[i] +
        (-2 * s3 + 3 * s2) * _h[i + 1] +
        (s3 - s2) * length * _slope[i + 1];
    final double slope =
        ((6 * s2 - 6 * s) * _h[i] +
            (3 * s2 - 4 * s + 1) * length * _slope[i] +
            (-6 * s2 + 6 * s) * _h[i + 1] +
            (3 * s2 - 2 * s) * length * _slope[i + 1]) /
        length;
    return (value, slope);
  }
}
