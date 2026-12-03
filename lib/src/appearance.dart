/// @docImport 'design_blend.dart';
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;

import 'corner_radius.dart';
import 'dart_literal.dart';

/// The opacity and blend mode of a layer, with any corners it supports.
@immutable
sealed class Appearance {
  const Appearance({this.opacity = maxOpacity, this.blendMode = .passThrough})
    : assert(opacity >= 0 && opacity <= maxOpacity, 'opacity must be 0–100');

  /// The most [opacity] takes, and what it is unless given: fully opaque.
  static const double maxOpacity = 100;

  /// The layer's opacity, in percent from `0` to `100`: its fill, stroke and effects fade together by it.
  final double opacity;

  /// How the layer, its fill, stroke and effects as one, mixes with what's drawn below it.
  final LayerBlendMode blendMode;

  /// This appearance with the given fields changed.
  Appearance copyWith({double? opacity, LayerBlendMode? blendMode});
}

/// How a layer's colors mix with what is already drawn below it. A canvas can't draw [plusDarker] or [softLight]: a
/// layer alone draws them as [normal], and [DesignBlend] draws them over what's below.
enum LayerBlendMode {
  /// The default: no effect of its own; blend modes inside the layer, such as its fills', reach what's below it.
  passThrough(ui.BlendMode.srcOver),

  /// The layer is drawn over what's below as it is: blend modes inside it only mix with each other. Until something
  /// inside a layer has a blend mode of its own, it draws the same as [passThrough].
  normal(ui.BlendMode.srcOver),

  /// Keeps the darker of each channel.
  darken(ui.BlendMode.darken),

  /// Multiplies the colors below, so it can only darken: white keeps them, black makes them black.
  multiply(ui.BlendMode.multiply),

  /// Adds the colors and takes away white: a linear burn. Drawn by [DesignBlend].
  plusDarker(null),

  /// Darkens the colors below by the layer's, deepening their contrast.
  colorBurn(ui.BlendMode.colorBurn),

  /// Keeps the lighter of each channel.
  lighten(ui.BlendMode.lighten),

  /// Multiplies the inverses, so it can only lighten: black keeps them, white makes them white.
  screen(ui.BlendMode.screen),

  /// Adds the colors: a linear dodge.
  plusLighter(ui.BlendMode.plus),

  /// Brightens the colors below by the layer's.
  colorDodge(ui.BlendMode.colorDodge),

  /// Multiplies or screens, by the colors below.
  overlay(ui.BlendMode.overlay),

  /// Darkens or lightens the colors below a little, by the layer's: the W3C soft light formula with its two branches
  /// swapped, not the web's. Drawn by [DesignBlend].
  softLight(null),

  /// Multiplies or screens, by the layer's colors.
  hardLight(ui.BlendMode.hardLight),

  /// The difference of each channel.
  difference(ui.BlendMode.difference),

  /// As [difference], with less contrast.
  exclusion(ui.BlendMode.exclusion),

  /// The layer's hue with the saturation and luminosity below.
  hue(ui.BlendMode.hue),

  /// The layer's saturation with the hue and luminosity below.
  saturation(ui.BlendMode.saturation),

  /// The layer's hue and saturation with the luminosity below.
  color(ui.BlendMode.color),

  /// The layer's luminosity with the hue and saturation below.
  luminosity(ui.BlendMode.luminosity);

  const LayerBlendMode(this._canvasBlendMode);

  final ui.BlendMode? _canvasBlendMode;
}

/// How the canvas draws a layer's blend mode.
extension LayerBlendModeRendering on LayerBlendMode {
  /// The canvas mode, or null where the blend needs a shader.
  ui.BlendMode? get canvasBlendMode => _canvasBlendMode;
}

/// How a fill's, a stroke's or a shadow's paint mixes with what's drawn below it. As [LayerBlendMode]'s, without Pass
/// through: a paint has nothing inside it. A paint mixes with the layer's paints below it, and, while the layer passes
/// through, with what's below the layer too. A canvas can't draw [plusDarker] or [softLight]: a paint draws them as
/// [normal].
enum PaintBlendMode {
  /// Over what's below, as it is.
  normal(ui.BlendMode.srcOver),

  /// Keeps the darker of each channel.
  darken(ui.BlendMode.darken),

  /// Multiplies the colors below, so it can only darken.
  multiply(ui.BlendMode.multiply),

  /// Adds the colors and takes away white: a linear burn.
  plusDarker(null),

  /// Darkens the colors below by the paint's.
  colorBurn(ui.BlendMode.colorBurn),

  /// Keeps the lighter of each channel.
  lighten(ui.BlendMode.lighten),

  /// Multiplies the inverses, so it can only lighten.
  screen(ui.BlendMode.screen),

  /// Adds the colors: a linear dodge.
  plusLighter(ui.BlendMode.plus),

  /// Brightens the colors below by the paint's.
  colorDodge(ui.BlendMode.colorDodge),

  /// Multiplies or screens, by the colors below.
  overlay(ui.BlendMode.overlay),

  /// The W3C soft light formula with its two branches swapped, not the web's.
  softLight(null),

  /// Multiplies or screens, by the paint's colors.
  hardLight(ui.BlendMode.hardLight),

  /// The difference of each channel.
  difference(ui.BlendMode.difference),

  /// As [difference], with less contrast.
  exclusion(ui.BlendMode.exclusion),

  /// The paint's hue with the saturation and luminosity below.
  hue(ui.BlendMode.hue),

  /// The paint's saturation with the hue and luminosity below.
  saturation(ui.BlendMode.saturation),

  /// The paint's hue and saturation with the luminosity below.
  color(ui.BlendMode.color),

  /// The paint's luminosity with the hue and saturation below.
  luminosity(ui.BlendMode.luminosity);

  const PaintBlendMode(this._canvasBlendMode);

  final ui.BlendMode? _canvasBlendMode;
}

/// How a paint's blend mode is drawn directly or as a layer.
extension PaintBlendModeRendering on PaintBlendMode {
  /// The canvas mode, or null where the blend needs a shader.
  ui.BlendMode? get canvasBlendMode => _canvasBlendMode;

  /// The layer blend mode that mixes as this does.
  LayerBlendMode get layer => LayerBlendMode.values.byName(name);
}

/// How a shape looks: its opacity, its corners and how it mixes with what's below it.
final class ShapeAppearance extends Appearance {
  /// Creates an appearance; corners are sharp unless [cornerRadius] is given.
  const ShapeAppearance({super.opacity, this.cornerRadius = .zero, this.cornerSmoothing = 0, super.blendMode})
    : assert(cornerSmoothing >= 0 && cornerSmoothing <= maxCornerSmoothing, 'cornerSmoothing must be 0–100');

  /// The most [cornerSmoothing] takes.
  static const int maxCornerSmoothing = 100;

  /// The radius of each corner.
  final CornerRadius cornerRadius;

  /// How smooth the corners are, in whole percent from `0` to `100`; `0` gives plain circular corners.
  final int cornerSmoothing;

  @override
  ShapeAppearance copyWith({
    double? opacity,
    CornerRadius? cornerRadius,
    int? cornerSmoothing,
    LayerBlendMode? blendMode,
  }) => ShapeAppearance(
    opacity: opacity ?? this.opacity,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    cornerSmoothing: cornerSmoothing ?? this.cornerSmoothing,
    blendMode: blendMode ?? this.blendMode,
  );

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
  String toString() => dartConstructor(
    'ShapeAppearance',
    named: <String, Object?>{
      if (opacity != Appearance.maxOpacity) 'opacity': opacity,
      if (blendMode != .passThrough) 'blendMode': blendMode,
      if (cornerRadius != CornerRadius.zero) 'cornerRadius': cornerRadius,
      if (cornerSmoothing != 0) 'cornerSmoothing': cornerSmoothing,
    },
  );
}

/// The appearance of a shape with one radius shared by its corners.
final class VectorAppearance extends Appearance {
  /// Creates an appearance with optional rounded and smoothed corners.
  const VectorAppearance({super.opacity, this.cornerRadius = 0, this.cornerSmoothing = 0, super.blendMode})
    : assert(cornerRadius >= 0 && cornerRadius <= double.maxFinite, 'cornerRadius must be finite and nonnegative'),
      assert(
        cornerSmoothing >= 0 && cornerSmoothing <= ShapeAppearance.maxCornerSmoothing,
        'cornerSmoothing must be 0–100',
      );

  /// The shared corner radius in logical pixels.
  final double cornerRadius;

  /// The corner smoothing in whole percent.
  final int cornerSmoothing;

  @override
  VectorAppearance copyWith({double? opacity, double? cornerRadius, int? cornerSmoothing, LayerBlendMode? blendMode}) =>
      VectorAppearance(
        opacity: opacity ?? this.opacity,
        cornerRadius: cornerRadius ?? this.cornerRadius,
        cornerSmoothing: cornerSmoothing ?? this.cornerSmoothing,
        blendMode: blendMode ?? this.blendMode,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VectorAppearance &&
          other.opacity == opacity &&
          other.cornerRadius == cornerRadius &&
          other.cornerSmoothing == cornerSmoothing &&
          other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(opacity, cornerRadius, cornerSmoothing, blendMode);

  @override
  String toString() => dartConstructor(
    'VectorAppearance',
    named: <String, Object?>{
      if (opacity != Appearance.maxOpacity) 'opacity': opacity,
      if (blendMode != .passThrough) 'blendMode': blendMode,
      if (cornerRadius != 0) 'cornerRadius': cornerRadius,
      if (cornerSmoothing != 0) 'cornerSmoothing': cornerSmoothing,
    },
  );
}

/// How a text looks as a whole: its opacity and how it mixes with what's below it.
final class TextAppearance extends Appearance {
  /// Creates an appearance of [opacity] percent.
  const TextAppearance({super.opacity, super.blendMode});

  @override
  TextAppearance copyWith({double? opacity, LayerBlendMode? blendMode}) =>
      TextAppearance(opacity: opacity ?? this.opacity, blendMode: blendMode ?? this.blendMode);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is TextAppearance && other.opacity == opacity && other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(opacity, blendMode);

  @override
  String toString() => dartConstructor(
    'TextAppearance',
    named: <String, Object?>{
      if (opacity != Appearance.maxOpacity) 'opacity': opacity,
      if (blendMode != .passThrough) 'blendMode': blendMode,
    },
  );
}

/// How a group looks as a whole: its opacity and how it mixes with what's below it.
final class GroupAppearance extends Appearance {
  /// Creates an appearance of [opacity] percent.
  const GroupAppearance({super.opacity, super.blendMode});

  @override
  GroupAppearance copyWith({double? opacity, LayerBlendMode? blendMode}) =>
      GroupAppearance(opacity: opacity ?? this.opacity, blendMode: blendMode ?? this.blendMode);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is GroupAppearance && other.opacity == opacity && other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(opacity, blendMode);

  @override
  String toString() => dartConstructor(
    'GroupAppearance',
    named: <String, Object?>{
      if (opacity != Appearance.maxOpacity) 'opacity': opacity,
      if (blendMode != .passThrough) 'blendMode': blendMode,
    },
  );
}
