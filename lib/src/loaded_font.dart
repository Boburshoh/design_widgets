import 'dart:typed_data';
import 'dart:ui' show FontStyle;

import 'package:flutter/painting.dart' show FontWeight;

import 'font_file.dart';
import 'font_ligatures.dart';
import 'font_outlines.dart';
import 'font_read_status.dart';
import 'font_shaping.dart';
import 'open_type_tables.dart';
import 'variable_font_axes.dart';

/// A loaded face's measures and how Flutter picks it.
final class LoadedFont {
  LoadedFont._(
    this._file,
    this._face,
    this._bytes,
    this._ligatures,
    this.flutterFamily,
    this._weight,
    this._style,
    this._asset,
    this.styleName,
    this._status, {
    this._variations = VariableFontAxes.none,
    this._base,
  });

  /// The font of its file's own style, which keeps the file's variants; null for that font itself.
  final LoadedFont? _base;
  final FontReadStatus _status;

  final FontFile _file;
  final FontFace _face;

  /// The style it's found by: the file's own, or one of a variable font's named instances.
  final String styleName;

  final VariableFontAxes _variations;

  /// Its file's variants, by the font each is varied from and its place on the axes, the most recently asked for last;
  /// kept by the font of the file's own style.
  final Map<(LoadedFont, VariableFontAxes), LoadedFont> _varied = <(LoadedFont, VariableFontAxes), LoadedFont>{};

  /// A variable font's other named styles, each the same file at its place on the axes.
  List<LoadedFont> _instances() => <LoadedFont>[
    for (final FontInstance instance in _file.instances)
      if (instance.style != _file.style)
        LoadedFont._(
          _file,
          _face,
          _bytes,
          _ligatures,
          flutterFamily,
          _weight,
          _style,
          _asset,
          instance.style,
          _status,
          variations: instance.coordinates,
          base: this,
        ),
  ];

  final Uint8List _bytes;
  late final FontOutlines? _outlines = readFontOutlines(_face, _variations, _status);
  late final FontShaper? _shaper = switch (outlines) {
    final FontOutlines o => readFontShaper(_face, o, _variations, _status),
    null => null,
  };

  final FontLigatures _ligatures;

  /// The family Flutter knows the file by.
  final String flutterFamily;

  final FontWeight _weight;
  final FontStyle _style;
  final String? _asset;

  /// Whether Flutter can pick its face by the weight and style assigned to it.
  bool get isPickable => _alike == null;

  List<LoadedFont>? _alike;
}

/// Reads a loaded font's file, outlines and shaping.
extension LoadedFontReading on LoadedFont {
  /// What the file says about itself; a variable font's named styles share their file.
  FontFile get file => _file;

  /// The table directory shared by all variants of this face.
  FontFace get face => _face;

  /// Where on a variable font's axes it's drawn; none for the file's default style.
  VariableFontAxes get variations => _variations;

  /// The whole font file it's drawn from; a variable font's named styles share it.
  Uint8List get bytes => _bytes;

  /// Its glyph outlines, or null when they cannot be read.
  FontOutlines? get outlines => _status.problem == null ? _outlines : null;

  /// Its glyph substitutions, or null when its font data cannot be read.
  FontShaper? get shaper => _status.problem == null ? _shaper : null;

  /// The letters it joins into one glyph.
  FontLigatures get ligatures => _ligatures;

  /// The most places on its axes a font file keeps at once, most recently used first.
  static const int keptVariants = 32;

  /// The same font moved to [settings] on its axes, each within the axis's range. Axes it lacks are left out.
  LoadedFont varied(VariableFontAxes settings) {
    final Map<FontAxisTag, double> at = variations.values;
    for (final FontAxis axis in file.axes) {
      if (settings[axis.tag] case final double value) at[axis.tag] = value.clamp(axis.min, axis.max);
    }
    final VariableFontAxes moved = VariableFontAxes.of(at);
    if (moved == variations) return this;
    final Map<(LoadedFont, VariableFontAxes), LoadedFont> kept = (_base ?? this)._varied;
    final (LoadedFont, VariableFontAxes) key = (this, moved);
    // Kept as the most recently asked for, so the longest unasked goes first.
    final LoadedFont font =
        kept.remove(key) ??
        LoadedFont._(
          file,
          _face,
          bytes,
          ligatures,
          flutterFamily,
          _weight,
          _style,
          _asset,
          styleName,
          _status,
          variations: moved,
          base: _base ?? this,
        );
    kept[key] = font;
    if (kept.length > keptVariants) kept.remove(kept.keys.first);
    return font;
  }
}

/// The registration state and instances a font loader manages.
extension LoadedFontRegistration on LoadedFont {
  /// Registers a face with its original bytes and its Flutter family's attributes.
  static LoadedFont create(
    FontFile file,
    FontFace face,
    Uint8List bytes,
    FontLigatures ligatures,
    String flutterFamily,
    FontWeight weight,
    FontStyle style,
    String? asset,
    FontReadStatus status,
  ) => LoadedFont._(file, face, bytes, ligatures, flutterFamily, weight, style, asset, file.style, status);

  /// Its file's other named instances.
  List<LoadedFont> registeredInstances() => _instances();

  /// The faces Flutter cannot distinguish from this one in the same family.
  List<LoadedFont>? get alike => _alike;

  set alike(List<LoadedFont>? fonts) => _alike = fonts;

  /// The first problem reading its tables, if any.
  String? get readProblem => _status.problem;
}

/// The same font [by] heavier on its weight axis, up to the axis's end.
LoadedFont heavierFont(LoadedFont font, double by) {
  final FontAxis? axis = font.file.axes.where((FontAxis a) => a.tag == FontAxisTag.weight).firstOrNull;
  if (axis == null) return font;
  return font.varied(VariableFontAxes(weight: (font.variations.weight ?? axis.defaultValue) + by));
}

/// The weight Flutter selects when drawing this face.
FontWeight flutterFontWeight(LoadedFont font) => font._weight;

/// The style Flutter selects when drawing this face.
FontStyle flutterFontStyle(LoadedFont font) => font._style;

/// The asset from which the face was loaded.
String? flutterFontAsset(LoadedFont font) => font._asset;
