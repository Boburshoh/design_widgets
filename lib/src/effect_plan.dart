import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'appearance.dart';
import 'effect.dart';
import 'effect_reach.dart';
import 'hex_color.dart';

/// Which kind of layer draws a list of effects, and so which of them it draws. Every kind draws drop and inner
/// shadows and layer blurs.
final class EffectLayer {
  /// The kind of layer [widget] draws, called [noun] in a sentence, drawing a background blur, a noise and a glass as
  /// it says.
  const EffectLayer(
    this.widget,
    this.noun, {
    this.backgroundBlur = false,
    this.noise = false,
    this.glass = false,
    this.texture = false,
  });

  /// A rectangle draws every effect.
  static const EffectLayer rectangle = EffectLayer(
    'DesignRectangle',
    'rectangle',
    backgroundBlur: true,
    noise: true,
    glass: true,
    texture: true,
  );

  /// A text draws effects over its letters.
  static const EffectLayer text = EffectLayer(
    'DesignText',
    'text',
    backgroundBlur: true,
    noise: true,
    glass: true,
    texture: true,
  );

  /// A frame draws no noise yet.
  static const EffectLayer frame = EffectLayer(
    'DesignFrame',
    'frame',
    backgroundBlur: true,
    glass: true,
    texture: true,
  );

  /// A group draws its shadows and layer blurs alone.
  static const EffectLayer group = EffectLayer('DesignGroup', 'group');

  /// The widget that draws this kind of layer.
  final String widget;

  /// What the layer is called in a sentence.
  final String noun;

  /// Whether it draws a [BackgroundBlur].
  final bool backgroundBlur;

  /// Whether it draws a [Noise].
  final bool noise;

  /// Whether it draws a [Glass].
  final bool glass;

  /// Whether it draws a [DesignTexture].
  final bool texture;
}

/// A drop or inner shadow as a layer draws it: a text's has no spread.
@immutable
final class CastShadow {
  /// The shadow [effect], grown by [spread], shown behind the layer's see-through parts when [showBehind].
  CastShadow.of(ShadowEffect effect, {this.spread = 0, this.showBehind = false})
    : offset = ui.Offset(effect.x, effect.y),
      blur = effect.blur,
      color = effect.color,
      blendMode = effect.blendMode;

  /// How far it's moved from the layer.
  final ui.Offset offset;

  /// The Gaussian's full width at half its peak.
  final double blur;

  /// How far it grows past the layer's outline; below zero, it shrinks.
  final double spread;

  /// Its color.
  final HexColor color;

  /// How it mixes with what's drawn below it.
  final PaintBlendMode blendMode;

  /// Whether a drop shadow shows behind the layer's see-through parts too.
  final bool showBehind;

  /// Its Gaussian's sigma: a blur is the full width at half the peak, which is 2.3548σ.
  double get sigma => blur / 2.3548;

  /// [blendMode] as the canvas draws it.
  ui.BlendMode get canvasBlendMode => blendMode.canvasBlendMode ?? .srcOver;

  /// How far past the silhouette it can paint, grown by its [spread] unless [spread] is false.
  double reach({bool spread = true}) => shadowReach(offset.dx, offset.dy, blur, spread ? this.spread : 0);

  @override
  bool operator ==(Object other) =>
      other is CastShadow &&
      other.offset == offset &&
      other.blur == blur &&
      other.spread == spread &&
      other.color == color &&
      other.blendMode == blendMode &&
      other.showBehind == showBehind;

  @override
  int get hashCode => Object.hash(offset, blur, spread, color, blendMode, showBehind);
}

/// An image filter applied around everything painted below it.
@immutable
sealed class EffectFilter {
  /// Creates an ordered image filter.
  const EffectFilter();
}

/// A blur applied to the content below it.
final class BlurFilter extends EffectFilter {
  /// Wraps [blur].
  const BlurFilter(this.blur);

  /// The blur's amounts and handles.
  final Blur blur;

  @override
  bool operator ==(Object other) => identical(this, other) || other is BlurFilter && other.blur == blur;

  @override
  int get hashCode => Object.hash(BlurFilter, blur);
}

/// A displacement applied to the content below it.
final class TextureFilter extends EffectFilter {
  /// Wraps [texture].
  const TextureFilter(this.texture);

  /// The displacement's settings.
  final DesignTexture texture;

  @override
  bool operator ==(Object other) => identical(this, other) || other is TextureFilter && other.texture == texture;

  @override
  int get hashCode => Object.hash(TextureFilter, texture);
}

/// What a layer draws of its [effects], sorted by what draws each: its drop and inner shadows, its image filters, its
/// background blur, its noises and its glass; the effects its kind of layer doesn't draw yet are left out.
@immutable
final class EffectPlan<E extends Effect> {
  /// The plan of [effects], topmost first, as a [layer] draws them.
  ///
  /// In debug mode, each kind of effect a kind of layer doesn't draw yet is reported once, by [debugPrint].
  factory EffectPlan(List<E> effects, {required EffectLayer layer}) {
    final List<CastShadow> drops = <CastShadow>[];
    final List<CastShadow> inners = <CastShadow>[];
    final List<E> shadows = <E>[];
    final List<Noise> noises = <Noise>[];
    final List<EffectFilter> filters = <EffectFilter>[];
    final List<E> undrawn = <E>[];
    BackgroundBlur? backgroundBlur;
    Glass? glass;
    for (final E effect in effects) {
      switch (effect) {
        case DropShadow(:final double spread, :final bool showBehind):
          drops.add(CastShadow.of(effect, spread: spread, showBehind: showBehind));
          shadows.add(effect);
        case TextDropShadow(:final bool showBehind):
          drops.add(CastShadow.of(effect, showBehind: showBehind));
          shadows.add(effect);
        case InnerShadow(:final double spread):
          inners.add(CastShadow.of(effect, spread: spread));
          shadows.add(effect);
        case TextInnerShadow():
          inners.add(CastShadow.of(effect));
          shadows.add(effect);
        case LayerBlur(:final Blur blur):
          filters.add(BlurFilter(blur));
        case DesignTexture() when layer.texture:
          filters.add(TextureFilter(effect));
        case BackgroundBlur() when layer.backgroundBlur:
          backgroundBlur ??= effect;
        case NoiseEffect(:final Noise noise) when layer.noise:
          noises.add(noise);
        case Glass() when layer.glass:
          glass ??= effect;
        case BackgroundBlur() || NoiseEffect() || Glass() || DesignTexture():
          undrawn.add(effect);
      }
    }
    if (kDebugMode) _report(undrawn, layer);
    return EffectPlan._(
      layer: layer,
      effects: effects,
      dropShadows: drops.reversed.toList(growable: false),
      innerShadows: inners.reversed.toList(growable: false),
      shadowEffects: shadows,
      filters: filters,
      backgroundBlur: backgroundBlur,
      noises: noises.reversed.toList(growable: false),
      glass: glass,
    );
  }

  const EffectPlan._({
    required this.layer,
    required this.effects,
    required this.dropShadows,
    required this.innerShadows,
    required this.shadowEffects,
    required this.filters,
    required this.backgroundBlur,
    required this.noises,
    required this.glass,
  });

  /// The kind of layer that draws them.
  final EffectLayer layer;

  /// The effects, topmost first.
  final List<E> effects;

  /// The drop shadows, the bottommost first, as they paint.
  final List<CastShadow> dropShadows;

  /// The inner shadows, the bottommost first, as they paint.
  final List<CastShadow> innerShadows;

  /// The drop and inner shadows among [effects], topmost first: for a layer whose shadows another draws.
  final List<E> shadowEffects;

  /// Layer blurs and textures, topmost first, each filtering the content below it.
  final List<EffectFilter> filters;

  /// The topmost background blur, if the layer draws one.
  final BackgroundBlur? backgroundBlur;

  /// The noises, the bottommost first, as they paint.
  final List<Noise> noises;

  /// The topmost glass, if the layer draws one.
  final Glass? glass;

  /// Whether it casts any shadow.
  bool get casts => dropShadows.isNotEmpty || innerShadows.isNotEmpty;

  /// Whether a noise or a texture samples the screen's pixel grid.
  bool get samplesScreenPixels => noises.isNotEmpty || filters.any((EffectFilter filter) => filter is TextureFilter);

  /// Whether a shadow or a noise mixes with what's below by a blend mode of its own.
  bool get blends =>
      dropShadows.any((CastShadow s) => s.blendMode != .normal) ||
      innerShadows.any((CastShadow s) => s.blendMode != .normal) ||
      noises.any((Noise n) => n.blendMode != .normal);

  /// Whether every effect, if any, is a layer blur.
  bool get blursAlone => filters.whereType<BlurFilter>().length == effects.length;

  /// How far past the silhouette the effects can paint together, as [effectsReach] measures; without the shadows
  /// when [shadows] is false, as far as the layer blurs blur.
  double reach({bool spread = true, bool shadows = true}) {
    if (shadows) return effectsReach(effects, spread: spread);
    double blurred = 0;
    for (final BlurFilter filter in filters.whereType<BlurFilter>()) {
      blurred += layerBlurReach(filter.blur);
    }
    for (final TextureFilter filter in filters.whereType<TextureFilter>()) {
      if (!filter.texture.clipToShape) blurred += filter.texture.radius;
    }
    return blurred;
  }

  /// Reports each of [undrawn] whose kind [layer] hasn't reported yet.
  static void _report(List<Effect> undrawn, EffectLayer layer) {
    for (final Effect effect in undrawn) {
      effectReports.report(layer, '${effect.runtimeType}');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is EffectPlan<E> && other.layer == layer && listEquals(other.effects, effects);

  @override
  int get hashCode => Object.hash(layer, Object.hashAll(effects));
}

/// Reports effects that the current layer or outline does not draw.
final EffectReports effectReports = EffectReports();

/// Keeps one report per unsupported effect and kind of layer.
final class EffectReports {
  final Set<String> _reported = <String>{};

  /// Reports [what] is undrawn by [layer] once in debug mode.
  void report(EffectLayer layer, String what, {String? fallback}) {
    if (!kDebugMode) return;
    final String notice = fallback == null
        ? '${layer.widget} doesn\'t draw $what yet: design_widgets draws the ${layer.noun} without it.'
        : '${layer.widget}: $what is $fallback.';
    if (_reported.add(notice)) debugPrint(notice);
  }

  /// Reports [notice] once, in every build mode: for what a debug build stops at an assertion and a release build
  /// draws its way round.
  void reportOnce(String notice) {
    if (_reported.add(notice)) debugPrint(notice);
  }

  /// Forgets the notices so they can be issued again.
  @visibleForTesting
  void forget() => _reported.clear();
}
