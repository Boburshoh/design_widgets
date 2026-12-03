/// A box of lines, measured by its content beyond its authored size and ordinary layout. Its lines sit on whole
/// pixels: a parent that lines boxes up by their baselines takes this one's at the nearest pixel.
abstract interface class BoxContent {
  /// The width of its longest line without wrapping, rounded up to a whole pixel.
  double get contentWidth;

  /// The height its content takes when wrapped at [width].
  double contentHeightAt(double width);
}

/// A box whose lines may determine its height when a parent assigns it a new width.
abstract interface class ReflowsAtWidth {
  /// Whether assigning a width can change the box's height to fit its lines.
  bool get reflowsAtWidth;
}

/// Parent data that asks a box to lay out its content again at a different tight width.
abstract interface class UsesAssignedContentWidth {}
