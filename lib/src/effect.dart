import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import 'appearance.dart';
import 'dart_literal.dart';
import 'fill.dart' show GradientHandle;
import 'hex_color.dart';

part 'effect_texture.dart';

const HexColor _defaultEffectColor = HexColor(0x000000, opacity: 25);

/// Something a layer's effects list holds: a [ShadowEffect], a [LayerBlur] of the whole layer, a [BackgroundBlur], a
/// [NoiseEffect], a [DesignTexture] or a [Glass].
@immutable
sealed class Effect {
  const Effect();
}

/// A shadow cast by a layer: a shape's [ShapeShadow] or a text's [TextShadow].
sealed class ShadowEffect extends Effect {
  const ShadowEffect({
    this.x = 0,
    this.y = 4,
    this.blur = 4,
    this.color = _defaultEffectColor,
    this.blendMode = .normal,
  }) : assert(blur >= 0, 'blur must be >= 0');

  /// How far the shadow moves to the right, zero by default.
  final double x;

  /// How far the shadow moves down, four by default.
  final double y;

  /// The Gaussian's full width at half its peak, four by default. The sigma is `blur / 2.3548`.
  final double blur;

  /// The shadow's color, black at 25% opacity by default.
  final HexColor color;

  /// How the shadow mixes with what's drawn below it.
  final PaintBlendMode blendMode;

  /// This shadow with the given fields changed.
  ShadowEffect copyWith({double? x, double? y, double? blur, HexColor? color, PaintBlendMode? blendMode});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is ShadowEffect &&
          other.x == x &&
          other.y == y &&
          other.blur == blur &&
          other.color == color &&
          other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(runtimeType, x, y, blur, color, blendMode);

  Map<String, Object?> get _arguments {
    const ShadowEffect defaults = DropShadow();
    return <String, Object?>{
      if (x != defaults.x) 'x': x,
      if (y != defaults.y) 'y': y,
      if (blur != defaults.blur) 'blur': blur,
      if (color != defaults.color) 'color': color,
      if (blendMode != defaults.blendMode) 'blendMode': blendMode,
    };
  }
}

/// An effect of a shape: a [DropShadow], an [InnerShadow], a [LayerBlur], a [BackgroundBlur], a [NoiseEffect] or a
/// [Glass].
sealed class ShapeEffect implements Effect {
  /// A [DropShadow] of [color], cast behind the shape.
  const factory dropShadow({
    double x,
    double y,
    double blur,
    double spread,
    HexColor color,
    PaintBlendMode blendMode,
    bool showBehind,
  }) = DropShadow;

  /// An [InnerShadow] of [color], cast inside the shape over its fill.
  const factory innerShadow({
    double x,
    double y,
    double blur,
    double spread,
    HexColor color,
    PaintBlendMode blendMode,
  }) = InnerShadow;

  /// A [LayerBlur] of the whole shape by [blur].
  const factory layerBlur(Blur blur) = LayerBlur;

  /// A [BackgroundBlur] of what's drawn below the shape, by [blur].
  const factory backgroundBlur(Blur blur) = BackgroundBlur;

  /// A textured displacement of the layer's rendered content.
  const factory texture({NoiseSize size, double radius, bool clipToShape, int? seed}) = DesignTexture;

  /// A noise with Mono, Duo or Multi settings.
  const factory noise(Noise noise) = NoiseEffect;

  /// A [Glass] over what's drawn below the shape.
  const factory glass({
    GlassLight light,
    double refraction,
    double depth,
    double dispersion,
    double frost,
    double splay,
  }) = Glass;
}

/// A shadow cast by a shape: a [DropShadow] or an [InnerShadow].
sealed class ShapeShadow extends ShadowEffect implements ShapeEffect {
  const ShapeShadow({super.x, super.y, super.blur, this.spread = 0, super.color, super.blendMode});

  /// How far the shadow grows past the shape; below zero, it shrinks.
  final double spread;

  @override
  ShapeShadow copyWith({
    double? x,
    double? y,
    double? blur,
    double? spread,
    HexColor? color,
    PaintBlendMode? blendMode,
  });

  @override
  bool operator ==(Object other) => super == other && other is ShapeShadow && other.spread == spread;

  @override
  int get hashCode => Object.hash(super.hashCode, spread);

  @override
  Map<String, Object?> get _arguments => <String, Object?>{...super._arguments, if (spread != 0) 'spread': spread};
}

/// Cast outside the shape, behind it.
final class DropShadow extends ShapeShadow {
  /// Creates a drop shadow.
  const DropShadow({super.x, super.y, super.blur, super.spread, super.color, super.blendMode, this.showBehind = false});

  /// Drawn behind the shape's see-through parts too, instead of only outside it.
  final bool showBehind;

  @override
  DropShadow copyWith({
    double? x,
    double? y,
    double? blur,
    double? spread,
    HexColor? color,
    PaintBlendMode? blendMode,
    bool? showBehind,
  }) => DropShadow(
    x: x ?? this.x,
    y: y ?? this.y,
    blur: blur ?? this.blur,
    spread: spread ?? this.spread,
    color: color ?? this.color,
    blendMode: blendMode ?? this.blendMode,
    showBehind: showBehind ?? this.showBehind,
  );

  @override
  bool operator ==(Object other) => super == other && other is DropShadow && other.showBehind == showBehind;

  @override
  int get hashCode => Object.hash(super.hashCode, showBehind);

  @override
  String toString() =>
      dartConstructor('DropShadow', named: <String, Object?>{..._arguments, if (showBehind) 'showBehind': showBehind});
}

/// Cast inside the shape, over its fill; the stroke paints over it.
final class InnerShadow extends ShapeShadow {
  /// Creates an inner shadow.
  const InnerShadow({super.x, super.y, super.blur, super.spread, super.color, super.blendMode});

  @override
  InnerShadow copyWith({
    double? x,
    double? y,
    double? blur,
    double? spread,
    HexColor? color,
    PaintBlendMode? blendMode,
  }) => InnerShadow(
    x: x ?? this.x,
    y: y ?? this.y,
    blur: blur ?? this.blur,
    spread: spread ?? this.spread,
    color: color ?? this.color,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  String toString() => dartConstructor('InnerShadow', named: _arguments);
}

/// An effect of a text: a [TextDropShadow], a [TextInnerShadow], a [LayerBlur], a [BackgroundBlur],
/// a [NoiseEffect] or a [Glass].
sealed class TextEffect implements Effect {
  /// A [TextDropShadow] of [color], cast behind the letters and their stroke.
  const factory dropShadow({
    double x,
    double y,
    double blur,
    HexColor color,
    PaintBlendMode blendMode,
    bool showBehind,
  }) = TextDropShadow;

  /// A [TextInnerShadow] of [color], cast inside the letters.
  const factory innerShadow({double x, double y, double blur, HexColor color, PaintBlendMode blendMode}) =
      TextInnerShadow;

  /// A [LayerBlur] of the whole text by [blur].
  const factory layerBlur(Blur blur) = LayerBlur;

  /// A [BackgroundBlur] of what's drawn below the text, by [blur], under its letters.
  const factory backgroundBlur(Blur blur) = BackgroundBlur;

  /// A textured displacement of the layer's rendered content.
  const factory texture({NoiseSize size, double radius, bool clipToShape, int? seed}) = DesignTexture;

  /// A noise with Mono, Duo or Multi settings.
  const factory noise(Noise noise) = NoiseEffect;

  /// A [Glass] that refracts and lights the backdrop through the letters, beneath their fills.
  const factory glass({
    GlassLight light,
    double refraction,
    double depth,
    double dispersion,
    double frost,
    double splay,
  }) = Glass;
}

/// A shadow cast by text: a [TextDropShadow] or a [TextInnerShadow]. Text has no spread.
sealed class TextShadow extends ShadowEffect implements TextEffect {
  const TextShadow({super.x, super.y, super.blur, super.color, super.blendMode});
}

/// Cast outside the letters and their stroke, behind them.
final class TextDropShadow extends TextShadow {
  /// Creates a drop shadow of text.
  const TextDropShadow({super.x, super.y, super.blur, super.color, super.blendMode, this.showBehind = false});

  /// Shows through the letters where they're see-through, instead of being cut out behind them.
  final bool showBehind;

  @override
  TextDropShadow copyWith({
    double? x,
    double? y,
    double? blur,
    HexColor? color,
    PaintBlendMode? blendMode,
    bool? showBehind,
  }) => TextDropShadow(
    x: x ?? this.x,
    y: y ?? this.y,
    blur: blur ?? this.blur,
    color: color ?? this.color,
    blendMode: blendMode ?? this.blendMode,
    showBehind: showBehind ?? this.showBehind,
  );

  @override
  bool operator ==(Object other) => super == other && other is TextDropShadow && other.showBehind == showBehind;

  @override
  int get hashCode => Object.hash(super.hashCode, showBehind);

  @override
  String toString() => dartConstructor(
    'TextDropShadow',
    named: <String, Object?>{..._arguments, if (showBehind) 'showBehind': showBehind},
  );
}

/// Cast inside the letters, over their fill; the stroke paints over it.
final class TextInnerShadow extends TextShadow {
  /// Creates an inner shadow of text.
  const TextInnerShadow({super.x, super.y, super.blur, super.color, super.blendMode});

  @override
  TextInnerShadow copyWith({double? x, double? y, double? blur, HexColor? color, PaintBlendMode? blendMode}) =>
      TextInnerShadow(
        x: x ?? this.x,
        y: y ?? this.y,
        blur: blur ?? this.blur,
        color: color ?? this.color,
        blendMode: blendMode ?? this.blendMode,
      );

  @override
  String toString() => dartConstructor('TextInnerShadow', named: _arguments);
}

/// How far a blur blurs: a [UniformBlur], alike everywhere, or a [ProgressiveBlur], changing from one handle to the
/// other. A [LayerBlur] and a [BackgroundBlur] take one.
@immutable
sealed class Blur {
  const Blur();

  /// A [UniformBlur] of [blur], alike everywhere: the panel's Type › Uniform.
  const factory Blur.uniform(double blur) = UniformBlur;

  /// A [ProgressiveBlur] from [start] at [startHandle] to [end] at [endHandle]: the panel's Type › Progressive.
  const factory Blur.progressive({
    double start,
    required double end,
    GradientHandle startHandle,
    GradientHandle endHandle,
  }) = ProgressiveBlur;
}

/// The extent of a blur for painting and clipping.
extension BlurRendering on Blur {
  /// The strongest blur anywhere.
  double get maxBlur => switch (this) {
    UniformBlur(:final double blur) => blur,
    ProgressiveBlur(:final double start, :final double end) => math.max(start, end),
  };
}

/// A blur alike everywhere.
final class UniformBlur extends Blur {
  /// Creates a blur of [blur].
  const UniformBlur(this.blur) : assert(blur >= 0, 'blur must be >= 0');

  /// How far the blur reaches past the layer.
  final double blur;

  /// This blur with the given amount.
  UniformBlur copyWith({double? blur}) => UniformBlur(blur ?? this.blur);

  @override
  bool operator ==(Object other) => identical(this, other) || other is UniformBlur && other.blur == blur;

  @override
  int get hashCode => Object.hash(UniformBlur, blur);

  @override
  String toString() => dartConstructor('UniformBlur', positional: <Object?>[blur]);
}

/// A blur that changes along a line, as a linear gradient's color does: [start] at [startHandle], [end] at
/// [endHandle], in proportion between them, and past either handle that handle's.
final class ProgressiveBlur extends Blur {
  /// Creates a blur from [start] at [startHandle] to [end] at [endHandle]; top-center to bottom-center by default.
  const ProgressiveBlur({
    this.start = 0,
    required this.end,
    this.startHandle = defaultStartHandle,
    this.endHandle = defaultEndHandle,
  }) : assert(start >= 0 && end >= 0, 'blur must be >= 0');

  /// Where the blur starts unless told: the top edge's middle.
  static const GradientHandle defaultStartHandle = GradientHandle(0.5, 0);

  /// Where the blur ends unless told: the bottom edge's middle.
  static const GradientHandle defaultEndHandle = GradientHandle(0.5, 1);

  /// The blur at [startHandle] and before it, measured as [UniformBlur.blur] is.
  final double start;

  /// The blur at [endHandle] and past it.
  final double end;

  /// Where the blur is [start], as a fraction of the box.
  final GradientHandle startHandle;

  /// Where the blur is [end], as a fraction of the box.
  final GradientHandle endHandle;

  /// This blur with the given fields changed.
  ProgressiveBlur copyWith({double? start, double? end, GradientHandle? startHandle, GradientHandle? endHandle}) =>
      ProgressiveBlur(
        start: start ?? this.start,
        end: end ?? this.end,
        startHandle: startHandle ?? this.startHandle,
        endHandle: endHandle ?? this.endHandle,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProgressiveBlur &&
          other.start == start &&
          other.end == end &&
          other.startHandle == startHandle &&
          other.endHandle == endHandle;

  @override
  int get hashCode => Object.hash(start, end, startHandle, endHandle);

  @override
  String toString() => dartConstructor(
    'ProgressiveBlur',
    named: <String, Object?>{
      if (start != 0) 'start': start,
      'end': end,
      if (startHandle != defaultStartHandle) 'startHandle': startHandle,
      if (endHandle != defaultEndHandle) 'endHandle': endHandle,
    },
  );
}

/// The whole layer blurred, its fill, stroke and shadows together, by [blur].
final class LayerBlur extends Effect implements ShapeEffect, TextEffect {
  /// Creates a layer blur by [blur], alike everywhere or changing along a line.
  const LayerBlur(this.blur);

  /// How far it blurs.
  final Blur blur;

  /// This effect with the given blur.
  LayerBlur copyWith({Blur? blur}) => LayerBlur(blur ?? this.blur);

  @override
  bool operator ==(Object other) => identical(this, other) || other is LayerBlur && other.blur == blur;

  @override
  int get hashCode => Object.hash(LayerBlur, blur);

  @override
  String toString() => 'LayerBlur($blur)';
}

/// What's drawn below a shape or a text, blurred within its outline (a text's letters), under its fill: shown only
/// while one of its fills shows (a color or gradient with any opacity), and faded with the layer. Only what lies
/// within the layer's box is blurred there, each point an average of its neighbours inside that box. On a frame
/// without a fill that shows, it lies under its layers' fills instead.
final class BackgroundBlur extends Effect implements ShapeEffect, TextEffect {
  /// Creates a background blur by [blur], alike everywhere or changing along a line.
  const BackgroundBlur(this.blur);

  /// How far it blurs, measured as a layer blur is.
  final Blur blur;

  /// This effect with the given blur.
  BackgroundBlur copyWith({Blur? blur}) => BackgroundBlur(blur ?? this.blur);

  @override
  bool operator ==(Object other) => identical(this, other) || other is BackgroundBlur && other.blur == blur;

  @override
  int get hashCode => Object.hash(BackgroundBlur, blur);

  @override
  String toString() => 'BackgroundBlur($blur)';
}

/// A layer's noise effect, configured by its Mono, Duo or Multi settings.
final class NoiseEffect extends Effect implements ShapeEffect, TextEffect {
  /// Creates a noise effect with [noise]'s settings.
  const NoiseEffect(this.noise);

  /// The Mono, Duo or Multi settings.
  final Noise noise;

  /// This effect with different noise settings.
  NoiseEffect copyWith({Noise? noise}) => NoiseEffect(noise ?? this.noise);

  @override
  bool operator ==(Object other) => identical(this, other) || other is NoiseEffect && other.noise == noise;

  @override
  int get hashCode => Object.hash(NoiseEffect, noise);

  @override
  String toString() => 'NoiseEffect($noise)';
}

/// The coloring of a noise's grains.
enum NoiseType {
  /// One color on the grains.
  mono,

  /// A color on each side of the field.
  duo,

  /// Grains whose colors vary within them.
  multi,
}

/// Fields that [Noise.copyWith] can clear.
enum NoiseField {
  /// The grain pattern's seed.
  seed,
}

/// Grains over a layer's fills and stroke, faded by the paints' alpha.
@immutable
sealed class Noise {
  const Noise._({this.size = const NoiseSize(0.5, 0.5), this.density = 100, this.seed, this.blendMode = .normal})
    : assert(density >= 0 && density <= maxDensity, 'density must be within 0 and $maxDensity');

  /// Creates grains of one [color].
  const factory Noise.mono({NoiseSize size, double density, HexColor color, int? seed, PaintBlendMode blendMode}) =
      MonoNoise;

  /// Creates grains of [secondaryColor], with [color] on the opposite side of the field.
  const factory Noise.duo({
    NoiseSize size,
    double density,
    required HexColor color,
    required HexColor secondaryColor,
    int? seed,
    PaintBlendMode blendMode,
  }) = DuoNoise;

  /// Creates multicolored grains at [opacity] percent.
  const factory Noise.multi({
    NoiseSize size,
    double density,
    required double opacity,
    int? seed,
    PaintBlendMode blendMode,
  }) = MultiNoise;

  /// The most the Density field takes, a percent.
  static const double maxDensity = 100;

  /// The coloring of its grains.
  NoiseType get type;

  /// The grains' size across and down, in the layer's units.
  final NoiseSize size;

  /// The density, a percent from 0 to 100.
  final double density;

  /// Any 32-bit seed for the grain pattern. Null uses the seed-zero pattern.
  final int? seed;

  /// How the grains mix with the layer below them.
  final PaintBlendMode blendMode;

  /// This noise with its shared settings changed. Include [NoiseField.seed] in [clear] to use the seed-zero pattern.
  Noise copyWith({
    NoiseSize? size,
    double? density,
    int? seed,
    PaintBlendMode? blendMode,
    Set<NoiseField> clear = const {},
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is Noise &&
          other.size == size &&
          other.density == density &&
          other.seed == seed &&
          other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(runtimeType, size, density, seed, blendMode);

  Map<String, Object?> get _arguments {
    const Noise defaults = MonoNoise();
    return <String, Object?>{
      if (size != defaults.size) 'size': size,
      if (density != defaults.density) 'density': density,
      'seed': seed,
      if (blendMode != defaults.blendMode) 'blendMode': blendMode,
    };
  }
}

/// Mono coloring of a noise's grains.
final class MonoNoise extends Noise {
  /// Creates a mono noise.
  const MonoNoise({super.size, super.density, super.seed, this.color = _defaultEffectColor, super.blendMode})
    : super._();

  @override
  NoiseType get type => .mono;

  /// The color on the grains, black at 25% opacity by default.
  final HexColor color;

  @override
  MonoNoise copyWith({
    NoiseSize? size,
    double? density,
    int? seed,
    HexColor? color,
    PaintBlendMode? blendMode,
    Set<NoiseField> clear = const {},
  }) => MonoNoise(
    size: size ?? this.size,
    density: density ?? this.density,
    seed: clear.contains(NoiseField.seed) ? null : seed ?? this.seed,
    color: color ?? this.color,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) => super == other && other is MonoNoise && other.color == color;

  @override
  int get hashCode => Object.hash(super.hashCode, color);

  @override
  String toString() => dartConstructor(
    'Noise.mono',
    named: <String, Object?>{..._arguments, if (color != _defaultEffectColor) 'color': color},
  );
}

/// Duo coloring of a noise's grains.
final class DuoNoise extends Noise {
  /// Creates a duo noise.
  const DuoNoise({
    super.size,
    super.density,
    super.seed,
    required this.color,
    required this.secondaryColor,
    super.blendMode,
  }) : super._();

  @override
  NoiseType get type => .duo;

  /// The color on the opposite side of the field.
  final HexColor color;

  /// The color on the grains.
  final HexColor secondaryColor;

  @override
  DuoNoise copyWith({
    NoiseSize? size,
    double? density,
    int? seed,
    HexColor? color,
    HexColor? secondaryColor,
    PaintBlendMode? blendMode,
    Set<NoiseField> clear = const {},
  }) => DuoNoise(
    size: size ?? this.size,
    density: density ?? this.density,
    seed: clear.contains(NoiseField.seed) ? null : seed ?? this.seed,
    color: color ?? this.color,
    secondaryColor: secondaryColor ?? this.secondaryColor,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) =>
      super == other && other is DuoNoise && other.color == color && other.secondaryColor == secondaryColor;

  @override
  int get hashCode => Object.hash(super.hashCode, color, secondaryColor);

  @override
  String toString() => dartConstructor(
    'Noise.duo',
    named: <String, Object?>{..._arguments, 'color': color, 'secondaryColor': secondaryColor},
  );
}

/// Multi coloring of a noise's grains.
final class MultiNoise extends Noise {
  /// Creates a multi noise.
  const MultiNoise({super.size, super.density, super.seed, required this.opacity, super.blendMode})
    : assert(opacity >= 0 && opacity <= 100, 'opacity must be within 0 and 100'),
      super._();

  @override
  NoiseType get type => .multi;

  /// The grains' opacity, in percent from 0 to 100.
  final double opacity;

  @override
  MultiNoise copyWith({
    NoiseSize? size,
    double? density,
    int? seed,
    double? opacity,
    PaintBlendMode? blendMode,
    Set<NoiseField> clear = const {},
  }) => MultiNoise(
    size: size ?? this.size,
    density: density ?? this.density,
    seed: clear.contains(NoiseField.seed) ? null : seed ?? this.seed,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) => super == other && other is MultiNoise && other.opacity == opacity;

  @override
  int get hashCode => Object.hash(super.hashCode, opacity);

  @override
  String toString() => dartConstructor('Noise.multi', named: <String, Object?>{..._arguments, 'opacity': opacity});
}

/// How big a [Noise]'s grains are, across ([x]) and down ([y]).
@immutable
final class NoiseSize {
  /// Creates a size of [x] across and [y] down, each within 0 and [max].
  const NoiseSize(this.x, this.y)
    : assert(x >= 0 && x <= max && y >= 0 && y <= max, 'a noise size must be within 0 and $max');

  /// The most the panel's Noise size takes, across or down.
  static const double max = 100;

  /// Across.
  final double x;

  /// Down.
  final double y;

  /// This size with the given sides changed.
  NoiseSize copyWith({double? x, double? y}) => NoiseSize(x ?? this.x, y ?? this.y);

  @override
  bool operator ==(Object other) => other is NoiseSize && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => dartConstructor('NoiseSize', positional: <Object?>[x, y]);
}

/// What's drawn below a shape seen through glass: frosted by [frost], bent inwards across a bevel
/// [depth] wide along the edge by [refraction], its red and blue bent apart by [dispersion] and turned towards the
/// middle by [splay], lit along its rim and shaded across the bevel by [light]. The fills paint over it; it shows with
/// no fill too. Text retains the glass settings. Drawing glass on text is pending.
final class Glass extends Effect implements ShapeEffect, TextEffect {
  /// Creates a glass; the defaults are a glass as first added.
  const Glass({
    this.light = const GlassLight(),
    this.refraction = 80,
    this.depth = 20,
    this.dispersion = 50,
    this.frost = 4,
    this.splay = 0,
  }) : assert(refraction >= 0 && refraction <= maxRefraction, 'refraction must be within 0 and $maxRefraction'),
       assert(depth >= minDepth && depth <= maxDepth, 'depth must be within $minDepth and $maxDepth'),
       assert(dispersion >= 0 && dispersion <= maxDispersion, 'dispersion must be within 0 and $maxDispersion'),
       assert(frost >= 0 && frost <= maxFrost, 'frost must be within 0 and $maxFrost'),
       assert(splay >= 0 && splay <= maxSplay, 'splay must be within 0 and $maxSplay');

  /// The most the panel's Refraction takes.
  static const double maxRefraction = 100;

  /// The narrowest bevel the panel's Depth takes.
  static const double minDepth = 1;

  /// The widest bevel the panel's Depth takes.
  static const double maxDepth = 100;

  /// The most the panel's Dispersion takes.
  static const double maxDispersion = 100;

  /// The most the panel's Frost takes.
  static const double maxFrost = 100;

  /// The most the panel's Splay takes.
  static const double maxSplay = 100;

  /// Where the rim's light comes from and how bright it is.
  final GlassLight light;

  /// How far the bevel bends what's below, from 0, not at all, to 100, the bevel's [depth] at most.
  final double refraction;

  /// How wide the bevel is, in the shape's units; never more than half its shorter side.
  final double depth;

  /// How far apart red and blue are bent, from 0 to 100, at 100 a tenth further and nearer than green.
  final double dispersion;

  /// How much what's below is blurred, measured as [UniformBlur.blur] is.
  final double frost;

  /// How far the bends turn towards the shape's middle, from 0 to 100.
  final double splay;

  /// This glass with the given fields changed.
  Glass copyWith({
    GlassLight? light,
    double? refraction,
    double? depth,
    double? dispersion,
    double? frost,
    double? splay,
  }) => Glass(
    light: light ?? this.light,
    refraction: refraction ?? this.refraction,
    depth: depth ?? this.depth,
    dispersion: dispersion ?? this.dispersion,
    frost: frost ?? this.frost,
    splay: splay ?? this.splay,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Glass &&
          other.light == light &&
          other.refraction == refraction &&
          other.depth == depth &&
          other.dispersion == dispersion &&
          other.frost == frost &&
          other.splay == splay;

  @override
  int get hashCode => Object.hash(Glass, light, refraction, depth, dispersion, frost, splay);

  @override
  String toString() {
    const Glass defaults = Glass();
    return dartConstructor(
      'Glass',
      named: <String, Object?>{
        if (light != defaults.light) 'light': light,
        if (refraction != defaults.refraction) 'refraction': refraction,
        if (depth != defaults.depth) 'depth': depth,
        if (dispersion != defaults.dispersion) 'dispersion': dispersion,
        if (frost != defaults.frost) 'frost': frost,
        if (splay != defaults.splay) 'splay': splay,
      },
    );
  }
}

/// The light on a [Glass]: from [angle] degrees (0 from above, 90 from the right), [intensity] percent bright.
@immutable
final class GlassLight {
  /// Creates a light from [angle] at [intensity]; the defaults are a glass's as first added.
  const GlassLight({this.angle = -45, this.intensity = 80})
    : assert(intensity >= 0 && intensity <= maxIntensity, 'intensity must be within 0 and $maxIntensity');

  /// The most the panel's Intensity takes, a percent.
  static const double maxIntensity = 100;

  /// Where it comes from, in degrees clockwise from above.
  final double angle;

  /// How bright the rim and the shade across the bevel are, a percent from 0, unlit, to 100.
  final double intensity;

  /// This light with the given fields changed.
  GlassLight copyWith({double? angle, double? intensity}) =>
      GlassLight(angle: angle ?? this.angle, intensity: intensity ?? this.intensity);

  @override
  bool operator ==(Object other) => other is GlassLight && other.angle == angle && other.intensity == intensity;

  @override
  int get hashCode => Object.hash(angle, intensity);

  @override
  String toString() {
    const GlassLight defaults = GlassLight();
    return dartConstructor(
      'GlassLight',
      named: <String, Object?>{
        if (angle != defaults.angle) 'angle': angle,
        if (intensity != defaults.intensity) 'intensity': intensity,
      },
    );
  }
}
