/// The unused width a truncation fit test can ignore when placing an ellipsis.
const double ellipsisFitTolerance = 1e-6;

/// The edge difference that still places a glyph against its right-to-left line start.
const double glyphEdgeTolerance = 1e-6;

/// How far above a whole pixel a measured width can be before it rounds up.
const double wholePixelTolerance = 1e-4;

/// The precision of width comparisons when deciding where to break lines.
const double lineFitTolerance = 1e-9;

/// The extra width that lets the engine leave the trailing letter spacing on a line.
const double trailingSpacingAllowance = 1e-3;

/// The extra room for the last line's bottom edge when fitting a height limit.
const double heightFitAllowance = 1e-6;

/// How close a line height can be to a whole pixel before it counts as a whole pixel.
const double fractionalHeightTolerance = 1e-3;

/// The least improvement in cost that changes a proposed wrap.
const double wrapCostTolerance = 1e-9;

/// How close a piece's start can be to a dot's start, in dot intervals.
const double dotStartTolerance = 1e-6;

/// How far a dot can reach beyond the end of a piece, in logical pixels.
const double dotEndTolerance = 1e-6;
