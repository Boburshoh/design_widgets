import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Rect, Size, TextAffinity, TextDirection;

import 'package:flutter/foundation.dart' show immutable;

import 'font_outlines.dart';
import 'list_markers.dart';
import 'loaded_font.dart';
import 'paragraph_breaks.dart';
import 'placed_glyph.dart';
import 'text_resizing.dart';
import 'text_run.dart';
import 'text_typeset.dart';
import 'typography.dart';

/// A line's character range and position as drawn.
@immutable
final class DrawnTextLine {
  /// The character range and position of a line.
  const DrawnTextLine({required this.start, required this.end, required this.x, required this.baseline});

  /// The first UTF-16 offset in the line.
  final int start;

  /// The UTF-16 offset after the line's last character, including its line break.
  final int end;

  /// Where the first letter starts across the box.
  final double x;

  /// The baseline below the top of the box.
  final double baseline;

  @override
  bool operator ==(Object other) =>
      other is DrawnTextLine && start == other.start && end == other.end && x == other.x && baseline == other.baseline;

  @override
  int get hashCode => Object.hash(start, end, x, baseline);
}

/// The font and dimensions used to draw a character's run.
@immutable
final class DrawnLetterStyle {
  /// A drawn character's font, outlines, size and line height.
  const DrawnLetterStyle({
    required this.font,
    required this.outlines,
    required this.fontSize,
    required this.lineHeight,
  });

  /// The loaded font for the run, if available.
  final LoadedFont? font;

  /// The run's font outlines, if available.
  final FontOutlines? outlines;

  /// The drawn font size in logical pixels.
  final double fontSize;

  /// The height of the run's line in logical pixels.
  final double lineHeight;

  @override
  bool operator ==(Object other) =>
      other is DrawnLetterStyle &&
      font == other.font &&
      outlines == other.outlines &&
      fontSize == other.fontSize &&
      lineHeight == other.lineHeight;

  @override
  int get hashCode => Object.hash(font, outlines, fontSize, lineHeight);
}

/// Reads the placed text for this layout.
DrawnText drawnTextOf(LaidOutText layout, String text, VerticalTrim trim, VerticalTextAlign align) =>
    DrawnText._(layout, text, trim, align);

/// Read-only geometry for the render object's current text layout.
///
/// Caret and selection offsets count UTF-16 code units. Read this view while its render object retains the layout.
final class DrawnText {
  const DrawnText._(this._layout, this._text, this._trim, this._align);

  final LaidOutText _layout;
  final String _text;
  final VerticalTrim _trim;
  final VerticalTextAlign _align;

  Offset _origin(Size box) => _layout.origin(box, _trim, _align);

  /// The drawn character range, horizontal start and baseline of each line in [box].
  List<DrawnTextLine> linesIn(Size box) {
    final Offset origin = _origin(box);
    final List<int> starts = _layout.startsOfLines();
    return <DrawnTextLine>[
      for (final (int i, int start) in starts.indexed)
        if (i + 1 >= starts.length || starts[i + 1] > start)
          DrawnTextLine(
            start: start,
            end: i + 1 < starts.length ? starts[i + 1] : _text.length,
            x: origin.dx + _layout.lineShift(i) + _layout.lineLeft(start, i) + _layout.alignmentShift(i),
            baseline: origin.dy + _layout.lineBaseline(i),
          ),
    ];
  }

  /// Returns the placed glyphs in source order, with their baseline starts in [box].
  ///
  /// A missing glyph has glyph ID 0 and occupies its usual advance without ink.
  /// With [cutOff], includes glyphs hidden by truncation.
  List<DrawnTextGlyph> glyphsIn(Size box, {bool cutOff = false}) => <DrawnTextGlyph>[
    for (final PlacedGlyph p in _layout.placesFrom(_origin(box), cutOff: cutOff))
      DrawnTextGlyph(glyph: p.glyph, character: p.character, at: p.at),
  ];

  /// The underline or strikethrough pieces as drawn in [box].
  List<Rect> decorationsIn(Size box) => _layout.decorationsFrom(_origin(box));

  /// The list marker glyphs and their baseline starts in [box].
  ///
  /// With [cutOff], includes the markers of lines hidden by truncation.
  List<MarkerGlyph> markersIn(Size box, {bool cutOff = false}) => _layout.markersFrom(_origin(box), cutOff: cutOff);

  /// The drawn style of the run at [character], or the base style when omitted.
  DrawnLetterStyle letterStyleAt([int? character]) {
    if (character == null || !_layout.mixed) {
      return DrawnLetterStyle(
        font: _layout.font,
        outlines: _layout.font?.outlines,
        fontSize: _layout.fontSize,
        lineHeight: _layout.lineHeight,
      );
    }
    final TextRun r = _layout.runAt(character);
    return DrawnLetterStyle(font: r.font, outlines: r.font?.outlines, fontSize: r.fontSize, lineHeight: r.lineHeight);
  }

  /// The normalized code points of the image glyph containing [character], or null for an outline glyph.
  List<int>? emojiPointsAt(int character) => _layout.emojiPointsAt(character);

  /// The outline ellipsis ending the last visible line in [box], if there is one.
  DrawnTextGlyph? ellipsisIn(Size box) => _layout.ellipsisFrom(_origin(box));

  List<DrawnTextLine> _caretLines(Size box) {
    final List<DrawnTextLine> lines = linesIn(box);
    if (_text.isEmpty || !textLineBreaks.contains(_text.codeUnitAt(_text.length - 1))) return lines;
    final Offset origin = _origin(box);
    final int last = lines.length;
    return <DrawnTextLine>[
      ...lines,
      DrawnTextLine(
        start: _text.length,
        end: _text.length,
        x: origin.dx + _layout.lineLeft(_text.length, last),
        baseline: origin.dy + _layout.lineBaseline(last),
      ),
    ];
  }

  int _lineOf(List<DrawnTextLine> lines, int offset) {
    int line = 0;
    for (final (int i, DrawnTextLine l) in lines.indexed) {
      if (l.start <= offset) line = i;
    }
    return line;
  }

  /// Returns the caret in [box] before the UTF-16 code unit at [offset].
  ///
  /// The caret follows the font's auto line height. At a wrap, upstream [affinity] places it on the earlier line.
  Rect caretIn(Size box, int offset, {TextAffinity affinity = TextAffinity.downstream}) {
    final Rect slot = gapIn(box, offset, affinity: affinity);
    final double baseline = slot.top + _layout.baselineInLine(_trim);
    return Rect.fromLTWH(slot.left, baseline.roundToDouble() - _layout.ascent, 0, _layout.autoLineHeight);
  }

  /// Returns the position of the gap in [box] before [offset], with its line's full height.
  Rect gapIn(Size box, int offset, {TextAffinity affinity = TextAffinity.downstream}) {
    offset = offset.clamp(0, _text.length);
    final List<DrawnTextLine> lines = _caretLines(box);
    int line = _lineOf(lines, offset);
    if (affinity == .upstream &&
        line > 0 &&
        offset == lines[line].start &&
        !textLineBreaks.contains(_text.codeUnitAt(offset - 1))) {
      line--;
    }
    final DrawnTextLine row = lines[line];
    final double top = row.baseline - _layout.baselineInLine(_trim);
    double x = row.x;
    final int last = _withoutBreak(row);
    final bool paragraphRtl = _layout.rightToLeftAt(row.start);
    final bool letterAfter = offset < last && offset >= row.start;
    if (paragraphRtl ||
        letterAfter && _measuredRightToLeft(offset) ||
        offset > row.start && _measuredRightToLeft(offset - 1)) {
      if (letterAfter) {
        if (_letterIn(box, offset, line) case final l?) x = l.rightToLeft ? l.right : l.left;
      } else if (!paragraphRtl) {
        x = _lineRightEdge(box, row, line);
      } else if (offset > row.start) {
        if (_letterIn(box, offset - 1, line) case final l?) x = l.rightToLeft ? l.left : l.right;
      }
      return Rect.fromLTWH(x, top, 0, _layout.lineHeight);
    }
    if (offset > lines[line].start) {
      final int index = _layout.index(offset - 1);
      final List<ui.TextBox> boxes = _layout.measure.getBoxesForRange(index, index + 1);
      bool ignoredSelector(int at) =>
          at >= 0 &&
          at < _text.length &&
          _layout.emojiPointsAt(at) == null &&
          (_text.codeUnitAt(at) == 0xFE0E || _text.codeUnitAt(at) == 0xFE0F);
      // An unconsumed presentation selector has zero width. Place its caret after the base glyph.
      final ui.GlyphInfo? info = _layout.measure.getGlyphInfoAt(index);
      final ui.TextRange? units = info?.graphemeClusterCodeUnitRange;
      if (units != null && units.end - units.start > 1 && !ignoredSelector(offset - 1)) {
        if (_letterIn(box, offset - 1, line) case final letter?) {
          return Rect.fromLTWH(letter.right, top, 0, _layout.lineHeight);
        }
      }
      final ui.Rect? grapheme =
          units != null && (units.end - units.start > 1 || ignoredSelector(offset) || ignoredSelector(offset - 1))
          ? info!.graphemeClusterLayoutBounds
          : null;
      if (boxes.isNotEmpty || grapheme != null) {
        final Offset origin = _origin(box);
        x =
            origin.dx +
            _layout.lineShift(line) +
            (grapheme?.right ?? boxes.last.right) +
            _layout.alignmentShift(line) +
            _layout.gridShift(index + 1, line);
      }
    }
    return Rect.fromLTWH(x, top, 0, _layout.lineHeight);
  }

  bool _measuredRightToLeft(int offset) =>
      _layout.measure.getGlyphInfoAt(_layout.index(offset))?.writingDirection == TextDirection.rtl;

  /// The visual end of a left-to-right line whose last logical letter is written right to left.
  double _lineRightEdge(Size box, DrawnTextLine row, int line) {
    double x = row.x;
    for (int at = row.start, end = _withoutBreak(row); at < end; at++) {
      if (_letterIn(box, at, line) case final l?) x = math.max(x, l.right);
    }
    return x;
  }

  /// Whether the glyph at the UTF-16 [offset] runs right to left in [box].
  bool letterRightToLeftAt(Size box, int offset) {
    final List<DrawnTextLine> lines = _caretLines(box);
    return _letterIn(box, offset, _lineOf(lines, offset))?.rightToLeft ?? false;
  }

  ({double left, double right, bool rightToLeft})? _letterIn(Size box, int offset, int line) {
    final ui.TextBox? letter = _layout.drawnBoxOf(offset, line);
    if (letter == null) return null;
    final double shift = _origin(box).dx;
    return (left: letter.left + shift, right: letter.right + shift, rightToLeft: letter.direction == TextDirection.rtl);
  }

  /// The line-height boxes in [box] for the UTF-16 range from [start] to [end].
  List<Rect> selectionIn(Size box, int start, int end) {
    start = start.clamp(0, _text.length);
    end = end.clamp(0, _text.length);
    if (start >= end) return const <Rect>[];
    final List<DrawnTextLine> lines = _caretLines(box);
    return <Rect>[
      for (final (int i, DrawnTextLine line) in lines.indexed)
        if (_layout.rightToLeftAt(line.start) || _hasRightToLeftLetters(line))
          ..._visualSelectionIn(box, line, i, start, end)
        else
          ?_leftToRightSelectionIn(box, line, start, end),
    ];
  }

  Rect? _leftToRightSelectionIn(Size box, DrawnTextLine line, int start, int end) {
    final int last = _withoutBreak(line);
    final bool goesOn = end > last && line.end > line.start && start < line.end;
    if (math.max(start, line.start) >= math.min(end, last) && !goesOn) return null;
    final Rect from = gapIn(box, math.max(start, line.start));
    final Rect to = gapIn(box, math.min(end, last), affinity: .upstream);
    return Rect.fromLTRB(from.left, from.top, goesOn ? math.max(box.width, to.left) : to.left, from.bottom);
  }

  bool _hasRightToLeftLetters(DrawnTextLine line) => _layout.measure
      .getBoxesForRange(_layout.index(line.start), _layout.index(_withoutBreak(line)))
      .any((ui.TextBox box) => box.direction == TextDirection.rtl);

  List<Rect> _visualSelectionIn(Size box, DrawnTextLine line, int index, int start, int end) {
    final int last = _withoutBreak(line);
    final List<({double left, double right})> spans = <({double left, double right})>[
      for (int o = math.max(start, line.start); o < math.min(end, last); o++)
        if (_letterIn(box, o, index) case final l?) (left: l.left, right: l.right),
    ]..sort((a, b) => a.left.compareTo(b.left));
    final double top = line.baseline - _layout.baselineInLine(_trim);
    if (end > last && line.end > line.start && start < line.end) {
      if (_layout.rightToLeftAt(line.start)) {
        spans.insert(0, (left: 0, right: spans.isEmpty ? 0 : spans.first.left));
      } else {
        final double last = spans.isEmpty ? _lineRightEdge(box, line, index) : spans.last.right;
        spans.add((left: last, right: math.max(last, box.width)));
      }
    }
    final List<Rect> out = <Rect>[];
    ({double left, double right})? run;
    for (final span in spans) {
      if (run != null && span.left - run.right < 0.5) {
        run = (left: run.left, right: math.max(run.right, span.right));
        continue;
      }
      if (run != null) out.add(Rect.fromLTRB(run.left, top, run.right, top + _layout.lineHeight));
      run = span;
    }
    if (run != null) out.add(Rect.fromLTRB(run.left, top, run.right, top + _layout.lineHeight));
    return out;
  }

  int _withoutBreak(DrawnTextLine line) => withoutTextLineBreaks(_text, line.start, line.end);
}
