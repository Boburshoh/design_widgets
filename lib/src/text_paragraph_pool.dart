import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show TextBaseline;

import 'emoji_sequence.dart';
import 'font_outlines.dart';
import 'loaded_font.dart' show LoadedFontReading;
import 'paragraph_breaks.dart';
import 'text_glyph_positions.dart';
import 'text_paragraphs.dart';
import 'text_pieces.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_work_counts.dart';
import 'typography.dart';

/// One engine paragraph owned by a text's pool.
final class PooledParagraph {
  /// Wraps the pool's paragraph, counting the questions for its boxes in [counts] when given.
  PooledParagraph(this.engine, [TextWorkCounts? counts]) : positions = EngineGlyphPositions(engine, counts);

  /// The engine's paragraph.
  final ui.Paragraph engine;

  /// The glyph positions in [engine].
  final GlyphPositions positions;
}

/// Builds a text's engine paragraphs and keeps them: the measuring one, one per paint (the whole text, or a line
/// each), and those of each line laid out for placing alone; and lets go of those a paint no longer draws.
final class TextParagraphPool {
  /// The pool of [runs]' paragraphs, of [pieces], built first with [measuredWith]'s paint, which [measuredWith] names.
  TextParagraphPool({
    required this._runs,
    required TextParagraphs paragraphs,
    required this._pieces,
    required TypesetLayout layout,
    required KeyedPaint measuredWith,
    this._counts,
  }) : _paragraphs = paragraphs,
       _engineAlign = layout.engineAlign,
       paragraphStyle = engineStyle(layout.engineAlign, direction: paragraphs.direction),
       measurePaint = measuredWith.paint {
    measure = PooledParagraph(build(0, _text.length, measurePaint, layoutWidth: null), _counts);
  }

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  TextPieces _pieces;
  final TextWorkCounts? _counts;

  String get _text => _paragraphs.text;

  /// The alignment the engine lays the lines out with.
  final HorizontalTextAlign _engineAlign;

  /// The text's own paragraph style: its alignment, and the direction its first paragraph runs.
  final ui.ParagraphStyle paragraphStyle;

  /// The separator has no language, so it can end the engine's shaping run without changing the surrounding text.
  static const ui.Locale _paragraphBoundaryLocale = ui.Locale('und');

  /// One paragraph style per alignment and direction, shared by every text.
  static final Map<(HorizontalTextAlign, ui.TextDirection), ui.ParagraphStyle> _styles =
      Map<(HorizontalTextAlign, ui.TextDirection), ui.ParagraphStyle>.unmodifiable({
        for (final HorizontalTextAlign align in HorizontalTextAlign.values)
          for (final ui.TextDirection direction in ui.TextDirection.values)
            (align, direction): ui.ParagraphStyle(textAlign: align.textAlign, textDirection: direction),
      });

  /// The paragraph style of [align] and [direction].
  static ui.ParagraphStyle engineStyle(HorizontalTextAlign align, {required ui.TextDirection direction}) =>
      _styles[(align, direction)]!;

  /// A paragraph of the text from [start] to [end], laid out at [layoutWidth] when set; with the breaks
  /// [TextPieces.forced] makes, unless [forced] is false; aligned as the text is, or by [paragraphStyle].
  ui.Paragraph build(
    int start,
    int end,
    ui.Paint paint, {
    required double? layoutWidth,
    bool forced = true,
    ui.ParagraphStyle? paragraphStyle,
    Set<int>? drawnRuns,
  }) {
    final TextRun base = _runs.base;
    final ui.ParagraphBuilder builder = ui.ParagraphBuilder(
      paragraphStyle ??
          (_paragraphs.directionsDiffer
              ? engineStyle(_engineAlign, direction: _paragraphs.directionAt(start))
              : this.paragraphStyle),
    )..pushStyle(base.engineStyle(paint, base.letterSpacing));
    for (final EngineTextPiece(text: String piece, :double? spacing, :int at, :bool paragraphBoundary) in _pieces.of(
      start,
      end,
      forced: forced,
    )) {
      final TextRun run = _runs.runOf(at);
      if (paragraphBoundary) {
        // A single long right-to-left run can shrink the measured advance of its first glyph.
        builder
          ..pushStyle(run.engineStyle(paint, run.letterSpacing, locale: _paragraphBoundaryLocale))
          ..addText(piece)
          ..pop();
        continue;
      }
      if (piece == '\r' && isPairedCarriageReturn(_text, at)) {
        builder.addPlaceholder(
          _carriageReturnWidth(run),
          run.lineHeight,
          ui.PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          baselineOffset: run.lineHeight / 2 + (run.ascent - run.descent) / 2,
        );
        continue;
      }
      if (piece.startsWith(TextPieces.indentSpace) && run.emoji != null) {
        builder.pushStyle(ui.TextStyle(fontSize: 0));
        builder.addPlaceholder(
          run.fontSize + run.letterSpacing,
          run.fontSize,
          ui.PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          baselineOffset: emojiAscent * run.fontSize,
        );
        if (piece.length > 1) builder.addText(piece.substring(1));
        builder.pop();
        continue;
      }
      if (piece == TextPieces.indentSpace) {
        // As tall as a line of the text, so a line it's alone on stands as tall.
        builder.addPlaceholder(
          spacing ?? 0,
          base.lineHeight,
          ui.PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          baselineOffset: _runs.baselineInLine(.standard),
        );
        continue;
      }
      if (_runs.mixed) {
        _addRuns(builder, piece, spacing, at, paint, drawnRuns);
        continue;
      }
      if (spacing != null) builder.pushStyle(base.engineStyle(paint, spacing));
      builder.addText(piece);
      if (spacing != null) builder.pop();
    }
    final ui.Paragraph paragraph = builder.build();
    if (_counts case final TextWorkCounts counts) counts.paragraphs++;
    if (layoutWidth != null) paragraph.layout(ui.ParagraphConstraints(width: layoutWidth));
    return paragraph;
  }

  static double _carriageReturnWidth(TextRun run) {
    final FontOutlines? outlines = run.font?.outlines;
    final int glyph = outlines?.glyphOf(0x0D) ?? 0;
    // The default blank advance is 0.26 em, rounded to the layout grid.
    final double em = glyph == 0
        ? 266 / 1024
        : (outlines!.advance(glyph) + outlines.gridAdvanceDelta(glyph)) / outlines.unitsPerEm;
    return math.max(0, run.fontSize * em + run.letterSpacing);
  }

  /// Adds [piece], from the text's character [at] (a mark the paragraph adds, by the character it's added for), in
  /// each run's own style it holds, [spacing] in place of the runs' letter spacing when set. Runs outside
  /// [drawnRuns] keep their shaping and layout with a transparent foreground.
  void _addRuns(
    ui.ParagraphBuilder builder,
    String piece,
    double? spacing,
    int at,
    ui.Paint paint,
    Set<int>? drawnRuns,
  ) {
    // A mark the paragraph adds isn't the text's: it takes the style of the character it's added for.
    final bool own = at + piece.length <= _text.length && _text.startsWith(piece, at);
    void add(TextRun run, String text) {
      if (own && run.missing) {
        _addMissingGlyph(builder, run, text.length);
        return;
      }
      final ui.Paint foreground = drawnRuns == null || drawnRuns.contains(run.start) ? paint : _clear;
      builder
        ..pushStyle(run.engineStyle(foreground, spacing ?? run.letterSpacing))
        ..addText(text)
        ..pop();
    }

    if (!own) {
      add(_runs.runAt(at), piece);
      return;
    }
    int from = 0;
    while (from < piece.length) {
      final TextRun r = _runs.runAt(at + from);
      final int to = math.min(piece.length, r.end - at);
      add(r, piece.substring(from, to));
      from = to;
    }
  }

  // The measuring paragraph uses the named font's advance on every platform.
  void _addMissingGlyph(ui.ParagraphBuilder builder, TextRun run, int units) {
    builder.addPlaceholder(
      math.max(0, run.missingAdvance + run.letterSpacing),
      run.lineHeight,
      ui.PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      baselineOffset: run.lineHeight / 2 + (run.ascent - run.descent) / 2,
    );
    // Keep the engine's UTF-16 indices aligned with the text for a supplementary character.
    if (units > 1) {
      builder
        ..pushStyle(run.engineStyle(_clear, 0))
        ..addText(TextPieces.joiner * (units - 1))
        ..pop();
    }
  }

  late final ui.Paint _clear = ui.Paint()..color = const ui.Color(0x00000000);

  /// The paragraph used to measure the whole text.
  late PooledParagraph measure;

  /// The paint the measuring paragraph is built with.
  final ui.Paint measurePaint;

  /// Each paint's letters: the whole text in one paragraph, or a paragraph each of the text's [ranges].
  final Map<Object, PooledParagraph> _drawn = <Object, PooledParagraph>{};

  /// The paragraphs the new plan draws, while its first paint sorts out the old ones.
  Set<Object>? _kept;

  /// Whether a plan has painted with these paragraphs; until then there is nothing old to let go of.
  bool _painted = false;

  final Map<ui.TextRange, PooledParagraph> _placements = <ui.TextRange, PooledParagraph>{};

  /// The engine paragraph of [range] drawn in [paint] and identified by [key].
  PooledParagraph drawing(Object key, ui.Paint paint, ui.TextRange range, double layoutWidth, {Set<int>? drawnRuns}) {
    final Object paragraphKey = (key, range, drawnRuns?.join(','));
    _kept?.add(paragraphKey);
    return _drawn.putIfAbsent(
      paragraphKey,
      () => PooledParagraph(
        build(range.start, range.end, paint, layoutWidth: layoutWidth, drawnRuns: drawnRuns),
        _counts,
      ),
    );
  }

  /// The paragraph used to place glyphs in [range].
  PooledParagraph placing(ui.TextRange range, double layoutWidth) => _placements.putIfAbsent(
    range,
    () => PooledParagraph(build(range.start, range.end, ui.Paint(), layoutWidth: layoutWidth), _counts),
  );

  /// Rebuilds the measuring paragraph at [layoutWidth] with the breaks in [pieces].
  void rebuildMeasure(TextPieces pieces, double? layoutWidth) {
    final PooledParagraph old = measure;
    _pieces = pieces;
    measure = PooledParagraph(build(0, _text.length, measurePaint, layoutWidth: layoutWidth), _counts);
    old.engine.dispose();
  }

  /// Starts keeping only the paragraphs the next paint draws.
  void sweep() {
    if (_painted) _kept = <Object>{};
    _painted = true;
  }

  /// Disposes drawing paragraphs that the current plan did not use.
  void swept() {
    final Set<Object>? kept = _kept;
    if (kept == null) return;
    _kept = null;
    _drawn.removeWhere((Object key, PooledParagraph paragraph) {
      if (kept.contains(key)) return false;
      paragraph.engine.dispose();
      return true;
    });
  }

  /// Lets go of every paragraph.
  void dispose() {
    for (final PooledParagraph paragraph in <PooledParagraph>[measure, ..._placements.values, ..._drawn.values]) {
      paragraph.engine.dispose();
    }
    _placements.clear();
    _drawn.clear();
    _kept = null;
  }
}
