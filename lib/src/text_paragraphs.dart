import 'dart:math' as math;
import 'dart:ui' show TextDirection, TextRange;

import 'font_outlines.dart';
import 'font_shaping.dart';
import 'list_markers.dart';
import 'loaded_font.dart';
import 'paragraph.dart';
import 'paragraph_breaks.dart';
import 'styled_text_segment.dart';
import 'text_style.dart';
import 'typography.dart';

/// Each paragraph's style in [text], of [segments] when it has them: its list, depth in it, space after it and first
/// line's indent, the text's own [paragraph] or those of the segment its first character is in. An item's list
/// spacing parts it from the next item, of whatever list; any other paragraph ends with its paragraph spacing, an item
/// before plain text too.
List<TextParagraphStyle> paragraphStylesOf(
  String text,
  List<StyledTextSegment> segments,
  DesignParagraph paragraph, {
  double Function(StyledTextSegment?)? lengthScale,
}) {
  final List<TextParagraphStyle> out = <TextParagraphStyle>[];
  final List<double> listSpacings = <double>[];
  final Iterator<TextRange> breaks = textParagraphBreaks(text).iterator;
  int start = 0, segment = 0, segmentStart = 0;
  while (true) {
    while (segment < segments.length - 1 && segmentStart + segments[segment].characters.length <= start) {
      segmentStart += segments[segment].characters.length;
      segment++;
    }
    final StyledTextSegment? s = segments.isEmpty ? null : segments[segment];
    final DesignParagraph? own = s?.paragraph;
    final double factor = lengthScale?.call(s) ?? 1;
    final TextListStyle list = own?.listStyle ?? paragraph.listStyle ?? DesignParagraph.defaultListStyle;
    final bool hasBreak = breaks.moveNext();
    final int end = hasBreak ? breaks.current.start : text.length;
    out.add(
      TextParagraphStyle(
        list: list,
        level: list == .none
            ? 0
            : (own?.indentation ?? paragraph.indentation ?? DesignParagraph.defaultIndentation).clamp(1, 5),
        spacing:
            (own?.paragraphSpacing ?? paragraph.paragraphSpacing ?? DesignParagraph.defaultParagraphSpacing) * factor,
        indent: list == .none
            ? (own?.paragraphIndent ?? paragraph.paragraphIndent ?? DesignParagraph.defaultParagraphIndent) * factor
            : 0,
        direction: switch (own?.textDirection ?? paragraph.textDirection ?? DesignParagraph.defaultTextDirection) {
          .auto => _startsRightToLeft(text.substring(start, end)) ? TextDirection.rtl : TextDirection.ltr,
          .leftToRight => TextDirection.ltr,
          .rightToLeft => TextDirection.rtl,
        },
      ),
    );
    listSpacings.add((own?.listSpacing ?? paragraph.listSpacing ?? DesignParagraph.defaultListSpacing) * factor);
    if (!hasBreak) break;
    start = breaks.current.end;
  }
  return <TextParagraphStyle>[
    for (final (int i, TextParagraphStyle p) in out.indexed)
      i + 1 < out.length && p.list != .none && out[i + 1].list != .none ? _spacedBy(p, listSpacings[i]) : p,
  ];
}

TextParagraphStyle _spacedBy(TextParagraphStyle style, double spacing) => TextParagraphStyle(
  list: style.list,
  level: style.level,
  spacing: spacing,
  indent: style.indent,
  direction: style.direction,
);

/// Whether [paragraph]'s first strong character runs right to left.
bool _startsRightToLeft(String paragraph) {
  for (final int c in paragraph.runes) {
    if (strongTextDirection(c) case final TextDirection direction) return direction == TextDirection.rtl;
  }
  return false;
}

/// Returns the direction a letter or strong directional mark gives a paragraph.
///
/// Pass a Unicode [codePoint], for example from `String.runes`. Digits, emoji and other characters without a
/// strong direction return `null`. Take the first non-null direction to resolve an Auto paragraph.
TextDirection? strongTextDirection(int codePoint) {
  if (codePoint < _firstRightToLeftCodePoint) {
    return codePoint >= 0 && _letter.hasMatch(String.fromCharCode(codePoint)) ? TextDirection.ltr : null;
  }
  if (codePoint == _leftToRightMark) return TextDirection.ltr;
  if (_rightToLeftSigns.contains(codePoint) ||
      _newRightToLeftLetters.any((range) => codePoint >= range.$1 && codePoint <= range.$2)) {
    return TextDirection.rtl;
  }
  if (codePoint > _lastUnicodeCodePoint) return null;
  final String character = String.fromCharCode(codePoint);
  if (!_letter.hasMatch(character)) return null;
  return _rightToLeftScript.hasMatch(character) ? TextDirection.rtl : TextDirection.ltr;
}

/// Where the first right-to-left script's block starts. No character before it runs right to left.
const int _firstRightToLeftCodePoint = 0x0590;

/// The highest code point a Unicode scalar can have.
const int _lastUnicodeCodePoint = 0x10FFFF;

/// The Unicode left-to-right mark.
const int _leftToRightMark = 0x200E;

/// Hebrew punctuation, Arabic letter mark and tatweel, and the right-to-left mark.
const Set<int> _rightToLeftSigns = <int>{0x05BE, 0x05C0, 0x05C3, 0x05C6, 0x05F3, 0x05F4, 0x061C, 0x0640, 0x200F};

/// Garay letters and vowel signs with class R, and Sidetic letters, from Unicode 17.0.
const List<(int, int)> _newRightToLeftLetters = <(int, int)>[
  (0x10D4A, 0x10D65),
  (0x10D6F, 0x10D85),
  (0x10940, 0x10959),
];

final RegExp _letter = RegExp(r'^\p{L}$', unicode: true);

/// Scripts whose letters have Unicode bidi class R or AL.
final RegExp _rightToLeftScript = RegExp(
  r'^(?:\p{Script=Adlam}|\p{Script=Arabic}|\p{Script=Avestan}|\p{Script=Chorasmian}|'
  r'\p{Script=Cypriot}|\p{Script=Elymaic}|\p{Script=Hanifi_Rohingya}|\p{Script=Hatran}|'
  r'\p{Script=Hebrew}|\p{Script=Imperial_Aramaic}|\p{Script=Inscriptional_Pahlavi}|'
  r'\p{Script=Inscriptional_Parthian}|\p{Script=Kharoshthi}|\p{Script=Lydian}|'
  r'\p{Script=Mandaic}|\p{Script=Manichaean}|\p{Script=Mende_Kikakui}|\p{Script=Meroitic_Cursive}|'
  r'\p{Script=Meroitic_Hieroglyphs}|\p{Script=Nabataean}|\p{Script=Nko}|\p{Script=Old_Hungarian}|'
  r'\p{Script=Old_North_Arabian}|\p{Script=Old_Sogdian}|\p{Script=Old_South_Arabian}|'
  r'\p{Script=Old_Turkic}|\p{Script=Old_Uyghur}|\p{Script=Palmyrene}|\p{Script=Phoenician}|'
  r'\p{Script=Psalter_Pahlavi}|\p{Script=Samaritan}|\p{Script=Sogdian}|\p{Script=Syriac}|'
  r'\p{Script=Thaana}|\p{Script=Yezidi})$',
  unicode: true,
);

/// A text's paragraphs: where each starts, its style, its list marker and indent, and which way it runs.
final class TextParagraphs {
  /// The paragraphs of [text], each of [styles] in order, a list's markers drawn in [font] at [fontSize]; with
  /// [hangingList], a list's markers hang before the box.
  TextParagraphs({
    required this.text,
    required this.styles,
    required this._font,
    required this._fontSize,
    required this.hangingList,
  });

  /// The text, its characters in their case.
  final String text;

  /// Each paragraph's style, in order.
  final List<TextParagraphStyle> styles;

  final LoadedFont? _font;
  final double _fontSize;

  /// Whether the first level of a list sits outside the text's measure.
  final bool hangingList;

  late final List<TextRange> _breaks = textParagraphBreaks(text).toList();

  /// Where each paragraph starts: after each paragraph ending, and at 0.
  late final List<int> starts = <int>[0, for (final ending in _breaks) ending.end];

  /// Where paragraph [p] ends, before its line break.
  int endOf(int p) => p < _breaks.length ? _breaks[p].start : text.length;

  /// The style of paragraph [paragraph], counted from 0.
  TextParagraphStyle styleOf(int paragraph) =>
      styles.isEmpty ? TextParagraphStyle.plain : styles[math.min(paragraph, styles.length - 1)];

  /// The paragraph the text's character [index] is in, counted from 0.
  int paragraphOf(int index) {
    int paragraph = 0;
    for (int i = 1; i < starts.length && starts[i] <= index; i++) {
      paragraph = i;
    }
    return paragraph;
  }

  /// The direction of the first paragraph.
  TextDirection get direction => styles.isEmpty ? TextDirection.ltr : styles.first.direction;

  /// Whether the first paragraph runs right to left.
  bool get rightToLeft => direction == TextDirection.rtl;

  /// The direction of the paragraph holding the character at [index].
  TextDirection directionAt(int index) => styleOf(paragraphOf(index)).direction;

  /// Whether the paragraph holding the text's character [index] runs right to left.
  bool rightToLeftAt(int index) => directionAt(index) == TextDirection.rtl;

  /// Whether the text holds a letter written right to left (Hebrew, Arabic and the like), whose runs a paragraph
  /// running left to right draws from the right too.
  late final bool holdsRightToLeft = text.runes.any(
    (int c) => c >= _firstRightToLeftCodePoint && strongTextDirection(c) == TextDirection.rtl,
  );

  /// Whether some paragraph runs the other way from the text. Each is then laid out isolated in the measuring
  /// paragraph ([isolates]), and its lines drawn on their own, each in its paragraph's direction.
  late final bool directionsDiffer = <int>[for (int p = 0; p < starts.length; p++) p]
      .any((int p) => styleOf(p).direction != direction);

  /// The marks that isolate each paragraph running the other way from the text in the measuring paragraph, by the
  /// text's character each comes before: one opening it at its start, one closing it before its line break.
  late final List<({int at, String mark})> isolates = <({int at, String mark})>[
    if (directionsDiffer)
      for (int p = 0; p < starts.length; p++)
        if (styleOf(p).direction != direction && endOf(p) > starts[p]) ...<({int at, String mark})>[
          (at: starts[p], mark: styleOf(p).rightToLeft ? rightToLeftIsolate : leftToRightIsolate),
          (at: endOf(p), mark: closeIsolate),
        ],
  ];

  /// The marks opening a paragraph isolated left to right or right to left, and closing it.
  static const String leftToRightIsolate = '\u2066', rightToLeftIsolate = '\u2067', closeIsolate = '\u2069';

  /// The [isolates] a paragraph built of the text from [start] to [end] holds at or before the text's character
  /// [upTo].
  int isolatesIn(int start, int end, int upTo) => isolates
      .where(
        (m) => m.at <= upTo && (m.mark == closeIsolate ? m.at > start && m.at <= end : m.at >= start && m.at < end),
      )
      .length;

  /// Whether any paragraph is a list item.
  late final bool anyList = styles.any((TextParagraphStyle p) => p.list != .none);

  /// Where to put indent placeholders: at paragraph starts and after an explicit line separator.
  late final List<int> indented = <int>[
    for (final (int paragraph, int start) in starts.indexed)
      if (styleOf(paragraph).indent > 0) start,
    for (int i = 0; i < text.length; i++)
      if (text.codeUnitAt(i) == textLineSeparator && styleOf(paragraphOf(i)).indent > 0) i + 1,
  ]..sort();

  /// Each list item's marker, by its paragraph ([listMarkers]); null for a plain paragraph.
  late final List<ListMarker?> markers = listMarkers(<TextParagraphStyle>[
    for (int p = 0; p < starts.length; p++) styleOf(p),
  ]);

  /// How far a list item's lines are set in a level: 1.5 em, and for numbers past nine [_digitStep] more a digit.
  late final double listStep =
      baseListStep + (hangingList && rightToLeft ? 0 : math.max(0, '$_mostNumber'.length - 1) * _digitStep);

  /// The width of one indentation level before extra digits.
  double get baseListStep => _listStepInEm * _fontSize;

  /// The width of one indentation level before extra digits, in ems.
  static const double _listStepInEm = 1.5;

  /// How far paragraph [paragraph]'s lines are set in: a level's [listStep] for each level of its list, one fewer
  /// while the markers hang; none for a plain paragraph.
  double indentOf(int paragraph) {
    final TextParagraphStyle style = styleOf(paragraph);
    return style.list == .none ? 0 : (style.level - (hangingList ? 1 : 0)) * listStep;
  }

  /// How far every line is set in: the least of the paragraphs'. Lines set in further move on by [extraIndentOf].
  late final double indent = starts.isEmpty
      ? 0
      : <double>[for (int p = 0; p < starts.length; p++) indentOf(p)].reduce(math.min);

  /// How much further than [indent] the line starting at the text's character [start] is set in.
  double extraIndentOf(int start) => indentOf(paragraphOf(start)) - indent;

  /// The most any paragraph is set in.
  late final double mostIndent = <double>[for (int p = 0; p < starts.length; p++) indentOf(p)].fold(0, math.max);

  /// Whether some lines are set in further than others.
  late final bool indentsDiffer = <int>[for (int p = 0; p < starts.length; p++) p]
      .any((int p) => indentOf(p) != indent);

  /// The highest number a numbered list's first level reaches, which sets every level's indent wider past nine.
  int get _mostNumber => <int>[
    for (final (int p, ListMarker? marker) in markers.indexed)
      if (marker case NumberMarker(:final count) when styleOf(p).level == 1) count,
  ].fold(1, math.max);

  /// What a list's indent grows by a digit: the advance of the font's glyph 48, the code of "0" taken as a glyph's
  /// number.
  double get _digitStep {
    final FontOutlines? outlines = _font?.outlines;
    if (outlines == null) return _figureWidth;
    return outlines.advance(48) * _fontSize / outlines.unitsPerEm;
  }

  /// A tabular figure's advance, as a number marker's digits are drawn.
  double get _figureWidth {
    final FontOutlines? outlines = _font?.outlines;
    final FontShaper? shaper = _font?.shaper;
    if (outlines == null || shaper == null) return 0.6 * _fontSize;
    final List<ShapedGlyph> zero = shaper.shape('0', features: listFigureFeatures);
    return outlines.advance(zero.first.glyph) * _fontSize / outlines.unitsPerEm;
  }
}
