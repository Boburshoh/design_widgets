import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';
import 'layout_sizing.dart';

/// Which way an auto layout frame lines its layers up: the section's flow segments.
enum AutoLayoutDirection {
  /// Horizontal: left to right, in a row.
  horizontal,

  /// Vertical: top to bottom, in a column.
  vertical,
}

/// Where an auto layout frame puts its layers: one of the alignment grid's nine places, as they are on screen.
enum AutoLayoutAlignment {
  /// Top left.
  topLeft,

  /// Top center.
  topCenter,

  /// Top right.
  topRight,

  /// Left, in the middle.
  centerLeft,

  /// In the middle.
  center,

  /// Right, in the middle.
  centerRight,

  /// Bottom left.
  bottomLeft,

  /// Bottom center.
  bottomCenter,

  /// Bottom right.
  bottomRight,
}

/// How the room left along an auto layout frame's direction is spread when its gap is Auto: Auto layout settings ›
/// Auto spacing.
enum AutoSpacing {
  /// Between: all of it between the layers, none at the ends.
  between,

  /// Evenly: the same before, between and after them.
  evenly,

  /// Around: the same either side of each, so half as much at the ends.
  around,
}

/// Which of an auto layout frame's layers is drawn on top: Auto layout settings › Canvas stacking.
enum CanvasStacking {
  /// Last on top: each layer over the one before it.
  lastOnTop,

  /// First on top: each layer over the one after it.
  firstOnTop,
}

/// Fields that [AutoLayout.copyWith] can clear.
enum AutoLayoutField {
  /// How the frame distributes space automatically.
  autoSpacing,
}

/// An auto layout: how a frame lines up its layers and sizes itself around them, as the Auto layout section and its
/// settings set it.
@immutable
final class AutoLayout {
  /// Lined up by [direction], [gap] apart, inside the padding, at [alignment].
  const AutoLayout({
    required this.direction,
    this.wrap = false,
    this.gap = 0,
    this.gapBetweenRows = 0,
    this.autoGapBetweenRows = false,
    this.autoSpacing,
    this.leftPadding = 0,
    this.topPadding = 0,
    this.rightPadding = 0,
    this.bottomPadding = 0,
    this.alignment = .topLeft,
    this.horizontalResizing = .hugContents,
    this.verticalResizing = .hugContents,
    this.insideStroke = .included,
    this.canvasStacking = .lastOnTop,
    this.alignTextBaseline = false,
  }) : assert(horizontalResizing != .fillContainer, 'AutoLayout horizontalResizing must be fixed or hugContents'),
       assert(verticalResizing != .fillContainer, 'AutoLayout verticalResizing must be fixed or hugContents');

  /// Which way its layers go.
  final AutoLayoutDirection direction;

  /// Whether it goes on to a new line when the next layer doesn't fit, a row's below and a column's beside: the Wrap
  /// segment. Hugging its length along, it lays them on one line.
  final bool wrap;

  /// Horizontal (or Vertical) gap between objects: between layers along its direction; negative overlaps them. Under
  /// [autoSpacing] it's kept but unused.
  final double gap;

  /// Vertical gap between rows (a column's Horizontal gap between columns): between a wrap's lines. Under
  /// [autoGapBetweenRows] it's kept but unused.
  final double gapBetweenRows;

  /// Whether the gap between rows is Auto: a wrap's lines spread across the frame, never overlapping.
  final bool autoGapBetweenRows;

  /// How the room left is spread along its direction when the gap is Auto; null when the gap is [gap].
  final AutoSpacing? autoSpacing;

  /// Left padding.
  final double leftPadding;

  /// Top padding.
  final double topPadding;

  /// Right padding.
  final double rightPadding;

  /// Bottom padding.
  final double bottomPadding;

  /// Where its layers go: along its direction, unless [autoSpacing] spreads them; across it, unless a row aligns its
  /// texts' baselines.
  final AutoLayoutAlignment alignment;

  /// Its width: its own, or hugging its layers.
  final Resizing horizontalResizing;

  /// Its height: its own, or hugging its layers.
  final Resizing verticalResizing;

  /// Whether its own inside stroke takes room from its layers.
  final InsideStroke insideStroke;

  /// Which of its layers is drawn on top.
  final CanvasStacking canvasStacking;

  /// Align text baseline: a row lines its layers up by their texts' first baselines, in whole pixels, a layer that
  /// isn't a text by its bottom. A column can't; it's kept there but unused.
  final bool alignTextBaseline;

  /// This auto layout with the settings given changed. Include [AutoLayoutField.autoSpacing] in [clear] to use
  /// the explicit gap.
  AutoLayout copyWith({
    AutoLayoutDirection? direction,
    bool? wrap,
    double? gap,
    double? gapBetweenRows,
    bool? autoGapBetweenRows,
    AutoSpacing? autoSpacing,
    double? leftPadding,
    double? topPadding,
    double? rightPadding,
    double? bottomPadding,
    AutoLayoutAlignment? alignment,
    Resizing? horizontalResizing,
    Resizing? verticalResizing,
    InsideStroke? insideStroke,
    CanvasStacking? canvasStacking,
    bool? alignTextBaseline,
    Set<AutoLayoutField> clear = const {},
  }) => AutoLayout(
    direction: direction ?? this.direction,
    wrap: wrap ?? this.wrap,
    gap: gap ?? this.gap,
    gapBetweenRows: gapBetweenRows ?? this.gapBetweenRows,
    autoGapBetweenRows: autoGapBetweenRows ?? this.autoGapBetweenRows,
    autoSpacing: clear.contains(AutoLayoutField.autoSpacing) ? null : autoSpacing ?? this.autoSpacing,
    leftPadding: leftPadding ?? this.leftPadding,
    topPadding: topPadding ?? this.topPadding,
    rightPadding: rightPadding ?? this.rightPadding,
    bottomPadding: bottomPadding ?? this.bottomPadding,
    alignment: alignment ?? this.alignment,
    horizontalResizing: horizontalResizing ?? this.horizontalResizing,
    verticalResizing: verticalResizing ?? this.verticalResizing,
    insideStroke: insideStroke ?? this.insideStroke,
    canvasStacking: canvasStacking ?? this.canvasStacking,
    alignTextBaseline: alignTextBaseline ?? this.alignTextBaseline,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AutoLayout &&
          other.direction == direction &&
          other.wrap == wrap &&
          other.gap == gap &&
          other.gapBetweenRows == gapBetweenRows &&
          other.autoGapBetweenRows == autoGapBetweenRows &&
          other.autoSpacing == autoSpacing &&
          other.leftPadding == leftPadding &&
          other.topPadding == topPadding &&
          other.rightPadding == rightPadding &&
          other.bottomPadding == bottomPadding &&
          other.alignment == alignment &&
          other.horizontalResizing == horizontalResizing &&
          other.verticalResizing == verticalResizing &&
          other.insideStroke == insideStroke &&
          other.canvasStacking == canvasStacking &&
          other.alignTextBaseline == alignTextBaseline;

  @override
  int get hashCode => Object.hash(
    direction,
    wrap,
    gap,
    gapBetweenRows,
    autoGapBetweenRows,
    autoSpacing,
    leftPadding,
    topPadding,
    rightPadding,
    bottomPadding,
    alignment,
    horizontalResizing,
    verticalResizing,
    insideStroke,
    canvasStacking,
    alignTextBaseline,
  );

  /// Its direction and every setting that isn't a new auto layout's.
  @override
  String toString() {
    final AutoLayout d = AutoLayout(direction: direction);
    return dartConstructor(
      'AutoLayout',
      named: <String, Object?>{
        'direction': direction,
        if (wrap != d.wrap) 'wrap': wrap,
        if (gap != d.gap) 'gap': gap,
        if (gapBetweenRows != d.gapBetweenRows) 'gapBetweenRows': gapBetweenRows,
        if (autoGapBetweenRows != d.autoGapBetweenRows) 'autoGapBetweenRows': autoGapBetweenRows,
        'autoSpacing': autoSpacing,
        if (leftPadding != d.leftPadding) 'leftPadding': leftPadding,
        if (topPadding != d.topPadding) 'topPadding': topPadding,
        if (rightPadding != d.rightPadding) 'rightPadding': rightPadding,
        if (bottomPadding != d.bottomPadding) 'bottomPadding': bottomPadding,
        if (alignment != d.alignment) 'alignment': alignment,
        if (horizontalResizing != d.horizontalResizing) 'horizontalResizing': horizontalResizing,
        if (verticalResizing != d.verticalResizing) 'verticalResizing': verticalResizing,
        if (insideStroke != d.insideStroke) 'insideStroke': insideStroke,
        if (canvasStacking != d.canvasStacking) 'canvasStacking': canvasStacking,
        if (alignTextBaseline != d.alignTextBaseline) 'alignTextBaseline': alignTextBaseline,
      },
    );
  }

  /// Whether its layers go across, in a row.
  bool get horizontal => direction == .horizontal;

  /// Whether it hugs its layers along its direction.
  bool get hugsAlong => (horizontal ? horizontalResizing : verticalResizing) == .hugContents;

  /// Whether it hugs them across it.
  bool get hugsAcross => (horizontal ? verticalResizing : horizontalResizing) == .hugContents;

  /// Whether its first layer is drawn over the others.
  bool get firstOnTop => canvasStacking == .firstOnTop;

  /// Whether its own inside stroke takes room from its layers.
  bool get strokeIncluded => insideStroke == .included;
}

/// The position of an alignment in the frame's alignment grid.
extension AutoLayoutAlignmentAxes on AutoLayoutAlignment {
  /// Its column: 0 left, 1 center, 2 right.
  int get column => index % 3;

  /// Its row: 0 top, 1 center, 2 bottom.
  int get row => index ~/ 3;
}
