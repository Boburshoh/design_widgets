import 'dart:ui' as ui;

import 'hex_color.dart';
import 'stroke.dart';

/// Which of a text's shapes a draw takes.
enum TextParts {
  /// The letters with their decoration.
  all,

  /// The letters with decorations that take the same fill.
  letters,

  /// The decoration alone, optionally restricted to one color.
  decoration,

  /// The letters, list markers and ellipsis without any decoration.
  letterOutlines,
}

/// How image glyphs contribute to a draw.
enum ImageGlyphMode {
  /// Their original artwork and edge coverage.
  artwork,

  /// Their artwork with hardened alpha for a silhouette.
  hardAlpha,

  /// Their square layout boxes, in the supplied paint.
  boxes,
}

/// One drawing of the letters or decorations with a particular paint.
final class TextGlyphDraw {
  /// Creates a draw with the given paint, origin and parts.
  const TextGlyphDraw({
    required this.key,
    required this.paint,
    required this.at,
    this.dashes = const <double>[],
    this.stroke,
    this.parts = .all,
    this.decorationColor,
    this.images = .artwork,
  });

  /// Identifies the paint so an equivalent draw can reuse its work.
  final Object key;

  /// The paint for this draw.
  final ui.Paint paint;

  /// The draw's origin on the canvas.
  final ui.Offset at;

  /// The lengths of alternating painted and unpainted sections of a stroke.
  final List<double> dashes;

  /// The stroke's geometry, including its width profile if it has one.
  final Stroke? stroke;

  /// The shapes to draw.
  final TextParts parts;

  /// Chooses the decorations with this color of their own when given.
  final HexColor? decorationColor;

  /// Chooses how image glyphs are drawn independently of [key].
  final ImageGlyphMode images;
}
