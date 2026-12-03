import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'backdrop_handoff.dart' show backdroppedIn, passThroughChanged;
import 'backdrop_paint_scope.dart';
import 'captured_paint.dart';
import 'effect_reach.dart' show boundsSlack;
import 'layer_wrapper.dart';
import 'paint_version.dart';
import 'paints.dart';
import 'pixel_grid.dart';

/// [child] drawn as one layer, faded by [opacity] and mixed with what's below by [blendMode], as a frame or group is
/// drawn: pass through at full opacity leaves the blend modes inside reaching what's below; anything else keeps them
/// inside.
final class LayerComposite extends SingleChildRenderObjectWidget {
  /// Draws [child] faded by [opacity] and mixed by [blendMode].
  const LayerComposite({super.key, required this.opacity, required this.blendMode, super.child});

  /// In percent.
  final double opacity;

  /// How it mixes with what's below.
  final LayerBlendMode blendMode;

  @override
  RenderLayerComposite createRenderObject(BuildContext context) =>
      RenderLayerComposite(opacity: opacity, blendMode: blendMode)
        ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderLayerComposite renderObject) {
    renderObject
      ..opacity = opacity
      ..blendMode = blendMode
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
  }
}

/// Draws its child as one layer, faded and mixed with what's below.
final class RenderLayerComposite extends RenderProxyBox
    with RefreshesCapture, DrawsAtViewPixels, WrapsLayer, KeepsPaintVersion
    implements LayerWrapper {
  /// Draws its child faded by [opacity] and mixed by [blendMode].
  RenderLayerComposite({required this._opacity, required this._blendMode});

  /// In percent.
  double get opacity => _opacity;
  double _opacity;
  set opacity(double value) {
    if (_opacity == value) return;
    final bool wasBoundary = isRepaintBoundary;
    final bool keptTogether = blocksPassThrough;
    _opacity = value;
    if (wasBoundary != isRepaintBoundary) {
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    } else if (isRepaintBoundary) {
      markNeedsCompositedLayerUpdate();
    } else {
      markNeedsPaint();
    }
    if (keptTogether != blocksPassThrough) passThroughChanged(this);
  }

  /// How it mixes with what's below.
  LayerBlendMode get blendMode => _blendMode;
  LayerBlendMode _blendMode;
  set blendMode(LayerBlendMode value) {
    if (_blendMode == value) return;
    final bool wasBoundary = isRepaintBoundary;
    final bool keptTogether = blocksPassThrough;
    _blendMode = value;
    if (wasBoundary != isRepaintBoundary) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    if (keptTogether != blocksPassThrough) passThroughChanged(this);
  }

  /// Its box as it's laid out, and where its child paints past it.
  @override
  Rect get paintBounds => (Offset.zero & size).expandToInclude(child?.paintBounds ?? Rect.zero);

  /// Whether it draws its child as a layer of its own: unless it passes through at full opacity, a frame or group
  /// keeps the blend modes inside it.
  bool get drawsAsOwnLayer => drawsAsLayer(_blendMode, _opacity / 100, keepsBlends: _blendMode != .passThrough);

  @override
  bool get blocksPassThrough => drawsAsOwnLayer;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('opacity', _opacity, unit: '%'));
    properties.add(EnumProperty<LayerBlendMode>('blendMode', _blendMode));
  }

  /// Whether it only fades its child, which an opacity layer does.
  bool get _fades => _opacity > 0 && _opacity < 100 && _blendMode.canvasBlendMode == .srcOver;

  @override
  bool get alwaysNeedsCompositing => _fades;

  // A fade keeps its child's painting while only the opacity changes. A child that draws what's below it is
  // painted again whenever what holds this one is, so there's no painting to keep. Without a child yet, as when
  // it's made, it is none: the framework takes what it was then for what it was last painted as.
  @override
  bool get isRepaintBoundary => switch (child) {
    final RenderBox child => _fades && backdroppedIn(child) == null,
    null => false,
  };

  bool _wasBoundary = false;

  @override
  void markNeedsPaint() {
    // The child begins or ceases to draw what's below it without this one being set anything.
    final bool boundary = isRepaintBoundary;
    if (_wasBoundary != boundary) {
      _wasBoundary = boundary;
      markNeedsCompositingBitsUpdate();
    }
    super.markNeedsPaint();
  }

  int get _alpha => ui.Color.getAlphaFromOpacity(_opacity / 100);
  final LayerHandle<OpacityLayer> _fadeLayer = LayerHandle<OpacityLayer>();

  @override
  OffsetLayer updateCompositedLayer({required OffsetLayer? oldLayer}) {
    _fadeLayer.layer?.alpha = _alpha;
    return super.updateCompositedLayer(oldLayer: oldLayer);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final RenderBox? child = this.child;
    final bool keep = omittedBackdropEffectsIn(context) == .none;
    final bool capture =
        child != null && child.needsCompositing && _opacity > 0 && _blendMode != .normal && _blendMode != .passThrough;
    refreshCapture(context, capture);
    if (child != null && _fades) {
      final OpacityLayer fade = context.pushOpacity(
        offset,
        _alpha,
        (PaintingContext c, Offset o) => c.paintChild(child, o),
        oldLayer: keep ? _fadeLayer.layer : null,
      );
      if (keep) _fadeLayer.layer = fade;
      return;
    }
    if (keep) _fadeLayer.layer = null;
    if (child == null || _opacity <= 0) return;
    if (!drawsAsOwnLayer) return context.paintChild(child, offset);
    final Rect bounds = paintBounds.inflate(boundsSlack);
    if (capture) {
      return paintCaptured(
        context,
        child,
        offset,
        bounds.shift(offset),
        pixel: screenPixelOf(this),
        paint: (ui.Canvas canvas, CapturedPaint draw) {
          canvas.saveLayer(bounds.shift(offset), layerPaint(_blendMode, _opacity / 100));
          draw(canvas, offset);
          canvas.restore();
        },
      );
    }
    if (child.needsCompositing) {
      context.pushClipRect(
        true,
        offset,
        bounds,
        (PaintingContext c, Offset o) => c.paintChild(child, o),
        clipBehavior: Clip.antiAliasWithSaveLayer,
      );
      return;
    }
    context.canvas.saveLayer(bounds.shift(offset), layerPaint(_blendMode, _opacity / 100));
    context.paintChild(child, offset);
    context.canvas.restore();
  }

  @override
  void dispose() {
    _fadeLayer.layer = null;
    super.dispose();
  }
}
