import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size, TextRange;

import 'paragraph_breaks.dart';
import 'text_hanging.dart';
import 'text_paragraphs.dart';
import 'text_resizing.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_tolerances.dart';
import 'typography.dart';

/// An auto-width text's width: the widest line, rounded up to whole pixels.
double wholePixelsUp(double width) => (width - wholePixelTolerance).ceilToDouble().clamp(0, double.infinity);

/// A line of a text of mixed styles as it's stacked: as tall as the tallest line height of the runs on it, its leading
/// split evenly around its runs' tallest ascent and deepest descent ([above]: how far below its top its baseline is),
/// its baseline its height below the last's.
final class StackedLine {
  /// The height and baseline of a line in a mixed text.
  const StackedLine({required this.height, required this.above, required this.baseline});

  /// The tallest line height among the line's runs.
  final double height;

  /// The distance between the line's top and its baseline.
  final double above;

  /// The baseline in the stack.
  final double baseline;
}

/// The dimensions and positions derived from a text's lines.
abstract base class TextLines {
  /// The lines of [runs]' text, in [paragraphs], their quotes and brackets [hanging] as it says, set as [layout] sets
  /// them.
  TextLines({required this._runs, required this._paragraphs, required this._hanging, required TypesetLayout layout})
    : _alignment = layout.alignmentShare;

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;

  /// How far across the room a line leaves it sits: 0 at the left, 0.5 centred, 1 at the right.
  final double _alignment;

  String get _text => _paragraphs.text;
  double get _lineHeight => _runs.base.lineHeight;

  /// Where each line starts when lines are drawn apart: the text engine spaces lines by whole pixels, the line height
  /// may not be whole; and lines may need moving across, see [shifts].
  List<int>? get starts;

  /// How far across each line is moved from where the engine aligns it, while lines are drawn apart; null for none. The
  /// engine aligns a line that wraps at a space without the spacing after its last letter; it's aligned with that
  /// spacing, as no other line is.
  List<double>? get shifts;

  /// Each line's top below the first's, while paragraphs are spaced; null when lines are a line height apart.
  List<double>? get tops;

  /// The lines of the measuring paragraph's layout.
  int get count;

  /// The first line's baseline in the measuring paragraph's layout, rounded to whole pixels.
  double get firstBaseline;

  /// How many lines are shown: all, or those truncation leaves.
  int get shown;

  /// Whether lines are cut off; the last shown then ends with an ellipsis.
  bool get truncated;

  /// The width justified lines stretch to: the box's, when it's fixed; null for none.
  double? get justifyTo;

  /// The box's width as laid out last.
  double get boxWidth;

  /// The width every paragraph is laid out at.
  double get layoutWidth;

  /// The widest line's letters, without the spacing after the last one, or the fixed width.
  double get width;

  /// How far across [line] is drawn from where the measuring paragraph aligns it.
  double lineShift(int line) => shifts?[line] ?? 0;

  /// How far below where the paragraphs are drawn line [line]'s baseline is.
  double lineBaseline(int line) => firstBaseline + lineTop(line);

  /// How far below the first line's top [line]'s top is: a line height a line, and the paragraph spacing after each
  /// paragraph; a line past the last, where a caret stands after a final line break, after the last's.
  double lineTop(int line) {
    if (_runs.mixed) {
      final List<StackedLine> lines = stackedLines;
      final int i = math.min(line, lines.length - 1);
      return lines[i].baseline - lines.first.baseline;
    }
    final List<double>? tops = this.tops;
    if (tops == null || tops.isEmpty) return line * _lineHeight;
    if (line < tops.length) return tops[line];
    return tops.last +
        (line - tops.length + 1) * (_lineHeight + _paragraphs.styleOf(_paragraphs.starts.length - 1).spacing);
  }

  /// A mixed text's lines as they're stacked.
  List<StackedLine> get stackedLines => stackLines();

  /// Stacks a mixed text's lines from their run metrics, with paragraph spacing when [includeParagraphSpacing].
  List<StackedLine> stackLines({bool includeParagraphSpacing = true}) {
    final List<int> starts = this.starts ?? const <int>[0];
    final List<StackedLine> lines = <StackedLine>[];
    for (int i = 0; i < starts.length; i++) {
      final int from = starts[i], to = math.max(i + 1 < starts.length ? starts[i + 1] : _text.length, from + 1);
      double height = 0, ascent = 0, descent = 0;
      for (final TextRun r in _runs.runs) {
        if (r.end <= from || r.start >= to) continue;
        height = math.max(height, r.lineHeight);
        ascent = math.max(ascent, r.ascent);
        descent = math.max(descent, r.descent);
      }
      final double above = (height - ascent - descent) / 2 + ascent;
      final double spacing = includeParagraphSpacing ? _spaceAfterLine(starts, i - 1) : 0;
      final double baseline = lines.isEmpty ? above : lines.last.baseline + height + spacing;
      lines.add(StackedLine(height: height, above: above, baseline: baseline));
    }
    return lines;
  }

  /// From the box's top to the last line's end: its baseline when trimmed to cap height.
  double contentHeight(VerticalTrim trim, {int? lineCount}) {
    final int visible = lineCount ?? shown;
    if (_runs.mixed) {
      final List<StackedLine> lines = stackedLines;
      final StackedLine last = lines[math.min(visible, lines.length) - 1];
      return switch (trim) {
        .standard => last.baseline + last.height - last.above,
        .capHeightToBaseline => last.baseline - lines.first.above + _runs.capHeight,
      };
    }
    final double spacing = tops == null ? 0 : lineTop(visible - 1) - (visible - 1) * _lineHeight;
    return switch (trim) {
      .standard => visible * _lineHeight + spacing,
      .capHeightToBaseline => (visible - 1) * _lineHeight + spacing + _runs.capHeight,
    };
  }

  /// How tall a box that follows the lines is: their [contentHeight] in whole pixels, a mixed text's rounded up; a
  /// mixed text truncation cuts keeps its lines' height as it is.
  double boxHeight(VerticalTrim trim) => switch (_runs.mixed) {
    true when truncated => contentHeight(trim),
    true => wholePixelsUp(contentHeight(trim)),
    false => contentHeight(trim).roundToDouble(),
  };

  /// Where the paragraphs are drawn in a [box] so the first baseline sits where the line height and trim put it.
  Offset origin(Size box, VerticalTrim trim, VerticalTextAlign vertical) {
    final double content = contentHeight(trim);
    final double top = switch (vertical) {
      .middle => (box.height - content) / 2,
      .bottom => box.height - content,
      .top => 0,
    };
    // Each line's leading splits evenly around the font's ascent and descent.
    final double baseline = switch (trim) {
      .standard when _runs.mixed => stackedLines.first.above,
      .standard => _runs.baselineInLine(.standard),
      .capHeightToBaseline => _runs.capHeight,
    };
    return Offset(originX(box.width), top + baseline - firstBaseline);
  }

  /// Where the paragraphs are drawn across in a box [width] wide. Each line aligns by its letters, without the spacing
  /// after the last one, which the engine counts in; it starts left-aligned lines half a spacing in. A text running
  /// right to left is set in on its right.
  double originX(double width) =>
      (_paragraphs.rightToLeft ? 0 : _paragraphs.indent) +
      (_alignment == 0
          ? -_runs.base.letterSpacing / 2
          : _alignment * (width - _paragraphs.indent - layoutWidth + _runs.base.letterSpacing));

  /// How far the line starting at [start] moves to align beside its item's indent.
  /// [originX] already applies the least indent on the first paragraph's starting side.
  double indentShiftOf(int start) {
    final double indent = _paragraphs.indentOf(_paragraphs.paragraphOf(start));
    return (_hanging.listOnRight(start) ? 0 : indent) -
        (_paragraphs.rightToLeft ? 0 : _paragraphs.indent) -
        _alignment * (indent - _paragraphs.indent);
  }

  /// Where the letters' ink can reach when drawn at [at].
  Rect ink(Offset at) {
    final double top = _runs.mixed ? firstBaseline - stackedLines.first.above : 0;
    final double largest = _runs.runs.map((TextRun run) => run.fontSize).fold(_runs.base.fontSize, math.max);
    return (at.translate(-_paragraphs.mostIndent - _hanging.starts.values.fold<double>(0, math.max), top) &
            Size(
              width + _paragraphs.mostIndent + _hanging.ends.values.fold<double>(0, math.max),
              contentHeight(.standard),
            ))
        .inflate(largest / 2);
  }

  /// Where each drawn paragraph's text starts and ends: one for the whole text, or one a line. The lines past [shown]
  /// aren't drawn.
  List<TextRange> ranges() {
    final List<int>? starts = this.starts;
    if (starts == null) return <TextRange>[TextRange(start: 0, end: _text.length)];
    return <TextRange>[
      for (int i = 0; i < math.min(starts.length, shown); i++)
        TextRange(
          start: starts[i],
          end: withoutLineEnd(starts[i], i + 1 < starts.length ? starts[i + 1] : _text.length),
        ),
    ];
  }

  /// Where the line from [start] to [end] ends without its break. The CR of CR LF keeps its blank advance.
  int withoutLineEnd(int start, int end) =>
      end - start >= 2 && isPairedCarriageReturn(_text, end - 2) ? end - 1 : withoutTextLineBreaks(_text, start, end);

  /// The space after line [i] of those starting at [starts]: its paragraph's, when the line ends it.
  double _spaceAfterLine(List<int> starts, int i) =>
      i + 1 < starts.length && starts[i + 1] > 0 && _paragraphs.starts.contains(starts[i + 1])
      ? _paragraphs.styleOf(_paragraphs.paragraphOf(starts[i])).spacing
      : 0;

  /// Each line's top below the first's, further after each line that ends a paragraph by the space after it.
  List<double> topsOf(List<int> starts) {
    final List<double> tops = <double>[];
    double top = 0;
    for (int i = 0; i < starts.length; i++) {
      tops.add(top);
      top += _lineHeight + _spaceAfterLine(starts, i);
    }
    return tops;
  }
}
