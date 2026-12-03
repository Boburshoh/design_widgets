import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart' show TextDirection;

import 'code_point_at.dart';
import 'font_outlines.dart';
import 'font_shaping.dart';
import 'loaded_font.dart';
import 'paragraph_breaks.dart';
import 'text_glyph_positions.dart';
import 'text_hanging.dart';
import 'text_paragraphs.dart';
import 'text_pieces.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_tolerances.dart';
import 'text_work_counts.dart';
import 'variable_font_axes.dart';

/// How much further each glyph of a paragraph starts on the layout grid than the engine puts it, by its first
/// character; how much longer each line is, by line; and that without the spaces ending each line, by line.
final class GridRoundings {
  /// The rounded adjustments for glyphs and lines.
  GridRoundings({
    required Map<int, double> before,
    required Map<int, double> lines,
    required Map<int, double> aligned,
    required Map<int, double> stretches,
  }) : before = Map<int, double>.unmodifiable(before),
       lines = Map<int, double>.unmodifiable(lines),
       aligned = Map<int, double>.unmodifiable(aligned),
       stretches = Map<int, double>.unmodifiable(stretches);

  /// The adjustment before each glyph, by its first character.
  final Map<int, double> before;

  /// The total adjustment for each line, by line index.
  final Map<int, double> lines;

  /// The adjustment for each line excluding trailing spaces, by line index.
  final Map<int, double> aligned;

  /// The justification adjustment of each glyph, by cluster.
  final Map<int, double> stretches;
}

/// A text's shaped runs and the kernings measured for its pairs of letters, shared by layouts at different widths.
final class TextShapeCache {
  /// Counts the shaper and engine's work on the text.
  TextShapeCache(this._counts);

  final TextWorkCounts _counts;

  /// The kerning of each pair of letters with its font at its default place on its axes, by the pair, and by its
  /// run's start in a text of several runs.
  final Map<String, double?> _defaultKernings = <String, double?>{};
  final Map<TextRun, Map<(ui.TextRange, bool), List<ShapedGlyph>>> _shaped =
      Map<TextRun, Map<(ui.TextRange, bool), List<ShapedGlyph>>>.identity();

  List<ShapedGlyph> _shape(
    String text,
    TextRun run,
    FontShaper shaper,
    Map<String, bool> features,
    ui.TextRange range, {
    required bool continueJoining,
    required List<int> fillBoundaries,
  }) => (_shaped[run] ??= <(ui.TextRange, bool), List<ShapedGlyph>>{}).putIfAbsent((range, continueJoining), () {
    _counts.shapes++;
    final List<ShapedGlyph> glyphs = shapeFontRun(
      shaper,
      text,
      range.start,
      range.end,
      features,
      continueJoining: continueJoining,
      fillBoundaries: fillBoundaries,
    );
    _counts.lookups += shapeMetrics[glyphs]?.lookups ?? 0;
    return glyphs;
  });
}

/// A text's advances as a design lays them out: each glyph's rounded to the layout grid, the kerning after it rounded
/// with it, and each justified line's spaces stretched to its box; and how far that moves each glyph and line from
/// where the engine puts them.
final class TextAdvances {
  static const int _advanceGridSteps = 1024;

  /// The advances from [measure]'s glyph positions, justified to [justifyTo] when set.
  TextAdvances({
    required this._runs,
    required this._paragraphs,
    required this._pieces,
    required this._justifyTo,
    required this._measure,
    required this._shapeCache,
    this._lineStarts = const <int>[],
    required TypesetLayout layout,
  }) : _alignment = layout.alignmentShare,
       _hangingPunctuation = layout.hangingPunctuation;

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextPieces _pieces;
  final double? _justifyTo;
  final GlyphPositions _measure;
  final TextShapeCache _shapeCache;
  final List<int> _lineStarts;
  final double _alignment;
  final bool _hangingPunctuation;
  final Map<(GlyphPositions, String, bool?, ui.TextRange), GridRoundings?> _roundings = {};
  final Map<ui.TextRange, List<(ShapedGlyph, TextRun)>?> _placedShapes = {};

  String get _text => _paragraphs.text;

  /// The glyphs in a [range] of the original text, with clusters indexed into its engine paragraph.
  List<(ShapedGlyph, TextRun)>? shapedIn(ui.TextRange range) => _placedShapes.putIfAbsent(range, () => _shape(range));

  /// The font's glyph origins on top of the measuring paragraph's boxes.
  FontGlyphPositions positioned(GlyphPositions paragraph, String text, List<(ShapedGlyph, TextRun)> shaped) =>
      FontGlyphPositions(paragraph, text, shaped);

  List<(ShapedGlyph, TextRun)>? _shape(ui.TextRange range) {
    if (!_runs.drawable) return null;
    final List<(ShapedGlyph, TextRun)> out = <(ShapedGlyph, TextRun)>[];
    final int first = _pieces.firstIndexOf(range.start);
    for (final (TextRun run, int end, List<int> fillBoundaries) in _shapingRuns()) {
      final int from = math.max(run.start, range.start), to = math.min(end, range.end);
      if (from >= to) continue;
      final int cluster = _pieces.index(from) - first;
      if (run.emoji != null || run.missing) {
        final double advance = run.missing ? run.font!.outlines!.advance(0) : 0;
        out.add((ShapedGlyph(glyph: 0, cluster: cluster, xAdvance: advance, xOffset: 0, yOffset: 0), run));
        continue;
      }
      for (final ui.TextRange fragment in _lineFragments(from, to)) {
        if (!_collectGlyphs(run, end, fillBoundaries, fragment, first, out)) return null;
      }
    }
    return out;
  }

  /// Adjacent runs with the same shaping settings, keeping the boundaries where their glyphs change paint.
  Iterable<(TextRun, int, List<int>)> _shapingRuns() sync* {
    final List<TextRun> runs = _runs.mixed ? _runs.runs : <TextRun>[_runs.base];
    int start = 0;
    while (start < runs.length) {
      final TextRun first = runs[start];
      final List<int> fillBoundaries = <int>[];
      int end = start + 1;
      while (end < runs.length && TextRun.shapedTogether(first, runs[end])) {
        if (!listEquals(runs[end - 1].fill, runs[end].fill)) fillBoundaries.add(runs[end].start);
        end++;
      }
      yield (first, runs[end - 1].end, fillBoundaries);
      start = end;
    }
  }

  Iterable<ui.TextRange> _lineFragments(int from, int to) sync* {
    int low = 0, high = _lineStarts.length;
    while (low < high) {
      final int middle = (low + high) >> 1;
      if (_lineStarts[middle] <= from) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    int start = from;
    for (int i = low; i < _lineStarts.length && _lineStarts[i] < to; i++) {
      final int end = _lineStarts[i];
      if (end == start) continue;
      yield ui.TextRange(start: start, end: end);
      start = end;
    }
    yield ui.TextRange(start: start, end: to);
  }

  bool _collectGlyphs(
    TextRun run,
    int end,
    List<int> fillBoundaries,
    ui.TextRange fragment,
    int first,
    List<(ShapedGlyph, TextRun)> out,
  ) {
    final (List<ShapedGlyph>, int)? shaped = _shapeRun(run, end, fillBoundaries, fragment);
    final FontOutlines? outlines = run.font!.outlines;
    if (shaped == null || outlines == null) return false;
    final (List<ShapedGlyph> glyphs, int start) = shaped;
    for (int i = _lowerCluster(glyphs, fragment.start - start); i < glyphs.length; i++) {
      final ShapedGlyph glyph = glyphs[i];
      final int character = start + glyph.cluster;
      if (character >= fragment.end) break;
      if (glyph.glyph != 0 && !outlines.canDraw(glyph.glyph)) return false;
      final ShapedGlyph placed = ShapedGlyph(
        glyph: glyph.glyph,
        cluster: _pieces.index(character) - first,
        xAdvance: glyph.xAdvance,
        xOffset: glyph.xOffset,
        yOffset: glyph.yOffset,
      );
      if (shapeMetrics[glyph] case final offsets?) shapeMetrics[placed] = offsets;
      if (shapeSyllable[glyph] case (final int from, final int to)) {
        shapeSyllable[placed] = (start + from, start + to);
      }
      out.add((placed, _runs.runOf(character)));
    }
    return true;
  }

  (List<ShapedGlyph>, int)? _shapeRun(TextRun run, int end, List<int> fillBoundaries, ui.TextRange line) {
    final int from = line.start, to = line.end;
    final FontShaper shaper = run.font!.shaper!;
    final Map<String, bool> features = <String, bool>{
      for (final String tag in run.featuresOff) tag: false,
      for (final String tag in run.featuresOn) tag: true,
    };
    final String fragment = _text.substring(from, to);
    if (ShapingPlan.forText(fragment).requiresEngine(shaper, fragment)) return null;
    final int start = run.start;
    final ui.TextRange whole = ui.TextRange(start: start, end: end);
    List<ShapedGlyph> shape(ui.TextRange range, {required bool continueJoining}) => _shapeCache._shape(
      _text,
      run,
      shaper,
      features,
      range,
      continueJoining: continueJoining,
      fillBoundaries: fillBoundaries,
    );
    final List<ShapedGlyph> glyphs = shape(whole, continueJoining: true);
    if (!_splitsGlyph(whole, glyphs, from) && !_splitsGlyph(whole, glyphs, to)) return (glyphs, start);
    return (shape(line, continueJoining: false), from);
  }

  /// A line boundary without a glyph of its own can fall inside a ligature.
  bool _splitsGlyph(ui.TextRange run, List<ShapedGlyph> glyphs, int boundary) {
    if (boundary <= run.start || boundary >= run.end || textLineBreaks.contains(_text.codeUnitAt(boundary))) {
      return false;
    }
    final int cluster = boundary - run.start;
    final int next = _lowerCluster(glyphs, cluster);
    return next > 0 && (next == glyphs.length || glyphs[next].cluster != cluster);
  }

  /// The first glyph whose cluster is at or after [start] in the run.
  static int _lowerCluster(List<ShapedGlyph> glyphs, int start) {
    int low = 0, high = glyphs.length;
    while (low < high) {
      final int middle = (low + high) >> 1;
      if (glyphs[middle].cluster < start) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// How much further each glyph of [paragraph] starts on the layout grid (by its first character), and how much longer
  /// each line is (by line): each advance is rounded to whole font units, then to 1/1024 of the em (see
  /// [FontOutlines.gridAdvanceDelta]); null for a font without outlines.
  GridRoundings? roundings(GlyphPositions paragraph, String text, {bool? endsParagraph, ui.TextRange? range}) {
    final ui.TextRange source = range ?? ui.TextRange(start: 0, end: _text.length);
    return _roundings.putIfAbsent((
      paragraph,
      text,
      endsParagraph,
      source,
    ), () => _round(paragraph, text, endsParagraph, source));
  }

  GridRoundings? _round(GlyphPositions paragraph, String text, bool? endsParagraph, ui.TextRange range) {
    final List<(ShapedGlyph, TextRun)>? shaped = shapedIn(range);
    if (shaped == null) return null;
    _shapeCache._counts.roundings++;
    final Map<int, double> before = <int, double>{}, lines = <int, double>{}, aligned = <int, double>{};
    final Map<int, double> widthDeltas = _syllabicWidthDeltas(paragraph, text, shaped);
    final Map<int, double> trackedGraphemes = _trackedGraphemeDeltas(paragraph, shaped);
    final GlyphPositions positions = paragraph is FontGlyphPositions || !_paragraphs.holdsRightToLeft
        ? paragraph
        : positioned(paragraph, text, shaped);
    for (final int i in _drawnOrder(paragraph, shaped)) {
      final (ShapedGlyph g, TextRun r) = shaped[i];
      final FontOutlines outlines = r.font!.outlines!;
      final double scale = r.fontSize / outlines.unitsPerEm;
      final int line = paragraph.lineAt(g.cluster) ?? 0;
      final double run = lines[line] ?? 0;
      before.putIfAbsent(g.cluster, () => run);
      if (shapeMetrics[g]?.indic == true) {
        lines[line] = run + (_roundedAdvance(outlines, g) - g.xAdvance) * scale + (widthDeltas[i] ?? 0);
        if (text[g.cluster].trim().isNotEmpty) aligned[line] = lines[line]!;
        continue;
      }
      if (trackedGraphemes[i] case final double delta) {
        aligned[line] = lines[line] = run + delta;
        continue;
      }
      if (r.missing) continue;
      double delta = r.emoji == null ? outlines.gridAdvanceDelta(g.glyph) : 0;
      final double? shapedDelta =
          _rightToLeftAdvanceDelta(positions, text, g, r, outlines, scale) ??
          _splitLigatureAdvanceDelta(paragraph, text, g, r, outlines, scale);
      // Kerning stays within what the engine shapes as one: runs apart only in their paint or decoration.
      if ((i + 1 < shaped.length ? shaped[i + 1] : null) case (final ShapedGlyph next, final TextRun nextRun)
          when shapedDelta == null && TextRun.shapedTogether(nextRun, r)) {
        final double? kerning = _kerning(paragraph, r, g, next, line);
        if (kerning != null) {
          // A variable font's kerning is rounded as two: the font's own, at its default place, to whole units and
          // the grid, and how its place changes that, to the grid alone.
          final double? own = _defaultKerning(text, r, g, next);
          if (r.font!.outlines == null) return null;
          delta += own == null
              ? outlines.gridDelta(kerning)
              : outlines.gridDelta(own) + outlines.gridDelta(kerning - own, whole: false);
        }
      }
      lines[line] = run + (shapedDelta ?? delta * scale);
      // A line is aligned without the spaces ending it, so their rounding doesn't move it.
      if (text[g.cluster].trim().isNotEmpty) aligned[line] = lines[line]!;
    }
    final double? width = _justifyTo;
    final Map<int, double> stretches = width == null
        ? const <int, double>{}
        : _justify(positions, text, shaped, before, lines, width, range.start, endsParagraph: endsParagraph);
    return GridRoundings(before: before, lines: lines, aligned: aligned, stretches: stretches);
  }

  /// The correction for the measuring paragraph's spacing in a grapheme that draws multiple glyphs.
  Map<int, double> _trackedGraphemeDeltas(GlyphPositions paragraph, List<(ShapedGlyph, TextRun)> shaped) {
    final Map<int, double> deltas = <int, double>{};
    for (int i = 0; i + 1 < shaped.length; i++) {
      final (ShapedGlyph first, TextRun run) = shaped[i];
      if (run.letterSpacing == 0 || run.missing || run.emoji != null || shapeMetrics[first]?.indic == true) continue;
      final ui.GlyphInfo? info = paragraph.graphemeAt(first.cluster);
      if (info == null || shaped[i + 1].$1.cluster >= info.graphemeClusterCodeUnitRange.end) continue;
      double width = 0;
      int end = i;
      for (; end < shaped.length; end++) {
        final (ShapedGlyph glyph, TextRun style) = shaped[end];
        if (glyph.cluster >= info.graphemeClusterCodeUnitRange.end) break;
        final FontOutlines font = style.font!.outlines!;
        width += roundedPositionedAdvance(font, glyph.glyph, glyph.xAdvance) * style.fontSize / font.unitsPerEm;
        width += style.letterSpacing;
        deltas[end] = 0;
      }
      i = end - 1;
      deltas[i] = width - info.graphemeClusterLayoutBounds.width;
    }
    return deltas;
  }

  /// Replaces an unsplit measuring syllable's width and puts one tracking share after each glyph.
  Map<int, double> _syllabicWidthDeltas(GlyphPositions paragraph, String text, List<(ShapedGlyph, TextRun)> shaped) {
    final Map<int, double> deltas = <int, double>{};
    for (int i = 0; i < shaped.length;) {
      final int start = i++;
      final (ShapedGlyph first, TextRun run) = shaped[start];
      final metrics = shapeMetrics[first];
      if (metrics?.indic != true || run.letterSpacing == 0 && metrics?.splitLigature != true) continue;
      final int line = paragraph.lineAt(first.cluster) ?? 0;
      while (i < shaped.length) {
        final (ShapedGlyph glyph, TextRun next) = shaped[i];
        if (shapeMetrics[glyph]?.indic != true ||
            !TextRun.shapedTogether(run, next) ||
            shapeSyllable[glyph] != shapeSyllable[first] ||
            paragraph.lineAt(glyph.cluster) != line) {
          break;
        }
        i++;
      }
      int end = math.min(
        i < shaped.length ? shaped[i].$1.cluster : text.length,
        paragraph.lineRangeAt(first.cluster).end,
      );
      while (end > first.cluster && textLineBreaks.contains(text.codeUnitAt(end - 1))) {
        end--;
      }
      final List<ui.TextBox> boxes = paragraph.boxes(first.cluster, end);
      if (boxes.isEmpty) continue;
      final double scale = run.fontSize / run.font!.outlines!.unitsPerEm;
      double width = (i - start) * run.letterSpacing;
      for (int at = start; at < i; at++) {
        width += shaped[at].$1.xAdvance * scale;
      }
      final double measured = boxes.fold(0, (double sum, ui.TextBox box) => sum + box.right - box.left);
      deltas[i - 1] = width - measured;
    }
    return deltas;
  }

  bool get _hasRightToLeftOrder =>
      _paragraphs.rightToLeft || _paragraphs.directionsDiffer || _paragraphs.holdsRightToLeft;

  /// Replaces the measured advance of a right-to-left grapheme with its shaped advance and tracking.
  double? _rightToLeftAdvanceDelta(
    GlyphPositions paragraph,
    String text,
    ShapedGlyph glyph,
    TextRun run,
    FontOutlines outlines,
    double scale,
  ) {
    if (glyph.xAdvance == 0 || !_paragraphs.holdsRightToLeft) return null;
    final int at = glyph.cluster;
    final ui.GlyphInfo? measured = paragraph.graphemeAt(at);
    if (measured == null || measured.writingDirection != TextDirection.rtl) return null;
    bool usesAdvanceAt(int index) =>
        index >= 0 && index < text.length && usesShapedRightToLeftAdvance(codePointAt(text, index));
    final bool wordSpace = text[at] == ' ' && (usesAdvanceAt(at - 1) || usesAdvanceAt(at + 1));
    if (!usesAdvanceAt(at) && !wordSpace) return null;
    final double width = measured.graphemeClusterLayoutBounds.width;
    // A hanging glyph can have a collapsed box with its advance intentionally left out.
    if (width <= glyphEdgeTolerance) return null;
    final double advance = _roundedAdvance(outlines, glyph) * scale;
    return advance + run.letterSpacing - width;
  }

  double _roundedAdvance(FontOutlines outlines, ShapedGlyph glyph) =>
      roundedPositionedAdvance(outlines, glyph.glyph, glyph.xAdvance);

  /// Replaces the measuring engine's share of a ligature with the advance of the glyph that takes its place.
  double? _splitLigatureAdvanceDelta(
    GlyphPositions paragraph,
    String text,
    ShapedGlyph glyph,
    TextRun run,
    FontOutlines outlines,
    double scale,
  ) {
    if (shapeMetrics[glyph]?.splitLigature != true || glyph.xAdvance == 0) return null;
    final int at = glyph.cluster;
    final int end = at + (codePointAt(text, at) > 0xFFFF ? 2 : 1);
    final ui.TextBox? box = paragraph.boxes(at, end).firstOrNull;
    return box == null ? null : _roundedAdvance(outlines, glyph) * scale + run.letterSpacing - (box.right - box.left);
  }

  /// The indexes of [shaped] in the order their rounded advances are added up: as they're drawn from the left, line by
  /// line, which differs from the letters' own order in a paragraph running right to left.
  Iterable<int> _drawnOrder(GlyphPositions paragraph, List<(ShapedGlyph, TextRun)> shaped) {
    final Iterable<int> logical = Iterable<int>.generate(shaped.length);
    if (!_hasRightToLeftOrder) return logical;
    double left(int c) {
      return paragraph.boxes(c, c + 1).firstOrNull?.left ??
          paragraph.graphemeAt(c)?.graphemeClusterLayoutBounds.left ??
          0;
    }

    final List<({int line, int index, double left})> keyed = <({int line, int index, double left})>[
      for (final (int i, (ShapedGlyph glyph, _)) in shaped.indexed)
        (line: paragraph.lineAt(glyph.cluster) ?? 0, index: i, left: left(glyph.cluster)),
    ];
    return (keyed..sort((a, b) {
          final int byLine = a.line.compareTo(b.line);
          if (byLine != 0) return byLine;
          final int byLeft = a.left.compareTo(b.left);
          return byLeft != 0 ? byLeft : a.index.compareTo(b.index);
        }))
        .map((k) => k.index);
  }

  /// Stretches each of [paragraph]'s lines but a paragraph's last to [width]: the room left after its last letter and
  /// that letter's spacing, each at its own run's size, is shared evenly by the spaces between its words, moving each
  /// glyph by the shares of the spaces before it.
  Map<int, double> _justify(
    GlyphPositions paragraph,
    String text,
    List<(ShapedGlyph, TextRun)> shaped,
    Map<int, double> before,
    Map<int, double> lines,
    double width,
    int sourceStart, {
    bool? endsParagraph,
  }) {
    final int sourceIndex = _pieces.firstIndexOf(sourceStart);
    final Map<int, double> stretched = <int, double>{};
    final Map<int, List<ShapedGlyph>> byLine = <int, List<ShapedGlyph>>{};
    final Map<int, TextRun> runOf = <int, TextRun>{};
    for (final (ShapedGlyph g, TextRun r) in shaped) {
      (byLine[paragraph.lineAt(g.cluster) ?? 0] ??= <ShapedGlyph>[]).add(g);
      runOf[g.cluster] = r;
    }
    bool blank(ShapedGlyph g) => text[g.cluster].trim().isEmpty;
    for (final MapEntry<int, List<ShapedGlyph>>(key: int line, value: List<ShapedGlyph> on) in byLine.entries) {
      final ui.TextRange range = paragraph.lineRangeAt(on.first.cluster);
      final bool lastOfParagraph =
          endsParagraph ??
          range.end >= text.length ||
              (range.end > 0 && paragraphBreakUnits.contains(text.codeUnitAt(range.end - 1))) ||
              paragraphBreakUnits.contains(text.codeUnitAt(range.end));
      final int lastInk = on.lastIndexWhere((ShapedGlyph g) => !blank(g));
      if (lastOfParagraph || lastInk < 0) continue;
      final List<int> spaces = <int>[
        for (int i = 0; i < lastInk; i++)
          if (blank(on[i])) on[i].cluster,
      ];
      if (spaces.isEmpty) continue;
      final bool rtl =
          _paragraphs.rightToLeftAt(_pieces.textIndex(sourceIndex + on.first.cluster)) &&
          on.any((g) => !blank(g) && paragraph.graphemeAt(g.cluster)?.writingDirection == TextDirection.rtl);
      final TextRun firstRun = runOf[on.first.cluster]!;
      final double? hung = _hungLineShift(text, on.first, firstRun);
      final bool trackedRtl = rtl && hung == null && (_runs.base.letterSpacing != 0 || firstRun.letterSpacing != 0);
      double? leftOf(int cluster) => rtl
          ? paragraph.graphemeAt(cluster)?.graphemeClusterLayoutBounds.left
          : paragraph.boxes(cluster, cluster + 1).firstOrNull?.left;
      double? endOf(ShapedGlyph glyph) {
        final double? left = leftOf(glyph.cluster);
        if (left == null) return null;
        final TextRun run = runOf[glyph.cluster]!;
        final FontOutlines outlines = run.font!.outlines!;
        final double advance = rtl
            ? _roundedAdvance(outlines, glyph)
            : outlines.advance(glyph.glyph) + outlines.gridAdvanceDelta(glyph.glyph);
        return left +
            (before[glyph.cluster] ?? 0) +
            advance * run.fontSize / outlines.unitsPerEm +
            (trackedRtl ? 0 : run.letterSpacing);
      }

      final Iterable<ShapedGlyph> ink = on.take(lastInk + 1).where((g) => g.xAdvance != 0 && !blank(g));
      final double? end = rtl ? ink.map(endOf).nonNulls.fold<double?>(null, _rightmost) : endOf(on[lastInk]);
      if (end == null) continue;
      // On a tracked right-to-left line the rounded trailing spaces start to the left of the first visual glyph.
      // Its origin stays fixed while the spaces between words take up the remaining room.
      final (double left, double leading) = trackedRtl ? _leftmost(ink, leftOf, before) : (0.0, 0.0);
      final double extra = trackedRtl
          ? width - (end - left - leading)
          : width +
                _runs.base.letterSpacing / 2 -
                end -
                (hung ?? -(firstRun.letterSpacing - _runs.base.letterSpacing) / 2);
      _spreadSpace(paragraph, on, lastInk, spaces, rtl ? leftOf : null, extra, leading, before, stretched);
      lines[line] = (lines[line] ?? 0) + extra;
    }
    return stretched;
  }

  double _rightmost(double? right, double current) => right == null ? current : math.max(right, current);

  /// Adds each interword space's share to the glyphs after it in visual order.
  void _spreadSpace(
    GlyphPositions paragraph,
    List<ShapedGlyph> glyphs,
    int lastInk,
    List<int> spaces,
    double? Function(int)? leftOf,
    double extra,
    double leading,
    Map<int, double> before,
    Map<int, double> stretched,
  ) {
    final int first = glyphs.first.cluster;
    final double? start = paragraph.boxes(first, first + 1).firstOrNull?.left;
    final Set<int> shifted = <int>{};
    for (final (int i, ShapedGlyph glyph) in glyphs.indexed) {
      final int cluster = glyph.cluster;
      if (leading != 0) {
        if (!shifted.add(cluster)) continue;
        before[cluster] = (before[cluster] ?? 0) - leading;
      }
      // A right-to-left line's trailing spaces stay to the left of its glyphs.
      if (i > lastInk && start != null) {
        final ui.TextBox? box = paragraph.boxes(cluster, cluster + 1).firstOrNull;
        if (box != null && box.right <= start + glyphEdgeTolerance) continue;
      }
      final double? left = leftOf?.call(cluster);
      final int shares = leftOf == null
          ? spaces.where((space) => space < cluster).length
          : spaces.where((space) {
              final double? at = leftOf(space);
              return at != null && left != null && at < left - glyphEdgeTolerance;
            }).length;
      final double shift = extra * shares / spaces.length;
      before[cluster] = (before[cluster] ?? 0) + shift;
      stretched[cluster] = shift;
    }
  }

  /// The measured edge and rounded offset of the first visually advancing glyph of a line.
  (double, double) _leftmost(Iterable<ShapedGlyph> glyphs, double? Function(int) leftOf, Map<int, double> before) {
    double left = double.infinity, leading = 0;
    for (final ShapedGlyph glyph in glyphs) {
      final double? edge = leftOf(glyph.cluster);
      if (edge == null || edge >= left) continue;
      left = edge;
      leading = before[glyph.cluster] ?? 0;
    }
    return (left.isFinite ? left : 0, leading);
  }

  /// How far the line [first] starts in a paragraph's [text] moves for a hanging quote or bracket starting it, as
  /// the line breaking moves the line for it; null when none does.
  double? _hungLineShift(String text, ShapedGlyph first, TextRun run) {
    final int c = first.cluster;
    if (!_hangingPunctuation || _alignment != 0 || c >= text.length || !TextHanging.hangs.hasMatch(text[c])) {
      return null;
    }
    final bool indented = c > 0 && text[c - 1] == TextPieces.indentSpace;
    if (c > 0 && !indented && !textLineBreaks.contains(text.codeUnitAt(c - 1))) return null;
    final FontOutlines outlines = run.font!.outlines!;
    return outlines.advance(first.glyph) * run.fontSize / outlines.unitsPerEm / 2 +
        (indented ? 0 : _runs.base.letterSpacing / 2);
  }

  /// The kerning, in font units, the text engine puts between [g] and [next] of [paragraph]: how much nearer [next]
  /// starts than [g]'s advance and the letter spacing take it. Null when they aren't on the same [line].
  double? _kerning(GlyphPositions paragraph, TextRun run, ShapedGlyph g, ShapedGlyph next, int line) {
    if (paragraph.lineAt(next.cluster) != line) return null;
    final GlyphStart? from = paragraph.startOf(g.cluster, g.cluster + 1);
    final GlyphStart? to = paragraph.startOf(next.cluster, next.cluster + 1);
    if (from == null || to == null) return null;
    final FontOutlines outlines = run.font!.outlines!;
    final double scale = run.fontSize / outlines.unitsPerEm;
    // Right to left, the next glyph stands to the left: the kerning is what's left between it and [g].
    if (from.direction == TextDirection.rtl && to.direction == TextDirection.rtl) {
      return (from.left - to.left - run.letterSpacing) / scale - outlines.advance(next.glyph);
    }
    return (to.left - from.left - run.letterSpacing) / scale - outlines.advance(g.glyph);
  }

  /// The kerning between [g] and [next] of [text] with the font at its default place on its axes, in font units; null
  /// for a font there already.
  double? _defaultKerning(String text, TextRun run, ShapedGlyph g, ShapedGlyph next) {
    final LoadedFont? font = run.font;
    if (font == null || font.file.axes.isEmpty) return null;
    final LoadedFont origin = font.varied(
      VariableFontAxes.of(<FontAxisTag, double>{
        for (final FontAxis axis in font.file.axes) axis.tag: axis.defaultValue,
      }),
    );
    if (identical(origin, font)) return null;
    final int end = next.cluster + (codePointAt(text, next.cluster) > 0xFFFF ? 2 : 1);
    final String pair = text.substring(g.cluster, end);
    return _shapeCache._defaultKernings.putIfAbsent(
      _runs.mixed ? '${run.start}|$pair' : pair,
      () => _kerningAt(pair, next.cluster - g.cluster, g.glyph, origin, run),
    );
  }

  /// The kerning after [glyph], the first of [pair], whose second character starts at [second], with [font]'s place
  /// on its axes, in font units.
  double? _kerningAt(String pair, int second, int glyph, LoadedFont font, TextRun run) {
    final FontOutlines? outlines = font.outlines;
    if (outlines == null) return null;
    final ui.ParagraphBuilder builder = ui.ParagraphBuilder(ui.ParagraphStyle())
      ..pushStyle(
        ui.TextStyle(
          fontFamily: run.family,
          fontSize: outlines.unitsPerEm.toDouble(),
          fontWeight: run.weight,
          fontStyle: run.style,
          fontVariations: <ui.FontVariation>[
            for (final MapEntry<String, double>(:String key, :double value) in font.variations.byTag.entries)
              ui.FontVariation(key, value),
          ],
          fontFeatures: <ui.FontFeature>[
            for (final String tag in run.featuresOn) ui.FontFeature(tag),
            for (final String tag in run.featuresOff) ui.FontFeature(tag, 0),
          ],
        ),
      )
      ..addText(pair);
    final ui.Paragraph paragraph = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
    _shapeCache._counts.paragraphs++;
    final GlyphPositions positions = EngineGlyphPositions(paragraph, _shapeCache._counts);
    final ui.TextBox? from = positions.boxes(0, 1).firstOrNull;
    final ui.TextBox? to = positions.boxes(second, pair.length).firstOrNull;
    paragraph.dispose();
    if (from == null || to == null) return null;
    return to.left - from.left - outlines.advance(glyph);
  }

  /// How far line [line]'s letters are moved across from where the engine aligns them: by its share of the rounded
  /// advances, as it's aligned.
  double alignmentShift(int line) => -_alignment * (_measureRounded?.aligned[line] ?? 0);

  /// The measuring paragraph's roundings, kept until it's laid out again or built anew.
  GridRoundings? get _measureRounded => _measureRoundings ??= roundings(_measure, _pieces.engineText(0, _text.length));

  GridRoundings? _measureRoundings;

  GridRoundings? _fitRoundings;
  bool _fitMeasured = false;

  GridRoundings? get _fitting {
    if (!_fitMeasured) {
      _fitMeasured = true;
      _fitRoundings = _justifyTo == null
          ? _measureRounded
          : roundings(_measure, _pieces.engineText(0, _text.length), endsParagraph: true);
    }
    return _fitRoundings;
  }

  /// The glyph boundaries of the measuring paragraph's roundings, sorted once for each.
  final Map<GridRoundings, _RoundedClusters> _clusters = Map<GridRoundings, _RoundedClusters>.identity();

  _RoundedClusters _clustersOf(GridRoundings rounded) => _clusters[rounded] ??= _RoundedClusters(rounded, _measure);

  /// The measuring paragraph's glyph boundaries, where a line may break without splitting a glyph, from the first.
  List<int> get fitClusters => switch (_fitting) {
    final GridRoundings rounded => _clustersOf(rounded).ascending,
    null => const <int>[],
  };

  /// Source offsets inside syllables and whether tracking affects native positions.
  ({Map<int, (int, int)> breaks, bool tracked}) get syllableLayout {
    final List<(ShapedGlyph, TextRun)>? glyphs = shapedIn(ui.TextRange(start: 0, end: _text.length));
    if (glyphs == null) return (breaks: const <int, (int, int)>{}, tracked: false);
    final Set<(int, int)> ranges = <(int, int)>{};
    bool tracked = false;
    for (final (ShapedGlyph glyph, TextRun run) in glyphs) {
      final (int, int)? range = shapeSyllable[glyph];
      if (range == null) continue;
      ranges.add(range);
      tracked |= run.letterSpacing != 0;
    }
    return (
      breaks: <int, (int, int)>{
        for (final (int start, int end) in ranges)
          for (int at = start + 1; at < end; at++) at: (start, end),
      },
      tracked: tracked,
    );
  }

  /// The advance of [from] to [to] on one measuring line, including its rounded glyph advances and kerning;
  /// null when its font has no outlines. Engine glyph boxes keep the precise width even when its line fitter
  /// accepts a slightly wider line.
  double? fitWidth(int from, int to) {
    final GridRoundings? rounded = _fitting;
    if (rounded == null || to <= from) return null;
    final List<ui.TextBox> boxes = _measure.boxes(from, to);
    if (boxes.isEmpty) return null;
    final _RoundedClusters clusters = _clustersOf(rounded);
    double delta = 0, spacing = 0;
    double? size;
    bool sameSize = true;
    for (final int place in clusters.placesWithin(from, to)) {
      _shapeCache._counts.fitClusters++;
      final TextRun run = _runs.runOf(_pieces.textIndex(clusters.drawn[place]));
      size ??= run.fontSize;
      sameSize = sameSize && run.fontSize == size;
      spacing += run.letterSpacing;
      delta += clusters.roundingAt(place);
    }
    final double left = boxes.map((ui.TextBox b) => b.left).reduce(math.min);
    final double right = boxes.map((ui.TextBox b) => b.right).reduce(math.max);
    final double width = right - left + delta;
    // Selection boxes are single precision. Recover the exact grid sum before comparing adjacent widths;
    // letter spacing is independent of the advance grid.
    return sameSize && size != null && size > 0
        ? ((width - spacing) * _advanceGridSteps / size).roundToDouble() * size / _advanceGridSteps + spacing
        : width;
  }

  /// How far the rounded advances move the gap before the measuring paragraph's character [index], on [line]: the sum
  /// of those of the glyphs before it there.
  double gridShift(int index, int line) {
    final GridRoundings? roundings = _measureRounded;
    if (roundings == null) return 0;
    final List<int> onLine = _clustersOf(roundings).on(line);
    final int before = _firstFrom(onLine, index);
    if (before == 0) return 0;
    // The glyph starting there moves the gap after it by its own share too.
    return before < onLine.length
        ? roundings.before[onLine[before]]!
        : roundings.lines[line] ?? roundings.before[onLine[before - 1]]!;
  }
}

/// Where in [sorted], which ascends, the first number not below [least] is: how many of them are below it.
int _firstFrom(List<int> sorted, int least) {
  int low = 0, high = sorted.length;
  while (low < high) {
    final int middle = (low + high) >> 1;
    if (sorted[middle] < least) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}

/// The glyph boundaries of a paragraph's [GridRoundings], found by character and by line without a walk through them
/// all: a long text asks once for each of its lines.
final class _RoundedClusters {
  _RoundedClusters(this._rounded, this._paragraph) : drawn = _rounded.before.keys.toList(growable: false);

  final GridRoundings _rounded;
  final GlyphPositions _paragraph;

  /// Each glyph's first character, in the order the glyphs are drawn in.
  final List<int> drawn;

  /// The places in [drawn], from the one of the first character.
  late final List<int> _places = List<int>.generate(drawn.length, (int place) => place, growable: false)
    ..sort((int a, int b) => drawn[a].compareTo(drawn[b]));

  /// [drawn], from the first character.
  late final List<int> ascending = <int>[for (final int place in _places) drawn[place]];

  /// Whether the glyphs are drawn from the first character to the last, as a text written one way is.
  late final bool _drawnAscending = !Iterable<int>.generate(drawn.length - 1)
      .any((int place) => drawn[place + 1] < drawn[place]);

  static const int _unasked = -2, _onNone = -1;
  late final List<int> _lines = List<int>.filled(drawn.length, _unasked);

  /// The line the glyph at [place] of [drawn] is on; null when on none.
  int? _lineAt(int place) {
    if (_lines[place] == _unasked) _lines[place] = _paragraph.lineAt(drawn[place]) ?? _onNone;
    return _lines[place] == _onNone ? null : _lines[place];
  }

  /// The places in [drawn] of the glyphs that start from [from] to before [to], in the order they're drawn in.
  List<int> placesWithin(int from, int to) {
    final int first = _firstFrom(ascending, from), end = _firstFrom(ascending, to);
    if (_drawnAscending) return <int>[for (int place = first; place < end; place++) place];
    return _places.sublist(first, end)..sort();
  }

  /// How much longer than the engine's the advance of the glyph at [place] of [drawn] is.
  double roundingAt(int place) {
    final int line = _lineAt(place) ?? 0;
    final double after = place + 1 < drawn.length && _lineAt(place + 1) == line
        ? _rounded.before[drawn[place + 1]]!
        : _rounded.lines[line] ?? 0;
    return after - _rounded.before[drawn[place]]!;
  }

  late final Map<int, List<int>> _byLine = _sortedByLine();

  Map<int, List<int>> _sortedByLine() {
    final Map<int, List<int>> lines = <int, List<int>>{};
    for (final int place in _places) {
      if (_lineAt(place) case final int line) (lines[line] ??= <int>[]).add(drawn[place]);
    }
    return lines;
  }

  /// The first characters of the glyphs on [line], from the first.
  List<int> on(int line) => _byLine[line] ?? const <int>[];
}
