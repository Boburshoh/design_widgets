import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;

import 'text_run.dart';

/// A glyph's ID, source character and baseline start in the drawn text box.
@immutable
final class DrawnTextGlyph {
  /// The [glyph] for [character], with its baseline starting [at].
  const DrawnTextGlyph({required this.glyph, required this.character, required this.at});

  /// The glyph ID in the font that draws it.
  final int glyph;

  /// The UTF-16 offset of the first character it draws.
  final int character;

  /// The start of its baseline.
  final ui.Offset at;

  @override
  bool operator ==(Object other) =>
      other is DrawnTextGlyph && glyph == other.glyph && character == other.character && at == other.at;

  @override
  int get hashCode => Object.hash(glyph, character, at);
}

/// A glyph and its position within the paragraph.
final class PlacedGlyph {
  /// The glyph's source, baseline position, offset and justification.
  const PlacedGlyph({
    required this.glyph,
    required this.character,
    required this.run,
    required this.x,
    required this.y,
    this.dx = 0,
    this.dy = 0,
    this.paintShift = 0,
    this.shapedAdvance,
    required this.stretch,
  });

  /// The glyph ID in [run]'s font.
  final int glyph;

  /// The UTF-16 offset of the first character it draws.
  final int character;

  /// The run that supplies the glyph.
  final TextRun run;

  /// The horizontal position of the glyph's baseline start.
  final double x;

  /// The vertical position of the glyph's baseline.
  final double y;

  /// The horizontal offset from [x].
  final double dx;

  /// The vertical offset from [y].
  final double dy;

  /// A positioned mark's vertical pixel adjustment when its outline is painted.
  final double paintShift;

  /// The positioned outline advance on the layout grid for a native syllabic glyph.
  final double? shapedAdvance;

  /// The distance justification adds before the glyph.
  final double stretch;

  /// The drawn baseline origin after the font's placement offsets.
  ui.Offset get at => ui.Offset(x + dx, y + dy);

  /// The outline's origin for painting, with the vertical pixel adjustment.
  ui.Offset get paintAt => ui.Offset(x + dx, y + dy + paintShift);
}

/// The ellipsis that ends a truncated line.
final class TextEllipsis {
  /// The ellipsis's source, glyph and baseline start.
  const TextEllipsis({required this.cut, required this.glyph, required this.at, required this.run});

  /// The first UTF-16 offset replaced by the ellipsis.
  final int cut;

  /// The ellipsis glyph ID in [run]'s font.
  final int glyph;

  /// The start of its baseline.
  final ui.Offset at;

  /// The run that supplies its style.
  final TextRun run;
}

/// The matrix that draws a glyph's outline, in font units y up, [scale] times as large with its baseline starting
/// where [p] is placed.
Float64List glyphMatrix(double scale, PlacedGlyph p) => glyphMatrixAt(scale, p.paintAt);

/// The matrix that draws a glyph's outline, in font units y up, [scale] times as large with its baseline starting at
/// [at].
Float64List glyphMatrixAt(double scale, ui.Offset at) =>
    Float64List.fromList(<double>[scale, 0, 0, 0, 0, -scale, 0, 0, 0, 0, 1, 0, at.dx, at.dy, 0, 1]);
