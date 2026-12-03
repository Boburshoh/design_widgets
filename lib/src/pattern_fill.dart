part of 'fill.dart';

/// How successive tiles are offset in a pattern.
enum PatternTileType {
  /// Starts each row and column on the regular rectangular grid.
  rectangular,

  /// Shifts every other row across by half the horizontal period.
  horizontalHexagonal,

  /// Shifts every other column down by half the vertical period.
  verticalHexagonal,
}

/// A paint that repeats the drawing of a widget.
///
/// Two pattern fills are equal when Flutter can update one source with the
/// other through [Widget.canUpdate] and the remaining settings are equal.
final class PatternFill extends Fill {
  /// Creates a repeating paint from [source].
  PatternFill({
    required this.source,
    this.tileType = .rectangular,
    this.scale = 100,
    this.spacing = Offset.zero,
    this.alignment = Alignment.topLeft,
    this.opacity = 100,
    super.blendMode,
  }) : assert(scale >= 1 && scale <= 2000, 'scale must be 1–2000'),
       assert(spacing.dx >= -50 && spacing.dx <= 2000, 'horizontal spacing must be −50–2000'),
       assert(spacing.dy >= -50 && spacing.dy <= 2000, 'vertical spacing must be −50–2000'),
       assert(
         const <double>[-1, 0, 1].contains(alignment.x) && const <double>[-1, 0, 1].contains(alignment.y),
         'alignment must be one of the nine fixed positions',
       ),
       assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The widget drawn into the tile at its own size.
  final Widget source;

  /// The grid and stagger of the tiles.
  final PatternTileType tileType;

  /// The tile's size as a percent of the source, from 1 to 2000.
  final double scale;

  /// The gap on each axis as a percent of the scaled tile, from −50 to 2000.
  final Offset spacing;

  /// The position of the starting tile within the fill bounds or the uncut stroke bounds.
  final Alignment alignment;

  /// The pattern's opacity as a percent, from 0 to 100.
  final double opacity;

  @override
  PatternFill copyWith({
    Widget? source,
    PatternTileType? tileType,
    double? scale,
    Offset? spacing,
    Alignment? alignment,
    double? opacity,
    PaintBlendMode? blendMode,
  }) => PatternFill(
    source: source ?? this.source,
    tileType: tileType ?? this.tileType,
    scale: scale ?? this.scale,
    spacing: spacing ?? this.spacing,
    alignment: alignment ?? this.alignment,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PatternFill &&
          Widget.canUpdate(source, other.source) &&
          tileType == other.tileType &&
          scale == other.scale &&
          spacing == other.spacing &&
          alignment == other.alignment &&
          opacity == other.opacity &&
          blendMode == other.blendMode;

  @override
  int get hashCode =>
      Object.hash(source.runtimeType, source.key, tileType, scale, spacing, alignment, opacity, blendMode);

  @override
  String toString() => dartConstructor(
    'PatternFill',
    named: <String, Object?>{
      'source': source,
      if (tileType != .rectangular) 'tileType': tileType,
      if (scale != 100) 'scale': scale,
      if (spacing != Offset.zero) 'spacing': spacing,
      if (alignment != Alignment.topLeft) 'alignment': alignment,
      if (opacity != 100) 'opacity': opacity,
      if (blendMode != .normal) 'blendMode': blendMode,
    },
  );
}
