import 'dart:ui' show TextAlign;

import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';
import 'font_name.dart';
import 'hex_color.dart';
import 'letter_case.dart';
import 'type_details.dart';
import 'variable_font_axes.dart';

/// Where each line sits across the box.
enum HorizontalTextAlign {
  /// Against the left edge.
  left,

  /// In the middle.
  center,

  /// Against the right edge.
  right,

  /// From edge to edge, the room left shared by the line's spaces; a paragraph's last line against the left edge.
  justified,
}

/// Maps each alignment to the text engine's equivalent.
extension HorizontalTextAlignRendering on HorizontalTextAlign {
  /// The same alignment as Flutter's.
  TextAlign get textAlign => switch (this) {
    .left => TextAlign.left,
    .center => TextAlign.center,
    .right => TextAlign.right,
    .justified => TextAlign.justify,
  };
}

/// How far the box reaches above the first line and below the last.
enum VerticalTrim {
  /// Each line takes its full line height.
  standard,

  /// The box starts at the capitals' top and ends at the last baseline.
  capHeightToBaseline,
}

/// Maps a text's characters to the case in which they will be laid out.
extension TextCaseRendering on TextCase {
  /// [text] in this case. A character whose other case is longer, as ß's capitals are, stays as typed, so each
  /// character keeps its place. Small capitals retain the typed text and use the font's own small-capital glyphs.
  /// [after] is the preceding text. Title case uses it to tell whether [text] starts at a word boundary.
  String apply(String text, {String after = ''}) {
    if (this == .asTyped || this == .smallCaps || this == .forcedSmallCaps) return text;
    final StringBuffer out = StringBuffer();
    bool wordStart = after.isEmpty || _endsWord(String.fromCharCode(after.runes.last));
    for (final int rune in text.runes) {
      final String character = String.fromCharCode(rune);
      final String changed = switch (this) {
        .uppercase => character.toUpperCase(),
        .lowercase => character.toLowerCase(),
        .titleCase || .asTyped || .smallCaps || .forcedSmallCaps => wordStart ? character.toUpperCase() : character,
      };
      out.write(changed.length == character.length ? changed : character);
      wordStart = _endsWord(character);
    }
    return out.toString();
  }

  static bool _endsWord(String character) => character.trim().isEmpty || character == '-';
}

/// A line drawn along a text's letters, in its fill and stroke.
enum TextDecorationLine {
  /// None.
  none,

  /// Under the letters, broken where they reach down through it.
  underline,

  /// Through the letters.
  strikethrough,
}

/// How an underline is drawn.
enum UnderlineStyle {
  /// A band.
  solid,

  /// Round dots as wide as the line is thick, two thicknesses apart.
  dotted,

  /// A wave between the band's top and bottom, its stroke two thirds as thick.
  wavy,
}

/// An underline's thickness, or how far below the baseline its top lies: the font's own, or set.
@immutable
sealed class UnderlineLength {
  const UnderlineLength();

  /// The font's own.
  static const UnderlineLength auto = AutoUnderlineLength._();

  /// [value] logical pixels.
  const factory pixels(double value) = PixelUnderlineLength;

  /// A percent of the font size: `10` is a tenth of it.
  const factory percent(double value) = PercentUnderlineLength;
}

/// Resolves the lengths used to draw an underline.
extension UnderlineLengthRendering on UnderlineLength {
  /// The length in logical pixels, for a text [fontSize] pixels high; null for the font's own.
  double? at(double fontSize) => switch (this) {
    AutoUnderlineLength() => null,
    PixelUnderlineLength(:final double value) => value,
    PercentUnderlineLength(:final double value) => fontSize * value / 100,
  };
}

/// The font's own underline thickness or position.
final class AutoUnderlineLength extends UnderlineLength {
  const AutoUnderlineLength._();

  @override
  String toString() => 'UnderlineLength.auto';
}

/// An underline length in logical pixels.
final class PixelUnderlineLength extends UnderlineLength {
  /// Creates a length of [value] pixels.
  const PixelUnderlineLength(this.value);

  /// The length, in logical pixels.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PixelUnderlineLength && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => dartConstructor('UnderlineLength.pixels', positional: <Object?>[value]);
}

/// An underline length as a percent of the font size.
final class PercentUnderlineLength extends UnderlineLength {
  /// Creates a length of [value] percent of the font size.
  const PercentUnderlineLength(this.value);

  /// The length, in percent of the font size.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PercentUnderlineLength && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => dartConstructor('UnderlineLength.percent', positional: <Object?>[value]);
}

/// An underline's color: Auto, the letters' fill, or its own.
@immutable
sealed class UnderlineColor {
  const UnderlineColor();

  /// Auto: the letters' fill.
  static const UnderlineColor auto = AutoUnderlineColor._();

  /// [color], painted over the letters.
  const factory solid(HexColor color) = SolidUnderlineColor;

  /// The color painted over the letters; null for Auto.
  HexColor? get color;
}

/// An underline in the letters' fill.
final class AutoUnderlineColor extends UnderlineColor {
  const AutoUnderlineColor._();

  @override
  HexColor? get color => null;

  @override
  String toString() => 'UnderlineColor.auto';
}

/// An underline of a color of its own.
final class SolidUnderlineColor extends UnderlineColor {
  /// Creates an underline color of [color].
  const SolidUnderlineColor(this.color);

  @override
  final HexColor color;

  @override
  bool operator ==(Object other) => identical(this, other) || other is SolidUnderlineColor && other.color == color;

  @override
  int get hashCode => color.hashCode;

  @override
  String toString() => 'UnderlineColor.solid($color)';
}

/// Whether a text's paragraphs are list items, and how each is marked.
enum TextListStyle {
  /// Plain paragraphs.
  none,

  /// Each item marked with the font's bullet.
  bulleted,

  /// Each item marked with its count and a full stop: 1, 2, 3 at the first depth, a, b, c at the second, i, ii, iii at
  /// the third, then again.
  numbered,
}

/// Which way a paragraph runs: its letters' runs ordered and its list marker placed from that side, its alignment kept
/// as it is.
enum ParagraphDirection {
  /// As its first letter that has a direction runs: right to left for Hebrew or Arabic, otherwise left to right.
  auto,

  /// Left to right.
  leftToRight,

  /// Right to left: "Hello world!" drawn "!Hello world", a list item's marker after its words.
  rightToLeft,
}

/// How a text's words are shared between the lines of each paragraph.
enum TextWrapStyle {
  /// As many words a line as fit.
  auto,

  /// As [auto], but a paragraph's last line isn't left a single word shorter than a third of the box: its last four
  /// lines are broken again, as evenly as they can be, the last holding two words or more.
  pretty,

  /// A paragraph of up to six lines broken into as many lines, as even in length as they can be.
  balance,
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
  String toString() => dartConstructor('LineHeight.pixels', positional: <Object?>[value]);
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
  String toString() => dartConstructor('LineHeight.percent', positional: <Object?>[value]);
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
}

/// Resolves the space the text engine adds between letters.
extension LetterSpacingRendering on LetterSpacing {
  /// The spacing in logical pixels, for a text [fontSize] pixels high.
  double at(double fontSize) => switch (this) {
    PixelLetterSpacing(:final double value) => value,
    PercentLetterSpacing(:final double value) => fontSize * value / 100,
  };
}

/// A letter spacing in logical pixels.
final class PixelLetterSpacing extends LetterSpacing {
  /// Creates a letter spacing of [value] pixels.
  const PixelLetterSpacing(this.value);

  /// The spacing, in logical pixels.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PixelLetterSpacing && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => dartConstructor('LetterSpacing.pixels', positional: <Object?>[value]);
}

/// A letter spacing as a percent of the font size.
final class PercentLetterSpacing extends LetterSpacing {
  /// Creates a letter spacing of [value] percent of the font size.
  const PercentLetterSpacing(this.value);

  /// The spacing, in percent of the font size: `100` is the size itself.
  final double value;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PercentLetterSpacing && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => dartConstructor('LetterSpacing.percent', positional: <Object?>[value]);
}

/// Fields that [DesignTypography.copyWith] can clear.
enum DesignTypographyField {
  /// The font.
  fontName,

  /// The font size.
  fontSize,

  /// The line height.
  lineHeight,

  /// The letter spacing.
  letterSpacing,

  /// The letter case.
  letterCase,

  /// The decoration line.
  decoration,

  /// The underline settings.
  underlineDetails,

  /// The OpenType features.
  details,

  /// The variable font axes.
  variableFontAxes,
}

/// How a text's letters are set: font, size, line height, letter spacing, case, decoration, OpenType features and
/// variable font axes, each of which can style a range of letters. A text's paragraphs are its `DesignParagraph`.
///
/// On a `DesignText`, a property left null is a new text's default; on a `StyledTextSegment`, it keeps the text's.
@immutable
final class DesignTypography {
  /// Typography with the properties given set.
  const DesignTypography({
    this.fontName,
    this.fontSize,
    this.lineHeight,
    this.letterSpacing,
    this.letterCase,
    this.decoration,
    this.underlineDetails,
    this.details,
    this.variableFontAxes,
  }) : assert(fontSize == null || fontSize >= 0, 'fontSize must be >= 0');

  /// A new text's font, Inter Regular: a `DesignText`'s while its [fontName] is null.
  static const FontName defaultFontName = FontName('Inter', 'Regular');

  /// A new text's size, 12: a `DesignText`'s while its [fontSize] is null.
  static const double defaultFontSize = 12;

  /// A new text's line height, the font's own: a `DesignText`'s while its [lineHeight] is null.
  static const LineHeight defaultLineHeight = LineHeight.auto;

  /// A new text's letter spacing, none: a `DesignText`'s while its [letterSpacing] is null.
  static const LetterSpacing defaultLetterSpacing = LetterSpacing.none;

  /// A new text's case, as typed: a `DesignText`'s while its [letterCase] is null.
  static const TextCase defaultLetterCase = TextCase.asTyped;

  /// A new text's decoration line, none.
  static const TextDecorationLine defaultDecoration = TextDecorationLine.none;

  /// A new text's place on a variable font's axes, its style's own: a `DesignText`'s while its [variableFontAxes] is
  /// null.
  static const VariableFontAxes defaultVariableFontAxes = VariableFontAxes.none;

  /// The font, by the names inside its file; it must be loaded by `DesignFonts.load` first. Default [defaultFontName].
  final FontName? fontName;

  /// The font size, in logical pixels; the system text scale doesn't change it. Default [defaultFontSize].
  final double? fontSize;

  /// The distance from one baseline to the next; a line of mixed sizes takes its tallest. Default
  /// [defaultLineHeight].
  final LineHeight? lineHeight;

  /// The space added after each letter but a line's last. Default [defaultLetterSpacing].
  final LetterSpacing? letterSpacing;

  /// The case the letters are drawn in, whatever the text holds; small capitals are the font's own. Default
  /// [defaultLetterCase].
  final TextCase? letterCase;

  /// The line under or through the letters.
  ///
  /// If omitted, a whole text uses [defaultDecoration] and a segment keeps the text's line.
  final TextDecorationLine? decoration;

  /// The style, thickness, offset, skip ink and color of an underline.
  ///
  /// Each omitted field uses the text's setting on a segment and its default on a whole text.
  final UnderlineDetails? underlineDetails;

  /// The OpenType features the letters are drawn with. Default the font's own.
  final TypeDetails? details;

  /// Where a variable font is drawn on its axes, over its style's own place: `VariableFontAxes(weight: 550)` between
  /// Regular and Bold. Axes the font lacks are left out; a value past an axis's end stops at it. A segment of its own
  /// font starts from that font's style, not the text's axes. Default [defaultVariableFontAxes].
  final VariableFontAxes? variableFontAxes;

  /// This typography with the given properties changed. Fields in [clear] return to the default, or to the text's
  /// setting on a segment.
  DesignTypography copyWith({
    FontName? fontName,
    double? fontSize,
    LineHeight? lineHeight,
    LetterSpacing? letterSpacing,
    TextCase? letterCase,
    TextDecorationLine? decoration,
    UnderlineDetails? underlineDetails,
    TypeDetails? details,
    VariableFontAxes? variableFontAxes,
    Set<DesignTypographyField> clear = const {},
  }) => DesignTypography(
    fontName: clear.contains(DesignTypographyField.fontName) ? null : fontName ?? this.fontName,
    fontSize: clear.contains(DesignTypographyField.fontSize) ? null : fontSize ?? this.fontSize,
    lineHeight: clear.contains(DesignTypographyField.lineHeight) ? null : lineHeight ?? this.lineHeight,
    letterSpacing: clear.contains(DesignTypographyField.letterSpacing) ? null : letterSpacing ?? this.letterSpacing,
    letterCase: clear.contains(DesignTypographyField.letterCase) ? null : letterCase ?? this.letterCase,
    decoration: clear.contains(DesignTypographyField.decoration) ? null : decoration ?? this.decoration,
    underlineDetails: clear.contains(DesignTypographyField.underlineDetails)
        ? null
        : underlineDetails ?? this.underlineDetails,
    details: clear.contains(DesignTypographyField.details) ? null : details ?? this.details,
    variableFontAxes: clear.contains(DesignTypographyField.variableFontAxes)
        ? null
        : variableFontAxes ?? this.variableFontAxes,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DesignTypography &&
          _sameFontName(other.fontName, fontName) &&
          other.fontSize == fontSize &&
          other.lineHeight == lineHeight &&
          other.letterSpacing == letterSpacing &&
          other.letterCase == letterCase &&
          other.decoration == decoration &&
          other.underlineDetails == underlineDetails &&
          other.details == details &&
          other.variableFontAxes == variableFontAxes;

  // An app can supply its own FontName implementation, such as an enum.
  static bool _sameFontName(FontName? a, FontName? b) => a?.family == b?.family && a?.style == b?.style;

  @override
  int get hashCode => Object.hash(
    fontName == null ? null : (fontName!.family, fontName!.style),
    fontSize,
    lineHeight,
    letterSpacing,
    letterCase,
    decoration,
    underlineDetails,
    details,
    variableFontAxes,
  );

  @override
  String toString() => dartConstructor(
    'DesignTypography',
    named: <String, Object?>{
      if (fontName case final FontName font) 'fontName': FontName(font.family, font.style),
      'fontSize': fontSize,
      'lineHeight': lineHeight,
      'letterSpacing': letterSpacing,
      'letterCase': letterCase,
      'decoration': decoration,
      'underlineDetails': underlineDetails,
      'details': details,
      'variableFontAxes': variableFontAxes,
    },
  );
}

/// Whether typography contributes any styling to a text run.
extension DesignTypographyRendering on DesignTypography {
  /// Whether it sets no properties.
  bool get isEmpty =>
      fontName == null &&
      fontSize == null &&
      lineHeight == null &&
      letterSpacing == null &&
      letterCase == null &&
      decoration == null &&
      underlineDetails == null &&
      details == null &&
      variableFontAxes == null;
}

/// Fields that [UnderlineDetails.copyWith] can clear.
enum UnderlineDetailsField {
  /// The underline's style.
  style,

  /// The underline's thickness.
  thickness,

  /// The underline's offset.
  offset,

  /// Whether the underline skips ink.
  skipInk,

  /// The underline's color.
  color,
}

/// The settings for how an underline is drawn.
///
/// A property left null takes its default on a whole text and the text's setting on a segment.
@immutable
final class UnderlineDetails {
  /// Creates details with the given settings.
  const UnderlineDetails({this.style, this.thickness, this.offset, this.skipInk, this.color});

  /// A new text's underline style, a band: a `DesignText`'s while its [style] is null.
  static const UnderlineStyle defaultStyle = UnderlineStyle.solid;

  /// A new text's underline thickness, the font's own: a `DesignText`'s while its [thickness] is null.
  static const UnderlineLength defaultThickness = UnderlineLength.auto;

  /// A new text's underline offset, where the font puts it: a `DesignText`'s while its [offset] is null.
  static const UnderlineLength defaultOffset = UnderlineLength.auto;

  /// Whether a new text's underline skips ink, as it does: a `DesignText`'s while its [skipInk] is null.
  static const bool defaultSkipInk = true;

  /// A new text's underline color, the letters' fill: a `DesignText`'s while its [color] is null.
  static const UnderlineColor defaultColor = UnderlineColor.auto;

  /// How an underline is drawn: a band, dots or a wave; a strikethrough is a band. Default [defaultStyle].
  final UnderlineStyle? style;

  /// How thick an underline is: the font's own, or set. Default [defaultThickness].
  final UnderlineLength? thickness;

  /// How far below the baseline an underline's top lies: where the font puts it, or set. Default [defaultOffset].
  final UnderlineLength? offset;

  /// Whether an underline breaks where letters reach down through it. Default [defaultSkipInk].
  final bool? skipInk;

  /// An underline's color: [UnderlineColor.auto], the letters' fill, or its own, painted over the letters. Default
  /// [defaultColor].
  final UnderlineColor? color;

  /// These details with the given rows changed. Fields in [clear] return to the default, or to the text's setting
  /// on a segment.
  UnderlineDetails copyWith({
    UnderlineStyle? style,
    UnderlineLength? thickness,
    UnderlineLength? offset,
    bool? skipInk,
    UnderlineColor? color,
    Set<UnderlineDetailsField> clear = const {},
  }) => UnderlineDetails(
    style: clear.contains(UnderlineDetailsField.style) ? null : style ?? this.style,
    thickness: clear.contains(UnderlineDetailsField.thickness) ? null : thickness ?? this.thickness,
    offset: clear.contains(UnderlineDetailsField.offset) ? null : offset ?? this.offset,
    skipInk: clear.contains(UnderlineDetailsField.skipInk) ? null : skipInk ?? this.skipInk,
    color: clear.contains(UnderlineDetailsField.color) ? null : color ?? this.color,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnderlineDetails &&
          other.style == style &&
          other.thickness == thickness &&
          other.offset == offset &&
          other.skipInk == skipInk &&
          other.color == color;

  @override
  int get hashCode => Object.hash(style, thickness, offset, skipInk, color);

  @override
  String toString() => dartConstructor(
    'UnderlineDetails',
    named: <String, Object?>{
      'style': style,
      'thickness': thickness,
      'offset': offset,
      'skipInk': skipInk,
      'color': color,
    },
  );
}
