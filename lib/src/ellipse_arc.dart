import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';

/// An ellipse's sweep and inner opening.
@immutable
final class EllipseArc {
  /// Creates an arc with [start] in degrees and [sweep] and [ratio] in percent.
  const EllipseArc({this.start = 0, this.sweep = 100, this.ratio = 0})
    : assert(start >= -double.maxFinite && start <= double.maxFinite, 'start must be finite'),
      assert(sweep >= -double.maxFinite && sweep <= double.maxFinite, 'sweep must be finite'),
      assert(ratio >= 0 && ratio <= 100, 'ratio must be 0–100');

  /// The starting angle in degrees, clockwise from the rightmost point.
  final double start;

  /// The signed portion of a turn, in percent.
  ///
  /// Positive sweeps run clockwise. A magnitude of 100 or more makes a full turn.
  final double sweep;

  /// The opening's radius as a percentage of each outer radius.
  final double ratio;

  /// This arc with the supplied settings changed.
  EllipseArc copyWith({double? start, double? sweep, double? ratio}) =>
      EllipseArc(start: start ?? this.start, sweep: sweep ?? this.sweep, ratio: ratio ?? this.ratio);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EllipseArc && other.start == start && other.sweep == sweep && other.ratio == ratio;

  @override
  int get hashCode => Object.hash(start, sweep, ratio);

  @override
  String toString() => dartConstructor(
    'EllipseArc',
    named: <String, Object?>{
      if (start != 0) 'start': start,
      if (sweep != 100) 'sweep': sweep,
      if (ratio != 0) 'ratio': ratio,
    },
  );
}
