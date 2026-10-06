import 'package:flutter/foundation.dart' show immutable;

/// How much room a layer takes: a [ShapeLayout] or a [TextLayout].
@immutable
sealed class Layout {
  const Layout();
}

/// How much room a shape takes.
final class ShapeLayout extends Layout {
  /// Creates a layout with an optional fixed [width] and [height].
  const ShapeLayout({this.width, this.height});

  /// The fixed width, or `null` to take the parent's.
  final double? width;

  /// The fixed height, or `null` to take the parent's.
  final double? height;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ShapeLayout && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'ShapeLayout(width: $width, height: $height)';
}

/// Where the lines sit in a box of fixed size.
enum VerticalTextAlign {
  /// Against the top edge.
  top,

  /// In the middle.
  center,

  /// Against the bottom edge.
  bottom,
}

/// Which sides of the text's box follow the text, and the sizes of those that don't.
@immutable
sealed class TextLayout extends Layout {
  const TextLayout();

  /// Auto width: the box fits the text, and lines break only where the text does.
  static const TextLayout autoWidth = AutoWidth._();

  /// Auto height: [width] is fixed, lines wrap to it, and the height fits them.
  const factory autoHeight({required double width}) = AutoHeight;

  /// Fixed size: both sides are fixed, and the lines sit in the box by [verticalAlign]; they may overflow it.
  const factory fixedSize({required double width, required double height, VerticalTextAlign verticalAlign}) = FixedSize;
}

/// The box fits the text.
final class AutoWidth extends TextLayout {
  const AutoWidth._();

  @override
  String toString() => 'TextLayout.autoWidth';
}

/// A fixed width, and a height that fits the wrapped lines.
final class AutoHeight extends TextLayout {
  /// Creates an auto-height layout [width] wide.
  const AutoHeight({required this.width}) : assert(width >= 0, 'width must be >= 0');

  /// The fixed width, in logical pixels.
  final double width;

  @override
  bool operator ==(Object other) => identical(this, other) || other is AutoHeight && other.width == width;

  @override
  int get hashCode => width.hashCode;

  @override
  String toString() => 'TextLayout.autoHeight(width: $width)';
}

/// A fixed width and height.
final class FixedSize extends TextLayout {
  /// Creates a fixed-size layout of [width] by [height].
  const FixedSize({required this.width, required this.height, this.verticalAlign = .top})
    : assert(width >= 0 && height >= 0, 'width and height must be >= 0');

  /// The fixed width, in logical pixels.
  final double width;

  /// The fixed height, in logical pixels.
  final double height;

  /// Where the lines sit between the top and bottom.
  final VerticalTextAlign verticalAlign;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FixedSize && other.width == width && other.height == height && other.verticalAlign == verticalAlign;

  @override
  int get hashCode => Object.hash(width, height, verticalAlign);

  @override
  String toString() => 'TextLayout.fixedSize(width: $width, height: $height, verticalAlign: $verticalAlign)';
}
