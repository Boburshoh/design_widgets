import 'dart:ui' show Paint, TextDirection;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' show TextScaler;

import 'font_name.dart';
import 'letter_case.dart';
import 'styled_text_segment.dart';
import 'type_details.dart';
import 'typography.dart';
import 'variable_font_axes.dart';

/// A paint and the key the paragraph pool identifies it by.
final class KeyedPaint {
  /// The [paint] identified by [key].
  const KeyedPaint({required this.key, required this.paint, this.sampleCoverage = false});

  /// The key the paragraph pool uses.
  final Object key;

  /// The paint used to draw the text.
  final Paint paint;

  /// Whether to resolve the outline's coverage together with the pattern's samples.
  final bool sampleCoverage;
}

/// [text], of [segments] when it has them, in its letter case: each segment's characters in its own case, or else
/// [textCase], its words starting where the whole text's start.
String casedText(String text, List<StyledTextSegment> segments, TextCase textCase) {
  if (segments.isEmpty) return textCase.apply(text);
  final StringBuffer out = StringBuffer();
  String before = '';
  for (final StyledTextSegment s in segments) {
    out.write((s.typography?.letterCase ?? textCase).apply(s.characters, after: before));
    if (s.characters.isNotEmpty) before = s.characters;
  }
  return out.toString();
}

/// The characters a text is typeset from, in their letter case, and its segments.
final class TypesetText {
  /// [text], of [segments] when it has them, in the letter case [textCase] and each segment's own give it.
  TypesetText.cased(String text, this.segments, TextCase textCase) : characters = casedText(text, segments, textCase);

  /// The characters drawn, each in its case; lines break at `\n` and U+2028.
  final String characters;

  /// The text's runs styled apart, in order; empty for a text of one style.
  final List<StyledTextSegment> segments;
}

/// A text's typography with every property it leaves null its default.
final class TypesetStyle {
  /// [typography] with its defaults filled in.
  TypesetStyle.of(DesignTypography typography, {this.textScaler})
    : fontName = typography.fontName ?? DesignTypography.defaultFontName,
      fontSize = typography.fontSize ?? DesignTypography.defaultFontSize,
      lineHeight = typography.lineHeight ?? DesignTypography.defaultLineHeight,
      letterSpacing = typography.letterSpacing ?? DesignTypography.defaultLetterSpacing,
      textCase = typography.letterCase ?? DesignTypography.defaultLetterCase,
      decoration = typography.decoration ?? DesignTypography.defaultDecoration,
      underline = typography.underlineDetails,
      details = typography.details ?? const TypeDetails(),
      variations = typography.variableFontAxes ?? DesignTypography.defaultVariableFontAxes;

  /// The font the letters are drawn in.
  final FontName fontName;

  /// The size the letters are drawn at.
  final double fontSize;

  /// Scales font sizes and associated pixel lengths when requested.
  final TextScaler? textScaler;

  /// A [size] in scaled pixels and the multiplier for lengths based on it.
  ({double size, double factor}) scale(double size) {
    final double scaled = textScaler?.scale(size) ?? size;
    return (size: scaled, factor: size == 0 ? 1 : scaled / size);
  }

  /// The distance between baselines.
  final LineHeight lineHeight;

  /// The space after each letter.
  final LetterSpacing letterSpacing;

  /// The case the letters are drawn in.
  final TextCase textCase;

  /// The line under or through the letters.
  final TextDecorationLine decoration;

  /// How an underline is drawn.
  final UnderlineDetails? underline;

  /// The OpenType features turned on or off.
  final TypeDetails details;

  /// A variable font's axes.
  final VariableFontAxes variations;
}

/// How a text's paragraphs and lines are set in its box.
final class TypesetLayout {
  /// Paragraphs of [paragraphs]' styles, their lines aligned by [align].
  const TypesetLayout({
    required this.paragraphs,
    required this.align,
    required this.hangingPunctuation,
    required this.hangingLists,
    required this.wrapStyle,
  });

  /// Each paragraph's style, in order.
  final List<TextParagraphStyle> paragraphs;

  /// Where each line sits across the box.
  final HorizontalTextAlign align;

  /// Whether a quote or bracket starting a paragraph hangs before its line, and one ending it, right-aligned, after.
  final bool hangingPunctuation;

  /// Whether a list's markers hang before the box, its lines not set in.
  final bool hangingLists;

  /// How each paragraph's words are shared between its lines, in a box of a set width.
  final TextWrapStyle wrapStyle;

  /// Whether its lines are justified: laid out left-aligned, then each stretched to the box by its spaces.
  bool get justified => align == .justified;

  /// The alignment the engine lays the lines out with: a justified text's left, stretched after.
  HorizontalTextAlign get engineAlign => justified ? .left : align;

  /// How far across the room a line leaves it sits: 0 at the left, 0.5 centred, 1 at the right.
  double get alignmentShare => switch (align) {
    .left || .justified => 0,
    .center => 0.5,
    .right => 1,
  };
}

/// A paragraph's list ([TextListStyle.none] for a plain one) and how deep in it (0 for none), the space after it, how
/// far a plain one's first line is set in, and which way it runs.
@immutable
final class TextParagraphStyle {
  /// A paragraph of the given style.
  const TextParagraphStyle({
    required this.list,
    required this.level,
    required this.spacing,
    required this.indent,
    required this.direction,
  });

  /// A plain paragraph running left to right, nothing set.
  static const TextParagraphStyle plain = TextParagraphStyle(
    list: TextListStyle.none,
    level: 0,
    spacing: 0,
    indent: 0,
    direction: TextDirection.ltr,
  );

  /// Its list; none for a plain paragraph.
  final TextListStyle list;

  /// How deep in its list it is, 1 to 5; 0 for a plain paragraph.
  final int level;

  /// The space after it.
  final double spacing;

  /// How far its first line is set in.
  final double indent;

  /// The direction the paragraph runs.
  final TextDirection direction;

  /// Whether the paragraph runs right to left.
  bool get rightToLeft => direction == TextDirection.rtl;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextParagraphStyle &&
          list == other.list &&
          level == other.level &&
          spacing == other.spacing &&
          indent == other.indent &&
          direction == other.direction;

  @override
  int get hashCode => Object.hash(list, level, spacing, indent, direction);
}
