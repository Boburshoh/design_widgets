import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable, listEquals, setEquals;
import 'package:flutter/painting.dart' show FontStyle, FontWeight, TextLeadingDistribution;

import 'emoji_sequence.dart';
import 'fill.dart';
import 'font_measures.dart';
import 'font_outlines.dart';
import 'loaded_font.dart';
import 'text_underline.dart';
import 'typography.dart';

/// Nullable fields that [TextRun.copyWith] can clear.
enum TextRunField {
  /// The font supplying the run's outlines.
  font,

  /// The run's own fill.
  fill,

  /// The image glyph's code points.
  emoji,
}

/// A run of a text styled apart from the rest: from [start] to [end] of the text, in its own font, size, line height
/// and letter spacing (in logical pixels), features, decoration and fill (null for the text's).
@immutable
final class TextRun {
  /// A run of the given style.
  const TextRun({
    required this.start,
    required this.end,
    required this.font,
    required this.fontSize,
    required this.lineHeight,
    required this.letterSpacing,
    required this.ascent,
    required this.descent,
    required this.family,
    required this.weight,
    required this.style,
    required this.variations,
    required this.featuresOn,
    required this.featuresOff,
    required this.decoration,
    required this.underline,
    required this.fill,
    required this.rise,
    this.emoji,
    this.missing = false,
  });

  /// Where it starts in the text.
  final int start;

  /// Where it ends in the text.
  final int end;

  /// The font its outlines come from; null when it can't be drawn as named.
  final LoadedFont? font;

  /// The size its letters are drawn at.
  final double fontSize;

  /// The distance between baselines its lines take.
  final double lineHeight;

  /// The space after each of its letters.
  final double letterSpacing;

  /// The ascent its lines are stacked by: its own font's at its own size.
  final double ascent;

  /// The descent its lines are stacked by.
  final double descent;

  /// The family Flutter picks its font by.
  final String family;

  /// The weight Flutter picks its font by.
  final FontWeight weight;

  /// The slant Flutter picks its font by.
  final FontStyle style;

  /// A variable font's axes, as the engine sets them.
  final List<ui.FontVariation> variations;

  /// The OpenType features turned on, by their tags (`tnum`).
  final Set<String> featuresOn;

  /// The OpenType features turned off, by their tags.
  final Set<String> featuresOff;

  /// The line under or through its letters.
  final TextDecorationLine decoration;

  /// How its underline is drawn.
  final TextUnderline underline;

  /// Its own fill; null for the text's.
  final List<Fill>? fill;

  /// How far above its line's baseline its glyphs' baselines are: a synthesized superscript's, or below, a
  /// subscript's.
  final double rise;

  /// The normalized code points of an image glyph, or null for an outline glyph.
  final List<int>? emoji;

  /// Whether this run is one character with no glyph in its font or fallbacks.
  final bool missing;

  /// The width of the missing glyph on the layout grid, in logical pixels.
  double get missingAdvance {
    final FontOutlines outlines = font!.outlines!;
    return (outlines.advance(0) + outlines.gridAdvanceDelta(0)) * fontSize / outlines.unitsPerEm;
  }

  /// The characters of [image] as one square image glyph, keeping the run's paint and typography.
  TextRun asEmoji(TextEmoji image, {required bool autoHeight}) => copyWith(
    start: image.start,
    end: image.end,
    lineHeight: autoHeight ? fontSize : lineHeight,
    ascent: emojiAscent * fontSize,
    descent: emojiDescent * fontSize,
    emoji: image.points,
  );

  /// The features as the engine takes them: those turned on, then those off.
  List<ui.FontFeature> get fontFeatures => <ui.FontFeature>[
    for (final String tag in featuresOn) ui.FontFeature(tag),
    for (final String tag in featuresOff) ui.FontFeature(tag, 0),
  ];

  /// The style the engine lays its letters out in with [paint] and [letterSpacing].
  ui.TextStyle engineStyle(ui.Paint paint, double letterSpacing, {ui.Locale? locale}) => ui.TextStyle(
    foreground: paint,
    fontFamily: family,
    fontSize: fontSize,
    fontWeight: weight,
    fontStyle: style,
    fontVariations: variations,
    fontFeatures: fontFeatures,
    locale: locale,
    height: fontSize == 0 ? null : lineHeight / fontSize,
    letterSpacing: letterSpacing,
    leadingDistribution: TextLeadingDistribution.even,
    decoration: switch (decoration) {
      .none => null,
      .underline => ui.TextDecoration.underline,
      .strikethrough => ui.TextDecoration.lineThrough,
    },
  );

  /// Its letters from [start] to [end] in [font], its sizes and lines as they were.
  TextRun inFont(int start, int end, LoadedFont font) {
    if (identical(font, this.font)) {
      return (start == this.start && end == this.end) ? this : copyWith(start: start, end: end);
    }
    final FontMeasures m = FontMeasures.of(font, fontSize);
    return copyWith(
      start: start,
      end: end,
      font: font,
      family: m.family,
      weight: m.weight,
      style: m.style,
      variations: m.variations,
    );
  }

  /// The run with the given values changed and the fields in [clear] restored to null.
  TextRun copyWith({
    int? start,
    int? end,
    LoadedFont? font,
    double? fontSize,
    double? lineHeight,
    double? letterSpacing,
    double? ascent,
    double? descent,
    String? family,
    FontWeight? weight,
    FontStyle? style,
    List<ui.FontVariation>? variations,
    Set<String>? featuresOn,
    Set<String>? featuresOff,
    TextDecorationLine? decoration,
    TextUnderline? underline,
    List<Fill>? fill,
    double? rise,
    List<int>? emoji,
    bool? missing,
    Set<TextRunField> clear = const {},
  }) => TextRun(
    start: start ?? this.start,
    end: end ?? this.end,
    font: clear.contains(TextRunField.font) ? null : font ?? this.font,
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    ascent: ascent ?? this.ascent,
    descent: descent ?? this.descent,
    family: family ?? this.family,
    weight: weight ?? this.weight,
    style: style ?? this.style,
    variations: variations ?? this.variations,
    featuresOn: featuresOn ?? this.featuresOn,
    featuresOff: featuresOff ?? this.featuresOff,
    decoration: decoration ?? this.decoration,
    underline: underline ?? this.underline,
    fill: clear.contains(TextRunField.fill) ? null : fill ?? this.fill,
    rise: rise ?? this.rise,
    emoji: clear.contains(TextRunField.emoji) ? null : emoji ?? this.emoji,
    missing: missing ?? this.missing,
  );

  /// Whether the engine shapes runs [a] and [b] together: they differ in nothing that changes their glyphs or places.
  static bool shapedTogether(TextRun a, TextRun b) =>
      identical(a, b) || !a.missing && !b.missing && a.emoji == null && b.emoji == null && a._sameShaping(b);

  bool _sameShaping(TextRun other) =>
      identical(font, other.font) &&
      missing == other.missing &&
      fontSize == other.fontSize &&
      letterSpacing == other.letterSpacing &&
      lineHeight == other.lineHeight &&
      rise == other.rise &&
      family == other.family &&
      weight == other.weight &&
      style == other.style &&
      listEquals(variations, other.variations) &&
      setEquals(featuresOn, other.featuresOn) &&
      setEquals(featuresOff, other.featuresOff);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextRun &&
          _sameShaping(other) &&
          start == other.start &&
          end == other.end &&
          ascent == other.ascent &&
          descent == other.descent &&
          decoration == other.decoration &&
          underline == other.underline &&
          listEquals(fill, other.fill) &&
          listEquals(emoji, other.emoji);

  @override
  int get hashCode => Object.hash(
    start,
    end,
    identityHashCode(font),
    fontSize,
    lineHeight,
    letterSpacing,
    ascent,
    descent,
    family,
    weight,
    style,
    Object.hashAll(variations),
    Object.hashAllUnordered(featuresOn),
    Object.hashAllUnordered(featuresOff),
    decoration,
    underline,
    fill == null ? null : Object.hashAll(fill!),
    rise,
    emoji == null ? null : Object.hashAll(emoji!),
    missing,
  );
}
