import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'design_frame.dart' show DesignFrame;
import 'frame_parent_data.dart';
import 'grid_layout.dart';
import 'layout_constraints.dart';
import 'layout_sizing.dart';

/// A layer in a frame: at [x] and [y] from the frame's top left, kept there by [constraints]; in an auto layout or a
/// grid, placed and sized by it unless it ignores auto layout.
final class FrameChild extends ParentDataWidget<FrameParentData> {
  /// [child] at [x], [y], kept there by [constraints].
  const FrameChild({
    super.key,
    this.x = 0,
    this.y = 0,
    this.constraints = const LayoutConstraints(),
    this.ignoreAutoLayout = false,
    this.horizontalResizing = .fixed,
    this.verticalResizing = .fixed,
    this.minWidth,
    this.maxWidth,
    this.minHeight,
    this.maxHeight,
    this.rotation = 0,
    this.mirrored = false,
    this.gridPlacement,
    required super.child,
  }) : assert(horizontalResizing != .hugContents, 'FrameChild horizontalResizing must be fixed or fillContainer'),
       assert(verticalResizing != .hugContents, 'FrameChild verticalResizing must be fixed or fillContainer'),
       assert(minWidth == null || minWidth >= 0, 'minWidth must be >= 0'),
       assert(maxWidth == null || maxWidth >= 0, 'maxWidth must be >= 0'),
       assert(minHeight == null || minHeight >= 0, 'minHeight must be >= 0'),
       assert(maxHeight == null || maxHeight >= 0, 'maxHeight must be >= 0'),
       assert(minWidth == null || maxWidth == null || minWidth <= maxWidth, 'minWidth must be <= maxWidth'),
       assert(minHeight == null || maxHeight == null || minHeight <= maxHeight, 'minHeight must be <= maxHeight');

  /// From the frame's left, in logical pixels.
  final double x;

  /// From the frame's top, in logical pixels.
  final double y;

  /// How it keeps its place when the frame is drawn at another size, and in an auto layout or grid when it ignores
  /// it.
  final LayoutConstraints constraints;

  /// Ignore auto layout: an auto layout or grid frame leaves it at [x] and [y], out of its flow.
  final bool ignoreAutoLayout;

  /// In an auto layout or grid frame, its width: its own, or filling the room the frame gives it.
  ///
  /// Its own width follows the child's settings, including a text's resizing or a frame's Hug contents.
  final Resizing horizontalResizing;

  /// In an auto layout or grid frame, its height: its own, or filling the room the frame gives it.
  ///
  /// Its own height follows the child's settings, including a text's resizing or a frame's Hug contents.
  final Resizing verticalResizing;

  /// Min width, Max width, Min height and Max height: the least and most an auto layout or grid makes it, or it makes
  /// itself hugging its own layers; null for no limit.
  final double? minWidth, maxWidth, minHeight, maxHeight;

  /// Degrees it's turned counterclockwise about its top-left corner, which [x] and [y] place.
  final double rotation;

  /// Whether its own y-axis is turned over before it's turned by [rotation], as a flip leaves a layer: its transform
  /// with a negative determinant.
  final bool mirrored;

  /// In a grid, its cell, spans and alignment; null to take the next free cell, as a layer the grid places
  /// automatically does.
  final GridPlacement? gridPlacement;

  @override
  void applyParentData(RenderObject renderObject) {
    final FrameParentData data = renderObject.parentData! as FrameParentData;
    if (data.x == x &&
        data.y == y &&
        data.constraints == constraints &&
        data.ignoreAutoLayout == ignoreAutoLayout &&
        data.horizontalResizing == horizontalResizing &&
        data.verticalResizing == verticalResizing &&
        data.minWidth == minWidth &&
        data.maxWidth == maxWidth &&
        data.minHeight == minHeight &&
        data.maxHeight == maxHeight &&
        data.rotation == rotation &&
        data.mirrored == mirrored &&
        data.gridPlacement == gridPlacement &&
        data.role == .content) {
      return;
    }
    data
      ..x = x
      ..y = y
      ..constraints = constraints
      ..ignoreAutoLayout = ignoreAutoLayout
      ..horizontalResizing = horizontalResizing
      ..verticalResizing = verticalResizing
      ..minWidth = minWidth
      ..maxWidth = maxWidth
      ..minHeight = minHeight
      ..maxHeight = maxHeight
      ..rotation = rotation
      ..mirrored = mirrored
      ..gridPlacement = gridPlacement
      ..role = .content;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => DesignFrame;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Key>('key', key, defaultValue: null))
      ..add(DoubleProperty('x', x))
      ..add(DoubleProperty('y', y))
      ..add(DiagnosticsProperty<LayoutConstraints>('constraints', constraints))
      ..add(FlagProperty('ignoreAutoLayout', value: ignoreAutoLayout, ifTrue: 'ignoring auto layout'))
      ..add(EnumProperty<Resizing>('horizontalResizing', horizontalResizing, defaultValue: Resizing.fixed))
      ..add(EnumProperty<Resizing>('verticalResizing', verticalResizing, defaultValue: Resizing.fixed))
      ..add(DoubleProperty('minWidth', minWidth, defaultValue: null))
      ..add(DoubleProperty('maxWidth', maxWidth, defaultValue: null))
      ..add(DoubleProperty('minHeight', minHeight, defaultValue: null))
      ..add(DoubleProperty('maxHeight', maxHeight, defaultValue: null))
      ..add(DiagnosticsProperty<GridPlacement>('gridPlacement', gridPlacement, defaultValue: null))
      ..add(DoubleProperty('rotation', rotation, defaultValue: 0))
      ..add(FlagProperty('mirrored', value: mirrored, ifTrue: 'mirrored'))
      ..add(DiagnosticsProperty<Widget>('child', child));
  }
}
