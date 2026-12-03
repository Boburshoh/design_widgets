import 'dart:ui' as ui;

import 'stroke.dart';
import 'text_letter_paths.dart';
import 'text_parts.dart';
import 'text_run.dart';

export 'text_parts.dart' show ImageGlyphMode, TextGlyphDraw, TextParts;

/// The letters of a text, drawn with any paint: laid-out paragraphs, or outlines.
abstract interface class TextGlyphs {
  /// Returns the local bounds of [parts], including [stroke]'s outer band when given.
  ui.Rect boundsOf({Stroke? stroke, TextParts parts = .all});

  /// Draws the letters and decorations on [canvas] according to [drawing].
  void draw(ui.Canvas canvas, TextGlyphDraw drawing);

  /// Whether the glyphs carry their own colors.
  bool get hasIntrinsicColors;

  /// The outline glyphs, with the image glyphs left out.
  TextGlyphs get outlineGlyphs;

  /// The image glyphs, with the outline glyphs left out; null when there are none.
  TextGlyphs? get imageGlyphs;
}

/// A paintable view of a layout, with its baseline origin and optional run selection.
final class LaidOutTextGlyphs implements TextGlyphs {
  /// The [paths] for this layout, with selected runs [runs] and a text origin at [top].
  LaidOutTextGlyphs(this._paths, this._textRuns, {this._top = 0, Set<int>? runs})
    : _runs = runs == null ? null : Set<int>.unmodifiable(runs);

  final TextLetterPaths _paths;
  final List<TextRun> _textRuns;
  final double _top;
  final Set<int>? _runs;

  bool _contains(TextRun run) => _runs?.contains(run.start) ?? true;

  @override
  bool get hasIntrinsicColors => _textRuns.any((TextRun r) => _contains(r) && r.emoji != null);

  @override
  late final TextGlyphs outlineGlyphs = LaidOutTextGlyphs(
    _paths,
    _textRuns,
    top: _top,
    runs: <int>{
      for (final TextRun run in _textRuns)
        if (_contains(run) && run.emoji == null) run.start,
    },
  );

  @override
  late final TextGlyphs? imageGlyphs = hasIntrinsicColors
      ? LaidOutTextGlyphs(
          _paths,
          _textRuns,
          top: _top,
          runs: <int>{
            for (final TextRun run in _textRuns)
              if (_contains(run) && run.emoji != null) run.start,
          },
        )
      : null;

  @override
  ui.Rect boundsOf({Stroke? stroke, TextParts parts = .all}) =>
      _paths.boundsOf(stroke: stroke, parts: parts, runs: _runs, drawnTop: _top);

  /// Where the painted outlines lie before raster baseline rounding. Image glyphs carry their own colors.
  ui.Rect patternBounds({Stroke? uncutStroke}) => _paths.boundsOf(
    stroke: uncutStroke,
    runs: _runs,
    drawnTop: _top,
    roundBaseline: false,
    includeImageGlyphs: false,
  );

  @override
  void draw(ui.Canvas canvas, TextGlyphDraw drawing) => _paths.draw(canvas, drawing, runs: _runs, drawnTop: _top);

  /// Paints the outlines and decorations without the image glyph artwork.
  void drawWithoutImages(ui.Canvas canvas, TextGlyphDraw drawing) =>
      _paths.draw(canvas, drawing, runs: _runs, drawnTop: _top, includeImages: false);

  /// Paints just the image glyph artwork using the current pixel footprint.
  void drawImages(ui.Canvas canvas, TextGlyphDraw drawing, {required double pixel}) =>
      _paths.drawImages(canvas, drawing, runs: _runs, drawnTop: _top, pixel: pixel);
}
