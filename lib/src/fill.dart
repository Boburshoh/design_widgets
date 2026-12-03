import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/painting.dart'
    show Alignment, AssetImage, ExactAssetImage, ImageProvider, NetworkImage, Offset, WebHtmlElementStrategy;
import 'package:flutter/widgets.dart' show Widget;

import 'appearance.dart';
import 'dart_literal.dart';
import 'hex_color.dart';

part 'image_fill.dart';
part 'pattern_fill.dart';

/// One paint layer of a fill or a stroke; in a list, the first is topmost.
@immutable
sealed class Fill {
  const Fill({this.blendMode = .normal});

  /// A [SolidFill] of [color].
  const factory solid(HexColor color, {PaintBlendMode blendMode}) = SolidFill;

  /// Creates an [ImageFill] from an image provider.
  const factory image(
    ImageProvider<Object> image, {
    ImageScaleMode scaleMode,
    int rotation,
    double scalingFactor,
    ImageTransform imageTransform,
    ImageFilters filters,
    double opacity,
    PaintBlendMode blendMode,
  }) = ImageFill;

  /// Creates a repeating paint from the drawing of [source].
  factory pattern({
    required Widget source,
    PatternTileType tileType,
    double scale,
    Offset spacing,
    Alignment alignment,
    double opacity,
    PaintBlendMode blendMode,
  }) = PatternFill;

  /// A [LinearGradientFill] through [stops], from [begin] to [end], its bands along [width] when given.
  const factory linearGradient({
    required List<GradientStop> stops,
    GradientHandle begin,
    GradientHandle end,
    GradientHandle? width,
    double opacity,
    PaintBlendMode blendMode,
  }) = LinearGradientFill;

  /// A [RadialGradientFill] through [stops], outward from [center] to the ellipse through [end] and [width].
  const factory radialGradient({
    required List<GradientStop> stops,
    GradientHandle center,
    GradientHandle end,
    GradientHandle width,
    double opacity,
    PaintBlendMode blendMode,
  }) = RadialGradientFill;

  /// An [AngularGradientFill] through [stops], around [center] from [end] towards [width].
  const factory angularGradient({
    required List<GradientStop> stops,
    GradientHandle center,
    GradientHandle end,
    GradientHandle width,
    double opacity,
    PaintBlendMode blendMode,
  }) = AngularGradientFill;

  /// A [DiamondGradientFill] through [stops], outward from [center] to the diamond through [end] and [width].
  const factory diamondGradient({
    required List<GradientStop> stops,
    GradientHandle center,
    GradientHandle end,
    GradientHandle width,
    double opacity,
    PaintBlendMode blendMode,
  }) = DiamondGradientFill;

  /// How the paint mixes with what's drawn below it.
  final PaintBlendMode blendMode;

  /// This paint with its blend mode changed.
  Fill copyWith({PaintBlendMode? blendMode});
}

/// A single flat color.
final class SolidFill extends Fill {
  /// Creates a fill of [color].
  const SolidFill(this.color, {super.blendMode});

  /// The fill's color.
  final HexColor color;

  @override
  SolidFill copyWith({HexColor? color, PaintBlendMode? blendMode}) =>
      SolidFill(color ?? this.color, blendMode: blendMode ?? this.blendMode);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is SolidFill && other.color == color && other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(color, blendMode);

  @override
  String toString() => dartConstructor(
    'SolidFill',
    positional: <Object?>[color],
    named: <String, Object?>{if (blendMode != .normal) 'blendMode': blendMode},
  );
}

/// A linear, radial, angular or diamond gradient.
sealed class GradientFill extends Fill {
  const GradientFill({required this.stops, this.opacity = 100, super.blendMode})
    : assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The color stops, at least one, in any order; a lone stop paints its color all over.
  final List<GradientStop> stops;

  /// The gradient's opacity, in percent from `0` to `100`; it multiplies each stop's own.
  final double opacity;

  /// This gradient with the given fields changed.
  @override
  GradientFill copyWith({List<GradientStop>? stops, double? opacity, PaintBlendMode? blendMode});
}

/// Fields that [LinearGradientFill.copyWith] can clear.
enum LinearGradientFillField {
  /// The gradient's third handle.
  width,
}

/// Stops run from [begin] to [end]; top-center to bottom-center by default.
final class LinearGradientFill extends GradientFill {
  /// Creates a linear gradient through [stops].
  const LinearGradientFill({
    required super.stops,
    this.begin = defaultBegin,
    this.end = defaultEnd,
    this.width,
    super.opacity,
    super.blendMode,
  });

  /// Where a gradient starts unless told: the top edge's middle.
  static const GradientHandle defaultBegin = GradientHandle(0.5, 0);

  /// Where a gradient ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEnd = GradientHandle(0.5, 1);

  /// Where the gradient starts.
  final GradientHandle begin;

  /// Where the gradient ends.
  final GradientHandle end;

  /// The third handle: the bands run parallel to the line from [begin] to here. Null keeps them square to the line from
  /// [begin] to [end] on screen; set, they slant, as when a layer with a slanted gradient is resized.
  final GradientHandle? width;

  /// This gradient with the given fields changed. Include [LinearGradientFillField.width] in [clear] to remove its
  /// third handle.
  @override
  LinearGradientFill copyWith({
    List<GradientStop>? stops,
    GradientHandle? begin,
    GradientHandle? end,
    GradientHandle? width,
    double? opacity,
    PaintBlendMode? blendMode,
    Set<LinearGradientFillField> clear = const {},
  }) => LinearGradientFill(
    stops: stops ?? this.stops,
    begin: begin ?? this.begin,
    end: end ?? this.end,
    width: clear.contains(LinearGradientFillField.width) ? null : width ?? this.width,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LinearGradientFill &&
          other.begin == begin &&
          other.end == end &&
          other.width == width &&
          other.opacity == opacity &&
          other.blendMode == blendMode &&
          listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(begin, end, width, opacity, blendMode, Object.hashAll(stops));

  @override
  String toString() => dartConstructor(
    'LinearGradientFill',
    named: <String, Object?>{
      'stops': stops,
      if (begin != defaultBegin) 'begin': begin,
      if (end != defaultEnd) 'end': end,
      'width': width,
      if (opacity != 100) 'opacity': opacity,
      if (blendMode != .normal) 'blendMode': blendMode,
    },
  );
}

/// A gradient laid out around [center] by two axes, to [end] and to [width]: radial, angular or diamond.
sealed class CenteredGradientFill extends GradientFill {
  const CenteredGradientFill({
    required super.stops,
    this.center = defaultCenter,
    this.end = defaultEnd,
    this.width = defaultWidth,
    super.opacity,
    super.blendMode,
  });

  /// Where a gradient's center is unless told: the box's middle.
  static const GradientHandle defaultCenter = GradientHandle(0.5, 0.5);

  /// Where the first axis ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEnd = GradientHandle(0.5, 1);

  /// Where the second axis ends unless told: the left edge's middle.
  static const GradientHandle defaultWidth = GradientHandle(0, 0.5);

  /// Where the gradient's middle is: the first stop of a radial or diamond one.
  final GradientHandle center;

  /// Where the first axis ends: the last stop of a radial or diamond one; an angular one's first stop points there.
  final GradientHandle end;

  /// Where the second axis ends.
  final GradientHandle width;

  /// This gradient with the given fields changed.
  @override
  CenteredGradientFill copyWith({
    List<GradientStop>? stops,
    GradientHandle? center,
    GradientHandle? end,
    GradientHandle? width,
    double? opacity,
    PaintBlendMode? blendMode,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is CenteredGradientFill &&
          other.center == center &&
          other.end == end &&
          other.width == width &&
          other.opacity == opacity &&
          other.blendMode == blendMode &&
          listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(runtimeType, center, end, width, opacity, blendMode, Object.hashAll(stops));

  @override
  String toString() => dartConstructor(
    switch (this) {
      RadialGradientFill() => 'RadialGradientFill',
      AngularGradientFill() => 'AngularGradientFill',
      DiamondGradientFill() => 'DiamondGradientFill',
    },
    named: <String, Object?>{
      'stops': stops,
      if (center != defaultCenter) 'center': center,
      if (end != defaultEnd) 'end': end,
      if (width != defaultWidth) 'width': width,
      if (opacity != 100) 'opacity': opacity,
      if (blendMode != .normal) 'blendMode': blendMode,
    },
  );
}

/// Stops run outward from [center] to the ellipse through [end] and [width].
final class RadialGradientFill extends CenteredGradientFill {
  /// Creates a radial gradient through [stops].
  const RadialGradientFill({
    required super.stops,
    super.center,
    super.end,
    super.width,
    super.opacity,
    super.blendMode,
  });

  @override
  RadialGradientFill copyWith({
    List<GradientStop>? stops,
    GradientHandle? center,
    GradientHandle? end,
    GradientHandle? width,
    double? opacity,
    PaintBlendMode? blendMode,
  }) => RadialGradientFill(
    stops: stops ?? this.stops,
    center: center ?? this.center,
    end: end ?? this.end,
    width: width ?? this.width,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );
}

/// Stops run once around [center], clockwise on screen from the direction of [end] towards [width]: the first stop
/// points at [end], the last comes back to it.
final class AngularGradientFill extends CenteredGradientFill {
  /// Creates an angular gradient through [stops].
  const AngularGradientFill({
    required super.stops,
    super.center,
    super.end,
    super.width,
    super.opacity,
    super.blendMode,
  });

  @override
  AngularGradientFill copyWith({
    List<GradientStop>? stops,
    GradientHandle? center,
    GradientHandle? end,
    GradientHandle? width,
    double? opacity,
    PaintBlendMode? blendMode,
  }) => AngularGradientFill(
    stops: stops ?? this.stops,
    center: center ?? this.center,
    end: end ?? this.end,
    width: width ?? this.width,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );
}

/// Stops run outward from [center] to the diamond through [end] and [width], by the distance along one axis plus the
/// distance along the other.
final class DiamondGradientFill extends CenteredGradientFill {
  /// Creates a diamond gradient through [stops].
  const DiamondGradientFill({
    required super.stops,
    super.center,
    super.end,
    super.width,
    super.opacity,
    super.blendMode,
  });

  @override
  DiamondGradientFill copyWith({
    List<GradientStop>? stops,
    GradientHandle? center,
    GradientHandle? end,
    GradientHandle? width,
    double? opacity,
    PaintBlendMode? blendMode,
  }) => DiamondGradientFill(
    stops: stops ?? this.stops,
    center: center ?? this.center,
    end: end ?? this.end,
    width: width ?? this.width,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );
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

  /// This handle with either coordinate changed.
  GradientHandle copyWith({double? x, double? y}) => GradientHandle(x ?? this.x, y ?? this.y);

  @override
  bool operator ==(Object other) => identical(this, other) || other is GradientHandle && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => dartConstructor('GradientHandle', positional: <Object?>[x, y]);
}

/// A color stop: where along the gradient it sits, in percent, and its color.
@immutable
final class GradientStop {
  /// Creates a stop at [position] percent with [color].
  const GradientStop(this.position, this.color) : assert(position >= 0 && position <= 100, 'position must be 0–100');

  /// Position along the gradient in percent, `0`–`100`, to any fraction (`22.596` from a drag).
  final double position;

  /// The stop's color.
  final HexColor color;

  /// This stop with the given fields changed.
  GradientStop copyWith({double? position, HexColor? color}) =>
      GradientStop(position ?? this.position, color ?? this.color);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is GradientStop && other.position == position && other.color == color;

  @override
  int get hashCode => Object.hash(position, color);

  @override
  String toString() => dartConstructor('GradientStop', positional: <Object?>[position, color]);
}
