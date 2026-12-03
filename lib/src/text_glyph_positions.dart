import 'dart:ui' as ui;

import 'code_point_at.dart';
import 'font_outlines.dart';
import 'font_shaping.dart';
import 'loaded_font.dart' show LoadedFontReading;
import 'paragraph_breaks.dart';
import 'text_run.dart';
import 'text_work_counts.dart';

/// A glyph's pen position, positioned offset and the cluster that supplies layout rounding.
typedef GlyphOrigin = ({double x, double dx, double dy, int anchor});

/// Where a character's box starts on the left, and which way it's written.
typedef GlyphStart = ({double left, ui.TextDirection direction});

/// The positions and line membership of glyphs in a measured paragraph.
abstract interface class GlyphPositions {
  /// The boxes for the UTF-16 range from [start] to [end].
  List<ui.TextBox> boxes(int start, int end);

  /// Where the first box of the character from [start] to [end] starts on the left, and which way it's written; null
  /// when it has no box.
  GlyphStart? startOf(int start, int end);

  /// The line containing [offset], if one does.
  int? lineAt(int offset);

  /// The measuring paragraph's grapheme at [offset].
  ui.GlyphInfo? graphemeAt(int offset);

  /// The boundaries of the line containing [offset].
  ui.TextRange lineRangeAt(int offset);
}

/// Glyph positions taken from a paragraph laid out by the text engine.
final class EngineGlyphPositions implements GlyphPositions {
  /// Uses boxes and line ranges from [paragraph], counting each question for boxes in [_counts] when given.
  const EngineGlyphPositions(this._paragraph, [this._counts]);

  final ui.Paragraph _paragraph;
  final TextWorkCounts? _counts;

  @override
  List<ui.TextBox> boxes(int start, int end) {
    _counts?.boxQueries++;
    return _paragraph.getBoxesForRange(start, end);
  }

  // The engine answers for one grapheme in a time that doesn't grow with the paragraph's lines; for a range's boxes
  // it goes through them all. A character that is a grapheme of its own has the grapheme's box.
  @override
  GlyphStart? startOf(int start, int end) {
    _counts?.glyphQueries++;
    if (_paragraph.getGlyphInfoAt(start) case final ui.GlyphInfo glyph
        when glyph.graphemeClusterCodeUnitRange.start == start && glyph.graphemeClusterCodeUnitRange.end == end) {
      return (left: glyph.graphemeClusterLayoutBounds.left, direction: glyph.writingDirection);
    }
    final ui.TextBox? box = boxes(start, end).firstOrNull;
    return box == null ? null : (left: box.left, direction: box.direction);
  }

  @override
  int? lineAt(int offset) => _paragraph.getLineNumberAt(offset);

  @override
  ui.GlyphInfo? graphemeAt(int offset) => _paragraph.getGlyphInfoAt(offset);

  @override
  ui.TextRange lineRangeAt(int offset) => _paragraph.getLineBoundary(ui.TextPosition(offset: offset));
}

/// Font placements within the graphemes measured by the engine.
final class FontGlyphPositions implements GlyphPositions {
  /// Places the outlines in [shaped] using [engine]'s line positions for [text].
  FontGlyphPositions(this._engine, String text, List<(ShapedGlyph, TextRun)> shaped)
    : origins = List<GlyphOrigin?>.filled(shaped.length, null) {
    _findRightToLeftLigatures(text, shaped);
    _findSyllabicClusters(text, shaped);
    final Map<(bool, int), List<int>> groups = <(bool, int), List<int>>{};
    int? indicStart, indicLine;
    for (final (int i, (ShapedGlyph glyph, _)) in shaped.indexed) {
      if (shapeMetrics[glyph]?.indic == true) {
        final int? line = lineAt(glyph.cluster);
        if (indicStart == null || line != indicLine) {
          indicStart = glyph.cluster;
          indicLine = line;
        }
        (groups[(true, indicStart)] ??= <int>[]).add(i);
        continue;
      }
      indicStart = null;
      final int start = graphemeAt(glyph.cluster)?.graphemeClusterCodeUnitRange.start ?? glyph.cluster;
      (groups[(false, start)] ??= <int>[]).add(i);
    }
    for (final MapEntry<(bool, int), List<int>> group in groups.entries) {
      _placeGroup(text, shaped, group.value, indic: group.key.$1);
    }
  }

  final GlyphPositions _engine;
  final Map<int, ui.GlyphInfo> _ligatures = <int, ui.GlyphInfo>{};

  /// The outline origins in the order of the shaped glyphs.
  final List<GlyphOrigin?> origins;

  @override
  List<ui.TextBox> boxes(int start, int end) => _engine.boxes(start, end);

  @override
  GlyphStart? startOf(int start, int end) => _engine.startOf(start, end);

  @override
  int? lineAt(int offset) => _engine.lineAt(offset);

  @override
  ui.GlyphInfo? graphemeAt(int offset) => _ligatures[offset] ?? _engine.graphemeAt(offset);

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _mark = RegExp(r'\p{M}', unicode: true);

  /// A joined glyph can consume another letter even when the engine gives both separate boxes for editing.
  void _findRightToLeftLigatures(String text, List<(ShapedGlyph, TextRun)> shaped) {
    for (int i = 0; i < shaped.length; i++) {
      final (ShapedGlyph glyph, _) = shaped[i];
      final int start = glyph.cluster;
      if (glyph.xAdvance == 0) continue;
      int next = i + 1;
      while (next < shaped.length && shaped[next].$1.xAdvance == 0) {
        next++;
      }
      final int limit = next < shaped.length ? shaped[next].$1.cluster : text.length;
      int end = start + (codePointAt(text, start) > 0xFFFF ? 2 : 1);
      if (end >= limit ||
          _letter.matchAsPrefix(text, start) == null ||
          _engine.graphemeAt(start)?.writingDirection != ui.TextDirection.rtl) {
        continue;
      }
      bool joinsAnotherLetter = false;
      while (end < limit) {
        final bool letter = _letter.matchAsPrefix(text, end) != null;
        if (!letter && _mark.matchAsPrefix(text, end) == null) break;
        joinsAnotherLetter |= letter;
        end += codePointAt(text, end) > 0xFFFF ? 2 : 1;
      }
      if (!joinsAnotherLetter) continue;
      final List<ui.TextBox> boxes = _engine.boxes(start, end);
      if (boxes.isEmpty || boxes.first.direction != ui.TextDirection.rtl) continue;
      final ui.Rect bounds = boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
      final ui.GlyphInfo whole = ui.GlyphInfo(bounds, ui.TextRange(start: start, end: end), ui.TextDirection.rtl);
      for (int offset = start; offset < end; offset++) {
        _ligatures[offset] = whole;
      }
    }
  }

  void _findSyllabicClusters(String text, List<(ShapedGlyph, TextRun)> shaped) {
    for (int index = 0; index < shaped.length;) {
      final ShapedGlyph first = shaped[index++].$1;
      if (shapeMetrics[first]?.indic != true) continue;
      final int start = first.cluster;
      while (index < shaped.length && shaped[index].$1.cluster == start) {
        index++;
      }
      int end = index == shaped.length ? text.length : shaped[index].$1.cluster;
      if (end - start < 2) continue;
      final ui.GlyphInfo? engine = _engine.graphemeAt(start);
      if (engine == null || engine.writingDirection != .ltr || engine.graphemeClusterCodeUnitRange.end >= end) {
        continue;
      }
      final int lineEnd = _engine.lineRangeAt(start).end;
      if (lineEnd > start && lineEnd < end) end = lineEnd;
      while (end > start && textLineBreaks.contains(text.codeUnitAt(end - 1))) {
        end--;
      }
      if (engine.graphemeClusterCodeUnitRange.end >= end) continue;
      final List<ui.TextBox> boxes = _engine.boxes(start, end);
      if (boxes.isEmpty) continue;
      final ui.Rect bounds = boxes.map((ui.TextBox box) => box.toRect()).reduce((a, b) => a.expandToInclude(b));
      final ui.GlyphInfo cluster = ui.GlyphInfo(bounds, ui.TextRange(start: start, end: end), .ltr);
      for (int offset = start; offset < end; offset++) {
        _ligatures[offset] = cluster;
      }
    }
  }

  @override
  ui.TextRange lineRangeAt(int offset) => _engine.lineRangeAt(offset);

  void _placeGroup(String text, List<(ShapedGlyph, TextRun)> shaped, List<int> group, {required bool indic}) {
    final (ShapedGlyph first, _) = shaped[group.first];
    final ui.GlyphInfo? grapheme = graphemeAt(first.cluster);
    final int end = first.cluster + (codePointAt(text, first.cluster) > 0xFFFF ? 2 : 1);
    final GlyphStart? box = startOf(first.cluster, end);
    final double? left =
        (!indic && group.length == 1 && !_ligatures.containsKey(first.cluster) ? box?.left : null) ??
        grapheme?.graphemeClusterLayoutBounds.left ??
        box?.left;
    if (left == null) return;
    final bool rtl = (grapheme?.writingDirection ?? box?.direction) == ui.TextDirection.rtl;
    double pen = left;
    for (final int i in rtl ? group.reversed : group) {
      final (ShapedGlyph glyph, TextRun run) = shaped[i];
      final FontOutlines? outlines = run.font?.outlines;
      if (outlines == null || run.emoji != null) {
        origins[i] = (x: pen, dx: 0, dy: 0, anchor: first.cluster);
        pen += run.fontSize;
        continue;
      }
      final double em = run.fontSize / outlines.unitsPerEm;
      final offsets = shapeMetrics[glyph];
      // The engine box is a pen position. Placement is independent of the advances already in those boxes.
      origins[i] = (
        x: pen,
        dx: (offsets?.dx ?? glyph.xOffset + outlines.gridDelta(glyph.xOffset)) * em,
        dy: -(offsets?.dy ?? glyph.yOffset + outlines.gridDelta(glyph.yOffset)) * em,
        anchor: first.cluster,
      );
      final double advance = indic
          ? roundedPositionedAdvance(outlines, glyph.glyph, glyph.xAdvance)
          : glyph.xAdvance + outlines.gridDelta(glyph.xAdvance);
      pen += advance * em + run.letterSpacing;
    }
  }
}
