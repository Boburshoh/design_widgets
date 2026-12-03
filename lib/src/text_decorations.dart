import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Rect;

import 'decoration_shapes.dart';
import 'font_outlines.dart';
import 'hex_color.dart';
import 'loaded_font.dart';
import 'placed_glyph.dart';
import 'synthesized_position.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_underline.dart';
import 'typography.dart';

/// The widest gap an underline leaves either side of a letter crossing it, in logical pixels.
const double skipInkLimit = 6.5;

/// The skip-ink padding for dots and waves relative to the underline thickness.
const double _patternedSkipInkShare = 0.6;

/// How far an underline [thickness] thick that skips ink stays from a letter crossing it, either side: as far as it's
/// thick, 0.6 as far dotted or wavy ([style]), at most [skipInkLimit].
double skipInkPad(double thickness, UnderlineStyle style) => thickness > skipInkLimit
    ? skipInkLimit
    : style == .solid
    ? thickness
    : _patternedSkipInkShare * thickness;

/// The pieces of an underline's [band], [thickness] thick, that skips ink: broken where each of [crossings] (from
/// where a letter crosses it to where that ends) crosses it and [pad] further either side; a piece narrower than half
/// the line is thick left out.
List<ui.Rect> underlinePieces(
  ui.Rect band,
  List<(double, double)> crossings, {
  required double pad,
  required double thickness,
}) {
  final double left = band.left, right = band.right;
  final List<({double left, double right})> gaps = <({double left, double right})>[
    for (final (double from, double to) in crossings) (left: from - pad, right: to + pad),
  ]..sort((a, b) => a.left.compareTo(b.left));
  final List<ui.Rect> pieces = <ui.Rect>[];
  double from = left;
  for (final (left: double gapLeft, right: double gapRight) in gaps) {
    if (gapLeft > from) pieces.add(ui.Rect.fromLTRB(from, band.top, math.min(gapLeft, right), band.bottom));
    from = math.max(from, gapRight);
  }
  if (from < right) pieces.add(ui.Rect.fromLTRB(from, band.top, right, band.bottom));
  return <ui.Rect>[
    for (final ui.Rect piece in pieces)
      if (piece.width >= thickness / 2) piece,
  ];
}

/// Where a text's underlines and strikethroughs are drawn along its placed glyphs: each line's pieces, broken where
/// letters cross an underline that skips ink, and the shapes drawn of them, dotted or wavy as each run's says.
final class TextDecorations {
  /// The decorations of [runs], along the glyphs of [text].
  TextDecorations({required this._runs, required this._text});

  final TextRuns _runs;
  final String _text;

  /// The decoration of a line of [places]: from the line's first letter to the end of its last that isn't a space; an
  /// underline the font's thickness, its top half that below the font's underline position (or as its run's underline
  /// sets them), unless it skips no ink broken where a letter crosses it and as far again either side (0.6 as far for
  /// dots and waves; at most [skipInkLimit]); a strikethrough from the font's strikeout position down.
  List<ui.Rect> _decorationOf(List<PlacedGlyph> places, FontOutlines outlines, [TextRun? run]) {
    final TextUnderline underline = run?.underline ?? _runs.base.underline;
    final LoadedFont? font = run == null ? _runs.base.font : run.font;
    final TextDecorationLine decoration = run?.decoration ?? _runs.base.decoration;
    final double drawnSize = run?.fontSize ?? _runs.base.fontSize;
    // A synthesized superscript's or subscript's line is the text's own size's, as far below its raised or lowered
    // letters as the text's own would be below its baseline.
    final double fontSize = (run?.rise ?? _runs.rise) != 0 ? drawnSize / SynthesizedPosition.scale : drawnSize;
    if (decoration == .none || font == null || places.isEmpty) return const <ui.Rect>[];
    final double em = fontSize / font.file.unitsPerEm;
    final double scale = drawnSize / outlines.unitsPerEm;
    final List<PlacedGlyph> inked = <PlacedGlyph>[...places];
    while (inked.isNotEmpty && _text[inked.last.character].trim().isEmpty) {
      inked.removeLast();
    }
    if (inked.isEmpty) return const <ui.Rect>[];
    // From the leftmost letter to the end of the rightmost, its advance rounded to the layout grid, as the letters
    // before it are placed: a line running right to left draws its letters' last first.
    double advance(PlacedGlyph p) => p.shapedAdvance ?? _gridAdvance(outlines, p.glyph) * scale;
    final double right = inked.map((PlacedGlyph p) => p.x + advance(p)).reduce(math.max);
    final double left = math.min(places.first.x, inked.map((PlacedGlyph p) => p.x).reduce(math.min));
    // Drawn on the letters' own baseline, not that rounded to whole pixels, the line keeps its place from them.
    final double baseline = places.first.y;
    if (decoration == .strikethrough) {
      final double top = baseline - font.file.strikeoutPosition * em;
      return <ui.Rect>[ui.Rect.fromLTRB(left, top, right, top + font.file.strikeoutSize * em)];
    }
    // A set thickness leaves the line's top where the font's own thickness puts it.
    final double fontThickness = font.file.underlineThickness * em;
    final double thickness = underline.thickness.at(fontSize) ?? fontThickness;
    // No line at all for a thickness of 0 or below.
    if (thickness <= 0) return const <ui.Rect>[];
    final double top =
        baseline + (underline.offset.at(fontSize) ?? -font.file.underlinePosition * em + fontThickness / 2);
    final ui.Rect band = ui.Rect.fromLTRB(left, top, right, top + thickness);
    if (!underline.skipInk) return <ui.Rect>[band];
    // A letter crosses the line within its own advance: a j's hook reaching back doesn't count.
    final List<(double, double)> crossings = <(double, double)>[
      for (final PlacedGlyph p in inked)
        if (_crossing(outlines.outline(p.glyph), glyphMatrix(scale, p), band) case final ui.Rect crossed)
          if (_crossingRange(crossed, p.x, advance(p)) case final (double, double) range) range,
    ];
    return underlinePieces(band, crossings, pad: skipInkPad(thickness, underline.style), thickness: thickness);
  }

  /// [glyph]'s advance in font units, rounded to the layout grid.
  static double _gridAdvance(FontOutlines outlines, int glyph) =>
      outlines.advance(glyph) + outlines.gridAdvanceDelta(glyph);

  /// Clips a spacing glyph's crossing to its own advance. A mark has no advance to clip to.
  static (double, double)? _crossingRange(ui.Rect ink, double start, double advance) {
    if (advance == 0) return (ink.left, ink.right);
    final double left = math.max(ink.left, start), right = math.min(ink.right, start + advance);
    return left <= right ? (left, right) : null;
  }

  /// Where [glyph], placed by [matrix], crosses [band]; null where it doesn't.
  static ui.Rect? _crossing(ui.Path glyph, Float64List matrix, ui.Rect band) {
    final ui.Path placed = ui.Path()..addPath(glyph, Offset.zero, matrix4: matrix);
    if (!placed.getBounds().overlaps(band)) return null;
    final ui.Rect crossed = ui.Path.combine(ui.PathOperation.intersect, placed, ui.Path()..addRect(band)).getBounds();
    return crossed.isEmpty ? null : crossed;
  }

  /// [_decorationOf] each line among [places], which hold one or, measured in one paragraph, several.
  Iterable<Rect> piecesByLine(List<PlacedGlyph> places, FontOutlines outlines) sync* {
    for (final List<PlacedGlyph> line in _byLine(places)) {
      for (final (List<PlacedGlyph> part, FontOutlines own, TextRun? run) in _decoratedParts(line, outlines)) {
        yield* _decorationOf(part, own, run);
      }
    }
  }

  /// [places] a line each.
  static Iterable<List<PlacedGlyph>> _byLine(List<PlacedGlyph> places) {
    final Map<double, List<PlacedGlyph>> lines = <double, List<PlacedGlyph>>{};
    for (final PlacedGlyph p in places) {
      (lines[p.y] ??= <PlacedGlyph>[]).add(p);
    }
    return lines.values;
  }

  /// Each line's decoration among [places] as the shapes drawn: a band each piece; or dots, or waves, as its run's
  /// underline draws an underline, a wave taking up on each line where the last left off. Of those [only] lets through
  /// alone: each part's own color, null for the letters' fill.
  List<List<Offset>> shapes(
    List<PlacedGlyph> places,
    FontOutlines outlines, {
    Set<int>? runs,
    bool Function(HexColor? color)? only,
  }) {
    final List<List<Offset>> shapes = <List<Offset>>[];
    int halves = 0;
    for (final List<PlacedGlyph> line in _byLine(places)) {
      for (final (List<PlacedGlyph> part, FontOutlines own, TextRun? run) in _decoratedParts(line, outlines, runs)) {
        if (_decorationOf(part, own, run) case final List<ui.Rect> pieces when pieces.isNotEmpty) {
          final bool underlined = (run?.decoration ?? _runs.base.decoration) == .underline;
          final TextUnderline underline = run?.underline ?? _runs.base.underline;
          final UnderlineStyle style = underlined ? underline.style : UnderlineStyle.solid;
          if (only == null || only(underlined ? underline.color : null)) {
            shapes.addAll(textDecorationShapes(pieces, style, left: part.first.x, halvesBefore: halves));
          }
          if (style == .wavy) halves += textDecorationHalfWaves(pieces);
        }
      }
    }
    return shapes;
  }

  /// The colors of the underlines drawn in a color of their own, of the runs starting at [runs] alone when set; each
  /// once. None while the text engine draws the letters.
  List<HexColor> colors([Set<int>? runs]) {
    if (!_runs.drawable) return const <HexColor>[];
    if (!_runs.mixed) {
      final HexColor? color = _runs.base.underline.color;
      return _runs.base.decoration == .underline && color != null ? <HexColor>[color] : const <HexColor>[];
    }
    return <HexColor>{
      for (final TextRun r in _runs.runs)
        if (r.decoration == .underline && (runs == null || runs.contains(r.start)))
          if (r.underline.color case final HexColor color) color,
    }.toList();
  }

  /// A line of [places] as its decorations go: whole in a text of one style; in a text of mixed styles, a part for
  /// each run along it, of [runs] alone when set, with its outlines and run.
  Iterable<(List<PlacedGlyph>, FontOutlines, TextRun?)> _decoratedParts(
    List<PlacedGlyph> line,
    FontOutlines outlines, [
    Set<int>? runs,
  ]) sync* {
    if (!_runs.mixed) {
      yield (line, outlines, null);
      return;
    }
    int from = 0;
    while (from < line.length) {
      final TextRun r = _runs.runOf(line[from].character);
      int to = from + 1;
      while (to < line.length && identical(_runs.runOf(line[to].character), r)) {
        to++;
      }
      if (r.decoration != .none && (runs == null || runs.contains(r.start))) {
        yield (line.sublist(from, to), r.font!.outlines!, r);
      }
      from = to;
    }
  }
}
