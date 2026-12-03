/// The shape at either end of an open stroke.
enum LineCap {
  /// A flat end at the endpoint.
  none,

  /// A rounded end.
  round,

  /// A squared end.
  square,

  /// An arrowhead with two round-ended arms.
  lineArrow,

  /// A filled equilateral triangle pointing out.
  triangleArrow,

  /// A filled triangle pointing toward the other end.
  reversedTriangle,

  /// A filled circle.
  circleArrow,

  /// A filled diamond.
  diamondArrow,
}
