import 'outline_sink.dart';

/// A source of glyph outlines in font units.
abstract interface class GlyphOutlineSource {
  /// Writes the outline of [glyph] into [sink].
  void write(int glyph, OutlineSink sink);
}
