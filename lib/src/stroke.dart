import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'fill.dart';

/// Where the stroke band sits relative to the shape's edge.
enum StrokeAlign {
  /// Straddles the edge, half on each side.
  center,

  /// Entirely inside the edge.
  inside,

  /// Entirely outside the edge.
  outside;

  /// How far a band [weight] wide reaches past the edge.
  double outset(double weight) => switch (this) {
    .center => weight / 2,
    .inside => 0,
    .outside => weight,
  };
}

/// A band painted along a shape's edge; [weight] and [align] apply to every layer of [fill].
@immutable
final class Stroke {
  /// Creates a stroke painted with [fill].
  const Stroke({required this.fill, required this.weight, required this.align})
    : assert(weight >= 0, 'weight must be >= 0');

  /// The paint layers, topmost first.
  final List<Fill> fill;

  /// The band's width, in logical pixels.
  final double weight;

  /// Where the band sits relative to the edge.
  final StrokeAlign align;

  /// How far the outer edge extends past the shape's edge.
  double get outset => align.outset(weight);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Stroke && listEquals(other.fill, fill) && other.weight == weight && other.align == align;

  @override
  int get hashCode => Object.hash(Object.hashAll(fill), weight, align);

  @override
  String toString() => 'Stroke(fill: $fill, weight: $weight, align: $align)';
}
