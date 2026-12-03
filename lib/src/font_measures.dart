import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show FontStyle, FontWeight;

import 'font_name.dart';
import 'loaded_font.dart';
import 'variable_font_axes.dart';

/// The ascent of an unavailable font relative to its font size.
const double _missingFontAscent = 0.8;

/// The descent of an unavailable font relative to its font size.
const double _missingFontDescent = 0.2;

/// The capital height of an unavailable font relative to its font size.
const double _missingFontCapHeight = 0.7;

/// The unrounded automatic line height of an unavailable font relative to its font size.
const double _missingFontLineHeight = 1.2;

/// A font's vertical measures at a size, in logical pixels, and how Flutter picks it.
final class FontMeasures {
  /// [font]'s measures at [fontSize]; Auto is its own line height, rounded to whole pixels.
  factory FontMeasures.of(LoadedFont font, double fontSize) {
    final double em = fontSize / font.file.unitsPerEm;
    return FontMeasures._(
      ascent: font.file.ascender * em,
      descent: font.file.descender * em,
      capHeight: font.file.capHeight * em,
      auto: ((font.file.ascender + font.file.descender + font.file.lineGap) * em).roundToDouble(),
      family: font.flutterFamily,
      weight: flutterFontWeight(font),
      style: flutterFontStyle(font),
      variations: <ui.FontVariation>[
        for (final MapEntry<String, double>(:String key, :double value) in font.variations.byTag.entries)
          ui.FontVariation(key, value),
      ],
    );
  }

  /// A missing font's likely measures: the named family, if Flutter has one, with the weight its style suggests.
  factory FontMeasures.missing(FontName name, double fontSize) {
    final (FontWeight weight, FontStyle style) = _guess(name.style);
    return FontMeasures._(
      ascent: fontSize * _missingFontAscent,
      descent: fontSize * _missingFontDescent,
      capHeight: fontSize * _missingFontCapHeight,
      auto: (fontSize * _missingFontLineHeight).roundToDouble(),
      family: name.family,
      weight: weight,
      style: style,
      variations: const <ui.FontVariation>[],
    );
  }

  FontMeasures._({
    required this.ascent,
    required this.descent,
    required this.capHeight,
    required this.auto,
    required this.family,
    required this.weight,
    required this.style,
    required this.variations,
  });

  /// How far above the baseline the font reaches.
  final double ascent;

  /// How far below the baseline the font reaches.
  final double descent;

  /// How tall the font's capitals are.
  final double capHeight;

  /// Auto line height.
  final double auto;

  /// The family Flutter picks the font by.
  final String family;

  /// The weight Flutter picks the font by.
  final FontWeight weight;

  /// The slant Flutter picks the font by.
  final FontStyle style;

  /// A variable font's named style, as the text engine sets its axes.
  final List<ui.FontVariation> variations;

  /// What a style's name may put between its words, as `Semi Bold`, `Semi_Bold` or `Semi-Bold`.
  static final RegExp _wordBreaks = RegExp('[ _-]');

  /// The weight and slant a style's name suggests, as `Semi Bold Italic`.
  static (FontWeight, FontStyle) _guess(String style) {
    final String name = style.toLowerCase().replaceAll(_wordBreaks, '');
    final int weight = switch (name) {
      _ when name.contains('thin') || name.contains('hairline') => 100,
      _ when name.contains('extralight') || name.contains('ultralight') => 200,
      _ when name.contains('light') => 300,
      _ when name.contains('medium') => 500,
      _ when name.contains('semibold') || name.contains('demibold') => 600,
      _ when name.contains('extrabold') || name.contains('ultrabold') => 800,
      _ when name.contains('bold') => 700,
      _ when name.contains('black') || name.contains('heavy') => 900,
      _ => 400,
    };
    final bool italic = name.contains('italic') || name.contains('oblique');
    return (FontWeight(weight), italic ? FontStyle.italic : FontStyle.normal);
  }
}
