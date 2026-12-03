import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'auto_layout.dart';
import 'auto_layout_axes.dart';
import 'box_content.dart';
import 'frame_parent_data.dart';
import 'grid_layout.dart';
import 'layer_wrapper.dart';
import 'render_design_shape.dart';
import 'render_work_counts.dart';

/// The frame dimensions and children read when measuring layout.
abstract interface class FrameMeasurementSource {
  /// The first child in the frame's linked list.
  RenderBox? get firstChild;

  /// The frame's auto layout settings, if any.
  AutoLayout? get autoLayout;

  /// The distance the frame's stroke extends into its box.
  double get strokeInside;

  /// The frame's supplied width.
  double? get designWidth;

  /// The frame's supplied height.
  double? get designHeight;

  /// The frame's dry size if it hugs its children on [axis] within [constraints]. The frame keeps each answer until
  /// it's to be laid out anew: a parent asks the same in every pass of its own layout.
  Size sizeHuggingAcross(Axis axis, BoxConstraints constraints);

  /// The frame's first baseline under [constraints], as [FrameMeasuring.firstBaseline] works it out, kept alike.
  double? firstBaselineAt(BoxConstraints constraints, {TextBaseline baseline, bool onWholePixels});
}

/// Measures the frame's children and asks its layout engines where to place them.
final class FrameMeasuring {
  /// Reads the frame's dimensions and children from [_frame].
  const FrameMeasuring(this._frame);

  final FrameMeasurementSource _frame;

  /// The frame's size before a layout says more: its supplied dimensions, a missing one taken as 0.
  Size get initialSize => Size(_frame.designWidth ?? 0, _frame.designHeight ?? 0);

  /// The frame's layers, bottom first.
  List<RenderBox> get _layers => <RenderBox>[
    for (RenderBox? c = _frame.firstChild; c != null; c = (c.parentData! as FrameParentData).nextSibling)
      if ((c.parentData! as FrameParentData).role == .content) c,
  ];

  /// Its first [baseline] under [constraints], as an auto layout row aligning baselines uses it: its first
  /// layer's in its flow, a text's first line's on a whole pixel, any other layer's bottom; null without auto
  /// layout or anything in its flow. Not [onWholePixels], a text's is where its letters are drawn.
  double? firstBaseline(BoxConstraints constraints, {TextBaseline baseline = .alphabetic, bool onWholePixels = true}) {
    final AutoLayout? layout = _frame.autoLayout;
    if (layout == null) return null;
    final (:List<RenderBox> layers, own: _, wrapped: _, :laid) = autoLaidOut(layout, constraints, dry: true);
    for (final (int i, RenderBox c) in layers.indexed) {
      final AutoLayoutPlace? place = laid.placed[i];
      if (place == null) continue;
      final FrameParentData data = c.parentData! as FrameParentData;
      // A turned layer's is the bottom of the box it covers.
      if (data.turned) return data.turnedBox(place.size).shift(place.offset).bottom;
      final BoxConstraints placed = BoxConstraints.tight(place.size);
      final double? inner = switch (_measurable(c)) {
        BoxContent() when onWholePixels => c.getDryBaseline(placed, baseline)?.roundToDouble(),
        BoxContent() => c.getDryBaseline(placed, baseline),
        final FrameMeasurementSource frame => frame.firstBaselineAt(
          placed,
          baseline: baseline,
          onWholePixels: onWholePixels,
        ),
        _ => null,
      };
      return place.room.top + (inner ?? place.room.height);
    }
    return null;
  }

  /// The smallest size [layout] allows when filling or stretched in auto layout: its padding and the room its inside
  /// stroke takes.
  static Size _least(AutoLayout layout, double strokeInside) {
    final double stroke = layout.strokeIncluded ? strokeInside * 2 : 0;
    return Size(layout.leftPadding + layout.rightPadding + stroke, layout.topPadding + layout.bottomPadding + stroke);
  }

  /// Its layers as [layOutAutoLayout] places them by [layout] within [constraints], each measured at its own size and
  /// at what it's asked, without being laid out where it can be ([dry] always): its layers, each one's own size (null
  /// out of the flow), the size each text was last measured at another width, and where they go.
  ({
    List<RenderBox> layers,
    List<Size?> own,
    Map<int, Size> wrapped,
    ({double width, double height, List<AutoLayoutPlace?> placed}) laid,
  })
  autoLaidOut(AutoLayout layout, BoxConstraints constraints, {required bool dry, Axis? hugAxis}) {
    assert(dry && countRenderWork((RenderWorkCounts counts) => counts.frameDryLayouts++) || !dry);
    final bool row = layout.horizontal;
    // A side its parent holds to one length is fixed at it; measured by its parent, it hugs its layers on the side the
    // parent asks.
    final bool mainHeld = row ? constraints.hasTightWidth : constraints.hasTightHeight;
    final bool crossHeld = row ? constraints.hasTightHeight : constraints.hasTightWidth;
    final bool hugsMain = hugAxis == (row ? Axis.horizontal : Axis.vertical);
    final bool hugsCross = hugAxis != null && !hugsMain;
    final bool baselines = layout.alignTextBaseline && row;
    final List<RenderBox> layers = _layers;
    final List<Size?> own = <Size?>[];
    final Map<int, Size> wrapped = <int, Size>{};
    final List<AutoLayoutItem> items = <AutoLayoutItem>[];
    for (final (int i, RenderBox c) in layers.indexed) {
      final FrameParentData data = c.parentData! as FrameParentData;
      if (!data.inFlow) {
        own.add(null);
        items.add(const AutoLayoutItem(size: Size.zero, inFlow: false));
        continue;
      }
      final (:Size size, :double? baseline) = measure(c, constraintsAtOwnSize(c, data), dry: dry, baseline: baselines);
      own.add(size);
      items.add(
        _autoItem(
          layout,
          c,
          data,
          size,
          baseline: baseline,
          baselines: baselines,
          rememberWrap: (Size lines) {
            wrapped[i] = lines;
          },
        ),
      );
    }
    final ({double width, double height, List<AutoLayoutPlace?> placed}) laid = layOutAutoLayout(
      _flowFor(
        layout,
        strokeInside: _frame.strokeInside,
        hugsAlong: !(mainHeld || (!hugsMain && !layout.hugsAlong)),
        hugsAcross: !(crossHeld || (!hugsCross && !layout.hugsAcross)),
      ),
      items,
      size: constraints.constrain(initialSize),
      // Hugging, it stays within what its parent allows: a least width holds one that would hug narrower.
      limits: SizeLimits(
        minWidth: constraints.minWidth,
        maxWidth: constraints.maxWidth,
        minHeight: constraints.minHeight,
        maxHeight: constraints.maxHeight,
      ),
    );
    return (layers: layers, own: own, wrapped: wrapped, laid: laid);
  }

  AutoLayoutItem _autoItem(
    AutoLayout layout,
    RenderBox c,
    FrameParentData data,
    Size size, {
    required double? baseline,
    required bool baselines,
    required void Function(Size) rememberWrap,
  }) {
    final Axis direction = layout.horizontal ? .horizontal : .vertical;
    final bool reflows = switch (c) {
      ReflowsAtWidth(reflowsAtWidth: true) => true,
      _ => false,
    };
    final AutoLayout? inner = data.turned ? null : _frameIn(c)?.autoLayout;
    return AutoLayoutItem(
      size: size,
      limits: data.limits,
      fillsAlong: data.growsIn(layout),
      fillsAcross: data.stretchesIn(layout),
      hugsWidth: inner != null && inner.horizontal && inner.horizontalResizing == .hugContents,
      hugsHeight: inner != null && !inner.horizontal && inner.verticalResizing == .hugContents,
      least: switch (inner) {
        final AutoLayout l => _least(l, _frameIn(c)!.strokeInside),
        null => switch (c) {
          final BoxContent content when !data.turned => Size(content.contentWidth, content.contentHeightAt(size.width)),
          _ => Size.zero,
        },
      },
      text: c is BoxContent && !data.turned,
      turn: data.turned ? AutoLayoutTurn(rotation: data.rotation, boxOf: data.turnedBox) : null,
      // A text's on a whole pixel; a frame's is its first layer's, already so.
      baseline: _measurable(c) is BoxContent ? baseline?.roundToDouble() : baseline,
      rewrap: reflows
          ? (double width) {
              final BoxConstraints atWidth = BoxConstraints.tightFor(width: width);
              final Size lines = c.getDryLayout(atWidth);
              final double? baseline = baselines ? c.getDryBaseline(atWidth, TextBaseline.alphabetic) : null;
              rememberWrap(lines);
              return (height: lines.height, baseline: baseline?.roundToDouble());
            }
          : null,
      contentAcross: (double along) => _contentAcross(c, data, direction: direction, along: along, own: size),
    );
  }

  /// Its layers in [grid]'s flow, each measured at its own size, without being laid out where it can be ([dry]
  /// always), and where [layOutGrid] puts them within [constraints].
  ({
    ({
      double width,
      double height,
      List<GridTrack> rows,
      List<double> columnSizes,
      List<double> rowSizes,
      List<(GridPlace, Rect)?> placed,
      bool turnedOver,
    })
    laid,
    List<RenderBox> flow,
    List<Size> own,
  })
  gridLaidOut(GridLayout grid, BoxConstraints constraints, {required bool dry}) {
    assert(dry && countRenderWork((RenderWorkCounts counts) => counts.frameDryLayouts++) || !dry);
    final List<RenderBox> flow = <RenderBox>[
      for (final RenderBox c in _layers)
        if ((c.parentData! as FrameParentData).inFlow) c,
    ];
    final List<Size> own = <Size>[
      for (final RenderBox c in flow)
        measure(c, constraintsAtOwnSize(c, c.parentData! as FrameParentData), dry: dry).size,
    ];
    final Size frame = constraints.constrain(initialSize);
    final laid = layOutGrid(
      grid.strokeIncluded ? grid.insetBy(_frame.strokeInside) : grid,
      <GridItem>[
        for (final (int i, RenderBox c) in flow.indexed)
          (
            named: switch ((c.parentData! as FrameParentData).gridPlacement) {
              final GridPlacement p => (
                row: p.row ?? -1,
                column: p.column ?? -1,
                rowSpan: p.rowSpan,
                columnSpan: p.columnSpan,
              ),
              null => (row: -1, column: -1, rowSpan: 1, columnSpan: 1),
            },
            width: own[i].width,
            height: switch (c) {
              final BoxContent content when (c.parentData! as FrameParentData).fillsHeight => content.contentHeightAt(
                own[i].width,
              ),
              _ => own[i].height,
            },
            fillsWidth: (c.parentData! as FrameParentData).fillsWidth,
            fillsHeight: (c.parentData! as FrameParentData).fillsHeight,
            text: c is BoxContent,
          ),
      ],
      width: frame.width,
      height: frame.height,
      widthHeld: constraints.hasTightWidth,
      heightHeld: constraints.hasTightHeight,
    );
    return (laid: laid, flow: flow, own: own);
  }

  /// [child]'s size by [constraints], and with [baseline] its first baseline: measured without laying it out where it
  /// can be, as this package's own layers can, or [dry] always; else laid out.
  static ({Size size, double? baseline}) measure(
    RenderBox child,
    BoxConstraints constraints, {
    required bool dry,
    bool baseline = false,
  }) {
    switch (_measurable(child)) {
      case BoxContent():
        return (
          size: child.getDryLayout(constraints),
          baseline: baseline ? child.getDryBaseline(constraints, TextBaseline.alphabetic) : null,
        );
      case final FrameMeasurementSource frame when baseline:
        return (size: child.getDryLayout(constraints), baseline: frame.firstBaselineAt(constraints));
      case RenderBox():
        // A shape has no baseline.
        return (size: child.getDryLayout(constraints), baseline: null);
      case null when dry:
        return (
          size: child.getDryLayout(constraints),
          baseline: baseline ? child.getDryBaseline(constraints, TextBaseline.alphabetic) : null,
        );
      case null:
        child.layout(constraints, parentUsesSize: true);
        return (
          size: child.size,
          baseline: baseline ? child.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true) : null,
        );
    }
  }

  /// The text, shape or frame [child] draws, through the layers a design widget draws it in: one measured without
  /// being laid out; null for any other layer.
  static RenderBox? _measurable(RenderBox child) {
    final RenderObject c = walkLayerWrappers(child, throughDrawing: true).last;
    return switch (c) {
      RenderBox() when c is BoxContent || c is RenderDesignShape<Appearance> || c is FrameMeasurementSource => c,
      _ => null,
    };
  }

  /// The sides an auto layout frame [child] hugs its own layers on; neither for any other layer.
  static ({bool width, bool height}) _hugs(RenderBox child) {
    final AutoLayout? layout = _frameIn(child)?.autoLayout;
    if (layout == null) return (width: false, height: false);
    return (width: layout.horizontalResizing == .hugContents, height: layout.verticalResizing == .hugContents);
  }

  /// The constraints [child] is laid out at its own size by: a frame's limits on the sides it hugs, else none.
  static BoxConstraints constraintsAtOwnSize(RenderBox child, FrameParentData data) {
    final (width: bool hugsWidth, height: bool hugsHeight) = _hugs(child);
    return BoxConstraints(
      minWidth: hugsWidth ? data.minWidth ?? 0 : 0,
      maxWidth: hugsWidth ? data.maxWidth ?? double.infinity : double.infinity,
      minHeight: hugsHeight ? data.minHeight ?? 0 : 0,
      maxHeight: hugsHeight ? data.maxHeight ?? double.infinity : double.infinity,
    );
  }

  /// The constraints [child], [current] big as last measured, is laid out by at [width] and [height]: a frame is fixed
  /// on the sides that changed, as resizing makes them, and hugs its layers again on the others it hugs, within its
  /// limits; any other layer is that size, a text made wider or narrower already the height of its lines there.
  static BoxConstraints resized(RenderBox child, FrameParentData data, double width, double height, Size current) {
    final (width: bool hugsWidth, height: bool hugsHeight) = _hugs(child);
    final BoxConstraints own = constraintsAtOwnSize(child, data);
    final bool keepsWidth = hugsWidth && width == current.width;
    final bool keepsHeight = hugsHeight && height == current.height;
    return BoxConstraints(
      minWidth: keepsWidth ? own.minWidth : width,
      maxWidth: keepsWidth ? own.maxWidth : width,
      minHeight: keepsHeight ? own.minHeight : height,
      maxHeight: keepsHeight ? own.maxHeight : height,
    );
  }

  /// What [child]'s content needs across its frame's [direction], [along] long that way, [own] big at its own size:
  /// a text's lines across a row, at its own width when it's turned; an auto layout frame's own layers hugged,
  /// unless one fills that way; null for any other layer, or a turned one, which needs only its least.
  static double? _contentAcross(
    RenderBox child,
    FrameParentData data, {
    required Axis direction,
    required double along,
    required Size own,
  }) {
    final bool row = direction == .horizontal;
    if (child case final BoxContent content) return row ? content.contentHeightAt(along) : null;
    if (data.turned) return null;
    final FrameMeasurementSource? frame = _frameIn(child);
    final AutoLayout? layout = frame?.autoLayout;
    if (layout == null) return null;
    // A layer in it filling that way leaves it nothing it needs.
    if (layout.horizontal != row && _fillsAlong(frame!)) return null;
    // Along, it keeps its own size and sizing unless the row or column made it longer or shorter.
    final BoxConstraints ownSize = constraintsAtOwnSize(child, data);
    final bool held = along != (row ? own.width : own.height);
    final BoxConstraints hugging = row
        ? BoxConstraints(
            minWidth: held ? along : ownSize.minWidth,
            maxWidth: held ? along : ownSize.maxWidth,
            minHeight: data.minHeight ?? 0,
            maxHeight: data.maxHeight ?? double.infinity,
          )
        : BoxConstraints(
            minWidth: data.minWidth ?? 0,
            maxWidth: data.maxWidth ?? double.infinity,
            minHeight: held ? along : ownSize.minHeight,
            maxHeight: held ? along : ownSize.maxHeight,
          );
    final Size needs = frame!.sizeHuggingAcross(row ? .vertical : .horizontal, hugging);
    return row ? needs.height : needs.width;
  }

  /// Whether one of the layers in its auto layout's flow fills along it.
  static bool _fillsAlong(FrameMeasurementSource frame) {
    final AutoLayout? layout = frame.autoLayout;
    if (layout == null) return false;
    for (RenderBox? c = frame.firstChild; c != null; c = (c.parentData! as FrameParentData).nextSibling) {
      final FrameParentData data = c.parentData! as FrameParentData;
      if (data.role == .content && data.inFlow && data.growsIn(layout)) return true;
    }
    return false;
  }

  /// The frame [child] is, through the wrappers that draw it; null for any other layer.
  static FrameMeasurementSource? _frameIn(RenderBox child) {
    final RenderBox? measured = _measurable(child);
    return switch (measured) {
      final FrameMeasurementSource frame => frame,
      _ => null,
    };
  }
}

/// The layout settings along and across the frame's direction. A parent may hold a side to one length or ask it
/// to hug. Auto spacing distributes the room along the direction, and a row can align its layers by text baseline.
AutoLayoutAxes _flowFor(
  AutoLayout layout, {
  required double strokeInside,
  required bool hugsAlong,
  required bool hugsAcross,
}) {
  final bool horizontal = layout.horizontal;
  final AutoLayoutAlignment alignment = layout.alignment;
  final int along = horizontal ? alignment.column : alignment.row;
  final int across = horizontal ? alignment.row : alignment.column;
  return AutoLayoutAxes(
    direction: layout.direction,
    wrap: layout.wrap,
    gap: layout.gap,
    gapBetweenRows: layout.gapBetweenRows,
    autoGapBetweenRows: layout.autoGapBetweenRows,
    alongAlignment: switch (layout.autoSpacing) {
      .between => .spaceBetween,
      .evenly => .spaceEvenly,
      .around => .spaceAround,
      null => const <AutoLayoutAlongAlignment>[.start, .center, .end][along],
    },
    acrossAlignment: layout.alignTextBaseline && horizontal
        ? .baseline
        : const <AutoLayoutAcrossAlignment>[.start, .center, .end][across],
    paddingAlongStart: horizontal ? layout.leftPadding : layout.topPadding,
    paddingAlongEnd: horizontal ? layout.rightPadding : layout.bottomPadding,
    paddingAcrossStart: horizontal ? layout.topPadding : layout.leftPadding,
    paddingAcrossEnd: horizontal ? layout.bottomPadding : layout.rightPadding,
    strokeRoom: layout.strokeIncluded ? strokeInside : 0,
    hugsAlong: hugsAlong,
    hugsAcross: hugsAcross,
  );
}
