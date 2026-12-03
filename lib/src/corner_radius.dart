import 'dart:math' as math;
import 'dart:ui' show RRect, Rect;

import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';

/// One value for every corner, or a value per corner.
@immutable
final class CornerRadius {
  /// Creates a radius per corner; a corner left out is sharp.
  const CornerRadius.only({this.topLeft = 0, this.topRight = 0, this.bottomRight = 0, this.bottomLeft = 0})
    : assert(topLeft >= 0 && topRight >= 0 && bottomRight >= 0 && bottomLeft >= 0, 'corner radii must be >= 0');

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

  /// These radii with the given corners changed.
  CornerRadius copyWith({double? topLeft, double? topRight, double? bottomRight, double? bottomLeft}) => .only(
    topLeft: topLeft ?? this.topLeft,
    topRight: topRight ?? this.topRight,
    bottomRight: bottomRight ?? this.bottomRight,
    bottomLeft: bottomLeft ?? this.bottomLeft,
  );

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
    if (isZero) return 'CornerRadius.zero';
    if (isUniform) return dartConstructor('CornerRadius.all', positional: <Object?>[topLeft]);
    return dartConstructor(
      'CornerRadius.only',
      named: <String, Object?>{
        if (topLeft != 0) 'topLeft': topLeft,
        if (topRight != 0) 'topRight': topRight,
        if (bottomRight != 0) 'bottomRight': bottomRight,
        if (bottomLeft != 0) 'bottomLeft': bottomLeft,
      },
    );
  }
}

/// Fits and adjusts corner radii when drawing rounded shapes.
extension CornerRadiusRendering on CornerRadius {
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

  /// Grows or shrinks every round corner by [delta], clamping at zero; a sharp one stays sharp, as a square box's
  /// shadow does when grown by its spread.
  CornerRadius expand(double delta) => delta == 0 ? this : map((double r) => r == 0 ? 0 : math.max(r + delta, 0));

  /// Each radius shares its two adjoining sides with their other corners.
  RRect toRRect(Rect rect) {
    final CornerRadius fitted = fitCornerRadii(rect, this);
    return .fromRectAndCorners(
      rect,
      topLeft: .circular(fitted.topLeft),
      topRight: .circular(fitted.topRight),
      bottomRight: .circular(fitted.bottomRight),
      bottomLeft: .circular(fitted.bottomLeft),
    );
  }
}

/// The corner radii that fit in [rect], with each side shared between its two requested radii.
CornerRadius fitCornerRadii(Rect rect, CornerRadius radius) => cornerRadiiWithBudget(rect, radius).fit;

/// The radii that fit in [rect] and the space available for smoothing each requested [radius].
({CornerRadius fit, CornerRadius budget}) cornerRadiiWithBudget(Rect rect, CornerRadius radius) {
  final CornerRadius budget = _budgets(rect, radius);
  return (fit: _fit(radius, budget), budget: budget);
}

CornerRadius _fit(CornerRadius radius, CornerRadius budget) => CornerRadius.only(
  topLeft: math.min(radius.topLeft, budget.topLeft),
  topRight: math.min(radius.topRight, budget.topRight),
  bottomRight: math.min(radius.bottomRight, budget.bottomRight),
  bottomLeft: math.min(radius.bottomLeft, budget.bottomLeft),
);

CornerRadius _budgets(Rect rect, CornerRadius radius) {
  double share(double r, double neighbour, double edge) => r > 0 ? math.max(0, edge) * r / (r + neighbour) : 0;
  double budget(double r, double across, double down) =>
      math.min(share(r, across, rect.width), share(r, down, rect.height));
  return CornerRadius.only(
    topLeft: budget(radius.topLeft, radius.topRight, radius.bottomLeft),
    topRight: budget(radius.topRight, radius.topLeft, radius.bottomRight),
    bottomRight: budget(radius.bottomRight, radius.bottomLeft, radius.topRight),
    bottomLeft: budget(radius.bottomLeft, radius.bottomRight, radius.topLeft),
  );
}
