import 'dart:ui' as ui;

import 'effect_reach.dart' show boundsSlack;
import 'emoji_sequence.dart';
import 'font_outlines.dart';
import 'font_registry.dart';
import 'font_shaping.dart' show ShapedGlyph, shapeSyllable;
import 'hex_color.dart';
import 'list_markers.dart';
import 'loaded_font.dart';
import 'placed_glyph.dart';
import 'text_advances.dart';
import 'text_decorations.dart';
import 'text_geometry.dart';
import 'text_glyph_places.dart';
import 'text_glyphs.dart';
import 'text_hanging.dart';
import 'text_letter_paths.dart';
import 'text_line_breaking.dart';
import 'text_line_layout.dart';
import 'text_paragraph_pool.dart';
import 'text_paragraphs.dart';
import 'text_pieces.dart';
import 'text_resizing.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_work_counts.dart';
import 'typography.dart';

/// Resolves a text's runs and keeps its recent layouts.
final class TextTypeset {
  /// The [text] in [style], its paragraphs and lines set as [layout] says, its measuring paragraph built with
  /// [measuredWith]'s paint, which [measuredWith] names.
  factory TextTypeset({
    required FontRegistry fonts,
    required TypesetText text,
    required TypesetStyle style,
    required TypesetLayout layout,
    required KeyedPaint measuredWith,
  }) {
    final TextRuns runs = TextRuns.resolve(fonts: fonts, text: text.characters, segments: text.segments, style: style);
    final TextParagraphs paragraphs = TextParagraphs(
      text: text.characters,
      styles: layout.paragraphs,
      font: runs.base.font,
      fontSize: runs.base.fontSize,
      hangingList: layout.hangingLists,
    );
    final TextHanging hanging = TextHanging(
      fonts: fonts,
      paragraphs: paragraphs,
      font: runs.base.font,
      fontSize: runs.base.fontSize,
      letterSpacing: runs.base.letterSpacing,
      alignment: layout.alignmentShare,
      hanging: layout.hangingPunctuation,
    );
    final TextPieces pieces = TextPieces(
      paragraphs: paragraphs,
      hanging: hanging,
      joined: runs.joined,
      emojis: <TextEmoji>[
        for (final TextRun r in runs.runs)
          if (r.emoji case final List<int> points) TextEmoji(r.start, r.end, points),
      ],
    );
    return TextTypeset._(fonts, runs, paragraphs, hanging, pieces, layout, measuredWith);
  }

  TextTypeset._(
    this._fonts,
    this._runs,
    this._paragraphs,
    this._hanging,
    this._unbroken,
    this._style,
    this._measuredWith,
  );

  static const int _keptLayouts = 4;

  final FontRegistry _fonts;
  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  final TextPieces _unbroken;
  final TypesetLayout _style;
  final KeyedPaint _measuredWith;
  final TextWorkCounts _counts = TextWorkCounts();
  late final TextShapeCache _shapes = TextShapeCache(_counts);

  /// Work performed across the cached layouts and their paints, which a text's render object shows to tests.
  TextWorkCounts get workCounts => _counts;
  final Map<({double? width, int? maxLines, double? maxHeight, VerticalTrim trim}), LaidOutText> _layouts = {};

  TextAdvances _advancesOf(
    TextPieces pieces,
    TextParagraphPool pool,
    double? justifyTo, [
    List<int> lineStarts = const <int>[],
  ]) => TextAdvances(
    runs: _runs,
    paragraphs: _paragraphs,
    pieces: pieces,
    justifyTo: justifyTo,
    measure: pool.measure.positions,
    shapeCache: _shapes,
    lineStarts: lineStarts,
    layout: _style,
  );

  TextLineWidths _measureWidths(
    TextPieces pieces,
    TextParagraphPool pool,
    double? justifyTo, {
    required bool unbounded,
  }) {
    final TextAdvances advances = _advancesOf(pieces, pool, justifyTo);
    if (unbounded) {
      final String text = pieces.engineText(0, _paragraphs.text.length);
      return TextLineWidths(roundedLines: advances.roundings(pool.measure.positions, text)?.lines);
    }
    final (:breaks, :tracked) = advances.syllableLayout;
    return TextLineWidths(
      clusters: advances.fitClusters,
      fit: advances.fitWidth,
      syllableBreaks: breaks,
      syllabicTracking: tracked,
    );
  }

  LaidOutText _buildLayout(double? width, int? maxLines, double? maxHeight, VerticalTrim trim) {
    _counts.layouts++;
    final (layout: TextLineLayout lines, :TextParagraphPool pool) = TextLineBreaker(
      runs: _runs,
      paragraphs: _paragraphs,
      hanging: _hanging,
      pieces: _unbroken,
      layout: _style,
      measuredWith: _measuredWith,
      counts: _counts,
      measureWidths: _measureWidths,
    ).measureAt(width, maxLines: maxLines, maxHeight: maxHeight, trim: trim);
    final TextGeometry geometry = TextGeometry(lines: lines, pool: pool, counts: _counts);
    final TextAdvances advances = _advancesOf(lines.pieces, pool, lines.justifyTo, lines.lineStarts);
    final TextGlyphPlaces places = TextGlyphPlaces(
      _fonts,
      runs: _runs,
      paragraphs: _paragraphs,
      hanging: _hanging,
      pieces: lines.pieces,
      lines: lines,
      pool: pool,
      geometry: geometry,
      advances: advances,
      trim: trim,
      layout: _style,
    );
    final TextDecorations decorations = TextDecorations(runs: _runs, text: _paragraphs.text);
    final TextLetterPaths letters = TextLetterPaths(
      fonts: _fonts,
      runs: _runs,
      lines: lines,
      pool: pool,
      geometry: geometry,
      places: places,
      decorations: decorations,
    );
    return LaidOutText._(
      runs: _runs,
      paragraphs: _paragraphs,
      hanging: _hanging,
      lines: lines,
      pool: pool,
      geometry: geometry,
      advances: advances,
      places: places,
      decorations: decorations,
      letters: letters,
    );
  }

  /// Why the font can't be drawn as named, or `null` when it can.
  String? get problem => _runs.problem;

  /// Missing segment fonts reported separately from the fallback drawing.
  Set<String> get missingSegments => _runs.missingSegments;

  /// Each paragraph's style, in order.
  List<TextParagraphStyle> get paragraphStyles => _paragraphs.styles;

  /// Finds the cached layout at [boxWidth] and the given limits, retaining the actual [keep] layout.
  LaidOutText layoutAt(
    double? boxWidth, {
    int? maxLines,
    double? maxHeight,
    VerticalTrim trim = .standard,
    LaidOutText? keep,
  }) {
    final key = (width: boxWidth, maxLines: maxLines, maxHeight: maxHeight, trim: trim);
    final LaidOutText entry = _layouts.remove(key) ?? _buildLayout(boxWidth, maxLines, maxHeight, trim);
    _layouts[key] = entry;
    if (_layouts.length > _keptLayouts) {
      final oldest = _layouts.keys.firstWhere((key) => !identical(_layouts[key], keep));
      _layouts.remove(oldest)!._pool.dispose();
    }
    return entry;
  }

  /// Releases the paragraphs of every cached layout.
  void dispose() {
    for (final LaidOutText entry in _layouts.values) {
      entry._pool.dispose();
    }
    _layouts.clear();
  }
}

/// The geometry and resources for one cached layout.
final class LaidOutText {
  const LaidOutText._({
    required this._runs,
    required this._paragraphs,
    required this._hanging,
    required this._lines,
    required this._pool,
    required this._geometry,
    required this._advances,
    required this._places,
    required this._decorations,
    required this._letters,
  });

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  final TextLineLayout _lines;
  final TextParagraphPool _pool;
  final TextGeometry _geometry;
  final TextAdvances _advances;
  final TextGlyphPlaces _places;
  final TextDecorations _decorations;
  final TextLetterPaths _letters;

  /// The font the letters' outlines come from; null when it can't be drawn as named.
  LoadedFont? get font => _runs.base.font;

  /// The size the text's own letters are drawn at: a synthesized superscript's or subscript's, smaller.
  double get fontSize => _runs.base.fontSize;

  /// The distance between baselines, in logical pixels.
  double get lineHeight => _runs.base.lineHeight;

  /// How far above the baseline the text's font reaches, at the text's own size.
  double get ascent => _runs.base.ascent;

  /// What Auto line height is for the text's font and size, however its lines are spaced: the caret's height.
  double get autoLineHeight => _runs.autoLineHeight;

  /// The image glyph's normalized code points at [character], or null for an outline glyph.
  List<int>? emojiPointsAt(int character) => _runs.runOf(character).emoji;

  /// Whether the text is drawn by its runs, each in its own style.
  bool get mixed => _runs.mixed;

  /// The run the text's character [index] is in; the last for one past the end.
  TextRun runAt(int index) => _runs.runAt(index);

  /// The text's runs grouped by the fill they take ([TextRuns.fillGroups]); null for a text of one fill.
  List<TextFillGroup>? fillGroups() => _runs.fillGroups();

  /// How far below a line's top its baseline is.
  double baselineInLine(VerticalTrim trim) => _runs.baselineInLine(trim);

  /// Whether the paragraph holding the text's character [index] runs right to left.
  bool rightToLeftAt(int index) => _paragraphs.rightToLeftAt(index);

  /// The paragraph the whole text is laid out and measured in.
  ui.Paragraph get measure => _pool.measure.engine;

  /// Where the character at [i] of the text is in [measure].
  int index(int i) => _lines.pieces.index(i);

  /// Where each line of [measure] starts in the text.
  List<int> startsOfLines() => _lines.lineStarts;

  /// The widest line's letters, without the spacing after the last one, or the fixed width.
  double get width => _lines.width;

  /// From the box's top to the last line's end: its baseline when trimmed to cap height.
  double contentHeight(VerticalTrim trim) => _lines.contentHeight(trim);

  /// How tall a box that follows the lines is.
  double boxHeight(VerticalTrim trim) => _lines.boxHeight(trim);

  /// Where the paragraphs are drawn in a [box] so the first baseline sits where the line height and trim put it.
  ui.Offset origin(ui.Size box, VerticalTrim trim, VerticalTextAlign vertical) => _lines.origin(box, trim, vertical);

  /// How far across [line] is drawn from where [measure] aligns it.
  double lineShift(int line) => _lines.lineShift(line);

  /// How far below where the paragraphs are drawn line [line]'s baseline is.
  double lineBaseline(int line) => _lines.lineBaseline(line);

  /// Where the letter at [start], the first of [line], starts across in [measure].
  double lineLeft(int start, int line) {
    if (start >= _paragraphs.text.length) return measure.getLineMetricsAt(line)?.left ?? 0;
    final bool rightToLeft = _paragraphs.rightToLeftAt(start) && _lines.starts != null;
    if (rightToLeft || _runs.runOf(start).letterSpacing != 0) {
      final int end = line + 1 < _lines.lineStarts.length ? _lines.lineStarts[line + 1] : _paragraphs.text.length;
      final ui.TextRange range = ui.TextRange(start: start, end: _lines.withoutLineEnd(start, end));
      final ShapedGlyph? glyph = rightToLeft ? null : _advances.shapedIn(range)?.firstOrNull?.$1;
      if (rightToLeft || glyph != null && shapeSyllable[glyph] != null) {
        final PlacedGlyph? first = _places
            .placesOf(_geometry.line(range), range)
            ?.where((g) => g.character == start)
            .firstOrNull;
        if (first != null) return first.at.dx - _advances.alignmentShift(line);
      }
    }
    return (measure.getBoxesForRange(index(start), index(start) + 1).firstOrNull?.left ?? 0) - _hanging.before(start);
  }

  /// Where the letters' ink can reach when drawn at [at].
  ui.Rect ink(ui.Offset at) {
    ui.Rect bounds = _lines.ink(at);
    for (final PlacedGlyph glyph in _places.placesFrom(at)) {
      if (glyph.glyph == 0 || glyph.dx == 0 && glyph.dy == 0) continue;
      final FontOutlines outlines = glyph.run.font!.outlines!;
      bounds = bounds.expandToInclude(_glyphInk(outlines, glyph.glyph, glyph.run.fontSize, glyph.at));
    }
    final FontOutlines? outlines = _runs.base.font?.outlines;
    if (!_paragraphs.anyList || outlines == null) return bounds;
    for (final MarkerGlyph marker in _places.markersFrom(at)) {
      bounds = bounds.expandToInclude(_glyphInk(outlines, marker.glyph, _runs.base.fontSize, marker.at));
    }
    return bounds;
  }

  static ui.Rect _glyphInk(FontOutlines outlines, int glyph, double fontSize, ui.Offset at) {
    final double scale = fontSize / outlines.unitsPerEm;
    final ui.Rect ink = outlines.outline(glyph).getBounds();
    return ui.Rect.fromLTRB(
      at.dx + ink.left * scale,
      at.dy - ink.bottom * scale,
      at.dx + ink.right * scale,
      at.dy - ink.top * scale,
    ).inflate(boundsSlack);
  }

  /// How far line [line]'s letters are moved across from where the engine aligns them.
  double alignmentShift(int line) => _advances.alignmentShift(line);

  /// How far the rounded advances move the gap before [measure]'s character [index], on [line].
  double gridShift(int index, int line) => _advances.gridShift(index, line);

  /// Every glyph drawn with its baseline's start from [at] ([TextGlyphPlaces.placesFrom]).
  List<PlacedGlyph> placesFrom(ui.Offset at, {bool cutOff = false}) => _places.placesFrom(at, cutOff: cutOff);

  /// Every list marker with the paragraphs drawn from [at] ([TextGlyphPlaces.markersFrom]).
  List<MarkerGlyph> markersFrom(ui.Offset at, {bool cutOff = false}) => _places.markersFrom(at, cutOff: cutOff);

  /// The ellipsis with the paragraphs drawn from [at]; null when no line is cut off.
  DrawnTextGlyph? ellipsisFrom(ui.Offset at) => _places.ellipsisFrom(at);

  /// The box of the text's character [offset] on [line] as drawn ([TextGlyphPlaces.drawnBoxOf]).
  ui.TextBox? drawnBoxOf(int offset, int line) => _places.drawnBoxOf(offset, line);

  /// The visible boxes along the text range, relative to the origin of the drawn paragraphs.
  Iterable<ui.Rect> shownBoxesOf(int start, int end) => _places.shownBoxesOf(start, end);

  /// Every line's decoration pieces with the paragraphs drawn from [at], as [placesFrom] places its glyphs.
  List<ui.Rect> decorationsFrom(ui.Offset at) {
    final FontOutlines? outlines = _runs.base.font?.outlines;
    if (!_runs.hasDecoration || outlines == null) return const <ui.Rect>[];
    final List<ui.TextRange> ranges = _lines.ranges();
    final List<TextLineGeometry> letters = _geometry.drawn;
    return <ui.Rect>[
      for (int i = 0; i < letters.length; i++)
        if (_places.shownPlacesOf(letters[i], ranges[i]) case final List<PlacedGlyph> places)
          for (final ui.Rect piece in _decorations.piecesByLine(places, outlines))
            piece.shift(
              at.translate(
                _lines.starts == null ? 0 : _lines.lineShift(i),
                _lines.starts == null ? 0 : _lines.lineTop(i),
              ),
            ),
    ];
  }

  /// The colors of the underlines drawn in a color of their own, of the runs starting at [runs] alone when set.
  List<HexColor> decorationColors([Set<int>? runs]) => _decorations.colors(runs);

  /// The glyphs drawn from the paragraph origin at [top].
  LaidOutTextGlyphs drawingAt(double top) => LaidOutTextGlyphs(_letters, _runs.runs, top: top);

  /// The letters of the runs starting at [runs] alone, to draw with their own fill.
  LaidOutTextGlyphs only(Set<int> runs, {double top = 0}) =>
      LaidOutTextGlyphs(_letters, _runs.runs, top: top, runs: runs);

  /// Starts keeping only the paragraphs the next paint draws.
  void sweep() => _pool.sweep();

  /// Lets go of the paragraphs the last paint didn't draw.
  void swept() => _pool.swept();
}
