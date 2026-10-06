import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;

import 'corner_radius.dart';

/// How a layer looks as a whole: a [ShapeAppearance] or a [TextAppearance].
@immutable
sealed class Appearance {
  const Appearance({this.opacity = 100}) : assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The layer's opacity, in percent from `0` to `100`: its fill, stroke and effects fade together by it.
  final double opacity;
}

/// How a layer's colors mix with what is already drawn below it.
enum LayerBlendMode {
  /// The default: no effect of its own; blend modes inside the layer, such as its fills', reach what's below it.
  passThrough(ui.BlendMode.srcOver),

  /// The layer is drawn over what's below as it is: blend modes inside it only mix with each other. Until something
  /// inside a layer has a blend mode of its own, it draws the same as [passThrough].
  normal(ui.BlendMode.srcOver),

  /// Multiplies the colors below, so it can only darken: white keeps them, black makes them black.
  multiply(ui.BlendMode.multiply);

  const LayerBlendMode(this.canvasBlendMode);

  /// The canvas blend mode that draws it.
  final ui.BlendMode canvasBlendMode;
}

/// How a shape looks: its opacity, its corners and how it mixes with what's below it.
final class ShapeAppearance extends Appearance {
  /// Creates an appearance; corners are sharp unless [cornerRadius] is given.
  const ShapeAppearance({
    super.opacity,
    this.cornerRadius = .zero,
    this.cornerSmoothing = 0,
    this.blendMode = .passThrough,
  }) : assert(cornerSmoothing >= 0 && cornerSmoothing <= 100, 'cornerSmoothing must be 0–100');

  /// The radius of each corner.
  final CornerRadius cornerRadius;

  /// How smooth the corners are, in whole percent from `0` to `100`; `0` gives plain circular corners.
  final int cornerSmoothing;

  /// How the shape, its fill, stroke and effects as one, mixes with what's drawn below it.
  final LayerBlendMode blendMode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ShapeAppearance &&
          other.opacity == opacity &&
          other.cornerRadius == cornerRadius &&
          other.cornerSmoothing == cornerSmoothing &&
          other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(opacity, cornerRadius, cornerSmoothing, blendMode);

  @override
  String toString() =>
      'ShapeAppearance(opacity: $opacity, cornerRadius: $cornerRadius, cornerSmoothing: $cornerSmoothing, '
      'blendMode: ${blendMode.name})';
}

/// How a text looks as a whole: its opacity.
final class TextAppearance extends Appearance {
  /// Creates an appearance of [opacity] percent.
  const TextAppearance({super.opacity});

  @override
  bool operator ==(Object other) => identical(this, other) || other is TextAppearance && other.opacity == opacity;

  @override
  int get hashCode => opacity.hashCode;

  @override
  String toString() => 'TextAppearance(opacity: $opacity)';
}
