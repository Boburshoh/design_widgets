import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show immutable;

/// An offset in logical pixels, as the X and Y fields of an effect.
@immutable
final class Position {
  /// Creates a position; an axis left out is `0`.
  const Position({this.x = 0, this.y = 0});

  /// No offset.
  static const Position zero = Position();

  /// The horizontal offset.
  final double x;

  /// The vertical offset.
  final double y;

  /// This offset as Flutter's.
  Offset toOffset() => Offset(x, y);

  @override
  bool operator ==(Object other) => identical(this, other) || other is Position && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Position(x: $x, y: $y)';
}
