import 'dart:math' as math;
import 'dart:ui' as ui;

import 'font_outlines.dart';
import 'font_registry.dart';
import 'font_shaping.dart';
import 'list_markers.dart';
import 'loaded_font.dart';
import 'paragraph_breaks.dart';
import 'placed_glyph.dart';
import 'text_advances.dart';
import 'text_geometry.dart';
import 'text_glyph_positions.dart';
import 'text_hanging.dart';
import 'text_lines.dart';
import 'text_paragraph_pool.dart';
import 'text_paragraphs.dart';
import 'text_pieces.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_tolerances.dart';
import 'text_wrap_rules.dart';
import 'typography.dart';

/// A caret's character box and the engine grapheme when divided into several character boxes.
typedef _CaretLetter = ({ui.TextBox box, ui.GlyphInfo? grapheme, double? shapedWidth});

/// Where a text's glyphs are drawn: from the engine's boxes, each glyph the font's own, moved by its advances rounded
/// to the layout grid; a quote or bracket that hangs drawn before its line; and the ellipsis ending a truncated text.
final class TextGlyphPlaces {
  /// The places of [runs]' glyphs in [geometry], laid out on [lines] as [layout] sets them.
  TextGlyphPlaces(
    this._fonts, {
    required this._runs,
    required this._paragraphs,
    required this._hanging,
    required this._pieces,
    required this._lines,
    required this._pool,
    required this._geometry,
    required this._advances,
    required this._trim,
    required TypesetLayout layout,
  }) : _alignment = layout.alignmentShare;

  final FontRegistry _fonts;
  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  final TextPieces _pieces;
  final TextLines _lines;
  final TextParagraphPool _pool;
  final TextGeometry _geometry;
  final TextAdvances _advances;
  final VerticalTrim _trim;
  final double _alignment;

  final Map<ui.TextRange, GlyphPositions> _caretPositions = <ui.TextRange, GlyphPositions>{};

  /// The divisor of the font size for the gap between a marker and its text.
  static const int _markerGapDivisor = 3;

  String get _text => _paragraphs.text;

  /// [placesOf], without the letters an ellipsis takes the place of.
  List<PlacedGlyph>? shownPlacesOf(TextLineGeometry paragraph, ui.TextRange range) => paragraph.shown(() {
    final List<PlacedGlyph>? places = placesOf(paragraph, range);
    final int? cut = ellipsisOf(paragraph, range)?.cut;
    return places == null || cut == null
        ? places
        : List<PlacedGlyph>.unmodifiable(places.where((PlacedGlyph p) => p.character < cut));
  });

  /// Where to draw the image glyphs whose placeholders the engine lays out.
  List<PlacedGlyph> engineImagePlaces(TextLineGeometry paragraph, ui.TextRange range) =>
      paragraph.engineImages(() => List<PlacedGlyph>.unmodifiable(_engineImagePlaces(paragraph, range)));

  Iterable<PlacedGlyph> _engineImagePlaces(TextLineGeometry paragraph, ui.TextRange range) sync* {
    final int first = _pieces.firstIndexOf(range.start);
    for (final TextRun run in _runs.runs) {
      if (run.emoji == null || run.start < range.start || run.end > range.end) continue;
      final int index = _pieces.index(run.start) - first;
      final ui.TextBox? box = paragraph.engine.getBoxesForRange(index, index + 1).firstOrNull;
      final int? line = paragraph.engine.getLineNumberAt(index);
      final ui.LineMetrics? metrics = line == null ? null : paragraph.engine.getLineMetricsAt(line);
      if (box != null && metrics != null) {
        final double baseline = _lines.starts == null ? metrics.baseline.roundToDouble() : _lines.firstBaseline;
        yield PlacedGlyph(glyph: 0, character: run.start, run: run, x: box.left, y: baseline - run.rise, stretch: 0);
      }
    }
  }

  /// The ellipsis ending [range], the last line shown while lines are cut off: the font's, taking the place of the
  /// letters from `cut` on, at the furthest letter where its ink still ends inside the box but after no space; where
  /// that letter starts, or where the line's letters end. Null for any other line, or for letters the text engine
  /// draws. A justified line's letters stretch; the ellipsis keeps where the letters would be unjustified.
  TextEllipsis? ellipsisOf(TextLineGeometry paragraph, ui.TextRange range) {
    final List<int>? starts = _lines.starts;
    if (!_lines.truncated || starts == null || range.start != starts[_lines.shown - 1]) return null;
    return paragraph.ellipsis(() => _ellipsis(paragraph, range));
  }

  TextEllipsis? _ellipsis(TextLineGeometry paragraph, ui.TextRange range) {
    final List<PlacedGlyph>? places = placesOf(paragraph, range);
    if (_runs.base.font?.outlines == null || places == null || places.isEmpty) return null;
    final PlacedGlyph last = places.last;
    final bool rtl = _paragraphs.rightToLeftAt(range.start);
    // Placed where the line would be, unjustified.
    final Map<int, double> edges = <int, double>{};
    for (final PlacedGlyph p in places) {
      final double edge = rtl ? _rightEdge(p) : p.x - p.stretch;
      if (p.shapedAdvance != null) {
        edges.putIfAbsent(p.character, () => edge);
      } else {
        edges[p.character] = edge;
      }
    }
    edges[range.end] = rtl
        ? places.map((p) => p.x - p.stretch).reduce(math.min)
        : _rightEdge(last) + last.run.letterSpacing;
    final double across = _lines.originX(_lines.boxWidth) + _lines.lineShift(_lines.shown - 1);
    bool fits(int cut) {
      final double? edge = edges[cut];
      if (edge == null) return false;
      final TextEllipsis ellipsis = _ellipsisAt(cut, edge, last, rtl: rtl);
      final FontOutlines outlines = ellipsis.run.font!.outlines!;
      final ui.Rect ink = outlines.outline(ellipsis.glyph).getBounds();
      final double bearing = (rtl ? ink.left : ink.right) * ellipsis.run.fontSize / outlines.unitsPerEm;
      final double end = across + ellipsis.at.dx + bearing;
      return rtl ? end >= -ellipsisFitTolerance : end <= _lines.boxWidth + ellipsisFitTolerance;
    }

    int cut = range.end;
    while (cut > range.start && !fits(cut)) {
      cut--;
    }
    while (cut > range.start && isWrapSpace(_text.codeUnitAt(cut - 1))) {
      cut--;
    }
    final double edge = edges[cut] ?? (rtl ? _rightEdge(places.first) : places.first.x);
    return _ellipsisAt(cut, edge, last, rtl: rtl);
  }

  /// Places the ellipsis at the adjoining edge in the style of the letter it replaces.
  TextEllipsis _ellipsisAt(int cut, double edge, PlacedGlyph last, {required bool rtl}) {
    TextRun run = _runs.runOf(cut);
    if (rtl && run.font!.outlines!.glyphOf(0x2026) == 0) {
      final LoadedFont font = _fonts.fallbacks.drawing(0x2026, _runs.base.font!);
      run = run.inFont(run.start, run.end, font);
    }
    final int glyph = run.font!.outlines!.glyphOf(0x2026);
    return TextEllipsis(
      cut: cut,
      glyph: glyph,
      at: ui.Offset(rtl ? edge - _glyphAdvance(run, glyph) : edge, last.y + last.run.rise - run.rise),
      run: run,
    );
  }

  /// The advance of an outline glyph on the layout grid.
  double _glyphAdvance(TextRun run, int glyph) {
    final FontOutlines outlines = run.font!.outlines!;
    return (outlines.advance(glyph) + outlines.gridAdvanceDelta(glyph)) * run.fontSize / outlines.unitsPerEm;
  }

  double _rightEdge(PlacedGlyph place) =>
      place.x -
      place.stretch +
      (place.shapedAdvance ?? (place.run.emoji == null ? _glyphAdvance(place.run, place.glyph) : place.run.fontSize));

  /// The ellipsis with the paragraphs drawn from [at], as [placesFrom] places its glyphs; null when no line is cut
  /// off.
  DrawnTextGlyph? ellipsisFrom(ui.Offset at) {
    if (!_lines.truncated || _lines.starts == null) return null;
    final List<ui.TextRange> ranges = _lines.ranges();
    final List<TextLineGeometry> letters = _geometry.drawn;
    final int line = ranges.length - 1;
    return switch (ellipsisOf(letters[line], ranges[line])) {
      final TextEllipsis e => DrawnTextGlyph(
        glyph: e.glyph,
        character: math.min(e.cut, _text.length - 1),
        at: e.at + at.translate(_lines.lineShift(line), _lines.lineTop(line)),
      ),
      null => null,
    };
  }

  /// The marker of the list item a line of [places] starts: a bullet centred in its level's step of the indent; a
  /// number, letter or numeral and full stop, numbers in tabular figures, ending ⅓ em before the line's letters.
  /// On the right, the bullet is centred in the step and the full stop comes before the digits.
  /// Empty for a line that doesn't start an item.
  List<MarkerGlyph> markerGlyphs(TextLineGeometry line, List<PlacedGlyph> places, FontOutlines outlines) =>
      line.markers(places, () => _markerGlyphs(line.range.start, places, outlines));

  List<MarkerGlyph> _markerGlyphs(int start, List<PlacedGlyph> places, FontOutlines outlines) {
    final FontShaper? shaper = _runs.base.font?.shaper;
    if (!_paragraphs.anyList || shaper == null || places.isEmpty) return const <MarkerGlyph>[];
    final int paragraph = _paragraphs.paragraphOf(start);
    if (_paragraphs.starts[paragraph] != start) return const <MarkerGlyph>[];
    final ListMarker? marker = _paragraphs.markers[paragraph];
    if (marker == null) return const <MarkerGlyph>[];
    final double fontSize = _runs.base.fontSize;
    final double scale = fontSize / outlines.unitsPerEm;
    final double baseline = places.first.y;
    final bool right = _hanging.listOnRight(start);
    final bool hanging = _paragraphs.hangingList;
    final bool roundRightEdge = right && (hanging || marker is NumberMarker);
    double advance(int glyph) =>
        (outlines.advance(glyph) + (roundRightEdge ? outlines.gridAdvanceDelta(glyph) : 0)) * scale;
    final double letters = hanging || roundRightEdge
        ? _listMarkerEdge(places, right: right)
        : right
        ? places.map((PlacedGlyph p) => p.x + advance(p.glyph)).reduce(math.max)
        : places.first.x;
    if (marker is BulletMarker) {
      final int bullet = outlines.glyphOf(0x2022);
      final double centre = right ? letters + _paragraphs.listStep / 2 : letters - _paragraphs.listStep / 2;
      return <MarkerGlyph>[MarkerGlyph(glyph: bullet, at: ui.Offset(centre - advance(bullet) / 2, baseline))];
    }
    final String label = right ? '.${marker.text.substring(0, marker.text.length - 1)}' : marker.text;
    final List<ShapedGlyph> number = shaper.shape(label, features: listFigureFeatures);
    final double numberWidth = number.fold<double>(0, (double a, ShapedGlyph g) => a + advance(g.glyph));
    double x = right
        ? letters + _paragraphs.baseListStep - fontSize / _markerGapDivisor - numberWidth
        : letters - fontSize / _markerGapDivisor - numberWidth;
    return <MarkerGlyph>[
      for (final ShapedGlyph g in number)
        MarkerGlyph(glyph: g.glyph, at: ui.Offset((x += advance(g.glyph)) - advance(g.glyph), baseline)),
    ];
  }

  /// The visual edge beside a marker, using each letter's own font and rounded advance.
  double _listMarkerEdge(List<PlacedGlyph> places, {required bool right}) {
    if (!right) return places.map((PlacedGlyph p) => p.x).reduce(math.min);
    double edge = double.negativeInfinity;
    for (final PlacedGlyph p in places) {
      final FontOutlines outlines = p.run.font!.outlines!;
      final double advance = p.run.emoji == null
          ? (outlines.advance(p.glyph) + outlines.gridAdvanceDelta(p.glyph)) * p.run.fontSize / outlines.unitsPerEm
          : p.run.fontSize;
      edge = math.max(edge, p.x + advance);
    }
    return edge;
  }

  /// Every list marker with the paragraphs drawn from [at], as [placesFrom] places its glyphs; with [cutOff], those of
  /// the lines cut off too.
  List<MarkerGlyph> markersFrom(ui.Offset at, {bool cutOff = false}) {
    final FontOutlines? outlines = _runs.base.font?.outlines;
    if (!_paragraphs.anyList || outlines == null) return const <MarkerGlyph>[];
    final (List<ui.TextRange> ranges, List<TextLineGeometry> letters) = _placingLines(cutOff: cutOff);
    return <MarkerGlyph>[
      for (int i = 0; i < letters.length; i++)
        if ((cutOff ? placesOf(letters[i], ranges[i]) : shownPlacesOf(letters[i], ranges[i]))
            case final List<PlacedGlyph> places)
          for (final MarkerGlyph m in markerGlyphs(letters[i], places, outlines))
            MarkerGlyph(glyph: m.glyph, at: m.at + at.translate(_lines.lineShift(i), _lines.lineTop(i))),
    ];
  }

  /// [paragraph]'s glyphs, holding the text from [range]'s start to its end: each the font's glyph, the character it
  /// starts at, and its baseline's start from where the paragraph is drawn. Null when the text engine must draw them:
  /// a font without outlines or a run that needs the engine's shaping.
  List<PlacedGlyph>? placesOf(TextLineGeometry paragraph, ui.TextRange range) =>
      paragraph.placed(() => _runs.drawable ? _places(paragraph, range) : null);

  /// Whether [line] needs the text engine to draw its glyphs.
  bool engineDraws(TextLineGeometry line) {
    placesOf(line, line.range);
    return line.usesEngine;
  }

  List<PlacedGlyph>? _places(TextLineGeometry paragraph, ui.TextRange range) {
    final String text = _pieces.engineText(range.start, range.end);
    // Where the paragraph's text starts in the measuring one: an [TextPieces.indentSpace] starting it is in both.
    final int first = _pieces.firstIndexOf(range.start);
    final List<(ShapedGlyph, TextRun)>? shaped = _advances.shapedIn(range);
    if (shaped == null) return null;
    final FontGlyphPositions positions = _advances.positioned(paragraph.paragraph.positions, text, shaped);
    // A line drawn on its own ends a paragraph where the text breaks after it, not where its own text ends.
    final bool? endsParagraph = _lines.starts == null
        ? null
        : range.end >= _text.length || paragraphBreakUnits.contains(_text.codeUnitAt(range.end));
    final GridRoundings? roundings = _advances.roundings(positions, text, endsParagraph: endsParagraph, range: range);
    if (!_runs.drawable) return null;
    return <PlacedGlyph>[
      for (final (int i, (ShapedGlyph glyph, TextRun run)) in shaped.indexed)
        if (_place(paragraph, positions.origins[i], glyph, run, first, roundings) case final PlacedGlyph placed) placed,
    ];
  }

  /// The drawn box of the text's character [offset] on [line], relative to the paragraph origin: in the line's own
  /// paragraph where lines are drawn apart, else in the measuring one; null for none laid out.
  ui.TextBox? drawnBoxOf(int offset, int line) {
    final (List<ui.TextRange> ranges, List<TextLineGeometry> letters) = _placingLines(cutOff: true);
    if (_lines.starts == null || line >= ranges.length) {
      final int index = _pieces.index(offset);
      final ui.TextRange source = ui.TextRange(start: 0, end: _text.length);
      final _CaretLetter? caret = _caretBox(_pool.measure.positions, index, source);
      if (caret == null) return null;
      final ui.TextBox box = caret.box;
      final double shift = _lines.lineShift(line) + _advances.alignmentShift(line);
      if (caret.grapheme case final ui.GlyphInfo grapheme when box.direction == .ltr) {
        final ui.Rect bounds = grapheme.graphemeClusterLayoutBounds;
        if (bounds.width > 0) {
          final ui.TextRange cluster = grapheme.graphemeClusterCodeUnitRange;
          final double before = _advances.gridShift(cluster.start, line);
          if (caret.shapedWidth != null) return _shapedCaretBox(caret, bounds, shift + before);
          final double after = _advances.gridShift(cluster.end, line);
          double round(double x) => x + shift + before + (after - before) * (x - bounds.left) / bounds.width;
          return ui.TextBox.fromLTRBD(round(box.left), box.top, round(box.right), box.bottom, box.direction);
        }
      }
      return ui.TextBox.fromLTRBD(box.left + shift, box.top, box.right + shift, box.bottom, box.direction);
    }
    final ui.TextRange source = ranges[line];
    final int first = _pieces.firstIndexOf(source.start);
    final _CaretLetter? caret = _caretBox(letters[line].paragraph.positions, _pieces.index(offset) - first, source);
    if (caret == null) return null;
    final ui.TextBox box = caret.box;
    // The parts of a divided grapheme move together, by the rounding at its pen.
    if (caret.grapheme case final ui.GlyphInfo grapheme) {
      final int start = _pieces.textIndex(first + grapheme.graphemeClusterCodeUnitRange.start);
      final List<PlacedGlyph>? placed = placesOf(letters[line], source);
      final double shift = _lines.lineShift(line) + _placedPenShift(placed, grapheme, start);
      if (caret.shapedWidth != null && box.direction == .ltr && grapheme.graphemeClusterLayoutBounds.width > 0) {
        return _shapedCaretBox(caret, grapheme.graphemeClusterLayoutBounds, shift);
      }
      return ui.TextBox.fromLTRBD(box.left + shift, box.top, box.right + shift, box.bottom, box.direction);
    }
    // Its edges move as the glyphs starting there do, by the rounded advances before them.
    double left = box.left, right = box.right;
    bool rightMoved = false;
    for (final PlacedGlyph p in placesOf(letters[line], source) ?? const <PlacedGlyph>[]) {
      final int at = _pieces.index(p.character) - first;
      final double? start = letters[line].engine.getBoxesForRange(at, at + 1).firstOrNull?.left;
      if (start == null) continue;
      if (p.character == offset) left = p.x;
      if ((start - box.right).abs() < glyphEdgeTolerance) {
        right = p.x;
        rightMoved = true;
      }
    }
    if (!rightMoved) right = left + box.right - box.left;
    final double shift = _lines.lineShift(line);
    return ui.TextBox.fromLTRBD(left + shift, box.top, right + shift, box.bottom, box.direction);
  }

  ui.TextBox _shapedCaretBox(_CaretLetter caret, ui.Rect measured, double shift) {
    final ui.TextBox box = caret.box;
    final double factor = caret.shapedWidth! / measured.width;
    double x(double at) => measured.left + shift + (at - measured.left) * factor;
    return ui.TextBox.fromLTRBD(x(box.left), box.top, x(box.right), box.bottom, box.direction);
  }

  static double _placedPenShift(List<PlacedGlyph>? placed, ui.GlyphInfo grapheme, int start) {
    for (final PlacedGlyph glyph in placed ?? const <PlacedGlyph>[]) {
      if (glyph.character == start) return glyph.x - grapheme.graphemeClusterLayoutBounds.left;
      if (glyph.character > start) break;
    }
    return 0;
  }

  _CaretLetter? _caretBox(GlyphPositions positions, int offset, ui.TextRange source) {
    final ui.TextBox? own = positions.boxes(offset, offset + 1).firstOrNull;
    final ui.GlyphInfo? measured = positions.graphemeAt(offset);
    final int textOffset = _pieces.textIndex(_pieces.firstIndexOf(source.start) + offset);
    final bool syllabic = textOffset < _text.length && isSyllabicShapingCharacter(_text.codeUnitAt(textOffset));
    final ui.GlyphInfo? grapheme = measured?.writingDirection == .rtl || syllabic
        ? _caretPositions
              .putIfAbsent(source, () {
                final String text = _pieces.engineText(source.start, source.end);
                final List<(ShapedGlyph, TextRun)>? shapes = _advances.shapedIn(source);
                return shapes == null ? positions : _advances.positioned(positions, text, shapes);
              })
              .graphemeAt(offset)
        : measured;
    final ui.TextRange? range = grapheme?.graphemeClusterCodeUnitRange;
    if (range == null || range.end - range.start <= 1) {
      return own == null ? null : (box: own, grapheme: null, shapedWidth: null);
    }
    final ui.Rect bounds = grapheme!.graphemeClusterLayoutBounds;
    final ui.TextDirection direction = grapheme.writingDirection;
    final (double, double, double?)? shares =
        direction == .rtl && !identical(measured, grapheme) && range != measured?.graphemeClusterCodeUnitRange
        ? (
            (offset - range.start) / (range.end - range.start),
            (offset + 1 - range.start) / (range.end - range.start),
            null,
          )
        : _caretShares(positions, source, range, offset);
    if (shares == null && own != null) return (box: own, grapheme: null, shapedWidth: null);
    final (double before, double after, double? shapedWidth) = shares ?? (0, 1, null);
    final (double left, double right) = direction == .rtl ? (1 - after, 1 - before) : (before, after);
    return (
      box: ui.TextBox.fromLTRBD(
        bounds.left + bounds.width * left,
        bounds.top,
        bounds.left + bounds.width * right,
        bounds.bottom,
        direction,
      ),
      grapheme: shares == null ? null : grapheme,
      shapedWidth: shapedWidth,
    );
  }

  /// Distributes a glyph's advance over the source characters it draws. Marks with their own zero advance keep
  /// a stop at the pen even when the stops either side of the mark have the same x.
  (double, double, double?)? _caretShares(
    GlyphPositions positions,
    ui.TextRange source,
    ui.TextRange grapheme,
    int offset,
  ) {
    final List<(ShapedGlyph, TextRun)>? shapes = _advances.shapedIn(source);
    if (shapes == null) return null;
    final Map<int, double> widths = <int, double>{};
    double total = 0;
    bool shaped = true;
    int low = 0, high = shapes.length;
    while (low < high) {
      final int mid = (low + high) >> 1;
      if (shapes[mid].$1.cluster < grapheme.start) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    for (int i = low; i < shapes.length; i++) {
      final (ShapedGlyph glyph, TextRun run) = shapes[i];
      if (glyph.cluster >= grapheme.end) break;
      final FontOutlines? outlines = run.font?.outlines;
      if (outlines == null || run.emoji != null) return null;
      final bool indic = shapeMetrics[glyph]?.indic == true;
      final bool hasTracking = run.letterSpacing != 0;
      shaped &= indic || hasTracking;
      final double units = indic || hasTracking
          ? roundedPositionedAdvance(outlines, glyph.glyph, glyph.xAdvance)
          : glyph.xAdvance;
      final bool tracked =
          hasTracking && i + 1 < shapes.length && shapes[i + 1].$1.cluster < positions.lineRangeAt(glyph.cluster).end;
      final double advance = units * run.fontSize / outlines.unitsPerEm + (tracked ? run.letterSpacing : 0);
      widths.update(glyph.cluster, (double width) => width + advance, ifAbsent: () => advance);
      total += advance;
    }
    if (total <= 0 || widths.keys.first != grapheme.start) return null;
    final List<int> starts = <int>[...widths.keys, grapheme.end];
    final int engineStart = _pieces.firstIndexOf(source.start);
    int textIndex(int engineIndex) => _pieces.textIndex(engineStart + engineIndex);
    double pen = 0;
    for (int i = 0; i + 1 < starts.length; i++) {
      final int start = starts[i], end = starts[i + 1];
      final double advance = widths[start]!;
      if (offset >= end) {
        pen += advance;
        continue;
      }
      final int from = textIndex(start), to = textIndex(end);
      final int span = _advancingCharacters(from, to);
      final double? width = shaped ? total : null;
      if (span == 0) return (pen / total, pen / total, width);
      final int before = _advancingCharacters(from, textIndex(offset));
      final int after = _advancingCharacters(from, textIndex(offset + 1));
      return ((pen + advance * before / span) / total, (pen + advance * after / span) / total, width);
    }
    return null;
  }

  /// The source characters sharing the advance. Presentation selectors keep a stop with no width.
  int _advancingCharacters(int from, int to) =>
      _text.substring(from, to).runes.where((int code) => code != 0xFE0E && code != 0xFE0F).length;

  /// The visible boxes along the text range, relative to the origin of the drawn paragraphs.
  Iterable<ui.Rect> shownBoxesOf(int start, int end) sync* {
    final (List<ui.TextRange> ranges, List<TextLineGeometry> letters) = _placingLines();
    for (final (int line, ui.TextRange range) in ranges.indexed) {
      final TextLineGeometry paragraph = letters[line];
      final int from = math.max(start, range.start);
      final int to = math.min(end, ellipsisOf(paragraph, range)?.cut ?? range.end);
      if (to <= from) continue;
      final int first = _pieces.firstIndexOf(range.start);
      final List<ui.TextBox> boxes = paragraph.engine.getBoxesForRange(
        _pieces.index(from) - first,
        _pieces.index(to - 1) + 1 - first,
      );
      if (_lines.starts == null) {
        for (final ui.TextBox box in boxes) {
          yield box.toRect();
        }
        continue;
      }
      final Map<double, double> lefts = <double, double>{};
      final Map<double, double> rights = <double, double>{};
      for (final PlacedGlyph glyph in placesOf(paragraph, range) ?? const <PlacedGlyph>[]) {
        final int at = _pieces.index(glyph.character) - first;
        final ui.TextBox? box = paragraph.engine.getBoxesForRange(at, at + 1).firstOrNull;
        if (box == null) continue;
        lefts[box.left] = glyph.x;
        rights[box.right] = box.right + glyph.x - box.left;
      }
      for (final ui.TextBox box in boxes) {
        final double left = lefts[box.left] ?? box.left;
        final double right = lefts[box.right] ?? rights[box.right] ?? box.right;
        yield ui.Rect.fromLTRB(
          left,
          box.top,
          right,
          box.bottom,
        ).translate(_lines.lineShift(line), _lines.lineTop(line));
      }
    }
  }

  PlacedGlyph? _place(
    TextLineGeometry paragraph,
    GlyphOrigin? origin,
    ShapedGlyph glyph,
    TextRun run,
    int first,
    GridRoundings? roundings,
  ) {
    if (origin == null) return null;
    final int? line = paragraph.paragraph.positions.lineAt(glyph.cluster);
    final ui.LineMetrics? metrics = line == null ? null : paragraph.engine.getLineMetricsAt(line);
    if (metrics == null) return null;
    // Lines drawn apart share a local baseline. Stacking places that baseline at each line's own height.
    final double baseline = _lines.starts == null ? metrics.baseline.roundToDouble() : _lines.firstBaseline;
    final double shift = (roundings?.before[origin.anchor] ?? 0) - _alignment * (roundings?.aligned[line] ?? 0);
    final int character = _pieces.textIndex(first + glyph.cluster);
    final FontOutlines? outlines = run.font?.outlines;
    final double rise = _runs.rise + run.rise;
    double paintShift = 0;
    if (glyph.xAdvance == 0 && origin.dy != 0) {
      final double drawingBaseline = _unsnappedTop + _lines.lineBaseline(_lineAtStart[paragraph.range.start] ?? line!);
      final double markOffset = origin.dy - rise;
      paintShift = (drawingBaseline + markOffset).roundToDouble() - drawingBaseline.roundToDouble() - markOffset;
    }
    return PlacedGlyph(
      glyph: glyph.glyph,
      character: character,
      run: run,
      x: origin.x + shift - _hanging.before(character),
      y: baseline - rise,
      dx: origin.dx,
      dy: origin.dy,
      paintShift: paintShift,
      shapedAdvance: shapeMetrics[glyph]?.indic == true && outlines != null
          ? roundedPositionedAdvance(outlines, glyph.glyph, glyph.xAdvance) * run.fontSize / outlines.unitsPerEm
          : null,
      stretch: roundings?.stretches[origin.anchor] ?? 0,
    );
  }

  late final Map<int, int> _lineAtStart = <int, int>{
    for (final (int i, int start) in (_lines.starts ?? const <int>[]).indexed) start: i,
  };
  late final double _unsnappedTop = _lines.origin(ui.Size(_lines.boxWidth, 0), _trim, .top).dy;

  /// Every glyph drawn with its baseline's start from [at], where the paragraphs are drawn, line by line; empty when
  /// the text engine draws the letters. With [cutOff], those truncation cuts off too, as laid out.
  List<PlacedGlyph> placesFrom(ui.Offset at, {bool cutOff = false}) {
    final (List<ui.TextRange> ranges, List<TextLineGeometry> letters) = _placingLines(cutOff: cutOff);
    return <PlacedGlyph>[
      for (int i = 0; i < letters.length; i++)
        for (final PlacedGlyph p
            in (cutOff ? placesOf(letters[i], ranges[i]) : shownPlacesOf(letters[i], ranges[i])) ??
                const <PlacedGlyph>[])
          PlacedGlyph(
            glyph: p.glyph,
            character: p.character,
            run: p.run,
            x: at.dx + (_lines.starts == null ? 0 : _lines.lineShift(i)) + p.x,
            y: at.dy + (_lines.starts == null ? 0 : _lines.lineTop(i)) + p.y,
            dx: p.dx,
            dy: p.dy,
            shapedAdvance: p.shapedAdvance,
            stretch: p.stretch,
          ),
    ];
  }

  /// The text's ranges a paragraph each, and those paragraphs laid out for placing: the lines shown, or with [cutOff]
  /// those cut off too.
  (List<ui.TextRange>, List<TextLineGeometry>) _placingLines({bool cutOff = false}) {
    final List<int>? starts = _lines.starts;
    if (starts == null || !cutOff || !_lines.truncated) return (_lines.ranges(), _geometry.drawn);
    final List<ui.TextRange> ranges = <ui.TextRange>[
      for (int i = 0; i < starts.length; i++)
        ui.TextRange(
          start: starts[i],
          end: _lines.withoutLineEnd(starts[i], i + 1 < starts.length ? starts[i + 1] : _text.length),
        ),
    ];
    return (ranges, ranges.map(_geometry.line).toList());
  }
}
