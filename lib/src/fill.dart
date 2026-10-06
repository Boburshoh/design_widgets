import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/painting.dart' show Alignment, Offset;

import 'hex_color.dart';

/// One paint layer of a fill or a stroke; in a list, the first is topmost.
@immutable
sealed class Fill {
  const Fill();

  /// A [SolidFill] of [color].
  const factory solid(HexColor color) = SolidFill;

  /// A [LinearGradientFill] through [stops], from [begin] to [end].
  const factory linearGradient({
    required List<GradientStop> stops,
    GradientHandle begin,
    GradientHandle end,
    double opacity,
  }) = LinearGradientFill;

  /// A [RadialGradientFill] through [stops], outward from [center] to the ellipse through [end] and [width].
  const factory radialGradient({
    required List<GradientStop> stops,
    GradientHandle center,
    GradientHandle end,
    GradientHandle width,
    double opacity,
  }) = RadialGradientFill;
}

/// A single flat color.
final class SolidFill extends Fill {
  /// Creates a fill of [color].
  const SolidFill(this.color);

  /// The fill's color.
  final HexColor color;

  @override
  bool operator ==(Object other) => identical(this, other) || other is SolidFill && other.color == color;

  @override
  int get hashCode => color.hashCode;

  @override
  String toString() => 'SolidFill($color)';
}

/// A linear or radial gradient.
sealed class GradientFill extends Fill {
  const GradientFill({required this.stops, this.opacity = 100})
    : assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The color stops, at least two, in any order.
  final List<GradientStop> stops;

  /// The gradient's opacity, in percent from `0` to `100`; it multiplies each stop's own.
  final double opacity;
}

/// Stops run from [begin] to [end]; top-center to bottom-center by default.
final class LinearGradientFill extends GradientFill {
  /// Creates a linear gradient through [stops].
  const LinearGradientFill({required super.stops, this.begin = defaultBegin, this.end = defaultEnd, super.opacity});

  /// Where a gradient starts unless told: the top edge's middle.
  static const GradientHandle defaultBegin = GradientHandle(0.5, 0);

  /// Where a gradient ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEnd = GradientHandle(0.5, 1);

  /// Where the gradient starts.
  final GradientHandle begin;

  /// Where the gradient ends.
  final GradientHandle end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LinearGradientFill &&
          other.begin == begin &&
          other.end == end &&
          other.opacity == opacity &&
          listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(begin, end, opacity, Object.hashAll(stops));

  @override
  String toString() => 'LinearGradientFill(begin: $begin, end: $end, opacity: $opacity, stops: $stops)';
}

/// Stops run outward from [center] to the ellipse through [end] and [width].
final class RadialGradientFill extends GradientFill {
  /// Creates a radial gradient through [stops].
  const RadialGradientFill({
    required super.stops,
    this.center = defaultCenter,
    this.end = defaultEnd,
    this.width = defaultWidth,
    super.opacity,
  });

  /// Where a gradient's center is unless told: the box's middle.
  static const GradientHandle defaultCenter = GradientHandle(0.5, 0.5);

  /// Where the first axis ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEnd = GradientHandle(0.5, 1);

  /// Where the second axis ends unless told: the left edge's middle.
  static const GradientHandle defaultWidth = GradientHandle(0, 0.5);

  /// Where the gradient starts: the first stop.
  final GradientHandle center;

  /// Where the last stop reaches along the first axis.
  final GradientHandle end;

  /// Where the last stop reaches along the second axis.
  final GradientHandle width;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadialGradientFill &&
          other.center == center &&
          other.end == end &&
          other.width == width &&
          other.opacity == opacity &&
          listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(center, end, width, opacity, Object.hashAll(stops));

  @override
  String toString() =>
      'RadialGradientFill(center: $center, end: $end, width: $width, opacity: $opacity, stops: $stops)';
}

/// A fraction of the box: `(0, 0)` is top-left, `(1, 1)` bottom-right.
@immutable
final class GradientHandle {
  /// Creates a handle at ([x], [y]).
  const GradientHandle(this.x, this.y);

  /// Remaps Flutter's `-1..1` alignment space to `0..1`.
  factory fromAlignment(Alignment alignment) => GradientHandle((alignment.x + 1) / 2, (alignment.y + 1) / 2);

  /// A handle at [offset]'s fractions of the box.
  factory fromOffset(Offset offset) => GradientHandle(offset.dx, offset.dy);

  /// The horizontal position: `0` is the left edge, `1` the right.
  final double x;

  /// The vertical position: `0` is the top edge, `1` the bottom.
  final double y;

  /// This handle's fractions of the box as an offset.
  Offset toOffset() => Offset(x, y);

  @override
  bool operator ==(Object other) => identical(this, other) || other is GradientHandle && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'GradientHandle($x, $y)';
}

/// A color stop: where along the gradient it sits, in percent, and its color.
@immutable
final class GradientStop {
  /// Creates a stop at [position] percent with [color].
  const GradientStop(this.position, this.color) : assert(position >= 0 && position <= 100, 'position must be 0–100');

  /// Position along the gradient in whole percent, `0`–`100`.
  final int position;

  /// The stop's color.
  final HexColor color;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is GradientStop && other.position == position && other.color == color;

  @override
  int get hashCode => Object.hash(position, color);

  @override
  String toString() => 'GradientStop($position%, $color)';
}
