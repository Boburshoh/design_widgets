/// How a frame or layer sizes itself along one axis.
enum Resizing {
  /// The frame or layer's own size along this axis.
  fixed,

  /// The size an auto layout or grid needs for its layers and padding.
  hugContents,

  /// The room the frame gives a layer along this axis.
  ///
  /// Along the frame's direction the layers that fill share what the others leave. Across it, or in a grid,
  /// each takes all of the available room.
  fillContainer,
}

/// Whether an auto layout or grid frame's own inside stroke takes room from its layers: Auto layout settings › Inside
/// stroke.
enum InsideStroke {
  /// Included: the layers are kept inside the stroke.
  included,

  /// Excluded: the stroke is drawn over them.
  excluded,
}
