import 'dart:math' as math;
import 'dart:ui' show RRect, Rect;

import 'package:flutter/foundation.dart' show immutable;

/// One value for every corner, or a value per corner.
@immutable
final class CornerRadius {
  /// Creates a radius per corner; a corner left out is sharp.
  const CornerRadius.only({this.topLeft = 0, this.topRight = 0, this.bottomRight = 0, this.bottomLeft = 0})
    : assert(topLeft >= 0 && topRight >= 0 && bottomRight >= 0 && bottomLeft >= 0);

  /// Creates the same [radius] on every corner.
  const CornerRadius.all(double radius)
    : this.only(topLeft: radius, topRight: radius, bottomRight: radius, bottomLeft: radius);

  /// Sharp corners everywhere.
  static const CornerRadius zero = CornerRadius.only();

  /// The top-left corner's radius.
  final double topLeft;

  /// The top-right corner's radius.
  final double topRight;

  /// The bottom-right corner's radius.
  final double bottomRight;

  /// The bottom-left corner's radius.
  final double bottomLeft;

  /// Whether every corner is sharp.
  bool get isZero => topLeft == 0 && topRight == 0 && bottomRight == 0 && bottomLeft == 0;

  /// Whether every corner has the same radius.
  bool get isUniform => topLeft == topRight && topRight == bottomRight && bottomRight == bottomLeft;

  /// Each corner's radius passed through [radius].
  CornerRadius map(double Function(double radius) radius) => .only(
    topLeft: radius(topLeft),
    topRight: radius(topRight),
    bottomRight: radius(bottomRight),
    bottomLeft: radius(bottomLeft),
  );

  /// Grows or shrinks every corner by [delta], clamping at zero.
  CornerRadius expand(double delta) => delta == 0 ? this : map((double r) => math.max(r + delta, 0));

  /// Radii that don't fit are scaled down proportionally.
  RRect toRRect(Rect rect) {
    return .fromRectAndCorners(
      rect,
      topLeft: .circular(topLeft),
      topRight: .circular(topRight),
      bottomRight: .circular(bottomRight),
      bottomLeft: .circular(bottomLeft),
    ).scaleRadii();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CornerRadius &&
          other.topLeft == topLeft &&
          other.topRight == topRight &&
          other.bottomRight == bottomRight &&
          other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  @override
  String toString() {
    if (isUniform) return 'CornerRadius.all($topLeft)';
    return 'CornerRadius.only(topLeft: $topLeft, topRight: $topRight, '
        'bottomRight: $bottomRight, bottomLeft: $bottomLeft)';
  }
}
