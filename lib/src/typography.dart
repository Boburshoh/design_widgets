import 'dart:ui' show TextAlign;

import 'package:flutter/foundation.dart' show immutable;

/// Where each line sits across the box.
enum HorizontalTextAlign {
  /// Against the left edge.
  left,

  /// In the middle.
  center,

  /// Against the right edge.
  right;

  /// The same alignment as Flutter's.
  TextAlign get textAlign => switch (this) {
    .left => TextAlign.left,
    .center => TextAlign.center,
    .right => TextAlign.right,
  };
}

/// How far the box reaches above the first line and below the last.
enum VerticalTrim {
  /// Each line takes its full line height.
  standard,

  /// The box starts at the capitals' top and ends at the last baseline.
  capHeightToBaseline,
}

/// The distance from one baseline to the next.
@immutable
sealed class LineHeight {
  const LineHeight();

  /// Auto: the font's own line height.
  static const LineHeight auto = AutoLineHeight._();

  /// A line height of [value] logical pixels.
  const factory pixels(double value) = PixelLineHeight;

  /// A percent of the font size: `100` is the size itself.
  const factory percent(double value) = PercentLineHeight;
}

/// The font's own line height.
final class AutoLineHeight extends LineHeight {
  const AutoLineHeight._();

  @override
  String toString() => 'LineHeight.auto';
}

/// A line height in logical pixels.
final class PixelLineHeight extends LineHeight {
  /// Creates a line height of [value] pixels.
  const PixelLineHeight(this.value) : assert(value >= 0, 'value must be >= 0');

  /// The line height, in logical pixels.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PixelLineHeight && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'LineHeight.pixels($value)';
}

/// A line height as a percent of the font size.
final class PercentLineHeight extends LineHeight {
  /// Creates a line height of [value] percent of the font size.
  const PercentLineHeight(this.value) : assert(value >= 0, 'value must be >= 0');

  /// The line height, in percent of the font size: `100` is the size itself.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PercentLineHeight && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'LineHeight.percent($value)';
}

/// The space added between letters: after each but a line's last, so a line's width and alignment are its letters'.
@immutable
sealed class LetterSpacing {
  const LetterSpacing();

  /// No space added.
  static const LetterSpacing none = PercentLetterSpacing(0);

  /// A letter spacing of [value] logical pixels; below zero, letters close up.
  const factory pixels(double value) = PixelLetterSpacing;

  /// A percent of the font size: `10` adds a tenth of it.
  const factory percent(double value) = PercentLetterSpacing;

  /// The spacing in logical pixels, for a text [fontSize] pixels high.
  double at(double fontSize);

  /// Whether no space is added.
  bool get isNone;
}

/// A letter spacing in logical pixels.
final class PixelLetterSpacing extends LetterSpacing {
  /// Creates a letter spacing of [value] pixels.
  const PixelLetterSpacing(this.value);

  /// The spacing, in logical pixels.
  final double value;

  @override
  double at(double fontSize) => value;

  @override
  bool get isNone => value == 0;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PixelLetterSpacing && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'LetterSpacing.pixels($value)';
}

/// A letter spacing as a percent of the font size.
final class PercentLetterSpacing extends LetterSpacing {
  /// Creates a letter spacing of [value] percent of the font size.
  const PercentLetterSpacing(this.value);

  /// The spacing, in percent of the font size: `100` is the size itself.
  final double value;

  @override
  double at(double fontSize) => fontSize * value / 100;

  @override
  bool get isNone => value == 0;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PercentLetterSpacing && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'LetterSpacing.percent($value)';
}
