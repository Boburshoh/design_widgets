/// Takes a glyph's outline command by command, in font units with y up.
abstract interface class OutlineSink {
  /// Starts a contour at ([x], [y]).
  void moveTo(double x, double y);

  /// A straight line to ([x], [y]).
  void lineTo(double x, double y);

  /// A quadratic curve towards ([x1], [y1]) ending at ([x], [y]).
  void quadTo(double x1, double y1, double x, double y);

  /// A cubic curve towards ([x1], [y1]) and ([x2], [y2]) ending at ([x], [y]), as a CFF font's.
  void cubicTo(double x1, double y1, double x2, double y2, double x, double y);

  /// Ends the contour, back at its start.
  void close();
}
