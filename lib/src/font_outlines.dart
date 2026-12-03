import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'cff_outlines.dart';
import 'character_map.dart';
import 'font_bytes.dart';
import 'font_read_status.dart';
import 'glyf_outlines.dart';
import 'glyph_outline_source.dart';
import 'glyph_variations.dart';
import 'open_type_tables.dart';
import 'outline_sink.dart';
import 'variable_font_axes.dart';

/// Whether [outlines] read a CFF or CFF2 table.
bool hasCffOutlines(FontOutlines outlines) => outlines._source is CffGlyphs;

/// A font's glyphs as outlines, TrueType's or CFF's, in font units with y up: what a text's letters are filled from,
/// where the text engine would draw the platform's glyph masks, whose contrast boost makes letters heavier.
final class FontOutlines {
  FontOutlines._(
    this._source,
    this._cmap,
    this.unitsPerEm,
    this._variations,
    this._coords,
    this._hmtx,
    this._metrics,
    this._status,
  );

  /// The outlines of [face], a variable font's at [coordinates] (by axis tag, in
  /// the axes' units; an axis left out at its default); null when it has neither TrueType nor CFF outlines (`CFF ` or
  /// `CFF2`), or can't be read.
  static FontOutlines? read(FontFace face, {VariableFontAxes coordinates = VariableFontAxes.none}) =>
      readFontOutlines(face, coordinates, FontReadStatus());

  static FontOutlines? _read(FontFace face, VariableFontAxes coordinates, FontReadStatus status) {
    final FontBytes? head = face.table('head'),
        maxp = face.table('maxp'),
        glyf = face.table('glyf'),
        loca = face.table('loca');
    final FontBytes? hhea = face.table('hhea'), hmtx = face.table('hmtx');
    if (head == null || maxp == null || !face.tables.containsKey('cmap') || hhea == null || hmtx == null) {
      throw const FormatException('missing glyph metrics or character map');
    }
    final int unitsPerEm = head.u16(18), glyphCount = maxp.u16(4), metrics = hhea.u16(34);
    if (unitsPerEm == 0 || glyphCount == 0 || metrics == 0 || metrics > glyphCount) {
      throw const FormatException('invalid glyph metrics');
    }
    final CharacterMap? characters = face.characterMap;
    if (characters == null) return null;
    if (glyf == null || loca == null) {
      // A CFF2 font varies its outlines by `blend` and its advances by `HVAR`; it has no `gvar`.
      final GlyphVariations? variations = !face.hasCff2 || coordinates.isEmpty
          ? null
          : GlyphVariations.read(
              face.table('fvar'),
              face.table('avar'),
              FontBytes(ByteData(0), 'gvar'),
              face.table('HVAR'),
            );
      final List<double> coords = variations?.normalize(coordinates) ?? const <double>[];
      final CffGlyphs? glyphs = face.cffGlyphsAt(coords);
      if (glyphs == null) return null;
      return FontOutlines._(glyphs, characters, unitsPerEm, variations, coords, hmtx, metrics, status);
    }
    final GlyphVariations? variations = coordinates.isEmpty
        ? null
        : GlyphVariations.read(face.table('fvar'), face.table('avar'), face.table('gvar'), face.table('HVAR'));
    final bool longOffsets = head.i16(50) == 1;
    final List<double> coords = variations?.normalize(coordinates) ?? const <double>[];
    final GlyfOutlines source = GlyfOutlines(glyf, loca, longOffsets, glyphCount, variations, coords);
    return FontOutlines._(source, characters, unitsPerEm, variations, coords, hmtx, metrics, status);
  }

  final GlyphOutlineSource _source;
  final CharacterMap _cmap;
  final GlyphVariations? _variations;
  final FontReadStatus _status;

  /// Where on the axes, as the tables count them; empty at the default.
  final List<double> _coords;
  final FontBytes _hmtx;

  /// How many glyphs have an advance of their own; the rest share the last one's.
  final int _metrics;

  /// [glyph]'s advance in font units, as the text engine lays it out: its own, moved by a variable font's `HVAR`.
  double advance(int glyph) =>
      _status.read('advance of glyph $glyph', () {
        final int own = _hmtx.u16(4 * math.min(glyph, _metrics - 1));
        return own + (_variations?.advanceDelta(glyph, _coords) ?? 0);
      }) ??
      0;

  /// The font units in one em.
  final int unitsPerEm;

  static const int _pathCacheLimit = 2048;

  final Map<int, ui.Path> _paths = <int, ui.Path>{};
  final Set<int> _engineGlyphs = <int>{};

  /// How much further [glyph] advances on the layout grid than as the text engine lays it, in font units: an advance is
  /// rounded to whole units (a variable font's vary between them), then to 1/1024 of the em, half up, before any
  /// kerning; the engine keeps it as it is.
  double gridAdvanceDelta(int glyph) => gridDelta(advance(glyph));

  /// How much more [units] of advance or kerning are on the layout grid: rounded to whole units unless [whole] is
  /// false, then to 1/1024 of the em, half up. A glyph's advance and the kerning after it are each rounded so.
  double gridDelta(double units, {bool whole = true}) {
    final double grid = unitsPerEm / 1024;
    return ((whole ? units.roundToDouble() : units) / grid + 0.5).floorToDouble() * grid - units;
  }

  /// The glyph the font draws [codePoint] with; 0, the missing glyph, when it has none.
  int glyphOf(int codePoint) => _cmap.glyphOf(codePoint);

  /// [glyph]'s outline in font units, y up; empty for a glyph without one, as a space.
  ui.Path outline(int glyph) => _readOutline(glyph) ?? ui.Path();

  ui.Path? _readOutline(int glyph) {
    if (_status.problem != null || _engineGlyphs.contains(glyph)) return null;
    try {
      final ui.Path? known = _paths.remove(glyph);
      if (known != null) {
        _paths[glyph] = known;
        return known;
      }
      final ui.Path? path = _status.read('outline of glyph $glyph', () {
        final _PathSink sink = _PathSink();
        _source.write(glyph, sink);
        return sink.path;
      });
      if (path != null) {
        _paths[glyph] = path;
        if (_paths.length > _pathCacheLimit) _paths.remove(_paths.keys.first);
      }
      return path;
    } on UnsupportedError {
      _engineGlyphs.add(glyph);
      return null;
    }
  }

  /// [glyph]'s outline, command by command, into [sink], in font units with y up: each contour from its first point
  /// on the curve back to it.
  void writeOutline(int glyph, OutlineSink sink) {
    if (_readOutline(glyph) != null) _source.write(glyph, sink);
  }
}

/// Opens [face]'s outlines, recording a malformed table on the status shared by all its instances.
FontOutlines? readFontOutlines(FontFace face, VariableFontAxes coordinates, FontReadStatus status) =>
    status.read<FontOutlines?>('glyph tables', () => FontOutlines._read(face, coordinates, status));

/// Checks glyphs before the renderer chooses between outlines and the engine.
extension FontOutlinesUse on FontOutlines {
  /// The face's character map used by this outline variant.
  @visibleForTesting
  CharacterMap get characterMap => _cmap;

  /// How many outlined paths the variant is keeping.
  @visibleForTesting
  int get cachedPathCount => _paths.length;

  /// Whether [glyph] has a readable outline and advance, including an intentionally empty outline.
  bool canDraw(int glyph) {
    advance(glyph);
    return _readOutline(glyph) != null;
  }
}

final class _PathSink implements OutlineSink {
  final ui.Path path = ui.Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void quadTo(double x1, double y1, double x, double y) => path.quadraticBezierTo(x1, y1, x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x, double y) => path.cubicTo(x1, y1, x2, y2, x, y);

  @override
  void close() => path.close();
}
