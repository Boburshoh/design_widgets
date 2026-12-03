import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'auto_layout.dart';
import 'auto_layout_axes.dart' show SizeLimits;
import 'box_content.dart';
import 'grid_layout.dart';
import 'layout_constraints.dart';
import 'layout_sizing.dart';

/// What a child of a frame is: one of its layers, or its own fills or strokes.
enum FrameChildRole {
  /// One of the frame's layers.
  content,

  /// The frame's fills and the shadows they cast, under its layers.
  background,

  /// The frame's strokes, over its layers.
  outline,
}

/// Where a frame's child is and how it keeps its place.
final class FrameParentData extends ContainerBoxParentData<RenderBox> implements UsesAssignedContentWidth {
  /// Creates the data of a child at the frame's top left, before the frame places it.
  FrameParentData();

  /// From the frame's left, at its own size.
  double x = 0;

  /// From the frame's top, at its own size.
  double y = 0;

  /// How it keeps its place when the frame is drawn at another size.
  LayoutConstraints constraints = const LayoutConstraints();

  FrameChildRole _role = .content;

  /// Whether an auto layout or grid frame leaves it at its place, out of its flow.
  bool ignoreAutoLayout = false;

  /// In an auto layout or grid frame, whether it fills the room it's given across.
  Resizing get horizontalResizing => _horizontalResizing;
  Resizing _horizontalResizing = .fixed;
  set horizontalResizing(Resizing value) {
    assert(value != .hugContents, 'FrameParentData horizontalResizing must be fixed or fillContainer');
    _horizontalResizing = value;
  }

  /// In an auto layout or grid frame, whether it fills the room it's given down.
  Resizing get verticalResizing => _verticalResizing;
  Resizing _verticalResizing = .fixed;
  set verticalResizing(Resizing value) {
    assert(value != .hugContents, 'FrameParentData verticalResizing must be fixed or fillContainer');
    _verticalResizing = value;
  }

  /// The least and most an auto layout makes it; null for no limit.
  double? minWidth, maxWidth, minHeight, maxHeight;

  /// Degrees it's turned counterclockwise about its top-left corner.
  double rotation = 0;

  /// Whether its own y-axis is turned over, before [rotation].
  bool mirrored = false;

  /// In a grid, its cell, spans and alignment; null for the next free cell.
  GridPlacement? gridPlacement;

  /// How it's turned, from the frame's top-left: to its place, then about its corner; null where it isn't turned.
  Matrix4? get turn => switch (_turning) {
    null => null,
    final Matrix4 t => Matrix4.translationValues(offset.dx, offset.dy, 0)..multiply(t),
  };

  /// How it's turned about its own top-left corner, mirrored first; null where it's neither.
  Matrix4? get _turning {
    if (!turned) return null;
    final double radians = rotation * math.pi / 180;
    final double cos = _exact(math.cos(radians)), sin = _exact(math.sin(radians));
    final double side = mirrored ? -1 : 1;
    return Matrix4(cos, -sin, 0, 0, side * sin, side * cos, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1);
  }

  /// Whether it's turned or mirrored.
  bool get turned => rotation != 0 || mirrored;

  /// The box it covers at [size], turned, from its own top-left corner.
  Rect turnedBox(Size size) => switch (_turning) {
    null => Offset.zero & size,
    final Matrix4 t => MatrixUtils.transformRect(t, Offset.zero & size),
  };

  /// Where it paints, from the frame's top-left.
  Rect paintedBy(RenderBox child) => switch (turn) {
    null => child.paintBounds.shift(offset),
    final Matrix4 t => MatrixUtils.transformRect(t, child.paintBounds),
  };

  /// [v], or the whole number it's within a rounding error of: a quarter turn's cosine is 0.
  static double _exact(double v) {
    final double whole = v.roundToDouble();
    return (v - whole).abs() < _roundingError ? whole + 0.0 : v;
  }

  /// A sine or cosine this near a whole number is that number: what its turn gives exactly.
  static const double _roundingError = 1e-12;

  /// [size] along [axis], kept within the least and most it can be.
  double clamped(double size, {required Axis axis}) => limits.clamp(size, axis: axis);

  /// The least and most an auto layout or grid makes it.
  SizeLimits get limits => SizeLimits(
    minWidth: minWidth ?? 0,
    maxWidth: maxWidth ?? double.infinity,
    minHeight: minHeight ?? 0,
    maxHeight: maxHeight ?? double.infinity,
  );
}

/// A layer's sizing in its frame, along and across the frame's direction.
extension FrameChildAxes on FrameParentData {
  /// Whether it's in its auto layout or grid frame's flow.
  bool get inFlow => !ignoreAutoLayout;

  /// In an auto layout frame of [layout], whether it shares out the room left along the direction with the others
  /// that do.
  bool growsIn(AutoLayout layout) => (layout.horizontal ? horizontalResizing : verticalResizing) == .fillContainer;

  /// In an auto layout frame of [layout], whether it fills the room across the direction.
  bool stretchesIn(AutoLayout layout) => (layout.horizontal ? verticalResizing : horizontalResizing) == .fillContainer;

  /// In a grid, whether it fills its area's width.
  bool get fillsWidth => horizontalResizing == .fillContainer;

  /// In a grid, whether it fills its area's height.
  bool get fillsHeight => verticalResizing == .fillContainer;
}

/// The role of a frame child in layout and painting, for the frame's own files: no barrel exports it.
extension FrameChildRoleAccess on FrameParentData {
  /// Which part of the frame this child draws.
  FrameChildRole get role => _role;

  /// Set by the widget that puts the child in the frame, as one of its layers or as its own fills or strokes.
  set role(FrameChildRole value) => _role = value;
}
