import 'package:flutter/foundation.dart' show immutable;

import 'fill.dart' show GradientHandle;
import 'hex_color.dart';
import 'position.dart';

/// Something a layer's effects list holds: a [ShadowEffect], or a [LayerBlur] of the whole layer.
@immutable
sealed class Effect {
  const Effect();
}

/// A shadow cast by a layer: a shape's [ShapeShadow] or a text's [TextShadow].
sealed class ShadowEffect extends Effect {
  const ShadowEffect({this.position = .zero, this.blur = 0, required this.color})
    : assert(blur >= 0, 'blur must be >= 0');

  /// How far the shadow is moved from the layer.
  final Position position;

  /// The Gaussian's full width at half its peak: a sigma of `blur / 2.3548`.
  final double blur;

  /// The shadow's color.
  final HexColor color;

  /// Whether it falls inside the layer rather than behind it.
  bool get inner;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is ShadowEffect &&
          other.position == position &&
          other.blur == blur &&
          other.color == color;

  @override
  int get hashCode => Object.hash(runtimeType, position, blur, color);

  @override
  String toString() => '$runtimeType(position: $position, blur: $blur, color: $color)';
}

/// An effect of a shape: a [DropShadow], an [InnerShadow] or a [LayerBlur].
sealed class ShapeEffect implements Effect {
  /// A [DropShadow] of [color], cast behind the shape.
  const factory dropShadow({Position position, double blur, double spread, required HexColor color}) = DropShadow;

  /// An [InnerShadow] of [color], cast inside the shape over its fill.
  const factory innerShadow({Position position, double blur, double spread, required HexColor color}) = InnerShadow;

  /// A [UniformBlur] of the whole shape by [blur].
  const factory layerBlur({required double blur}) = UniformBlur;

  /// A [ProgressiveBlur] of the whole shape, from [startBlur] at [start] to [endBlur] at [end].
  const factory progressiveBlur({GradientHandle start, GradientHandle end, double startBlur, required double endBlur}) =
      ProgressiveBlur;
}

/// A shadow cast by a shape: a [DropShadow] or an [InnerShadow].
sealed class ShapeShadow extends ShadowEffect implements ShapeEffect {
  const ShapeShadow({super.position, super.blur, this.spread = 0, required super.color});

  /// How far the shadow grows past the shape; below zero, it shrinks.
  final double spread;

  @override
  bool operator ==(Object other) => super == other && other is ShapeShadow && other.spread == spread;

  @override
  int get hashCode => Object.hash(super.hashCode, spread);

  @override
  String toString() => '$runtimeType(position: $position, blur: $blur, spread: $spread, color: $color)';
}

/// Cast outside the shape, behind it.
final class DropShadow extends ShapeShadow {
  /// Creates a drop shadow.
  const DropShadow({super.position, super.blur, super.spread, required super.color});

  @override
  bool get inner => false;
}

/// Cast inside the shape, over its fill; the stroke paints over it.
final class InnerShadow extends ShapeShadow {
  /// Creates an inner shadow.
  const InnerShadow({super.position, super.blur, super.spread, required super.color});

  @override
  bool get inner => true;
}

/// An effect of a text: a [TextDropShadow], a [TextInnerShadow] or a [LayerBlur].
sealed class TextEffect implements Effect {
  /// A [TextDropShadow] of [color], cast behind the letters and their stroke.
  const factory dropShadow({Position position, double blur, required HexColor color}) = TextDropShadow;

  /// A [TextInnerShadow] of [color], cast inside the letters.
  const factory innerShadow({Position position, double blur, required HexColor color}) = TextInnerShadow;

  /// A [UniformBlur] of the whole text by [blur].
  const factory layerBlur({required double blur}) = UniformBlur;

  /// A [ProgressiveBlur] of the whole text, from [startBlur] at [start] to [endBlur] at [end].
  const factory progressiveBlur({GradientHandle start, GradientHandle end, double startBlur, required double endBlur}) =
      ProgressiveBlur;
}

/// A shadow cast by text: a [TextDropShadow] or a [TextInnerShadow]. Text has no spread.
sealed class TextShadow extends ShadowEffect implements TextEffect {
  const TextShadow({super.position, super.blur, required super.color});
}

/// Cast outside the letters and their stroke, behind them.
final class TextDropShadow extends TextShadow {
  /// Creates a drop shadow of text.
  const TextDropShadow({super.position, super.blur, required super.color});

  @override
  bool get inner => false;
}

/// Cast inside the letters, over their fill; the stroke paints over it.
final class TextInnerShadow extends TextShadow {
  /// Creates an inner shadow of text.
  const TextInnerShadow({super.position, super.blur, required super.color});

  @override
  bool get inner => true;
}

/// The whole layer blurred, its fill, stroke and shadows together: a [UniformBlur], alike everywhere, or a
/// [ProgressiveBlur], changing from one handle to the other.
sealed class LayerBlur extends Effect implements ShapeEffect, TextEffect {
  const LayerBlur();

  /// The strongest blur anywhere on the layer.
  double get maxBlur;
}

/// The whole layer blurred alike.
final class UniformBlur extends LayerBlur {
  /// Creates a blur of [blur].
  const UniformBlur({required this.blur}) : assert(blur >= 0, 'blur must be >= 0');

  /// The Gaussian's full width at half its peak, as a shadow's blur: a sigma of `blur / 2.3548`.
  final double blur;

  @override
  double get maxBlur => blur;

  @override
  bool operator ==(Object other) => identical(this, other) || other is UniformBlur && other.blur == blur;

  @override
  int get hashCode => Object.hash(UniformBlur, blur);

  @override
  String toString() => 'UniformBlur(blur: $blur)';
}

/// A blur that changes along a line, as a linear gradient's color does: [startBlur] at [start], [endBlur] at [end],
/// in proportion between them, and past either handle that handle's.
final class ProgressiveBlur extends LayerBlur {
  /// Creates a blur from [startBlur] at [start] to [endBlur] at [end]; top-center to bottom-center by default.
  const ProgressiveBlur({this.start = defaultStart, this.end = defaultEnd, this.startBlur = 0, required this.endBlur})
    : assert(startBlur >= 0 && endBlur >= 0, 'blur must be >= 0');

  /// Where the blur starts unless told: the top edge's middle.
  static const GradientHandle defaultStart = GradientHandle(0.5, 0);

  /// Where the blur ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEnd = GradientHandle(0.5, 1);

  /// Where the blur is [startBlur], as a fraction of the box.
  final GradientHandle start;

  /// Where the blur is [endBlur], as a fraction of the box.
  final GradientHandle end;

  /// The blur at [start] and before it, measured as [UniformBlur.blur] is.
  final double startBlur;

  /// The blur at [end] and past it.
  final double endBlur;

  @override
  double get maxBlur => startBlur > endBlur ? startBlur : endBlur;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProgressiveBlur &&
          other.start == start &&
          other.end == end &&
          other.startBlur == startBlur &&
          other.endBlur == endBlur;

  @override
  int get hashCode => Object.hash(start, end, startBlur, endBlur);

  @override
  String toString() => 'ProgressiveBlur(start: $start, end: $end, startBlur: $startBlur, endBlur: $endBlur)';
}
