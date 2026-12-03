import 'package:flutter/widgets.dart';

import 'auto_layout.dart';
import 'auto_layout_axes.dart' show FlowLayerNeeds, hugTakesGivenLength;
import 'design_frame.dart';
import 'design_text.dart';
import 'frame_child.dart';
import 'grid_layout.dart';
import 'layout_constraints.dart';
import 'layout_sizing.dart';

/// What a frame's layout reads of the frame's own values, for a tool that writes frames out.
extension DesignFrameRendering on DesignFrame {
  /// Whether the [DesignFrame.width], or across [Axis.vertical] the [DesignFrame.height], is read when the frame is
  /// laid out: always on a fixed side. On a side it hugs, where a layer outside the flow is kept from another side
  /// than the left or top, which places it against that size; or where its layers give the frame no size there and
  /// the one given isn't 0, which is what it is left out. Where it isn't read, the frame is the same without it.
  ///
  /// Its children are read as the [FrameChild]s they are, any other widget as a layer in the flow at a fixed size.
  bool readsSize(Axis axis) {
    final bool horizontal = axis == .horizontal;
    final double? given = horizontal ? width : height;
    if (given == null) return false;
    final AutoLayout? auto = autoLayout;
    final GridLayout? grid = auto == null ? gridLayout : null;
    final Resizing? resizing = horizontal
        ? auto?.horizontalResizing ?? grid?.horizontalResizing
        : auto?.verticalResizing ?? grid?.verticalResizing;
    if (resizing != .hugContents) return true;
    final List<FrameChild> flow = <FrameChild>[];
    for (final Widget widget in children) {
      final FrameChild child = widget is FrameChild ? widget : FrameChild(child: widget);
      if (!child.ignoreAutoLayout) {
        flow.add(child);
      } else if ((horizontal ? child.constraints.horizontal.pin : child.constraints.vertical.pin) != .start) {
        return true;
      }
    }
    if (given == 0) return false;
    if (auto != null) {
      return hugTakesGivenLength(
        flow.map((FrameChild child) => _ChildNeeds(auto, child)),
        along: auto.horizontal == horizontal,
        row: auto.horizontal,
        wrap: auto.wrap,
        autoGapBetweenRows: auto.autoGapBetweenRows,
      );
    }
    return gridHugTakesGivenLength(grid!, <GridItem>[
      for (final FrameChild child in flow) _named(child.gridPlacement),
    ], horizontal: horizontal);
  }

  static GridItem _named(GridPlacement? cell) => (
    named: (
      row: cell?.row ?? -1,
      column: cell?.column ?? -1,
      rowSpan: cell?.rowSpan ?? 1,
      columnSpan: cell?.columnSpan ?? 1,
    ),
    width: 0,
    height: 0,
    fillsWidth: false,
    fillsHeight: false,
    text: false,
  );
}

/// A frame's child as its auto layout knows it before it's built: what the frame's render object finds of the layer
/// it becomes.
final class _ChildNeeds implements FlowLayerNeeds {
  const _ChildNeeds(this._layout, this._child);

  final AutoLayout _layout;
  final FrameChild _child;

  bool get _row => _layout.horizontal;
  bool get _turned => _child.rotation != 0 || _child.mirrored;

  /// The auto layout of the frame it holds, unless it's turned.
  AutoLayout? get _inner => switch (_child.child) {
    DesignFrame(:final AutoLayout? autoLayout) when !_turned => autoLayout,
    _ => null,
  };

  @override
  bool get fillsAlong => (_row ? _child.horizontalResizing : _child.verticalResizing) == .fillContainer;

  @override
  bool get stretches {
    if ((_row ? _child.verticalResizing : _child.horizontalResizing) != .fillContainer) return false;
    return switch (_inner) {
      // A column in a row, or a row in a column, hugging its own layers along is left at their length.
      final AutoLayout inner when inner.horizontal != _row =>
        (_row ? inner.verticalResizing : inner.horizontalResizing) != .hugContents,
      _ => true,
    };
  }

  @override
  bool get text => _child.child is DesignText && !_turned;

  @override
  bool get needsAcross {
    if (_child.child is DesignText) return _row;
    final AutoLayout? inner = _inner;
    if (inner == null) return false;
    // A layer in it filling across this frame's direction leaves it nothing it needs there.
    return inner.horizontal == _row || !_fillsAlong(inner, (_child.child as DesignFrame).children);
  }

  static bool _fillsAlong(AutoLayout layout, List<Widget> children) => children.whereType<FrameChild>().any(
    (FrameChild child) =>
        !child.ignoreAutoLayout &&
        (layout.horizontal ? child.horizontalResizing : child.verticalResizing) == .fillContainer,
  );
}
