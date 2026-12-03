import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'dart_literal.dart';
import 'layout_constraints.dart' show ConstraintPin;
import 'layout_sizing.dart' show InsideStroke, Resizing;

/// A grid's column or row and how it's sized: Grid settings' Track sizing.
@immutable
sealed class GridTrack {
  const GridTrack();

  /// Fixed width (or height): [size] pixels.
  const factory GridTrack.fixed(double size) = FixedGridTrack;

  /// Hug contents: as large as the largest layer in it.
  const factory GridTrack.hugContents() = HugContentsGridTrack;

  /// Fill container: [fraction] of the room the other tracks leave, its share among the tracks that fill; 1 is 1fr.
  const factory GridTrack.fillContainer([double fraction]) = FillContainerGridTrack;

  /// This track, keeping its sizing mode.
  GridTrack copyWith();
}

/// A track of its own size.
final class FixedGridTrack extends GridTrack {
  /// A track [size] pixels wide (a column) or tall (a row).
  const FixedGridTrack(this.size) : assert(size >= 0, 'size must be >= 0');

  /// Its width or height, in logical pixels.
  final double size;

  /// This fixed track with the given size.
  @override
  FixedGridTrack copyWith({double? size}) => FixedGridTrack(size ?? this.size);

  @override
  bool operator ==(Object other) => identical(this, other) || other is FixedGridTrack && other.size == size;

  @override
  int get hashCode => Object.hash(FixedGridTrack, size);

  @override
  String toString() => dartConstructor('GridTrack.fixed', positional: <Object?>[size]);
}

/// A track as large as what's in it.
final class HugContentsGridTrack extends GridTrack {
  /// A track hugging its layers.
  const HugContentsGridTrack();

  @override
  HugContentsGridTrack copyWith() => this;

  @override
  bool operator ==(Object other) => other is HugContentsGridTrack;

  @override
  int get hashCode => (HugContentsGridTrack).hashCode;

  @override
  String toString() => 'GridTrack.hugContents()';
}

/// A track sharing the room the others leave.
final class FillContainerGridTrack extends GridTrack {
  /// A track taking [fraction] of the room left, against the other filling tracks' fractions.
  const FillContainerGridTrack([this.fraction = 1]) : assert(fraction > 0, 'fraction must be > 0');

  /// Its share of the room left, as Grid settings' size reads it: 1 for 1fr, 2 for 2fr.
  final double fraction;

  /// This filling track with the given share.
  @override
  FillContainerGridTrack copyWith({double? fraction}) => FillContainerGridTrack(fraction ?? this.fraction);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FillContainerGridTrack && other.fraction == fraction;

  @override
  int get hashCode => Object.hash(FillContainerGridTrack, fraction);

  @override
  String toString() => dartConstructor('GridTrack.fillContainer', positional: <Object?>[if (fraction != 1) fraction]);
}

/// Where a layer lines up across its grid area: the alignment's first radio group.
enum HorizontalGridAlign {
  /// Align left, the default.
  left,

  /// Align horizontal centers.
  center,

  /// Align right.
  right,
}

/// Where a layer lines up down its grid area: the alignment's second radio group.
enum VerticalGridAlign {
  /// Align top, the default.
  top,

  /// Align vertical centers.
  center,

  /// Align bottom.
  bottom,
}

/// Fields that [GridPlacement.copyWith] can clear.
enum GridPlacementField {
  /// The starting row.
  row,

  /// The starting column.
  column,
}

/// Where a layer goes in a grid: the cell it starts in, the panel's Column span and Row span, and its alignment there.
@immutable
final class GridPlacement {
  /// In [row] and [column], spanning [rowSpan] rows and [columnSpan] columns; with either null, in the next free cell.
  const GridPlacement({
    this.row,
    this.column,
    this.rowSpan = 1,
    this.columnSpan = 1,
    this.horizontalAlign = .left,
    this.verticalAlign = .top,
  }) : assert(rowSpan >= 1, 'rowSpan must be >= 1'),
       assert(columnSpan >= 1, 'columnSpan must be >= 1');

  /// The row it starts in, from 0; null for the next free cell.
  final int? row;

  /// The column it starts in, from 0; null for the next free cell.
  final int? column;

  /// Row span: how many rows it takes.
  final int rowSpan;

  /// Column span: how many columns it takes.
  final int columnSpan;

  /// Where it lines up across its area.
  final HorizontalGridAlign horizontalAlign;

  /// Where it lines up down its area.
  final VerticalGridAlign verticalAlign;

  /// This placement with the given settings changed. Clearing either starting coordinate in [clear] leaves
  /// placement to the next free cell.
  GridPlacement copyWith({
    int? row,
    int? column,
    int? rowSpan,
    int? columnSpan,
    HorizontalGridAlign? horizontalAlign,
    VerticalGridAlign? verticalAlign,
    Set<GridPlacementField> clear = const {},
  }) => GridPlacement(
    row: clear.contains(GridPlacementField.row) ? null : row ?? this.row,
    column: clear.contains(GridPlacementField.column) ? null : column ?? this.column,
    rowSpan: rowSpan ?? this.rowSpan,
    columnSpan: columnSpan ?? this.columnSpan,
    horizontalAlign: horizontalAlign ?? this.horizontalAlign,
    verticalAlign: verticalAlign ?? this.verticalAlign,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridPlacement &&
          other.row == row &&
          other.column == column &&
          other.rowSpan == rowSpan &&
          other.columnSpan == columnSpan &&
          other.horizontalAlign == horizontalAlign &&
          other.verticalAlign == verticalAlign;

  @override
  int get hashCode => Object.hash(row, column, rowSpan, columnSpan, horizontalAlign, verticalAlign);

  @override
  String toString() => dartConstructor(
    'GridPlacement',
    named: <String, Object?>{
      'row': row,
      'column': column,
      if (rowSpan != 1) 'rowSpan': rowSpan,
      if (columnSpan != 1) 'columnSpan': columnSpan,
      if (horizontalAlign != .left) 'horizontalAlign': horizontalAlign,
      if (verticalAlign != .top) 'verticalAlign': verticalAlign,
    },
  );
}

/// A grid: how a frame sets its layers in columns and rows, as the Layout section with Grid chosen and Grid settings
/// set it.
@immutable
final class GridLayout {
  /// [columns] and [rows], [gapBetweenColumns] and [gapBetweenRows] apart, inside the padding; by default a new grid's
  /// 2 × 2 of Fill container tracks.
  const GridLayout({
    this.columns = const <GridTrack>[.fillContainer(), .fillContainer()],
    this.rows = const <GridTrack>[.fillContainer(), .fillContainer()],
    this.gapBetweenColumns = 0,
    this.gapBetweenRows = 0,
    this.leftPadding = 0,
    this.topPadding = 0,
    this.rightPadding = 0,
    this.bottomPadding = 0,
    this.horizontalResizing = .fixed,
    this.verticalResizing = .fixed,
    this.automaticPositioning = false,
    this.autoRows = false,
    this.insideStroke = .included,
  }) : assert(horizontalResizing != .fillContainer, 'GridLayout horizontalResizing must be fixed or hugContents'),
       assert(verticalResizing != .fillContainer, 'GridLayout verticalResizing must be fixed or hugContents');

  /// This grid with the settings given changed.
  GridLayout copyWith({
    List<GridTrack>? columns,
    List<GridTrack>? rows,
    double? gapBetweenColumns,
    double? gapBetweenRows,
    double? leftPadding,
    double? topPadding,
    double? rightPadding,
    double? bottomPadding,
    Resizing? horizontalResizing,
    Resizing? verticalResizing,
    bool? automaticPositioning,
    bool? autoRows,
    InsideStroke? insideStroke,
  }) => GridLayout(
    columns: columns ?? this.columns,
    rows: rows ?? this.rows,
    gapBetweenColumns: gapBetweenColumns ?? this.gapBetweenColumns,
    gapBetweenRows: gapBetweenRows ?? this.gapBetweenRows,
    leftPadding: leftPadding ?? this.leftPadding,
    topPadding: topPadding ?? this.topPadding,
    rightPadding: rightPadding ?? this.rightPadding,
    bottomPadding: bottomPadding ?? this.bottomPadding,
    horizontalResizing: horizontalResizing ?? this.horizontalResizing,
    verticalResizing: verticalResizing ?? this.verticalResizing,
    automaticPositioning: automaticPositioning ?? this.automaticPositioning,
    autoRows: autoRows ?? this.autoRows,
    insideStroke: insideStroke ?? this.insideStroke,
  );

  /// Its columns, left to right.
  final List<GridTrack> columns;

  /// Its rows, top to bottom.
  final List<GridTrack> rows;

  /// Gap between columns.
  final double gapBetweenColumns;

  /// Gap between rows.
  final double gapBetweenRows;

  /// Left padding.
  final double leftPadding;

  /// Top padding.
  final double topPadding;

  /// Right padding.
  final double rightPadding;

  /// Bottom padding.
  final double bottomPadding;

  /// Its width: its own, or hugging its layers.
  final Resizing horizontalResizing;

  /// Its height: its own, or hugging its layers.
  final Resizing verticalResizing;

  /// Toggle automatic positioning: its layers flow into the next free cells, row by row, in their order, rather than
  /// keeping the cells they name.
  final bool automaticPositioning;

  /// Auto rows, the rows field's "Auto": as many rows as its layers take, the empty ones at its end taken away.
  final bool autoRows;

  /// Whether its own inside stroke takes room from its layers.
  final InsideStroke insideStroke;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridLayout &&
          listEquals(other.columns, columns) &&
          listEquals(other.rows, rows) &&
          other.gapBetweenColumns == gapBetweenColumns &&
          other.gapBetweenRows == gapBetweenRows &&
          other.leftPadding == leftPadding &&
          other.topPadding == topPadding &&
          other.rightPadding == rightPadding &&
          other.bottomPadding == bottomPadding &&
          other.horizontalResizing == horizontalResizing &&
          other.verticalResizing == verticalResizing &&
          other.automaticPositioning == automaticPositioning &&
          other.autoRows == autoRows &&
          other.insideStroke == insideStroke;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(columns),
    Object.hashAll(rows),
    gapBetweenColumns,
    gapBetweenRows,
    leftPadding,
    topPadding,
    rightPadding,
    bottomPadding,
    horizontalResizing,
    verticalResizing,
    automaticPositioning,
    autoRows,
    insideStroke,
  );

  /// Every setting that isn't a new grid's.
  @override
  String toString() {
    const GridLayout d = GridLayout();
    return dartConstructor(
      'GridLayout',
      named: <String, Object?>{
        if (!listEquals(columns, d.columns)) 'columns': columns,
        if (!listEquals(rows, d.rows)) 'rows': rows,
        if (gapBetweenColumns != d.gapBetweenColumns) 'gapBetweenColumns': gapBetweenColumns,
        if (gapBetweenRows != d.gapBetweenRows) 'gapBetweenRows': gapBetweenRows,
        if (leftPadding != d.leftPadding) 'leftPadding': leftPadding,
        if (topPadding != d.topPadding) 'topPadding': topPadding,
        if (rightPadding != d.rightPadding) 'rightPadding': rightPadding,
        if (bottomPadding != d.bottomPadding) 'bottomPadding': bottomPadding,
        if (horizontalResizing != d.horizontalResizing) 'horizontalResizing': horizontalResizing,
        if (verticalResizing != d.verticalResizing) 'verticalResizing': verticalResizing,
        if (automaticPositioning != d.automaticPositioning) 'automaticPositioning': automaticPositioning,
        if (autoRows != d.autoRows) 'autoRows': autoRows,
        if (insideStroke != d.insideStroke) 'insideStroke': insideStroke,
      },
    );
  }
}

/// A grid's settings as its frame lays its layers out by them.
extension GridLayoutAxes on GridLayout {
  /// Whether it hugs its layers across.
  bool get hugsWidth => horizontalResizing == .hugContents;

  /// Whether it hugs them down.
  bool get hugsHeight => verticalResizing == .hugContents;

  /// Whether its own inside stroke takes room from its layers.
  bool get strokeIncluded => insideStroke == .included;

  /// The same grid with [inset] more padding on every side, as its frame's own inside stroke takes room.
  GridLayout insetBy(double inset) => inset == 0
      ? this
      : copyWith(
          leftPadding: leftPadding + inset,
          topPadding: topPadding + inset,
          rightPadding: rightPadding + inset,
          bottomPadding: bottomPadding + inset,
        );
}

/// A layer's cell in a grid: the row and column it starts in and how many it spans.
typedef GridPlace = ({int row, int column, int rowSpan, int columnSpan});

/// A layer a grid places: the cell it names (a negative row or column for none), its size, and whether it fills its
/// area's width or height; a text's size counts toward the tracks it fills, its `height` then that of its lines.
typedef GridItem = ({GridPlace named, double width, double height, bool fillsWidth, bool fillsHeight, bool text});

/// Where [grid] puts [items] in a frame [width] × [height] at its own size: its width and height then, its rows (more
/// or fewer than given, as below), each column's and row's size, and each item's cell and area; an item that fits in no
/// cell has none. A row is added, like its last, for each row's worth of layers that fit in none (none placing them
/// automatically without Auto rows: those layers are left out), or with [GridLayout.autoRows] the empty rows at its end
/// are taken away; a Hug contents track is as large as its largest layer, one spanning more growing its Hug contents
/// tracks evenly; Fill container tracks share what's left. Nothing is rounded to pixels. The result's `turnedOver`
/// says whether removing rows took the fixed height below 0. The parent turns the frame over its own y-axis.
///
/// A side a parent holds to one length is fixed at it, whatever its resizing says ([widthHeld], [heightHeld]).
({
  double width,
  double height,
  List<GridTrack> rows,
  List<double> columnSizes,
  List<double> rowSizes,
  List<(GridPlace, Rect)?> placed,
  bool turnedOver,
})
layOutGrid(
  GridLayout grid,
  List<GridItem> items, {
  required double width,
  required double height,
  bool widthHeld = false,
  bool heightHeld = false,
}) {
  final bool hugsWidth = grid.hugsWidth && !widthHeld;
  final bool hugsHeight = grid.hugsHeight && !heightHeld;
  final List<GridTrack> rows = _rowsFitted(grid, items);
  final (double fittedHeight, bool turnedOver) = hugsHeight || rows.length == grid.rows.length
      ? (height, false)
      : _heightAfterFittingRows(grid, rows, items, height);
  height = fittedHeight;
  final List<GridPlace?> cells = _cells(grid, rows, items);
  bool counts(GridItem item, bool fills) => !fills || item.text;
  final (List<double> columns, double contentWidth) = _sizes(
    grid.columns,
    grid.gapBetweenColumns,
    <_TrackLayer>[
      for (final (int i, GridPlace? c) in cells.indexed)
        if (c != null)
          (start: c.column, span: c.columnSpan, size: items[i].width, counts: counts(items[i], items[i].fillsWidth)),
    ],
    room: width - grid.leftPadding - grid.rightPadding,
    hugging: hugsWidth,
  );
  final (List<double> rowSizes, double contentHeight) = _sizes(
    rows,
    grid.gapBetweenRows,
    <_TrackLayer>[
      for (final (int i, GridPlace? c) in cells.indexed)
        if (c != null)
          (start: c.row, span: c.rowSpan, size: items[i].height, counts: counts(items[i], items[i].fillsHeight)),
    ],
    room: height - grid.topPadding - grid.bottomPadding,
    hugging: hugsHeight,
  );
  double startOf(List<double> sizes, double gap, double padding, int index) =>
      padding + sizes.take(index).fold<double>(0, (double a, double b) => a + b) + gap * index;
  double spanOf(List<double> sizes, double gap, int index, int span) =>
      sizes.skip(index).take(span).fold<double>(0, (double a, double b) => a + b) + gap * (span - 1);
  return (
    width: hugsWidth ? grid.leftPadding + contentWidth + grid.rightPadding : width,
    height: hugsHeight ? grid.topPadding + contentHeight + grid.bottomPadding : height,
    rows: rows,
    columnSizes: columns,
    rowSizes: rowSizes,
    turnedOver: turnedOver,
    placed: <(GridPlace, Rect)?>[
      for (final GridPlace? c in cells)
        if (c == null)
          null
        else
          (
            c,
            Rect.fromLTWH(
              startOf(columns, grid.gapBetweenColumns, grid.leftPadding, c.column),
              startOf(rowSizes, grid.gapBetweenRows, grid.topPadding, c.row),
              spanOf(columns, grid.gapBetweenColumns, c.column, c.columnSpan),
              spanOf(rowSizes, grid.gapBetweenRows, c.row, c.rowSpan),
            ),
          ),
    ],
  );
}

/// Resizes a fixed-height frame as rows are added or removed, turning it over whenever the height crosses zero.
(double, bool) _heightAfterFittingRows(GridLayout grid, List<GridTrack> rows, List<GridItem> items, double height) {
  bool turnedOver = false;
  double sizeOfLast(List<GridTrack> tracks) {
    final List<GridPlace?> before = _cells(grid, tracks, items);
    final (List<double> sizes, _) = _sizes(
      tracks,
      grid.gapBetweenRows,
      <_TrackLayer>[
        for (final (int i, GridPlace? c) in before.indexed)
          if (c != null) (start: c.row, span: c.rowSpan, size: items[i].height, counts: true),
      ],
      room: height - grid.topPadding - grid.bottomPadding,
      hugging: false,
    );
    return sizes.isEmpty ? 0 : sizes.last;
  }

  final double last = sizeOfLast(grid.rows);
  for (int r = grid.rows.length; r < rows.length; r++) {
    height += last + grid.gapBetweenRows;
  }
  for (int r = grid.rows.length; r > rows.length; r--) {
    height -= sizeOfLast(grid.rows.sublist(0, r)) + grid.gapBetweenRows;
    if (height < 0) {
      height = -height;
      turnedOver = !turnedOver;
    }
    height = math.max(height, grid.topPadding + grid.bottomPadding);
  }
  return (height, turnedOver);
}

/// [grid]'s rows with one added, like its last, for each row's worth of [items] that fit in none (but for a grid
/// placing its layers automatically without Auto rows, which leaves them out); or, with [GridLayout.autoRows], the
/// empty rows at its end taken away, one always kept.
List<GridTrack> _rowsFitted(GridLayout grid, List<GridItem> items) {
  final List<GridTrack> rows = <GridTrack>[...grid.rows];
  if (grid.automaticPositioning && !grid.autoRows) return rows;
  List<GridPlace?> cells = _cells(grid, rows, items);
  // Every layer fits once there are as many more rows as they span between them.
  final int enough = grid.rows.length + items.fold<int>(0, (int sum, GridItem i) => sum + math.max(1, i.named.rowSpan));
  while (cells.contains(null) && rows.length < enough) {
    rows.add(rows.isEmpty ? const GridTrack.fillContainer() : rows.last);
    cells = _cells(grid, rows, items);
  }
  if (grid.autoRows) {
    final int used = cells.nonNulls.fold<int>(0, (int most, GridPlace c) => math.max(most, c.row + c.rowSpan));
    while (rows.length > math.max(1, used)) {
      rows.removeLast();
    }
  }
  return rows;
}

/// Each of [items]' cells in [grid] with [rows]. Each keeps the cell it names, unless the grid flows its layers; the
/// rest take the first free cell, row by row, they fit in, from the start or, flowing, from past the last one placed.
/// One that fits nowhere has none.
List<GridPlace?> _cells(GridLayout grid, List<GridTrack> rows, List<GridItem> items) {
  final int columnCount = grid.columns.length, rowCount = rows.length;
  final bool flows = grid.automaticPositioning;
  final Set<int> taken = <int>{};
  final List<GridPlace?> cells = List<GridPlace?>.filled(items.length, null);
  Iterable<int> cellsOf(int row, int column, int rowSpan, int columnSpan) sync* {
    for (int r = row; r < row + rowSpan; r++) {
      for (int c = column; c < column + columnSpan; c++) {
        yield r * columnCount + c;
      }
    }
  }

  final List<int> waiting = <int>[];
  for (final (int i, GridItem item) in items.indexed) {
    final GridPlace named = item.named;
    if (flows || named.row < 0 || named.column < 0 || named.row >= rowCount || named.column >= columnCount) {
      waiting.add(i);
      continue;
    }
    final GridPlace kept = (
      row: named.row,
      column: named.column,
      rowSpan: math.min(named.rowSpan, rowCount - named.row),
      columnSpan: math.min(named.columnSpan, columnCount - named.column),
    );
    cells[i] = kept;
    taken.addAll(cellsOf(kept.row, kept.column, kept.rowSpan, kept.columnSpan));
  }
  int from = 0;
  for (final int i in waiting) {
    final GridPlace named = items[i].named;
    final int rowSpan = math.min(named.rowSpan, rowCount), columnSpan = math.min(named.columnSpan, columnCount);
    for (int at = from; at < rowCount * columnCount; at++) {
      final int row = at ~/ columnCount, column = at % columnCount;
      if (row + rowSpan > rowCount || column + columnSpan > columnCount) continue;
      final List<int> area = cellsOf(row, column, rowSpan, columnSpan).toList();
      if (area.any(taken.contains)) continue;
      cells[i] = (row: row, column: column, rowSpan: rowSpan, columnSpan: columnSpan);
      taken.addAll(area);
      if (flows) from = at + columnSpan;
      break;
    }
  }
  return cells;
}

/// A layer placed in a grid along one way: the track it starts in, how many it spans, its size that way, and whether
/// that size counts toward its tracks'.
typedef _TrackLayer = ({int start, int span, double size, bool counts});

/// Each track's size along one way, and the room inside the frame they take that way, for the layers placed,
/// [items]. A hug track is as large as its largest layer that counts,
/// or with none, its largest; one spanning more grows its hug tracks evenly by what it needs more, unless it fills
/// that way or spans a flex track. Flex tracks share
/// what's left of [room] by their values, an empty hug track as a share of 1. A frame [hugging] treats its flex tracks
/// as hug ones, and fits them, but with an empty track that isn't fixed it only grows, those tracks taking what's left
/// evenly.
(List<double>, double) _sizes(
  List<GridTrack> tracks,
  double gap,
  List<_TrackLayer> items, {
  required double room,
  required bool hugging,
}) {
  final int count = tracks.length;
  bool grows(int t) => tracks[t] is HugContentsGridTrack || (hugging && tracks[t] is FillContainerGridTrack);
  final List<double> sizes = <double>[
    for (final GridTrack t in tracks)
      if (t case FixedGridTrack(:final double size)) size else 0,
  ];
  final Set<int> filled = <int>{
    for (final (:int start, :int span, size: _, counts: _) in items)
      for (int t = start; t < start + span; t++) t,
  };
  final Set<int> counted = <int>{
    for (final (:int start, :int span, size: _, :bool counts) in items)
      if (counts)
        for (int t = start; t < start + span; t++) t,
  };
  bool heeded(int start, int span, bool counts) =>
      counts || !<int>[for (int t = start; t < start + span; t++) t].any(counted.contains);
  for (final (:int start, :int span, :double size, :bool counts) in items) {
    if (span == 1 && grows(start) && heeded(start, span, counts)) sizes[start] = math.max(sizes[start], size);
  }
  // One spanning more grows them only when it counts and spans no flex track, as CSS's grid.
  bool spansFlex(int start, int span) =>
      !hugging &&
      <int>[for (int t = start; t < start + span; t++) t].any((int t) => tracks[t] is FillContainerGridTrack);
  for (final (:int start, :int span, :double size, counts: _)
      in items.where((_TrackLayer e) => e.span > 1 && e.counts && !spansFlex(e.start, e.span)).toList()
        ..sort((_TrackLayer a, _TrackLayer b) => a.span.compareTo(b.span))) {
    final List<int> spanned = <int>[for (int t = start; t < start + span; t++) t];
    final double has = spanned.fold<double>(0, (double a, int t) => a + sizes[t]) + gap * (span - 1);
    final List<int> growing = spanned.where(grows).toList();
    if (size <= has || growing.isEmpty) continue;
    for (final int t in growing) {
      sizes[t] += (size - has) / growing.length;
    }
  }
  final double gaps = gap * math.max(0, count - 1);
  final double content = sizes.fold<double>(0, (double a, double b) => a + b) + gaps;
  if (hugging) {
    final List<int> empty = _emptyTracks(tracks, filled);
    if (empty.isEmpty) return (sizes, content);
    final double inner = math.max(room, content);
    for (final int t in empty) {
      sizes[t] += (inner - content) / empty.length;
    }
    return (sizes, inner);
  }
  double share(int t) => switch (tracks[t]) {
    FillContainerGridTrack(:final double fraction) => fraction,
    HugContentsGridTrack() when !filled.contains(t) => 1,
    _ => 0,
  };
  final double shares = <double>[for (int t = 0; t < count; t++) share(t)]
      .fold<double>(0, (double a, double b) => a + b);
  if (shares > 0) {
    final double left = math.max(0, room - content);
    for (int t = 0; t < count; t++) {
      if (share(t) > 0) sizes[t] = left * share(t) / shares;
    }
  }
  return (sizes, room);
}

/// Those of [tracks] that aren't a fixed size and hold no layer, [filled] being those that hold one: a grid that hugs
/// shares out among them what's left of the length it's given.
List<int> _emptyTracks(List<GridTrack> tracks, Set<int> filled) => <int>[
  for (int t = 0; t < tracks.length; t++)
    if (!filled.contains(t) && tracks[t] is! FixedGridTrack) t,
];

/// Whether [grid] takes the length it's given on a side it hugs, across when [horizontal], else down: with a column, or
/// a row once its rows are fitted to [items], that isn't a fixed size and holds no layer. Only the cells [items] name
/// are read.
bool gridHugTakesGivenLength(GridLayout grid, List<GridItem> items, {required bool horizontal}) {
  final List<GridTrack> rows = _rowsFitted(grid, items);
  final Set<int> filled = <int>{
    for (final GridPlace cell in _cells(grid, rows, items).nonNulls)
      for (int i = 0; i < (horizontal ? cell.columnSpan : cell.rowSpan); i++) (horizontal ? cell.column : cell.row) + i,
  };
  return _emptyTracks(horizontal ? grid.columns : rows, filled).isNotEmpty;
}

/// A grid layer's alignment in its area, across or down, as the end it keeps to.
extension HorizontalGridAlignPin on HorizontalGridAlign {
  /// The end it keeps to: [ConstraintPin.start], [ConstraintPin.center] or [ConstraintPin.end].
  ConstraintPin get pin => switch (this) {
    .left => .start,
    .center => .center,
    .right => .end,
  };
}

/// A grid layer's alignment down its area as the end it keeps to.
extension VerticalGridAlignPin on VerticalGridAlign {
  /// The end it keeps to: [ConstraintPin.start], [ConstraintPin.center] or [ConstraintPin.end].
  ConstraintPin get pin => switch (this) {
    .top => .start,
    .center => .center,
    .bottom => .end,
  };
}
