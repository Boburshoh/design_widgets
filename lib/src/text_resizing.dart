import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';
import 'typography.dart';

/// Where the lines sit in a box of fixed size.
enum VerticalTextAlign {
  /// Against the top edge.
  top,

  /// In the middle.
  middle,

  /// Against the bottom edge.
  bottom,
}

/// Where a text's lines sit in its box, across and up and down.
@immutable
final class TextAlignment {
  /// An alignment of [horizontal] and [vertical].
  const TextAlignment({this.horizontal = .left, this.vertical = .top});

  /// Where each line sits across the box: left, center, right or justified.
  final HorizontalTextAlign horizontal;

  /// Where the lines sit between the box's top and bottom, in a fixed size; a box that follows the text has none to
  /// spare.
  final VerticalTextAlign vertical;

  /// This alignment with the given sides changed.
  TextAlignment copyWith({HorizontalTextAlign? horizontal, VerticalTextAlign? vertical}) =>
      TextAlignment(horizontal: horizontal ?? this.horizontal, vertical: vertical ?? this.vertical);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is TextAlignment && other.horizontal == horizontal && other.vertical == vertical;

  @override
  int get hashCode => Object.hash(horizontal, vertical);

  @override
  String toString() => dartConstructor(
    'TextAlignment',
    named: <String, Object?>{
      if (horizontal != .left) 'horizontal': horizontal,
      if (vertical != .top) 'vertical': vertical,
    },
  );
}

/// Which sides of the text's box follow the text, and the sizes of those that don't.
@immutable
sealed class TextResizing {
  const TextResizing();

  /// Auto width: the box fits the text, and lines break only where the text does.
  static const TextResizing autoWidth = TextAutoWidth._();

  /// Auto height: [width] is fixed, lines wrap to it, and the height fits them.
  const factory autoHeight({required double width}) = TextAutoHeight;

  /// Fixed size: both sides are fixed, and the lines sit in the box by the text's vertical alignment; they may overflow
  /// it.
  const factory fixedSize({required double width, required double height}) = TextFixedSize;

  /// This resizing, keeping its kind.
  TextResizing copyWith();
}

/// The box fits the text.
final class TextAutoWidth extends TextResizing {
  const TextAutoWidth._();

  @override
  TextAutoWidth copyWith() => this;

  @override
  String toString() => 'TextResizing.autoWidth';
}

/// A fixed width, and a height that fits the wrapped lines.
final class TextAutoHeight extends TextResizing {
  /// Creates an auto-height layout [width] wide.
  const TextAutoHeight({required this.width}) : assert(width >= 0, 'width must be >= 0');

  /// The fixed width, in logical pixels.
  final double width;

  /// This auto-height resizing with the given width.
  @override
  TextAutoHeight copyWith({double? width}) => TextAutoHeight(width: width ?? this.width);

  @override
  bool operator ==(Object other) => identical(this, other) || other is TextAutoHeight && other.width == width;

  @override
  int get hashCode => width.hashCode;

  @override
  String toString() => dartConstructor('TextResizing.autoHeight', named: <String, Object?>{'width': width});
}

/// A fixed width and height.
final class TextFixedSize extends TextResizing {
  /// Creates a fixed-size layout of [width] by [height].
  const TextFixedSize({required this.width, required this.height})
    : assert(width >= 0 && height >= 0, 'width and height must be >= 0');

  /// The fixed width, in logical pixels.
  final double width;

  /// The fixed height, in logical pixels.
  final double height;

  /// This fixed resizing with either dimension changed.
  @override
  TextFixedSize copyWith({double? width, double? height}) =>
      TextFixedSize(width: width ?? this.width, height: height ?? this.height);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is TextFixedSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() =>
      dartConstructor('TextResizing.fixedSize', named: <String, Object?>{'width': width, 'height': height});
}
