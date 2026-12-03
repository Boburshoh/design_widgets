import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';

/// Where a layer in a frame keeps its place across as the frame is drawn at another width: Constraints' first select.
enum HorizontalConstraint {
  /// Left: kept from the frame's left side.
  left,

  /// Right: kept from the frame's right side.
  right,

  /// Left + Right: kept from both sides, so it grows and shrinks with the frame.
  leftAndRight,

  /// Center: kept from the frame's middle.
  center,

  /// Scale: its place and width kept in proportion to the frame's.
  scale,
}

/// Where a layer in a frame keeps its place down as the frame is drawn at another height: Constraints' second select.
enum VerticalConstraint {
  /// Top: kept from the frame's top.
  top,

  /// Bottom: kept from the frame's bottom.
  bottom,

  /// Top + Bottom: kept from both, so it grows and shrinks with the frame.
  topAndBottom,

  /// Center: kept from the frame's middle.
  center,

  /// Scale: its place and height kept in proportion to the frame's.
  scale,
}

/// How a frame's layer keeps its place across and down when the frame is drawn at another size: the panel's
/// Constraints.
@immutable
final class LayoutConstraints {
  /// Kept by [horizontal] across and [vertical] down; by default Left and Top.
  const LayoutConstraints({this.horizontal = .left, this.vertical = .top});

  /// Across.
  final HorizontalConstraint horizontal;

  /// Down.
  final VerticalConstraint vertical;

  /// These constraints with the given axes changed.
  LayoutConstraints copyWith({HorizontalConstraint? horizontal, VerticalConstraint? vertical}) =>
      LayoutConstraints(horizontal: horizontal ?? this.horizontal, vertical: vertical ?? this.vertical);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayoutConstraints && other.horizontal == horizontal && other.vertical == vertical;

  @override
  int get hashCode => Object.hash(horizontal, vertical);

  @override
  String toString() => dartConstructor(
    'LayoutConstraints',
    named: <String, Object?>{
      if (horizontal != .left) 'horizontal': horizontal,
      if (vertical != .top) 'vertical': vertical,
    },
  );
}

/// How a constraint keeps a layer's side as its frame is drawn at another size.
enum ConstraintPin {
  /// From the frame's start: its left, or top.
  start,

  /// From its middle.
  center,

  /// From its end: its right, or bottom.
  end,

  /// From both ends, growing and shrinking with it.
  both,

  /// In proportion to it.
  scale,
}

/// A horizontal constraint as the side it keeps.
extension HorizontalConstraintPin on HorizontalConstraint {
  /// The side it keeps.
  ConstraintPin get pin => switch (this) {
    .left => .start,
    .right => .end,
    .leftAndRight => .both,
    .center => .center,
    .scale => .scale,
  };
}

/// A vertical constraint as the side it keeps.
extension VerticalConstraintPin on VerticalConstraint {
  /// The side it keeps.
  ConstraintPin get pin => switch (this) {
    .top => .start,
    .bottom => .end,
    .topAndBottom => .both,
    .center => .center,
    .scale => .scale,
  };
}
