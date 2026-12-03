/// Counts the work done for a text's layouts and paints.
final class TextWorkCounts {
  /// The number of engine paragraphs built.
  int paragraphs = 0;

  /// The number of run strings passed to the font shaper.
  int shapes = 0;

  /// The number of OpenType lookup applications to eligible glyphs.
  int lookups = 0;

  /// The number of passes that round glyph advances to the layout grid.
  int roundings = 0;

  /// The number of paths made from line geometry.
  int paths = 0;

  /// The number of layouts built: the text broken into lines at a width.
  int layouts = 0;

  /// The number of glyph boundaries walked to fit lines to a width.
  int fitClusters = 0;

  /// The number of times a paragraph of the engine is asked for the boxes of a range: each answer takes longer the
  /// more lines the paragraph has.
  int boxQueries = 0;

  /// The number of times a paragraph of the engine is asked where one character starts.
  int glyphQueries = 0;
}
