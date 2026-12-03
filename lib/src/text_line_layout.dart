import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'text_lines.dart';
import 'text_pieces.dart';

/// A line's source range and position in a line layout.
@immutable
final class TextLayoutLine {
  /// The characters and geometry of one line.
  const TextLayoutLine({
    required this.start,
    required this.end,
    required this.top,
    required this.baseline,
    required this.shift,
  });

  /// The first UTF-16 offset on the line.
  final int start;

  /// The UTF-16 offset after the last character, including the line break.
  final int end;

  /// The line's top, relative to the first line's top.
  final double top;

  /// The baseline relative to the paragraph origin.
  final double baseline;

  /// The horizontal adjustment from the engine's aligned position.
  final double shift;

  @override
  bool operator ==(Object other) =>
      other is TextLayoutLine &&
      start == other.start &&
      end == other.end &&
      top == other.top &&
      baseline == other.baseline &&
      shift == other.shift;

  @override
  int get hashCode => Object.hash(start, end, top, baseline, shift);
}

/// The line breaks, placements and dimensions for one layout of a text.
@immutable
final class TextLineLayout extends TextLines {
  /// The final values read from the measuring paragraph and the line breaking passes.
  TextLineLayout({
    required super.runs,
    required super.paragraphs,
    required super.hanging,
    required super.layout,
    required this.pieces,
    required List<int> lineStarts,
    required this.textLength,
    required List<int>? starts,
    required List<double>? shifts,
    required List<double>? tops,
    required this.count,
    required this.firstBaseline,
    required this.shown,
    required this.truncated,
    required this.justifyTo,
    required this.boxWidth,
    required this.layoutWidth,
    required this.width,
  }) : starts = starts == null ? null : List<int>.unmodifiable(starts),
       shifts = shifts == null ? null : List<double>.unmodifiable(shifts),
       tops = tops == null ? null : List<double>.unmodifiable(tops),
       lineStarts = List<int>.unmodifiable(lineStarts);

  /// The text with the breaks used in this layout.
  final TextPieces pieces;

  /// The start offset of every line of the measuring paragraph.
  final List<int> lineStarts;

  /// The length of the laid-out text in UTF-16 code units.
  final int textLength;

  @override
  final List<int>? starts;
  @override
  final List<double>? shifts;
  @override
  final List<double>? tops;
  @override
  final int count;
  @override
  final double firstBaseline;
  @override
  final int shown;
  @override
  final bool truncated;
  @override
  final double? justifyTo;
  @override
  final double boxWidth;
  @override
  final double layoutWidth;
  @override
  final double width;

  @override
  late final List<StackedLine> stackedLines = List<StackedLine>.unmodifiable(stackLines());

  /// The lines of the measuring paragraph, including any hidden by truncation.
  late final List<TextLayoutLine> lines = List<TextLayoutLine>.unmodifiable(<TextLayoutLine>[
    for (final (int i, int start) in lineStarts.indexed)
      TextLayoutLine(
        start: start,
        end: i + 1 < lineStarts.length ? lineStarts[i + 1] : textLength,
        top: lineTop(i),
        baseline: lineBaseline(i),
        shift: lineShift(i),
      ),
  ]);

  /// The text's ink bounds relative to the paragraph origin.
  late final Rect localInk = ink(Offset.zero);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextLineLayout &&
          listEquals(lines, other.lines) &&
          listEquals(starts, other.starts) &&
          listEquals(pieces.forced, other.pieces.forced) &&
          count == other.count &&
          shown == other.shown &&
          truncated == other.truncated &&
          justifyTo == other.justifyTo &&
          boxWidth == other.boxWidth &&
          width == other.width &&
          layoutWidth == other.layoutWidth &&
          localInk == other.localInk;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(lines),
    starts == null ? null : Object.hashAll(starts!),
    Object.hashAll(pieces.forced),
    count,
    shown,
    truncated,
    justifyTo,
    boxWidth,
    width,
    layoutWidth,
    localInk,
  );
}
