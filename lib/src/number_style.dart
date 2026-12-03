/// How a text's numbers are drawn: the font's own figures, or its lining (capital-height) or old-style ones, each
/// proportional or all one width.
enum NumberStyle {
  /// The font's own figures.
  fontDefault,

  /// Lining figures, each as wide as its shape (`lnum` and `pnum`).
  proportionalLining,

  /// Lining figures, all one width, so columns of them line up (`lnum` and `tnum`).
  monospaceLining,

  /// Old-style figures, each as wide as its shape (`onum` and `pnum`).
  proportionalOldstyle,

  /// Old-style figures, all one width (`onum` and `tnum`).
  monospaceOldstyle,
}

/// Whether a text's characters are drawn as superscripts or subscripts: the font's own forms (`sups`, `subs`), or,
/// where it has none for a character, the character itself a size smaller, a weight heavier, raised or lowered.
enum NumberPosition {
  /// On the baseline.
  normal,

  /// Raised, as in x².
  superscript,

  /// Lowered, as in H₂O.
  subscript,
}
