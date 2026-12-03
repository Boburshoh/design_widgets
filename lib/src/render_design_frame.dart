import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'auto_layout.dart';
import 'auto_layout_axes.dart' show AutoLayoutPlace, layOutAutoLayout;
import 'awaited_resource.dart';
import 'backdrop_handoff.dart' show BackdropsOwnChildren, HandsBackdropToLayers, LayerBackdrops;
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'corner_radius.dart';
import 'effect_plan.dart' show effectReports;
import 'fill.dart';
import 'frame_backdrop.dart' show FrameBackdropFill;
import 'frame_measuring.dart';
import 'frame_mixing.dart';
import 'frame_parent_data.dart';
import 'grid_layout.dart';
import 'layer_wrapper.dart';
import 'layout_constraints.dart';
import 'offscreen_picture.dart';
import 'paint_version.dart';
import 'paints.dart' show FillRendering;
import 'pixel_grid.dart' show DrawsAtViewPixels;
import 'rectangle_geometry.dart';
import 'render_design_shape.dart';
import 'render_work_counts.dart';
import 'sided_outline.dart' show SidedOutline, innerOffsets, outerOffsets;
import 'stroke.dart';
import 'stroke_rendering.dart';
import 'texture_drawing.dart' show TextureOriginFrame;

/// Lays a frame's layers out at their places, kept by their constraints when the frame is drawn at another size,
/// and draws its fills under them and its strokes over them, the layers cut to its box when it clips.
final class RenderDesignFrame extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FrameParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FrameParentData>,
        AwaitsDesignResources,
        DrawsAtViewPixels,
        KeepsPaintVersion
    implements
        BackdropsOwnChildren,
        FrameBackdropFill,
        FrameMeasurementSource,
        KeepsLayerPictures,
        PaintsOutsideRetainedLayer,
        HandsBackdropToLayers,
        TextureOriginFrame {
  /// A frame with the given design dimensions. A hugging side may use its laid-out size as its baseline.
  RenderDesignFrame({
    this._designWidth,
    this._designHeight,
    this._autoLayout,
    this._gridLayout,
    this._strokeInside = 0,
    required this._clipContent,
    required this._cornerRadius,
    required this._cornerSmoothing,
    this._scalesLayers = false,
  }) : assert(_designWidth == null || _designWidth >= 0, 'designWidth must be >= 0'),
       assert(_designHeight == null || _designHeight >= 0, 'designHeight must be >= 0');

  /// Whether its layers scale with it when it's drawn at another size, whatever their constraints, as a group's do.
  @override
  bool get scalesLayers => _scalesLayers;
  bool _scalesLayers;
  set scalesLayers(bool value) {
    if (_scalesLayers == value) return;
    _scalesLayers = value;
    markNeedsLayout();
  }

  /// The width at which its layers' positions were measured. Null uses the hugged width.
  @override
  double? get designWidth => _designWidth;
  double? _designWidth;
  set designWidth(double? value) {
    assert(value == null || value >= 0, 'designWidth must be >= 0');
    if (_designWidth == value) return;
    _designWidth = value;
    markNeedsLayout();
  }

  /// The height at which its layers' positions were measured. Null uses the hugged height.
  @override
  double? get designHeight => _designHeight;
  double? _designHeight;
  set designHeight(double? value) {
    assert(value == null || value >= 0, 'designHeight must be >= 0');
    if (_designHeight == value) return;
    _designHeight = value;
    markNeedsLayout();
  }

  late final FrameMeasuring _measuring = FrameMeasuring(this);

  /// How it lines up its layers and sizes itself; null to leave each at its place.
  @override
  AutoLayout? get autoLayout => _autoLayout;
  AutoLayout? _autoLayout;
  set autoLayout(AutoLayout? value) {
    if (_autoLayout == value) return;
    _autoLayout = value;
    markNeedsLayout();
  }

  /// How it sets its layers in rows and columns; null for none.
  GridLayout? get gridLayout => _gridLayout;
  GridLayout? _gridLayout;
  set gridLayout(GridLayout? value) {
    if (_gridLayout == value) return;
    _gridLayout = value;
    markNeedsLayout();
  }

  /// How far its own stroke reaches inside it, which an auto layout that includes strokes keeps clear.
  @override
  double get strokeInside => _strokeInside;
  double _strokeInside;
  set strokeInside(double value) {
    if (_strokeInside == value) return;
    _strokeInside = value;
    markNeedsLayout();
  }

  /// Whether its layers are cut to its box.
  bool get clipContent => _clipContent;
  bool _clipContent;
  set clipContent(bool value) {
    if (_clipContent == value) return;
    _clipContent = value;
    markNeedsPaint();
  }

  /// Its corners, which the cut follows.
  CornerRadius get cornerRadius => _cornerRadius;
  CornerRadius _cornerRadius;
  set cornerRadius(CornerRadius value) {
    if (_cornerRadius == value) return;
    _cornerRadius = value;
    markNeedsPaint();
  }

  /// Its corners' smoothing, which the cut follows.
  int get cornerSmoothing => _cornerSmoothing;
  int _cornerSmoothing;
  set cornerSmoothing(int value) {
    if (_cornerSmoothing == value) return;
    _cornerSmoothing = value;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FrameParentData) child.parentData = FrameParentData();
  }

  /// Its width as it sizes itself with no more than [height] down: its own, or what it hugs; the least it can be and
  /// the most alike.
  @override
  double computeMinIntrinsicWidth(double height) => getDryLayout(BoxConstraints(maxHeight: height)).width;

  /// The same as [computeMinIntrinsicWidth].
  @override
  double computeMaxIntrinsicWidth(double height) => getDryLayout(BoxConstraints(maxHeight: height)).width;

  /// Its height as it sizes itself with no more than [width] across: its own, or what it hugs; the least it can be
  /// and the most alike.
  @override
  double computeMinIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  /// The same as [computeMinIntrinsicHeight].
  @override
  double computeMaxIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  /// Measures the frame with [axis] hugging its children wherever [constraints] let that axis vary.
  @override
  Size sizeHuggingAcross(Axis axis, BoxConstraints constraints) =>
      _keptHugging[(axis, constraints)] ??= _sizeHugging(axis, constraints);

  Size _sizeHugging(Axis axis, BoxConstraints constraints) {
    final AutoLayout? layout = _autoLayout;
    if (layout == null) return getDryLayout(constraints);
    final (:double width, :double height, placed: _) = _measuring
        .autoLaidOut(layout, constraints, dry: true, hugAxis: axis)
        .laid;
    return constraints.constrain(Size(width, height));
  }

  @override
  double? firstBaselineAt(
    BoxConstraints constraints, {
    TextBaseline baseline = .alphabetic,
    bool onWholePixels = true,
  }) {
    final (BoxConstraints, TextBaseline, bool) asked = (constraints, baseline, onWholePixels);
    if (_keptBaselines.containsKey(asked)) return _keptBaselines[asked];
    return _keptBaselines[asked] = _measuring.firstBaseline(
      constraints,
      baseline: baseline,
      onWholePixels: onWholePixels,
    );
  }

  /// Its sizes hugging across and its first baselines, each by what was asked, kept until it's to be laid out anew:
  /// the frame that holds it asks the same in every pass of its own layout.
  final Map<(Axis, BoxConstraints), Size> _keptHugging = <(Axis, BoxConstraints), Size>{};
  final Map<(BoxConstraints, TextBaseline, bool), double?> _keptBaselines =
      <(BoxConstraints, TextBaseline, bool), double?>{};

  /// The size [performLayout] gives it, its layers measured without being laid out.
  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (_autoLayout case final AutoLayout layout) {
      final (:double width, :double height, placed: _) = _measuring.autoLaidOut(layout, constraints, dry: true).laid;
      return constraints.constrain(Size(width, height));
    }
    if (_gridLayout case final GridLayout grid) {
      final (:laid, flow: _, own: _) = _measuring.gridLaidOut(grid, constraints, dry: true);
      return constraints.constrain(Size(laid.width, laid.height));
    }
    return constraints.constrain(_measuring.initialSize);
  }

  /// Its first baseline from its top, by which a row lines it up with texts: its auto layout's first layer's, a
  /// text's where its letters are drawn; null without an auto layout.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      firstBaselineAt(BoxConstraints.tight(size), baseline: baseline, onWholePixels: false);

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      firstBaselineAt(constraints, baseline: baseline, onWholePixels: false);

  @override
  void performLayout() {
    assert(countRenderWork((RenderWorkCounts counts) => counts.frameLayouts++));
    _layouts++;
    assert(_autoLayout == null || _gridLayout == null, 'a frame has an auto layout or a grid, not both');
    // Without the assertion it lays out by its auto layout, and says so once.
    if (_autoLayout != null && _gridLayout != null) {
      effectReports.reportOnce('RenderDesignFrame has an auto layout and a grid: it lays out by the auto layout.');
    }
    _layingOut = true;
    try {
      if (_autoLayout case final AutoLayout layout) {
        _layOutAuto(layout);
      } else if (_gridLayout case final GridLayout grid) {
        _layOutGrid(grid);
      } else {
        size = constraints.constrain(_measuring.initialSize);
        _layOutRest();
      }
    } finally {
      _layingOut = false;
    }
    // Its layers are at their new sizes: what it draws of them is worked out again when next asked, here and in the
    // frame above, which may have asked while these were being laid out.
    _forgetSteps(tellAbove: true);
    _askWrappersAbove();
  }

  /// Single-child wrappers and the frames above them composite by what it reads of what's below it (a fade
  /// keeps its painting only while this takes no backdrop, and the frame that hands one over draws away from the
  /// screen): each is asked again now, though it may be marked for painting already, so that none finds out while
  /// the framework is working the compositing out.
  void _askWrappersAbove() {
    for (RenderObject? above = parent; above != null; above = above.parent) {
      if (above is RenderDesignFrame) {
        above.markNeedsPaint();
        return above._askWrappersAbove();
      }
      if (above is LayerWrapper) {
        above.markNeedsPaint();
      } else if (onlyChildOf(above) == null) {
        return;
      }
    }
  }

  /// Whether it's laying its layers out: some are still at their old sizes, so it doesn't work out what it draws.
  bool _layingOut = false;

  @override
  void markNeedsLayout() {
    // A layer added, removed or moved comes with a layout.
    _forgetSteps();
    _keptHugging.clear();
    _keptBaselines.clear();
    super.markNeedsLayout();
  }

  /// Drops the steps kept, here and in each frame above that draws this one: among its own steps when this one
  /// passes through, or as one step whose backdrop this one hands on to its layers. A frame with none kept has told
  /// the one above already, unless it's to [tellAbove] all the same.
  void _forgetSteps({bool tellAbove = false}) {
    final bool kept = _mixing.forgetSteps();
    if (kept) _forgetStepLayers();
    if (kept || tellAbove) _frameAbove?._forgetSteps();
  }

  @override
  void mixingChanged() {
    _forgetSteps();
    markNeedsPaint();
    _askWrappersAbove();
  }

  /// Its fills and strokes at its size, and the layers out of a flow at their places.
  void _layOutRest() {
    for (RenderBox? child = firstChild; child != null; child = (child.parentData! as FrameParentData).nextSibling) {
      final FrameParentData data = child.parentData! as FrameParentData;
      if (data.role != .content) {
        child.layout(BoxConstraints.tight(size));
        data.offset = Offset.zero;
      } else if (!data.inFlow || (_autoLayout == null && _gridLayout == null)) {
        _placeAt(child, data);
      }
    }
  }

  /// Lays out the layers by its auto layout, as [layOutAutoLayout] places them, each laid out once at the size it
  /// gives; the layers that ignore auto layout keep their places, as in a frame without auto layout.
  void _layOutAuto(AutoLayout layout) {
    final (:List<RenderBox> layers, :List<Size?> own, :Map<int, Size> wrapped, :laid) = _measuring.autoLaidOut(
      layout,
      constraints,
      dry: false,
    );
    for (final (int i, RenderBox c) in layers.indexed) {
      final AutoLayoutPlace? place = laid.placed[i];
      if (place == null) continue;
      final FrameParentData data = c.parentData! as FrameParentData;
      // As it was last measured: a text at its last width, any other layer at its own size.
      final Size current = wrapped[i] ?? own[i]!;
      final BoxConstraints kept = wrapped.containsKey(i)
          ? BoxConstraints.tightFor(width: current.width)
          : FrameMeasuring.constraintsAtOwnSize(c, data);
      final Size given = place.size;
      final bool resized = given.width != current.width || given.height != current.height;
      c.layout(
        resized ? FrameMeasuring.resized(c, data, given.width, given.height, current) : kept,
        parentUsesSize: true,
      );
      // A turned layer's box, the size it's laid out at, in the middle of its room.
      data.offset = data.turned ? place.room.center - data.turnedBox(c.size).center : place.offset;
    }
    size = constraints.constrain(Size(laid.width, laid.height));
    _layOutRest();
  }

  /// Sets the layers in [grid]'s rows and columns, as [layOutGrid] says, each lined up in its area as it says and made
  /// as wide or tall as it where it fills it, laid out once at that size; the frame hugging them where it isn't fixed.
  /// Layers that ignore auto layout, and one that fits in no cell, keep their places.
  void _layOutGrid(GridLayout grid) {
    final (:laid, :List<RenderBox> flow, :List<Size> own) = _measuring.gridLaidOut(grid, constraints, dry: false);
    size = constraints.constrain(Size(laid.width, laid.height));
    double lined(ConstraintPin align, double start, double room, double length) => switch (align) {
      .center => start + (room - length) / 2,
      .end => start + room - length,
      _ => start,
    };
    for (final (int i, RenderBox c) in flow.indexed) {
      final FrameParentData data = c.parentData! as FrameParentData;
      final (GridPlace, Rect)? placed = laid.placed[i];
      if (placed == null) {
        c.layout(FrameMeasuring.constraintsAtOwnSize(c, data), parentUsesSize: true);
        data.offset = Offset(data.x, data.y);
        continue;
      }
      final Rect area = placed.$2;
      final double width = data.fillsWidth ? data.clamped(area.width, axis: .horizontal) : own[i].width;
      final double height = data.fillsHeight ? data.clamped(area.height, axis: .vertical) : own[i].height;
      c.layout(
        width != own[i].width || height != own[i].height
            ? BoxConstraints.tight(Size(width, height))
            : FrameMeasuring.constraintsAtOwnSize(c, data),
        parentUsesSize: true,
      );
      data.offset = Offset(
        lined(data.gridPlacement?.horizontalAlign.pin ?? .start, area.left, area.width, c.size.width),
        lined(data.gridPlacement?.verticalAlign.pin ?? .start, area.top, area.height, c.size.height),
      );
    }
    _layOutRest();
  }

  /// [child] at its `x` and `y`, kept there by its constraints as the frame is drawn at another size; laid out once,
  /// at its own size or the one its constraints give it.
  void _placeAt(RenderBox child, FrameParentData data) {
    final BoxConstraints ownSize = FrameMeasuring.constraintsAtOwnSize(child, data);
    final Size own = FrameMeasuring.measure(child, ownSize, dry: false).size;
    final (double left, double width) = _place(
      data.x,
      own.width,
      _designWidth ?? size.width,
      size.width,
      _scalesLayers ? .scale : data.constraints.horizontal.pin,
    );
    final (double top, double height) = _place(
      data.y,
      own.height,
      _designHeight ?? size.height,
      size.height,
      _scalesLayers ? .scale : data.constraints.vertical.pin,
    );
    if (width != own.width || height != own.height) {
      child.layout(BoxConstraints.tight(Size(math.max(0, width), math.max(0, height))));
    } else {
      child.layout(ownSize, parentUsesSize: true);
    }
    data.offset = Offset(left, top);
  }

  /// Where a child at [at], [length] long, goes on a side of a frame [design] long at its own size and [actual] long
  /// now, as [pin] keeps it; and how long it is then.
  /// The frame's growth counts in whole pixels, halves up; scaled places stay exact.
  static (double, double) _place(double at, double length, double design, double actual, ConstraintPin pin) {
    final double grown = actual - design;
    double whole(double v) => (v + 0.5).floorToDouble();
    return switch (pin) {
      .start => (at, length),
      .center => (at + whole(grown / 2), length),
      .end => (at + whole(grown), length),
      .both => (at, length + whole(grown)),
      .scale when design > 0 => (at * actual / design, length * actual / design),
      .scale => (at, length),
    };
  }

  /// Its box, and where its children paint past it: its fills' shadows, its strokes, and its layers unless it clips.
  @override
  Rect get paintBounds {
    Rect bounds = Offset.zero & size;
    for (RenderBox? c = firstChild; c != null; c = (c.parentData! as FrameParentData).nextSibling) {
      final FrameParentData data = c.parentData! as FrameParentData;
      if (data.role != .content || !_clipContent) bounds = bounds.expandToInclude(data.paintedBy(c));
    }
    return bounds;
  }

  @override
  void paint(PaintingContext context, Offset offset) => paintAwaiting(context, offset, _paint);

  @override
  bool get alwaysNeedsCompositing {
    // While it lays its layers out it answers as it last did; its layout ends by asking again.
    if (_layingOut) return _readsBelow;
    return _readsBelow = hasSize && _mixing.steps().any((FramePaintStep step) => step.needsBelow);
  }

  bool _readsBelow = false;

  // Neither a frame whose steps the one above paints, nor one the frame above hands what's below it, has a
  // painting of its own to keep: it's painted again whenever that frame is.
  @override
  bool get isRepaintBoundary => alwaysNeedsCompositing && _passThroughParent == null && !_takesBackdropFromAbove;

  bool get _takesBackdropFromAbove => drawsBackdrop && _frameAbove != null;

  /// Whether one of its layers draws what's below it. Kept together by a fade, a blend or an effect on all it draws,
  /// it is one layer of the frame above, which hands it what's below it there; it hands that on, under what it has
  /// drawn itself, to each such layer.
  @override
  bool get drawsBackdrop {
    if (_layingOut) return _takesBackdrop;
    return _takesBackdrop = hasSize && _mixing.takesBackdrop();
  }

  bool _takesBackdrop = false;

  @override
  @internal
  BackdropEffects get backdropEffects => hasSize && !_layingOut ? _mixing.backdropEffects : .none;

  @override
  @internal
  bool drawsBackdropIn(BackdropEffects omitted) =>
      hasSize && !_layingOut && _mixing.takesBackdrop(omittedEffects: omitted);

  @override
  bool get drawsGlass => backdropEffects.keeping(.glass) != .none;

  @override
  double get backdropReach => _mixing.backdropReach;

  @override
  set backdrop(BackdropPainter? painter) => _handedBackdrops = painter == null ? null : LayerBackdrops(painter);

  LayerBackdrops? _handedBackdrops;

  @override
  @internal
  set layerBackdrops(LayerBackdrops? drawings) => _handedBackdrops = drawings;

  /// The frame that draws this one as one of its layers, through single-child wrappers.
  RenderDesignFrame? get _frameAbove {
    RenderObject box = this;
    for (RenderObject? above = parent; above != null; box = above, above = above.parent) {
      if (above is RenderDesignFrame) {
        return (box.parentData! as FrameParentData).role == .content ? above : null;
      }
      if (above is! LayerWrapper && onlyChildOf(above) == null) return null;
    }
    return null;
  }

  // A frame whose steps are painted by its parent has no separate painting to keep.
  RenderDesignFrame? get _passThroughParent {
    RenderObject box = this;
    for (final RenderObject parent in walkLayerWrappers(this, upward: true).skip(1)) {
      if (parent is RenderDesignFrame) {
        return (box.parentData! as FrameParentData).role == .content ? parent : null;
      }
      box = parent;
    }
    return null;
  }

  bool _wasEffectBoundary = false;
  bool _wasReadingBelow = false;
  final OffscreenRefresh _backdropRefresh = OffscreenRefresh();

  late final FrameMixing _mixing = FrameMixing(
    owner: this,
    drawn: _drawn,
    mixingFor: _mixingFor,
    clipsContent: () => _clipContent,
    hasRoundedCorners: () => !_cornerRadius.isZero,
    clipPath: () => _clipShape.closedOutline!,
    paintPlaced: _paintPlaced,
    refresh: _backdropRefresh,
    placing: () => (_layouts, size, _clipContent, _cornerRadius, _cornerSmoothing),
  );

  /// How many times it has laid its layers out: what a layer painted is kept only while they lie where they did.
  int _layouts = 0;

  // A layer under one that reads what's below it paints again on its own: the picture read is made anew.
  @internal
  @override
  bool layerPaintsAlone() {
    if (!_readsBelow) return false;
    markNeedsPaint();
    return true;
  }

  static FrameMixing? _mixingFor(RenderBox box) => box is RenderDesignFrame ? box._mixing : null;

  void _updateEffectBoundary(bool boundary) {
    if (_wasEffectBoundary == boundary) return;
    _wasEffectBoundary = boundary;
    markNeedsCompositingBitsUpdate();
  }

  @override
  void markNeedsPaint() {
    // A layer of an app's own doesn't say when it mixes otherwise: it's asked again before each paint.
    if (_mixing.mixesUntoldLayers) _forgetSteps();
    final bool readsBelow = alwaysNeedsCompositing;
    final RenderDesignFrame? through = readsBelow || _wasReadingBelow ? _passThroughParent : null;
    _wasReadingBelow = readsBelow;
    _updateEffectBoundary(readsBelow && through == null && !_takesBackdropFromAbove);
    super.markNeedsPaint();
    if (through == null) return;
    // A parent may have painted only our individual steps, leaving this and the wrappers on the way marked dirty:
    // the framework stops at them, so they are numbered and the parent marked from here.
    for (RenderObject? above = parent; above != null && !identical(above, through); above = above.parent) {
      if (above case final KeepsPaintVersion wrapper) wrapper.paintsOtherwise();
    }
    through.markNeedsPaint();
  }

  void _paint(PaintingContext context, Offset offset) {
    // A drawing that omits effects leaves alone the layers the frame keeps for the screen.
    final BackdropEffects omitted = omittedBackdropEffectsIn(context);
    final bool kept = omitted == .none;
    final List<FramePaintStep> steps = _mixing.steps(omittedEffects: omitted);
    if (!(preparingBackdropBoundaries && _takesBackdropFromAbove) && steps.any((FramePaintStep s) => s.needsBelow)) {
      if (kept) _clip.layer = null;
      return _mixing.paintSteps(context, offset, steps, under: _handedBackdrops);
    }
    if (kept) _backdropRefresh.cancel();
    _paintRole(context, offset, .background);
    ContainerLayer? clip;
    if (_clipContent) {
      final Rect box = Offset.zero & size;
      final ContainerLayer? oldClip = kept ? _clip.layer : null;
      if (_cornerRadius.isZero) {
        clip = context.pushClipRect(
          needsCompositing,
          offset,
          box,
          (PaintingContext c, Offset o) => _paintRole(c, o, .content),
          oldLayer: oldClip is ClipRectLayer ? oldClip : null,
        );
      } else {
        clip = context.pushClipPath(
          needsCompositing,
          offset,
          box,
          _clipShape.closedOutline!,
          (PaintingContext c, Offset o) => _paintRole(c, o, .content),
          oldLayer: oldClip is ClipPathLayer ? oldClip : null,
        );
      }
    } else {
      _paintRole(context, offset, .content);
    }
    if (kept) _clip.layer = clip;
    _paintRole(context, offset, .outline);
  }

  final LayerHandle<ContainerLayer> _clip = LayerHandle<ContainerLayer>();

  final KeptRectangleGeometry _clipGeometry = KeptRectangleGeometry();

  @override
  void reassemble() {
    _clipGeometry.forget();
    // The code that painted them may be another now.
    _forgetSteps();
    _mixing.dispose();
    super.reassemble();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('designWidth', _designWidth, defaultValue: null));
    properties.add(DoubleProperty('designHeight', _designHeight, defaultValue: null));
    properties.add(DiagnosticsProperty<AutoLayout>('autoLayout', _autoLayout, defaultValue: null));
    properties.add(DiagnosticsProperty<GridLayout>('gridLayout', _gridLayout, defaultValue: null));
    properties.add(DoubleProperty('strokeInside', _strokeInside, defaultValue: 0));
    properties.add(FlagProperty('clipContent', value: _clipContent, ifFalse: 'not clipping'));
    properties.add(DiagnosticsProperty<CornerRadius>('cornerRadius', _cornerRadius));
    properties.add(IntProperty('cornerSmoothing', _cornerSmoothing, defaultValue: 0));
    properties.add(FlagProperty('scalesLayers', value: _scalesLayers, ifTrue: 'scaling its layers'));
  }

  /// Its box with its corners, which its layers are clipped to.
  RectangleGeometry get _clipShape =>
      _clipGeometry.forBox(Offset.zero & size, (radius: _cornerRadius, smoothing: _cornerSmoothing));

  /// Its children of [role] in the order they're drawn: its layers last first when the first is on top.
  List<RenderBox> _drawn(FrameChildRole role) {
    final List<RenderBox> drawn = <RenderBox>[
      for (RenderBox? c = firstChild; c != null; c = (c.parentData! as FrameParentData).nextSibling)
        if ((c.parentData! as FrameParentData).role == role) c,
    ];
    return role == .content && (_autoLayout?.firstOnTop ?? false) ? drawn.reversed.toList() : drawn;
  }

  @override
  RenderBox? get backdropFill => _drawn(.background).firstOrNull;

  /// Its children of [role] as they're drawn.
  void _paintRole(PaintingContext context, Offset offset, FrameChildRole role) {
    for (final RenderBox child in _drawn(role)) {
      _paintChild(context, offset, child);
    }
  }

  /// [child] at its place, turned as its [FrameParentData.rotation] says.
  void _paintChild(PaintingContext context, Offset offset, RenderBox child) {
    _paintPlaced(
      context,
      offset,
      child,
      (PaintingContext c, Offset o) => c.paintChild(child, o),
      compositing: needsCompositing,
    );
  }

  /// The transform layer of each turned child, kept from one paint to the next.
  final Map<RenderBox, LayerHandle<TransformLayer>> _turnLayers = <RenderBox, LayerHandle<TransformLayer>>{};

  /// A turned child that passes through is drawn once for each step in it, each in a transform layer of its own: kept
  /// by the step's layer, until the steps are made again.
  final Map<RenderBox, Map<RenderBox, LayerHandle<TransformLayer>>> _turnLayersBySteps =
      <RenderBox, Map<RenderBox, LayerHandle<TransformLayer>>>{};

  void _forgetStepLayers([RenderBox? child]) {
    final Iterable<Map<RenderBox, LayerHandle<TransformLayer>>> dropped = child == null
        ? _turnLayersBySteps.values
        : <Map<RenderBox, LayerHandle<TransformLayer>>>[?_turnLayersBySteps[child]];
    for (final Map<RenderBox, LayerHandle<TransformLayer>> layers in dropped) {
      for (final LayerHandle<TransformLayer> turn in layers.values) {
        turn.layer = null;
      }
    }
    if (child == null) {
      _turnLayersBySteps.clear();
    } else {
      _turnLayersBySteps.remove(child);
    }
  }

  /// [child] painted by [paint] at its place and turn. [step] is the layer drawn when [child] passes through and is
  /// drawn step by step; null when [child] is drawn whole.
  void _paintPlaced(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    PaintingContextCallback paint, {
    required bool compositing,
    RenderBox? step,
  }) {
    final FrameParentData data = child.parentData! as FrameParentData;
    final Matrix4? turn = data.turn;
    final bool kept = omittedBackdropEffectsIn(context) == .none;
    if (kept) {
      // Drawn whole it has one layer, drawn by its steps one for each: never both.
      if (step == null) {
        _forgetStepLayers(child);
      } else {
        _turnLayers.remove(child)?.layer = null;
      }
      if (turn == null) (step == null ? _turnLayers : _turnLayersBySteps[child])?.remove(step ?? child)?.layer = null;
    }
    if (turn == null) {
      return paint(context, data.offset + offset);
    }
    final Map<RenderBox, LayerHandle<TransformLayer>>? layers = !kept
        ? null
        : step == null
        ? _turnLayers
        : _turnLayersBySteps[child] ??= <RenderBox, LayerHandle<TransformLayer>>{};
    final TransformLayer? old = layers?[step ?? child]?.layer;
    final TransformLayer? layer = context.pushTransform(compositing, offset, turn, paint, oldLayer: old);
    assert(layer == null || identical(layer, old) || countRenderWork((RenderWorkCounts c) => c.turnLayers++));
    if (layers == null) return;
    if (layer == null) {
      layers.remove(step ?? child)?.layer = null;
    } else {
      (layers[step ?? child] ??= LayerHandle<TransformLayer>()).layer = layer;
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final FrameParentData data = child.parentData! as FrameParentData;
    final Matrix4? turn = data.turn;
    if (turn == null) return super.applyPaintTransform(child, transform);
    transform.multiply(turn);
  }

  /// Unclipped, a layer takes a tap where it's drawn, past the frame's box too.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_clipContent || size.contains(position)) return super.hitTest(result, position: position);
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  /// The frame's layers, starting with the one drawn on top; none where its clipping cuts them off.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_clipContent && !_cornerRadius.isZero && !_clipShape.contains(position)) return false;
    for (final RenderBox child in _drawn(.content).reversed) {
      final FrameParentData data = child.parentData! as FrameParentData;
      bool hitChild(BoxHitTestResult result, Offset transformed) => child.hitTest(result, position: transformed);
      final bool hit = switch (data.turn) {
        null => result.addWithPaintOffset(offset: data.offset, position: position, hitTest: hitChild),
        final Matrix4 turn => result.addWithPaintTransform(transform: turn, position: position, hitTest: hitChild),
      };
      if (hit) return true;
    }
    return false;
  }

  @override
  bool hitTestSelf(Offset position) {
    for (final RenderBox child in _drawn(.background)) {
      if (child is RenderDesignShape<Appearance> && child.hasShowingFill && _clipShape.contains(position)) {
        return true;
      }
    }
    for (final RenderBox child in _drawn(.outline)) {
      if (child is! RenderDesignShape<Appearance>) continue;
      final Stroke? stroke = child.stroke;
      if (stroke != null &&
          stroke.weights.any((double weight) => weight > 0) &&
          stroke.fill.any((Fill layer) => layer.shows) &&
          _hitsStroke(stroke, position)) {
        return true;
      }
    }
    return false;
  }

  bool _hitsStroke(Stroke stroke, Offset position) {
    final StrokeSides? sides = stroke.sides;
    if (sides != null && !sides.even) {
      final BasicStrokeSettings settings = stroke.drawnSettings;
      final SidedOutline outline = _clipShape.sidedOutline;
      return !outline.outlineBySides(innerOffsets(stroke), .miter).contains(position) &&
          outline
              .outlineBySides(outerOffsets(stroke), settings.join, bevel: settings.miterLimit < math.sqrt2)
              .contains(position);
    }
    final double weight = sides?.top ?? stroke.weight;
    final double outer = stroke.position.outset(weight);
    return !_clipShape.outlineAt(outer - weight).contains(position) && _clipShape.outlineAt(outer).contains(position);
  }

  @override
  void dropChild(RenderObject child) {
    _turnLayers.remove(child)?.layer = null;
    if (child is RenderBox) _forgetStepLayers(child);
    super.dropChild(child);
  }

  @override
  void detach() {
    _backdropRefresh.cancel();
    super.detach();
  }

  @override
  void dispose() {
    _mixing.dispose();
    _clip.layer = null;
    for (final LayerHandle<TransformLayer> turn in _turnLayers.values) {
      turn.layer = null;
    }
    _turnLayers.clear();
    _forgetStepLayers();
    super.dispose();
  }
}
