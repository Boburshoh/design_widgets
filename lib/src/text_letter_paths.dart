import 'dart:ui' as ui;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show immutable, setEquals;

import 'emoji_sequence.dart';
import 'font_outlines.dart';
import 'font_registry.dart';
import 'hex_color.dart';
import 'image_sampling.dart';
import 'list_markers.dart';
import 'loaded_font.dart' show LoadedFontReading;
import 'placed_glyph.dart';
import 'stroke.dart';
import 'stroke_dashes.dart';
import 'stroke_rendering.dart';
import 'stroke_width_profile.dart' show StrokeWidthProfile;
import 'text_decorations.dart';
import 'text_emoji.dart';
import 'text_geometry.dart';
import 'text_glyph_places.dart';
import 'text_lines.dart';
import 'text_outline_pieces.dart';
import 'text_paragraph_pool.dart';
import 'text_parts.dart';
import 'text_run.dart';
import 'text_runs.dart';
import 'text_stroke_profile.dart';

/// A text's letters drawn as their fonts' outlines, each paragraph's kept until it's laid out again: whole, filled
/// with their decoration, stroked, dashed, or of some runs alone; or by the text engine where the outlines can't.
final class TextLetterPaths {
  /// The letters of [runs] in [pool]'s paragraphs, drawn on [lines] where [places] puts them.
  TextLetterPaths({
    required this._fonts,
    required this._runs,
    required this._lines,
    required this._pool,
    required this._geometry,
    required this._places,
    required this._decorations,
  });

  final FontRegistry _fonts;
  final TextRuns _runs;
  final TextLines _lines;
  final TextParagraphPool _pool;
  final TextGeometry _geometry;
  final TextGlyphPlaces _places;
  final TextDecorations _decorations;

  void _drawImages(
    ui.Canvas canvas,
    TextLineGeometry paragraph,
    ui.TextRange range,
    ui.Offset at,
    ui.Paint paint, {
    Set<int>? runs,
    ImageGlyphMode images = .artwork,
    ImagePixelAxes? pixels,
  }) {
    if (paint.style == ui.PaintingStyle.stroke) return;
    for (final (ui.Rect bounds, List<int> points) in _imagePlaces(paragraph, range, at, runs)) {
      if (images == .boxes) {
        canvas.drawRect(bounds, paint);
        continue;
      }
      final String text = String.fromCharCodes(points);
      final ui.Image image = _fonts.emojiImage((
        text,
        images,
      ), () => rasterizeEmoji(_fonts, text, hard: images == .hardAlpha));
      final ui.Paint picturePaint = ui.Paint()
        ..color = ui.Color.fromRGBO(255, 255, 255, paint.color.a)
        ..blendMode = paint.blendMode
        ..filterQuality = ui.FilterQuality.medium;
      final ui.FragmentShader? shader = pixels == null ? null : fittedPictureShader(image, bounds, pixels);
      if (pixels != null && shader != null) {
        final double x = (pixels.across.dx.abs() + pixels.down.dx.abs()) / 2;
        final double y = (pixels.across.dy.abs() + pixels.down.dy.abs()) / 2;
        final ui.Rect coverage = ui.Rect.fromLTRB(bounds.left - x, bounds.top - y, bounds.right + x, bounds.bottom + y);
        canvas.drawRect(coverage, picturePaint..shader = shader);
        shader.dispose();
        continue;
      }
      canvas.drawImageRect(
        image,
        ui.Offset.zero & ui.Size(image.width.toDouble(), image.height.toDouble()),
        bounds,
        picturePaint,
      );
    }
  }

  Iterable<(ui.Rect, List<int>)> _imagePlaces(
    TextLineGeometry paragraph,
    ui.TextRange range,
    ui.Offset at,
    Set<int>? runs,
  ) sync* {
    final Iterable<PlacedGlyph> places =
        _places.shownPlacesOf(paragraph, range) ?? _places.engineImagePlaces(paragraph, range);
    for (final PlacedGlyph place in places) {
      final TextRun run = _runs.runOf(place.character);
      if (run.emoji case final List<int> points when runs == null || runs.contains(run.start)) {
        final double em = run.fontSize;
        // Image glyphs share the line's whole-pixel drawing baseline.
        yield (ui.Rect.fromLTWH(at.dx + place.x, at.dy + place.y - emojiAscent * em, em, em), points);
      }
    }
  }

  /// Which decorations a draw of [parts] takes, by their own color: with the letters, those without one; alone, those
  /// of [color], or all when it's null.
  static bool Function(HexColor? own)? _decorationFilter(TextParts parts, HexColor? color) => switch (parts) {
    .letterOutlines => (HexColor? own) => false,
    .letters => (HexColor? own) => own == null,
    .decoration when color != null => (HexColor? own) => own == color,
    _ => null,
  };

  static String? _runsKey(Set<int>? runs) => runs == null ? null : (runs.toList()..sort()).join(',');

  List<List<Offset>> _decorationShapes(
    TextLineGeometry paragraph,
    List<PlacedGlyph> places,
    FontOutlines outlines,
    Set<int>? runs,
    bool Function(HexColor?)? only,
    TextParts parts,
    HexColor? color,
  ) => paragraph.decorationShapes((
    only == null ? #all : parts,
    color,
    _runsKey(runs),
  ), () => _decorations.shapes(places, outlines, runs: runs, only: only));

  /// The bounds of the selected paths and image glyphs in the text box.
  ui.Rect boundsOf({
    Stroke? stroke,
    TextParts parts = .all,
    Set<int>? runs,
    required double drawnTop,
    bool roundBaseline = true,
    bool includeImageGlyphs = true,
  }) {
    final List<ui.TextRange> ranges = _lines.ranges();
    final List<TextLineGeometry> paragraphs = _geometry.drawn;
    final bool includesImages =
        includeImageGlyphs &&
        (parts == .all || parts == .letters) &&
        _runs.runs.any((TextRun run) => run.emoji != null);
    ui.Rect? bounds;
    for (int i = 0; i < paragraphs.length; i++) {
      final TextLineGeometry paragraph = paragraphs[i];
      final ui.Offset place = _drawnPlace(Offset.zero, i, drawnTop, roundBaseline: roundBaseline);
      if (includesImages) {
        for (final (ui.Rect image, _) in _imagePlaces(paragraph, ranges[i], place, runs)) {
          bounds = bounds?.expandToInclude(image) ?? image;
        }
      }
      ui.Path? path = runs != null
          ? _runLettersOf(paragraph, ranges[i], runs, parts: parts)
          : switch (parts) {
              .letterOutlines => _lettersOf(paragraph, ranges[i]),
              .letters => _lettersWithFillDecorationOf(paragraph, ranges[i]),
              .decoration => _decorationShapeOf(paragraph, ranges[i]),
              .all => _outlinesOf(paragraph, ranges[i]),
            };
      if (path == null) continue;
      if (stroke != null && stroke.outset > 0) {
        final ui.Path band = _profiled(
          paragraph,
          stroke.copyWith(weight: 2 * stroke.outset, position: .center),
          range: ranges[i],
          parts: parts,
          runs: runs,
        );
        path = ui.Path.from(path)..addPath(band, Offset.zero);
      }
      final ui.Rect own = path.getBounds().shift(place);
      if (!own.isEmpty) bounds = bounds?.expandToInclude(own) ?? own;
    }
    return bounds ?? ui.Rect.zero;
  }

  /// [paragraph]'s letters of the runs starting at [runs], as its [_lettersOf] draws all of them, with their
  /// decorations as [parts] and [decorationColor] take them; with [parts] `.decoration`, those alone.
  ui.Path? _runLettersOf(
    TextLineGeometry paragraph,
    ui.TextRange range,
    Set<int> runs, {
    TextParts parts = .all,
    HexColor? decorationColor,
  }) => paragraph.path((#runLetters, parts, decorationColor, _runsKey(runs)), () {
    final List<PlacedGlyph>? places = _places.shownPlacesOf(paragraph, range);
    if (places == null) return null;
    final bool Function(HexColor? color)? only = _decorationFilter(parts, decorationColor);
    final FontOutlines? textOutlines = _runs.base.font?.outlines;
    if (parts == .decoration) {
      if (textOutlines == null) return null;
      final ui.Path decoration = ui.Path();
      for (final List<Offset> shape in _decorationShapes(
        paragraph,
        places,
        textOutlines,
        runs,
        only,
        parts,
        decorationColor,
      )) {
        decoration.addPolygon(shape, true);
      }
      return decoration;
    }
    final ui.Path path = ui.Path();
    for (final PlacedGlyph p in places) {
      if (p.glyph == 0) continue;
      final TextRun r = _runs.runOf(p.character);
      if (!runs.contains(r.start)) continue;
      final FontOutlines own = r.font!.outlines!;
      path.addPath(own.outline(p.glyph), Offset.zero, matrix4: glyphMatrix(r.fontSize / own.unitsPerEm, p));
    }
    final FontOutlines? outlines = _runs.base.font?.outlines;
    if (outlines == null) return path;
    // A list's markers take the text's own style, so they're drawn with the runs that take its fill.
    if (_drawsMarkers(runs)) {
      final double scale = _runs.base.fontSize / outlines.unitsPerEm;
      for (final MarkerGlyph m in _places.markerGlyphs(paragraph, places, outlines)) {
        path.addPath(outlines.outline(m.glyph), Offset.zero, matrix4: glyphMatrixAt(scale, m.at));
      }
    }
    if (_places.ellipsisOf(paragraph, range) case final TextEllipsis e when runs.contains(e.run.start)) {
      final _AddedGlyph g = _ellipsisGlyph(e);
      path.addPath(g.outlines.outline(g.glyph), Offset.zero, matrix4: glyphMatrixAt(g.scale, g.at));
    }
    final List<List<Offset>> shapes = _decorationShapes(
      paragraph,
      places,
      outlines,
      runs,
      only,
      parts,
      decorationColor,
    );
    if (shapes.isEmpty) return path;
    final ui.Path decoration = ui.Path();
    for (final List<Offset> shape in shapes) {
      decoration.addPolygon(shape, true);
    }
    return ui.Path.combine(.union, path, decoration);
  });

  /// Draws the selected paths and any engine fallback in the supplied paint.
  void draw(
    ui.Canvas canvas,
    TextGlyphDraw drawing, {
    required double drawnTop,
    Set<int>? runs,
    bool includeImages = true,
  }) {
    final TextGlyphDraw(:key, :paint, :at, :dashes, :stroke, :parts, :decorationColor, :images) = drawing;
    final bool stroked = paint.style == ui.PaintingStyle.stroke;
    final Stroke? profile = stroked && stroke?.profiled == true ? stroke : null;
    final List<TextLineGeometry> letters = _geometry.drawn;
    // Each line's paragraph has the first line's baseline; one line height apart.
    for (int i = 0; i < letters.length; i++) {
      final TextLineGeometry line = letters[i];
      final ui.Offset place = _drawnPlace(at, i, drawnTop);
      final ui.Path? outlines = _pathForDraw(
        line,
        parts: parts,
        runs: runs,
        dashes: dashes,
        profile: profile,
        stroked: stroked,
        decorationColor: decorationColor,
      );
      if (outlines != null) {
        final ui.Paint drawn = profile == null ? paint : (ui.Paint.from(paint)..style = ui.PaintingStyle.fill);
        canvas
          ..save()
          ..translate(place.dx, place.dy)
          ..drawPath(outlines, drawn)
          ..restore();
      } else if (parts != .decoration) {
        final PooledParagraph paragraph = _pool.drawing(key, paint, line.range, _lines.layoutWidth, drawnRuns: runs);
        canvas.drawParagraph(paragraph.engine, place.translate(0, _engineRounding(paragraph)));
      }
      if (includeImages && parts != .decoration) {
        _drawImages(canvas, line, line.range, place, paint, runs: runs, images: images);
      }
    }
  }

  /// Paints intrinsic artwork directly when the outline coverage is resolved on a separate grid.
  void drawImages(
    ui.Canvas canvas,
    TextGlyphDraw drawing, {
    required double drawnTop,
    required double pixel,
    Set<int>? runs,
  }) {
    if (drawing.parts == .decoration || drawing.paint.style == .stroke) return;
    final ImagePixelAxes pixels = imagePixelsOn(canvas, pixel);
    for (final (int index, TextLineGeometry line) in _geometry.drawn.indexed) {
      final Offset place = _drawnPlace(drawing.at, index, drawnTop);
      _drawImages(canvas, line, line.range, place, drawing.paint, runs: runs, images: drawing.images, pixels: pixels);
    }
  }

  ui.Path? _pathForDraw(
    TextLineGeometry line, {
    required TextParts parts,
    required Set<int>? runs,
    required List<double> dashes,
    required Stroke? profile,
    required bool stroked,
    required HexColor? decorationColor,
  }) {
    final ui.TextRange range = line.range;
    if (_places.engineDraws(line)) return null;
    if (runs != null) {
      if (profile != null) {
        return _profiled(line, profile, range: range, parts: parts, runs: runs, decorationColor: decorationColor);
      }
      return parts == .all && dashes.isNotEmpty
          ? _dashedOutlinesOf(line, range, dashes, runs: runs)
          : _runLettersOf(line, range, runs, parts: parts, decorationColor: decorationColor);
    }
    final ui.Path? outlines = switch (parts) {
      .letterOutlines => _lettersOf(line, range),
      .letters => _lettersWithFillDecorationOf(line, range),
      .decoration => _decorationShapeOf(line, range, parts: .decoration, color: decorationColor) ?? ui.Path(),
      .all when dashes.isNotEmpty && profile == null => _dashedOutlinesOf(line, range, dashes),
      .all when stroked => _outlinesOf(line, range),
      .all => _filledOutlinesOf(line, range),
    };
    return profile == null || outlines == null
        ? outlines
        : _profiled(line, profile, range: range, parts: parts, decorationColor: decorationColor);
  }

  ui.Path _profiled(
    TextLineGeometry paragraph,
    Stroke stroke, {
    required ui.TextRange range,
    required TextParts parts,
    Set<int>? runs,
    HexColor? decorationColor,
  }) {
    final BasicStrokeSettings settings = stroke.drawnSettings;
    final _ProfileKey key = _ProfileKey(
      parts: parts,
      decorationColor: decorationColor,
      runs: runs,
      weight: stroke.weight,
      profile: settings.widthProfile,
      join: settings.join,
      miterLimit: settings.miterLimit,
    );
    return paragraph.path(key, () {
      final List<PlacedGlyph>? places = _places.shownPlacesOf(paragraph, range);
      final FontOutlines? outlines = _runs.base.font?.outlines;
      if (places == null || outlines == null) return ui.Path();
      final List<List<ProfileContour>> glyphs = <List<ProfileContour>>[];
      if (parts != .decoration) {
        for (final PlacedGlyph p in places) {
          if (p.glyph == 0) continue;
          final TextRun r = _runs.runOf(p.character);
          if (runs != null && !runs.contains(r.start)) continue;
          final FontOutlines own = r.font!.outlines!;
          glyphs.add(
            OutlinePieces.fromGlyph(own, p.glyph, scale: r.fontSize / own.unitsPerEm, at: p.paintAt).profileContours,
          );
        }
        for (final _AddedGlyph g in _glyphsAdded(paragraph, range, places, outlines, runs: runs)) {
          glyphs.add(OutlinePieces.fromGlyph(g.outlines, g.glyph, scale: g.scale, at: g.at).profileContours);
        }
      }
      return profiledGlyphs(
        glyphs,
        stroke,
        decorations: _decorationShapes(
          paragraph,
          places,
          outlines,
          runs,
          _decorationFilter(parts, decorationColor),
          parts,
          decorationColor,
        ),
      );
    })!;
  }

  /// Where the [i]th paragraph drawn goes when they start at [at]: its line where it's laid out, but for its baseline
  /// landing on a whole pixel of the box. Only the drawing rounds it: what's laid out and what's written out keep it.
  ui.Offset _drawnPlace(ui.Offset at, int i, double drawnTop, {bool roundBaseline = true}) {
    final double baseline = drawnTop + _lines.lineBaseline(i);
    final double rounding = roundBaseline ? baseline.roundToDouble() - baseline : 0;
    return _lines.starts == null
        ? at.translate(0, rounding)
        : at.translate(_lines.lineShift(i), _lines.lineTop(i) + rounding);
  }

  /// How far to shift [paragraph], containing one line, so the engine's baseline lands on the text's first baseline.
  double _engineRounding(PooledParagraph paragraph) =>
      _lines.starts != null ? _lines.firstBaseline - paragraph.engine.alphabeticBaseline.roundToDouble() : 0;

  /// [_outlinesOf] as a fill draws it: with a decoration, the letters and it as one shape, so neither cuts the other
  /// nor doubles where they cross; a stroke outlines each apart.
  ui.Path? _filledOutlinesOf(TextLineGeometry paragraph, ui.TextRange range) => paragraph.path(#filled, () {
    final ui.Path? letters = _lettersOf(paragraph, range);
    final ui.Path? decoration = letters == null ? null : _decorationShapeOf(paragraph, range);
    return decoration == null ? letters : ui.Path.combine(.union, letters!, decoration);
  });

  /// [paragraph]'s font outlines where [TextGlyphPlaces.placesOf] puts them, with its marker and ellipsis;
  /// null when the text engine must draw them.
  ui.Path? _lettersOf(TextLineGeometry paragraph, ui.TextRange range) => paragraph.path(#letters, () {
    final List<PlacedGlyph>? places = _places.shownPlacesOf(paragraph, range);
    final FontOutlines? outlines = _runs.base.font?.outlines;
    ui.Path? path;
    if (places != null && outlines != null) {
      path = ui.Path();
      for (final PlacedGlyph p in places) {
        if (p.glyph == 0) continue;
        final TextRun r = _runs.runOf(p.character);
        final FontOutlines own = r.font!.outlines!;
        path.addPath(own.outline(p.glyph), Offset.zero, matrix4: glyphMatrix(r.fontSize / own.unitsPerEm, p));
      }
      for (final _AddedGlyph m in _glyphsAdded(paragraph, range, places, outlines)) {
        path.addPath(m.outlines.outline(m.glyph), Offset.zero, matrix4: glyphMatrixAt(m.scale, m.at));
      }
    }
    return path;
  });

  /// [paragraph]'s decoration as drawn: its bands, dots or waves, filtered by their own [color] when
  /// set; null for none, or letters the text engine draws.
  ui.Path? _decorationShapeOf(
    TextLineGeometry paragraph,
    ui.TextRange range, {
    TextParts parts = .all,
    HexColor? color,
  }) {
    final bool Function(HexColor? color)? only = _decorationFilter(parts, color);
    // Kept by which of them it takes: all, those drawn in the fill, or those of one color.
    final Object key = (#decoration, only == null ? #all : parts, color);
    return paragraph.path(key, () {
      final List<PlacedGlyph>? places = _places.shownPlacesOf(paragraph, range);
      final FontOutlines? outlines = _runs.base.font?.outlines;
      ui.Path? path;
      if (places != null && outlines != null && _runs.hasDecoration) {
        final List<List<Offset>> shapes = _decorationShapes(paragraph, places, outlines, null, only, parts, color);
        if (shapes.isNotEmpty) {
          path = ui.Path();
          for (final List<Offset> shape in shapes) {
            path.addPolygon(shape, true);
          }
        }
      }
      return path;
    });
  }

  /// [paragraph]'s letters and, as one shape with them, the decorations drawn in their fill: those without a color of
  /// their own, while others have one.
  ui.Path? _lettersWithFillDecorationOf(TextLineGeometry paragraph, ui.TextRange range) =>
      paragraph.path(#lettersAndFill, () {
        final ui.Path? letters = _lettersOf(paragraph, range);
        if (letters == null) return null;
        final ui.Path? decoration = _decorationShapeOf(paragraph, range, parts: .letters);
        return decoration == null ? letters : ui.Path.combine(.union, letters, decoration);
      });

  /// [paragraph]'s letters, and its decoration's contours apart, as a stroke outlines them; null when the text engine
  /// must draw them.
  ui.Path? _outlinesOf(TextLineGeometry paragraph, ui.TextRange range) => paragraph.path(#outlined, () {
    final ui.Path? letters = _lettersOf(paragraph, range);
    final ui.Path? decoration = letters == null ? null : _decorationShapeOf(paragraph, range);
    return decoration == null
        ? letters
        : (ui.Path()
            ..addPath(letters!, Offset.zero)
            ..addPath(decoration, Offset.zero));
  });

  /// [paragraph]'s letters' outlines dashed: each contour's segments, as the font gives them, pieces of the outline
  /// (`dashedOutline`), each letter at its own run's size; with [runs], only the letters of the runs starting there.
  /// Null when the text engine must draw them, which draws them solid.
  ui.Path? _dashedOutlinesOf(TextLineGeometry paragraph, ui.TextRange range, List<double> dashes, {Set<int>? runs}) {
    return paragraph.path((#dashed, dashes.join(','), _runsKey(runs)), () {
      final List<PlacedGlyph>? places = _places.shownPlacesOf(paragraph, range);
      final FontOutlines? outlines = _runs.base.font?.outlines;
      if (places == null || outlines == null) return null;
      bool drawn(TextRun run) => runs == null || runs.contains(run.start);
      final ui.Path path = ui.Path();
      final double scale = _runs.base.fontSize / outlines.unitsPerEm;
      for (final _AddedGlyph g in <_AddedGlyph>[
        for (final PlacedGlyph p in places)
          if (_runs.runOf(p.character) case final TextRun r when p.glyph != 0 && drawn(r))
            _AddedGlyph(
              glyph: p.glyph,
              at: p.paintAt,
              outlines: r.font!.outlines!,
              scale: r.fontSize / r.font!.outlines!.unitsPerEm,
            ),
        if (runs == null || _drawsMarkers(runs))
          for (final MarkerGlyph m in _places.markerGlyphs(paragraph, places, outlines))
            _AddedGlyph(glyph: m.glyph, at: m.at, outlines: outlines, scale: scale),
        if (_places.ellipsisOf(paragraph, range) case final TextEllipsis e when drawn(e.run)) _ellipsisGlyph(e),
      ]) {
        final OutlinePieces pieces = OutlinePieces.fromGlyph(g.outlines, g.glyph, scale: g.scale, at: g.at);
        for (final List<ui.Path> contour in pieces.contours) {
          path.addPath(dashedOutline(contour, dashes), Offset.zero);
        }
      }
      for (final List<Offset> shape in _decorationShapes(paragraph, places, outlines, runs, null, .all, null)) {
        final OutlinePieces pieces = OutlinePieces()..moveTo(shape.first);
        for (final Offset point in shape.skip(1)) {
          pieces.lineTo(point);
        }
        pieces.close();
        for (final List<ui.Path> contour in pieces.contours) {
          path.addPath(dashedOutline(contour, dashes), Offset.zero);
        }
      }
      return path;
    });
  }

  /// Whether the runs starting at [runs] draw the list markers: those taking the text's own fill, as markers do.
  bool _drawsMarkers(Set<int> runs) => runs.any((int start) => _runs.runAt(start).fill == null);

  /// The glyphs drawn with a line's letters that the text doesn't hold: its list marker, in the text's own style, and
  /// its ellipsis, in its run's.
  List<_AddedGlyph> _glyphsAdded(
    TextLineGeometry paragraph,
    ui.TextRange range,
    List<PlacedGlyph> places,
    FontOutlines outlines, {
    Set<int>? runs,
  }) => <_AddedGlyph>[
    if (runs == null || _drawsMarkers(runs))
      for (final MarkerGlyph m in _places.markerGlyphs(paragraph, places, outlines))
        _AddedGlyph(glyph: m.glyph, at: m.at, outlines: outlines, scale: _runs.base.fontSize / outlines.unitsPerEm),
    if (_places.ellipsisOf(paragraph, range) case final TextEllipsis e when runs == null || runs.contains(e.run.start))
      _ellipsisGlyph(e),
  ];

  static _AddedGlyph _ellipsisGlyph(TextEllipsis e) {
    final FontOutlines outlines = e.run.font!.outlines!;
    return _AddedGlyph(glyph: e.glyph, at: e.at, outlines: outlines, scale: e.run.fontSize / outlines.unitsPerEm);
  }
}

/// A glyph drawn with a line's letters that the text doesn't hold, in [outlines] at [scale].
final class _AddedGlyph {
  const _AddedGlyph({required this.glyph, required this.at, required this.outlines, required this.scale});

  final int glyph;
  final Offset at;
  final FontOutlines outlines;
  final double scale;
}

/// The immutable geometry and glyph selection of one cached width-profile band.
@immutable
final class _ProfileKey {
  const _ProfileKey({
    required this.parts,
    required this.decorationColor,
    required this.runs,
    required this.weight,
    required this.profile,
    required this.join,
    required this.miterLimit,
  });

  final TextParts parts;
  final HexColor? decorationColor;
  final Set<int>? runs;
  final double weight;
  final StrokeWidthProfile profile;
  final LineJoin join;
  final double miterLimit;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ProfileKey &&
          other.parts == parts &&
          other.decorationColor == decorationColor &&
          setEquals(other.runs, runs) &&
          other.weight == weight &&
          other.profile == profile &&
          other.join == join &&
          other.miterLimit == miterLimit;

  @override
  int get hashCode => Object.hash(
    parts,
    decorationColor,
    runs == null ? null : Object.hashAllUnordered(runs!),
    weight,
    profile,
    join,
    miterLimit,
  );
}
