import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' show Axis;

import 'auto_layout.dart' show AutoLayout, AutoLayoutDirection;

/// Where an auto layout puts its layers along its direction.
enum AutoLayoutAlongAlignment {
  /// At its start: left, or top.
  start,

  /// In the middle.
  center,

  /// At its end: right, or bottom.
  end,

  /// Auto spacing's Between: the room left between the layers, none at the ends.
  spaceBetween,

  /// Auto spacing's Evenly: the same room before, between and after them.
  spaceEvenly,

  /// Auto spacing's Around: the same room either side of each, so half as much at the ends.
  spaceAround,
}

/// Where an auto layout puts its layers across its direction.
enum AutoLayoutAcrossAlignment {
  /// At its start: top, or left.
  start,

  /// In the middle.
  center,

  /// At its end: bottom, or right.
  end,

  /// A row's layers lined up by their first baselines ([AutoLayoutItem.baseline]); in a column, at the start.
  baseline,
}

/// An [AutoLayout] expressed along and across its direction, as [layOutAutoLayout] uses it to place the layers.
@immutable
final class AutoLayoutAxes {
  /// Its layers lined up by [direction], [gap] apart, inside the padding.
  const AutoLayoutAxes({
    required this.direction,
    this.wrap = false,
    this.gap = 0,
    this.gapBetweenRows = 0,
    this.autoGapBetweenRows = false,
    this.alongAlignment = .start,
    this.acrossAlignment = .start,
    this.paddingAlongStart = 0,
    this.paddingAlongEnd = 0,
    this.paddingAcrossStart = 0,
    this.paddingAcrossEnd = 0,
    this.strokeRoom = 0,
    this.hugsAlong = false,
    this.hugsAcross = false,
  });

  /// Which way its layers go: across in a row, down in a column.
  final AutoLayoutDirection direction;

  /// Whether it goes on to a new line when the next layer doesn't fit, a row's lines one under another and a column's
  /// side by side; one hugging its layers along never does.
  final bool wrap;

  /// Between layers along its direction; negative overlaps them ([flowGap]).
  final double gap;

  /// Between a wrap's lines, unless [autoGapBetweenRows].
  final double gapBetweenRows;

  /// Whether a wrap's lines are spread across it, never closer than touching.
  final bool autoGapBetweenRows;

  /// Where its layers go along its direction.
  final AutoLayoutAlongAlignment alongAlignment;

  /// Where they go across it.
  final AutoLayoutAcrossAlignment acrossAlignment;

  /// Its padding where its direction starts: left, or top.
  final double paddingAlongStart;

  /// Its padding where its direction ends: right, or bottom.
  final double paddingAlongEnd;

  /// Its padding where across it starts: top, or left.
  final double paddingAcrossStart;

  /// Its padding where across it ends: bottom, or right.
  final double paddingAcrossEnd;

  /// How far its own inside stroke takes room from its layers on every side, beyond the padding: the stroke's weight
  /// when it's inside and included in layout, else 0.
  final double strokeRoom;

  /// Whether it hugs its layers along its direction, rather than keeping its own length.
  final bool hugsAlong;

  /// Whether it hugs them across it.
  final bool hugsAcross;
}

/// The least and most a layer can be made each way: Min width, Max width, Min height and Max height.
@immutable
final class SizeLimits {
  /// No less than the mins and no more than the maxes; by default no limit.
  const SizeLimits({
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
  });

  /// Min width.
  final double minWidth;

  /// Max width.
  final double maxWidth;

  /// Min height.
  final double minHeight;

  /// Max height.
  final double maxHeight;

  /// [length] along [axis], kept within the least and most that way; a min past the max wins.
  double clamp(double length, {required Axis axis}) => switch (axis) {
    .horizontal => math.max(minWidth, math.min(maxWidth, length)),
    .vertical => math.max(minHeight, math.min(maxHeight, length)),
  };
}

/// How a layer is turned, which an auto layout places by the box it covers turned.
@immutable
final class AutoLayoutTurn {
  /// Turned [rotation] degrees, covering [boxOf] its size.
  const AutoLayoutTurn({required this.rotation, required this.boxOf});

  /// Degrees it's turned counterclockwise.
  final double rotation;

  /// The box it covers at a size, turned, from its own top-left corner.
  final Rect Function(Size size) boxOf;

  /// Whether its own width, rather than its height, takes a length the layout gives it along the frame's width
  /// ([horizontal]) or height, filling the frame's direction ([along]) or stretched across it: the side turned less
  /// than 45° from that way; at exactly 45°, the width filling along and the height stretched.
  bool widthTakes({required bool horizontal, required bool along}) {
    if (rotation == 0) return horizontal;
    final double radians = rotation * math.pi / 180;
    final double sin = math.sin(radians).abs(), cos = math.cos(radians).abs();
    if ((sin - cos).abs() < _halfwayTurn) return along;
    return horizontal ? sin < cos : cos < sin;
  }

  /// A turn whose sine and cosine are within this of each other is one of 45°.
  static const double _halfwayTurn = 1e-9;
}

/// A text laid out again at another width: the height of its lines and its first baseline then, in whole pixels.
typedef AutoLayoutRewrapped = ({double height, double? baseline});

/// A layer an auto layout places ([layOutAutoLayout]).
@immutable
final class AutoLayoutItem {
  /// A layer of its own [size].
  const AutoLayoutItem({
    required this.size,
    this.inFlow = true,
    this.limits = const SizeLimits(),
    this.fillsAlong = false,
    this.fillsAcross = false,
    this.hugsWidth = false,
    this.hugsHeight = false,
    this.least = Size.zero,
    this.text = false,
    this.turn,
    this.baseline,
    this.rewrap,
    this.contentAcross,
  });

  /// Its own size, before it's turned.
  final Size size;

  /// Whether the layout places it; one that ignores auto layout, or is hidden, is left where it is.
  final bool inFlow;

  /// The least and most it can be made, filling or stretched.
  final SizeLimits limits;

  /// Whether it shares out the room left along the direction with the others that do: Fill container that way.
  final bool fillsAlong;

  /// Whether it takes the room across the direction: Fill container that way.
  final bool fillsAcross;

  /// Whether it's a row hugging its own layers along, across: a column doesn't stretch it, filling or not.
  final bool hugsWidth;

  /// Whether it's a column hugging its own layers along, down: a row doesn't stretch it, filling or not.
  final bool hugsHeight;

  /// The least it's made, filling or stretched: an auto layout frame's padding and the room its inside stroke takes,
  /// from which it fills, sharing what's left with the others; for a text its content, its Auto width and the height of
  /// its lines at its width.
  final Size least;

  /// An unturned text set to fill along a frame that hugs in that direction. The frame hugs it at its
  /// content, its Auto width along a row, the height of its lines down a column ([least]).
  final bool text;

  /// How it's turned; null where it isn't.
  final AutoLayoutTurn? turn;

  /// Its first baseline from its top at its own size, as a row lines it up by it, measured in whole pixels;
  /// null where it has none, its bottom counting instead.
  final double? baseline;

  /// For a text that isn't a fixed size: its lines laid out again at a width, as it is made wider or narrower, turned
  /// or not; null for any other layer, whose height stays.
  final AutoLayoutRewrapped Function(double width)? rewrap;

  /// What its content needs across the frame's direction when it's a length along it, as a frame hugging across makes
  /// room for it stretched: a text's lines across a row, an auto layout frame's own layers hugged; null, or
  /// a null answer, for a layer that needs only its least. A turned text is asked at its own width; a turned
  /// layer of any other kind needs only its least.
  final double? Function(double along)? contentAcross;
}

/// Where an auto layout puts a layer.
@immutable
final class AutoLayoutPlace {
  /// At [offset], [size] big, in [room].
  const AutoLayoutPlace({
    required this.offset,
    required this.size,
    required this.room,
    this.widthSet = false,
    this.heightSet = false,
  });

  /// Its own top-left corner, from the frame's top-left.
  final Offset offset;

  /// Its own size: [room]'s, or a turned layer's own, with its side that lies along a filled or stretched way made
  /// that long; a text whose width that made it takes the height of its lines there.
  final Size size;

  /// The room it takes in the flow, which a turned layer's box sits in the middle of.
  final Rect room;

  /// Whether the layout made its own width, filling or stretched the way that lies nearer it: a text that
  /// isn't a fixed size is then Auto height.
  final bool widthSet;

  /// Whether the layout made its own height, other than the height of its lines for a text that isn't a fixed size:
  /// such a text becomes a fixed size.
  final bool heightSet;
}

/// Lays out [items] in an auto layout frame of [flow], [size] big at its own size: its width and height, hugging its
/// layers where it hugs within [limits], and each item's place, null for one out of the flow.
///
/// Along the direction from the padding, [AutoLayoutAxes.gap] apart (no gap with Auto spacing, which spreads what's
/// left), those that fill sharing what's left within their limits, line by line in a wrap, a row's or a column's
/// alike; across it where the alignment says, or by their baselines, those that fill taking the room across, or their
/// line's. A fixed side is never shorter than the padding, a layer never outside its own limits, and a frame hugging
/// along a layer that fills that way keeps its length. Widths first, then until nothing changes: a text made wider or
/// narrower takes the height of its lines, turned or not, and a turned layer the box it covers. Nothing is rounded to
/// pixels.
///
/// A wrap that hugs its layers along and is held shorter than them by [limits] breaks its lines at that length. Where
/// a line's break hangs on the size a turned layer is stretched to, and the two never agree, the lines are broken at
/// the size it was last made.
({double width, double height, List<AutoLayoutPlace?> placed}) layOutAutoLayout(
  AutoLayoutAxes flow,
  List<AutoLayoutItem> items, {
  required Size size,
  SizeLimits limits = const SizeLimits(),
}) => _AutoLayoutSolver(flow, items, size, limits).solve();

/// What an auto layout knows of a layer in its flow that tells whether its frame's layers give the frame a length on a
/// side it hugs ([hugTakesGivenLength]).
abstract interface class FlowLayerNeeds {
  /// Whether it's Fill container along the frame's direction.
  bool get fillsAlong;

  /// Whether it's made as long across the direction as its line or the frame: Fill container that way, and no frame
  /// that hugs its own layers there, unless turned.
  bool get stretches;

  /// Whether it's a text that isn't turned.
  bool get text;

  /// Whether its content needs a length across the direction when it's stretched: a text's lines across a row, an auto
  /// layout frame's own layers unless one of them fills that way.
  bool get needsAcross;
}

/// Whether an auto layout frame takes the length it's given on a side it hugs, the layers of its [flow] giving it
/// none there: [along] its direction with no layers, or with one that fills that way and isn't a text; across it with
/// none, or with every layer stretched and none needing a length of its own, unless it's a wrap whose lines are spread
/// by an Auto gap, which then has only its padding.
bool hugTakesGivenLength(
  Iterable<FlowLayerNeeds> flow, {
  required bool along,
  required bool row,
  required bool wrap,
  required bool autoGapBetweenRows,
}) {
  if (along) return flow.isEmpty || flow.any((FlowLayerNeeds layer) => layer.fillsAlong && !layer.text);
  return !(wrap && autoGapBetweenRows) &&
      flow.every((FlowLayerNeeds layer) => layer.stretches && !layer.needsAcross && !(layer.text && !row));
}

final class _EntryNeeds implements FlowLayerNeeds {
  const _EntryNeeds(this._solver, this._entry);

  final _AutoLayoutSolver _solver;
  final _LayoutEntry _entry;

  @override
  bool get fillsAlong => _entry.item.fillsAlong;

  @override
  bool get stretches => _solver._stretches(_entry);

  @override
  bool get text => _entry.item.text;

  @override
  bool get needsAcross => _solver._contentAcross(_entry) != null;
}

typedef _AutoLayoutResult = ({double width, double height, List<AutoLayoutPlace?> placed});

final class _LayoutEntry {
  _LayoutEntry(this.index, this.item);

  final int index;
  final AutoLayoutItem item;
  late Size own;
  late double along;
  late double across;

  /// Whether the layout made its width, or its height, in place of the one it came with.
  bool widthMade = false;
  bool heightMade = false;
  bool grows = false;
  double? room;
  double? wrappedAt;
  double? wrappedBaseline;
  double? linesHeight;

  Size get taken => item.turn?.boxOf(own).size ?? own;
}

final class _AutoLayoutSolver {
  _AutoLayoutSolver(this.flow, this.items, this.size, this.limits, {this.held = false});

  // A pass follows each change through: a width to its lines, their height to its line, the line to what stretches.
  // A layout that settles does so in a few passes. One whose wrap breaks and stretches undo each other never does,
  // and more passes would not end it: after the last, its sizes are kept and its lines broken once more.
  static const int _settlePassLimit = 50;

  final AutoLayoutAxes flow;
  final List<AutoLayoutItem> items;
  final Size size;
  final SizeLimits limits;
  final bool held;

  late final bool row = flow.direction == AutoLayoutDirection.horizontal;
  late final Axis main = row ? Axis.horizontal : Axis.vertical;
  late final Axis cross = row ? Axis.vertical : Axis.horizontal;
  late final double padMainStart = flow.paddingAlongStart + flow.strokeRoom;
  late final double padMainEnd = flow.paddingAlongEnd + flow.strokeRoom;
  late final double padCrossStart = flow.paddingAcrossStart + flow.strokeRoom;
  late final double padCrossEnd = flow.paddingAcrossEnd + flow.strokeRoom;
  late final double gap = switch (flow.alongAlignment) {
    .spaceBetween || .spaceEvenly || .spaceAround => 0,
    _ => flow.gap,
  };
  late final bool mainFixed = held || !flow.hugsAlong || inFlow.isNotEmpty && _takesGivenLength(along: true);
  late final double frameMain = math.max(limits.clamp(_mainOf(size), axis: main), padMainStart + padMainEnd);
  late final double mainInner = frameMain - padMainStart - padMainEnd;
  late bool crossFixed = !flow.hugsAcross;
  late double frameCross = math.max(limits.clamp(_crossOf(size), axis: cross), padCrossStart + padCrossEnd);

  bool get wrap => flow.wrap;
  late final bool baseline = flow.acrossAlignment == .baseline && row;
  late final double setLineGap = flow.autoGapBetweenRows ? 0 : flow.gapBetweenRows;

  late final List<_LayoutEntry> entries = <_LayoutEntry>[
    for (final (int index, AutoLayoutItem item) in items.indexed) _LayoutEntry(index, item),
  ];
  late final List<_LayoutEntry> inFlow = <_LayoutEntry>[
    for (final _LayoutEntry entry in entries)
      if (entry.item.inFlow) entry,
  ];
  late final List<_LayoutEntry> hugged = <_LayoutEntry>[
    for (final _LayoutEntry entry in inFlow)
      if (entry.item.fillsAlong && !_fillsAlongHere(entry)) entry,
  ];
  late List<List<_LayoutEntry>> lines;
  final List<double> lineCross = <double>[];
  final List<double> lineBase = <double>[];

  _AutoLayoutResult solve() {
    _measureItems();
    lines = _breakLines();
    // With nothing across to hug, keep the frame's own size unless it spreads wrapping lines.
    if (!crossFixed && inFlow.isNotEmpty && _takesGivenLength(along: false)) crossFixed = true;
    _settle();
    _breakLast();
    double contentCross = _measureLines();
    // A limit may give the stretched items a different cross size.
    if (!crossFixed &&
        inFlow.any(_stretches) &&
        limits.clamp(_huggedAcross(contentCross), axis: cross) != _huggedAcross(contentCross)) {
      frameCross = limits.clamp(_huggedAcross(contentCross), axis: cross);
      crossFixed = true;
      _settle();
      _breakLast();
      contentCross = _measureLines();
    }
    final double crossSize = crossFixed ? frameCross : limits.clamp(_huggedAcross(contentCross), axis: cross);
    final double mainSize = mainFixed
        ? frameMain
        : limits.clamp(inFlow.isEmpty ? frameMain : _huggedAlong(), axis: main);
    if (wrap && !mainFixed && inFlow.isNotEmpty && mainSize < _huggedAlong()) {
      return _AutoLayoutSolver(
        flow,
        items,
        row ? Size(mainSize, size.height) : Size(size.width, mainSize),
        limits,
        held: true,
      ).solve();
    }
    return (
      width: row ? mainSize : crossSize,
      height: row ? crossSize : mainSize,
      placed: _place(mainSize - padMainStart - padMainEnd, crossSize - padCrossStart - padCrossEnd, contentCross),
    );
  }

  bool _takesGivenLength({required bool along}) => hugTakesGivenLength(
    inFlow.map((_LayoutEntry entry) => _EntryNeeds(this, entry)),
    along: along,
    row: row,
    wrap: wrap,
    autoGapBetweenRows: flow.autoGapBetweenRows,
  );

  double _mainOf(Size size) => row ? size.width : size.height;
  double _crossOf(Size size) => row ? size.height : size.width;
  double _sum(Iterable<double> lengths) => lengths.fold<double>(0, (double a, double b) => a + b);

  bool _fillsAlongHere(_LayoutEntry entry) =>
      entry.item.fillsAlong && (!flow.hugsAlong || !entry.item.text || mainFixed);

  bool _stretches(_LayoutEntry entry) {
    final AutoLayoutItem item = entry.item;
    return item.fillsAcross && (item.turn != null || !(row ? item.hugsHeight : item.hugsWidth));
  }

  double _ownKept(_LayoutEntry entry, {required Axis axis, required double length}) =>
      (axis == main ? entry.item.fillsAlong : _stretches(entry)) ? length : entry.item.limits.clamp(length, axis: axis);

  double _along(_LayoutEntry entry) => entry.item.limits.clamp(_mainOf(entry.taken), axis: main);
  double _across(_LayoutEntry entry) => entry.item.limits.clamp(_crossOf(entry.taken), axis: cross);

  void _measureItems() {
    for (final _LayoutEntry entry in inFlow) {
      entry.own = Size(
        _ownKept(entry, axis: .horizontal, length: entry.item.size.width),
        _ownKept(entry, axis: .vertical, length: entry.item.size.height),
      );
    }
    for (final _LayoutEntry entry in inFlow) {
      entry.along = _along(entry);
      entry.across = _across(entry);
      entry.grows = _fillsAlongHere(entry) && mainFixed;
    }
  }

  // Gives the nearest side of a turned box the room it fills, and keeps both the room and the box within their limits.
  double _setRoom(_LayoutEntry entry, {required Axis axis, required double length}) {
    final AutoLayoutItem item = entry.item;
    final bool horizontal = axis == .horizontal;
    final bool width = item.turn?.widthTakes(horizontal: horizontal, along: axis == main) ?? horizontal;
    if (width) {
      entry.widthMade = true;
    } else {
      entry.heightMade = true;
    }
    final double room = item.limits.clamp(length, axis: axis);
    final double kept = math.max(1, item.limits.clamp(room, axis: width ? .horizontal : .vertical));
    entry.own = width ? Size(kept, entry.own.height) : Size(entry.own.width, kept);
    return room;
  }

  // A text whose width changed takes the height and baseline of its new lines.
  void _rewrap() {
    for (final _LayoutEntry entry in inFlow) {
      final AutoLayoutItem item = entry.item;
      final AutoLayoutRewrapped Function(double)? rewrap = item.rewrap;
      if (rewrap == null) continue;
      final double width = entry.own.width;
      if (width == (entry.wrappedAt ?? item.size.width)) continue;
      entry.wrappedAt = width;
      final AutoLayoutRewrapped lines = rewrap(width);
      entry.wrappedBaseline = lines.baseline;
      entry.linesHeight = lines.height;
      if (item.turn == null) {
        final double height = _ownKept(entry, axis: .vertical, length: lines.height);
        if (height != lines.height) entry.heightMade = true;
        entry.own = Size(width, height);
        if (row) {
          entry.across = height;
        } else {
          entry.along = height;
        }
      } else if (!entry.heightMade) {
        entry.own = Size(width, lines.height);
        if (entry.grows) {
          entry.across = _across(entry);
        } else {
          entry.along = _along(entry);
        }
      }
    }
  }

  double? _linesAt(_LayoutEntry entry, double width) {
    final AutoLayoutRewrapped Function(double)? rewrap = entry.item.rewrap;
    if (rewrap == null) return null;
    if (entry.wrappedAt == width) return entry.linesHeight;
    return rewrap(width).height;
  }

  // A text that fills a hugging side contributes its content there.
  double _contentAlong(_LayoutEntry entry) =>
      row ? entry.item.least.width : _linesAt(entry, entry.own.width) ?? entry.item.least.height;
  double _leastAlong(_LayoutEntry entry) => switch (entry.item.text) {
    true when held => _contentAlong(entry),
    true => flow.hugsAlong && !row ? _linesAt(entry, entry.own.width) ?? entry.item.least.height : 0,
    false => row ? entry.item.least.width : entry.item.least.height,
  };
  double _basis(_LayoutEntry entry) => entry.item.text && !held ? 0 : _leastAlong(entry);
  double _least(_LayoutEntry entry) => math.max(1, entry.item.limits.clamp(_leastAlong(entry), axis: main));

  double _naturalAcross(_LayoutEntry entry) =>
      entry.item.turn == null || _stretches(entry) ? entry.across : _crossOf(entry.taken);
  double _inLine(_LayoutEntry entry) => wrap && crossFixed && entry.item.fillsAcross && !_stretches(entry)
      ? math.max(1, row ? entry.item.least.height : entry.item.least.width)
      : _naturalAcross(entry);
  double _lengthOf(_LayoutEntry entry) => entry.grows
      ? entry.room ?? _least(entry)
      : entry.item.turn == null
      ? entry.along
      : _mainOf(entry.taken);
  double _gapOf(List<_LayoutEntry> line, {required double room}) =>
      flowGap(gap, <double?>[for (final _LayoutEntry entry in line) entry.grows ? null : entry.along], room: room);

  // A negative gap may bring the end of the line back. Use the end of its last layer to decide if the next fits.
  List<List<_LayoutEntry>> _breakLines() {
    if (!wrap || !mainFixed) return <List<_LayoutEntry>>[inFlow];
    final List<List<_LayoutEntry>> broken = <List<_LayoutEntry>>[];
    List<_LayoutEntry> line = <_LayoutEntry>[];
    for (final _LayoutEntry entry in inFlow) {
      final double length = entry.grows ? _least(entry) : entry.along;
      if (line.isNotEmpty) {
        final double lineGap = _gapOf(line, room: double.infinity);
        double at = 0, end = 0;
        for (final _LayoutEntry previous in line) {
          final double current = previous.grows ? _least(previous) : previous.along;
          end = at + current;
          at += current + lineGap;
        }
        if (end + lineGap + length > mainInner) {
          broken.add(line);
          line = <_LayoutEntry>[];
        }
      }
      line.add(entry);
    }
    if (line.isNotEmpty) broken.add(line);
    return broken;
  }

  double _fill(_LayoutEntry entry, double share) =>
      math.max(_leastAlong(entry), entry.item.limits.clamp(_basis(entry) + share, axis: main));

  // Share the line's space among growing layers, redistributing after each layer that reaches a limit.
  void _growLine(List<_LayoutEntry> line) {
    final List<_LayoutEntry> open = <_LayoutEntry>[
      for (final _LayoutEntry entry in line)
        if (entry.grows) entry,
    ];
    if (open.isEmpty) return;
    double left =
        mainInner -
        _gapOf(line, room: mainInner) * (line.length - 1) -
        _sum(<double>[for (final _LayoutEntry entry in line) entry.grows ? _basis(entry) : entry.along]);
    while (open.isNotEmpty) {
      final double share = left / open.length;
      final List<_LayoutEntry> limited = <_LayoutEntry>[
        for (final _LayoutEntry entry in open)
          if (_fill(entry, share) != _basis(entry) + share) entry,
      ];
      if (limited.isEmpty) {
        for (final _LayoutEntry entry in open) {
          entry.room = _setRoom(entry, axis: main, length: _basis(entry) + share);
        }
        break;
      }
      for (final _LayoutEntry entry in limited) {
        entry.room = _setRoom(entry, axis: main, length: _fill(entry, share));
        left -= entry.room! - _basis(entry);
        open.remove(entry);
      }
    }
    for (final _LayoutEntry entry in line) {
      if (!entry.grows) continue;
      entry.along = math.max(1, entry.room!);
      if (entry.item.turn != null) entry.across = _across(entry);
    }
  }

  double? _contentAcross(_LayoutEntry entry) =>
      entry.item.contentAcross?.call(entry.item.turn == null ? entry.along : entry.own.width);
  double _leastAcross(_LayoutEntry entry) =>
      entry.item.text ? 0 : (row ? entry.item.least.height : entry.item.least.width);

  // Stretch to a line or the frame's room. When that side hugs, also count the content of stretched items.
  double? _roomAcross(List<_LayoutEntry> line, List<_LayoutEntry> stretching) {
    final List<double> unstretched = <double>[
      for (final _LayoutEntry entry in line)
        if (!_stretches(entry)) _inLine(entry),
    ];
    final List<double> others = <double>[
      ...unstretched,
      if (!crossFixed)
        for (final _LayoutEntry entry in stretching) ?_contentAcross(entry),
      if (!crossFixed && !row && unstretched.isEmpty)
        for (final _LayoutEntry entry in stretching)
          if (entry.item.text) entry.item.least.width,
    ];
    return switch (others) {
      <double>[] when wrap && crossFixed && lines.length == 1 && !flow.autoGapBetweenRows =>
        frameCross - padCrossStart - padCrossEnd,
      _ when wrap => others.fold<double>(0, math.max),
      _ when crossFixed => frameCross - padCrossStart - padCrossEnd,
      <double>[] => null,
      _ => others.reduce(math.max),
    };
  }

  List<_LayoutEntry> _stretchingIn(List<_LayoutEntry> line) => line.where(_stretches).toList();

  void _stretch() {
    for (final List<_LayoutEntry> line in lines) {
      final List<_LayoutEntry> stretching = _stretchingIn(line);
      if (stretching.isEmpty) continue;
      final double? room = _roomAcross(line, stretching);
      if (room == null) continue;
      for (final _LayoutEntry entry in stretching) {
        entry.across = math.max(1, _setRoom(entry, axis: cross, length: math.max(_leastAcross(entry), room)));
        if (entry.item.turn != null && !entry.grows) entry.along = _along(entry);
      }
    }
  }

  List<double> _sizes() => <double>[
    for (final _LayoutEntry entry in inFlow) ...<double>[entry.along, entry.across],
  ];

  // Resolve widths first in either direction. A changed text or turned box may then change the other axis.
  void _settle() {
    for (int pass = 0; pass < _settlePassLimit; pass++) {
      final List<double> was = _sizes();
      lines = _breakLines();
      if (!row) {
        _stretch();
        _rewrap();
      }
      for (final List<_LayoutEntry> line in lines) {
        _growLine(line);
      }
      for (final _LayoutEntry entry in hugged) {
        entry.along = math.max(1, _setRoom(entry, axis: main, length: _contentAlong(entry)));
      }
      _rewrap();
      _stretch();
      _rewrap();
      final List<double> now = _sizes();
      if (!Iterable<int>.generate(now.length).any((int k) => now[k] != was[k])) break;
    }
  }

  // When a turned item's size and line break disagree, keep its size and place it in its last line's room.
  void _breakLast() {
    lines = _breakLines();
    for (final List<_LayoutEntry> line in lines) {
      final List<_LayoutEntry> stretching = _stretchingIn(line);
      final double? room = stretching.isEmpty ? null : _roomAcross(line, stretching);
      if (room == null) continue;
      for (final _LayoutEntry entry in stretching) {
        if (entry.item.turn == null) continue;
        entry.across = math.max(1, entry.item.limits.clamp(math.max(_leastAcross(entry), room), axis: cross));
      }
    }
  }

  bool _turnedStretched(_LayoutEntry entry) => entry.item.turn != null && _stretches(entry);
  double _baselineOf(_LayoutEntry entry) {
    if (entry.item.turn != null) return _crossOf(entry.taken);
    return (entry.wrappedAt == null ? entry.item.baseline : entry.wrappedBaseline) ?? entry.across;
  }

  double _measureLines() {
    lineCross.clear();
    lineBase.clear();
    for (final List<_LayoutEntry> line in lines) {
      final double base = baseline ? line.map(_baselineOf).fold<double>(0, math.max) : 0;
      lineBase.add(base);
      lineCross.add(
        line.isEmpty
            ? 0
            : line
                  .map(
                    (_LayoutEntry entry) => baseline && !_turnedStretched(entry)
                        ? base - _baselineOf(entry) + _inLine(entry)
                        : _inLine(entry),
                  )
                  .reduce(math.max),
      );
    }
    return lineCross.isEmpty ? 0 : _sum(lineCross) + setLineGap * (lineCross.length - 1);
  }

  double _huggedAcross(double contentCross) => switch (inFlow.isEmpty) {
    false => padCrossStart + padCrossEnd + contentCross,
    true when wrap && flow.autoGapBetweenRows => padCrossStart + padCrossEnd,
    true when wrap => math.max(frameCross, padCrossStart + padCrossEnd + 1),
    true => frameCross,
  };
  double _huggedAlong() =>
      padMainStart + padMainEnd + _sum(inFlow.map(_lengthOf)) + _gapOf(inFlow, room: mainInner) * (inFlow.length - 1);

  List<AutoLayoutPlace?> _place(double inner, double crossInner, double contentCross) {
    double lineAt = padCrossStart;
    double lineGap = setLineGap;
    if (lines.length > 1 || wrap) {
      final double free = crossInner - contentCross;
      if (flow.autoGapBetweenRows && lines.length > 1 && free >= 0) {
        lineGap = free / (lines.length - 1);
      } else {
        lineAt += switch (flow.acrossAlignment) {
          .center => free / 2,
          .end => free,
          _ => 0,
        };
      }
    }
    final List<AutoLayoutPlace?> placed = List<AutoLayoutPlace?>.filled(entries.length, null);
    for (final (int index, List<_LayoutEntry> line) in lines.indexed) {
      final double room = lines.length > 1 || wrap ? lineCross[index] : crossInner;
      _placeLine(line, placed, inner: inner, lineAt: lineAt, lineRoom: room, base: lineBase[index]);
      lineAt += lineCross[index] + lineGap;
    }
    return placed;
  }

  /// Puts [line]'s places into [placed]: along [inner], the line [lineAt] across with [lineRoom] there, its baseline
  /// [base] from its top.
  void _placeLine(
    List<_LayoutEntry> line,
    List<AutoLayoutPlace?> placed, {
    required double inner,
    required double lineAt,
    required double lineRoom,
    required double base,
  }) {
    final int count = line.length;
    final double gapAlong = _gapOf(line, room: mainInner);
    final double used = _sum(line.map(_lengthOf));
    final double left = math.max(0, inner - used);
    final double? spread = switch (flow.alongAlignment) {
      .spaceBetween when count > 1 => left / (count - 1),
      .spaceEvenly => left / (count + 1),
      .spaceAround when count > 0 => left / count,
      _ => null,
    };
    final double free = inner - used - gapAlong * math.max(0, count - 1);
    double at =
        padMainStart +
        switch (flow.alongAlignment) {
          .center => free / 2,
          .end => free,
          .spaceEvenly => spread!,
          .spaceAround => (spread ?? 0) / 2,
          _ => 0,
        };
    for (final _LayoutEntry entry in line) {
      final double crossAt =
          lineAt +
          switch (flow.acrossAlignment) {
            .center => (lineRoom - entry.across) / 2,
            .end => lineRoom - entry.across,
            .baseline when row && !_turnedStretched(entry) => base - _baselineOf(entry),
            _ => 0,
          };
      placed[entry.index] = _placeItem(entry, at, crossAt);
      at += entry.along + (spread ?? gapAlong);
    }
  }

  AutoLayoutPlace _placeItem(_LayoutEntry entry, double at, double crossAt) {
    final double width = row ? entry.along : entry.across;
    final double height = row ? entry.across : entry.along;
    final Rect slot = (row ? Offset(at, crossAt) : Offset(crossAt, at)) & Size(width, height);
    final AutoLayoutTurn? turn = entry.item.turn;
    final Size own = turn == null ? Size(width, height) : entry.own;
    return AutoLayoutPlace(
      offset: turn == null ? slot.topLeft : slot.center - turn.boxOf(own).center,
      size: own,
      room: slot,
      widthSet: entry.widthMade,
      heightSet: entry.heightMade && own.height != _linesAt(entry, own.width),
    );
  }
}

/// The gap between the layers of a line set one after another [gap] apart, their [lengths] along it in order.
///
/// A negative [gap] brings each layer back no further than the shortest of the line's layers of known length, so a
/// layer never goes before the one ahead of it. A null length is a layer filling [room] with the others, which holds
/// no gap back; when they all fill, the gap overlaps them no further than [room].
double flowGap(double gap, List<double?> lengths, {required double room}) {
  if (gap >= 0) return gap;
  final Iterable<double> known = lengths.nonNulls;
  return math.max(gap, known.isEmpty ? -room : -known.reduce(math.min));
}
