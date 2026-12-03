import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'awaited_resource.dart';
import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'blur_quality.dart';
import 'captured_paint.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'effect_plan.dart';
import 'effect_reach.dart' show boundsSlack;
import 'layer_wrapper.dart';
import 'paint_version.dart';
import 'paints.dart';
import 'pixel_grid.dart';
import 'rectangle_geometry.dart';
import 'shadow_painting.dart';
import 'texture_drawing.dart';

/// Shadows of whatever [child] paints, taken from it all together: drop shadows behind, inner shadows over it, cast
/// from all its layers as one; then all of it blurred by the layer blurs.
final class ContentEffects extends SingleChildRenderObjectWidget {
  /// Casts [effects]' shadows (unless not [castsShadows]) and layer blurs from [child].
  const ContentEffects({super.key, required this.effects, this.castsShadows = true, this.knockOut, super.child});

  /// A frame's or group's effects; its shadows are cast without a spread, as the content has no outline to grow.
  final EffectPlan effects;

  /// Whether it casts the shadows: a filled frame's fill casts them instead.
  final bool castsShadows;

  /// The corners of the frame's box, as it's laid out, within which drop shadows are hidden.
  ///
  /// When this is null, drop shadows are hidden wherever [child] paints.
  final FrameCorners? knockOut;

  @override
  RenderContentEffects createRenderObject(BuildContext context) => RenderContentEffects(
    effects: effects,
    castsShadows: castsShadows,
    knockOut: knockOut,
    blurDrawing: DesignBlurQuality.blursOf(context),
  )..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderContentEffects renderObject) {
    renderObject
      ..effects = effects
      ..castsShadows = castsShadows
      ..knockOut = knockOut
      ..blurDrawing = DesignBlurQuality.blursOf(context)
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
  }
}

/// Paints its child with shadows taken from the child's paint.
final class RenderContentEffects extends RenderProxyBox
    with AwaitsDesignResources, RefreshesCapture, DrawsAtViewPixels, WrapsLayer, KeepsPaintVersion
    implements LayerWrapper, HandsBackdropToLayers {
  /// Draws [effects]' layer blurs over its child and, when [castsShadows], the shadows the child's drawing casts.
  RenderContentEffects({
    required this._effects,
    this._castsShadows = true,
    this._knockOut,
    this._blurDrawing = .screen,
  });

  /// How the shadows and blurs are drawn.
  BlurQuality get blurDrawing => _blurDrawing;
  BlurQuality _blurDrawing;
  set blurDrawing(BlurQuality value) {
    if (_blurDrawing == value) return;
    _blurDrawing = value;
    markNeedsPaint();
  }

  /// The frame's or group's effects.
  EffectPlan get effects => _effects;
  EffectPlan _effects;
  set effects(EffectPlan value) {
    if (_effects == value) return;
    final bool drew = draws;
    _effects = value;
    markNeedsPaint();
    if (drew != draws) passThroughChanged(this);
  }

  /// Whether it casts the shadows.
  bool get castsShadows => _castsShadows;
  bool _castsShadows;
  set castsShadows(bool value) {
    if (_castsShadows == value) return;
    final bool drew = draws;
    _castsShadows = value;
    markNeedsPaint();
    if (drew != draws) passThroughChanged(this);
  }

  /// The corners of the frame's box, as it's laid out, within which drop shadows are hidden.
  FrameCorners? get knockOut => _knockOut;
  FrameCorners? _knockOut;
  set knockOut(FrameCorners? value) {
    if (_knockOut == value) return;
    _knockOut = value;
    markNeedsPaint();
  }

  /// Whether it draws anything of its own: a shadow it casts, or a layer blur.
  bool get draws => _castsShadows && _effects.casts || _effects.filters.isNotEmpty;

  @override
  bool get blocksPassThrough => draws;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IterableProperty<Effect>('effects', _effects.effects));
    properties.add(FlagProperty('castsShadows', value: _castsShadows, ifFalse: 'casting no shadows'));
    properties.add(DiagnosticsProperty<FrameCorners>('knockOut', _knockOut, defaultValue: null));
    properties.add(EnumProperty<BlurQuality>('blurDrawing', _blurDrawing));
  }

  final LayerHandle<ImageFilterLayer> _blurLayer = LayerHandle<ImageFilterLayer>();

  /// Its box and where the child paints, then as far as the effects reach past them.
  @override
  Rect get paintBounds => (Offset.zero & size).expandToInclude(child?.paintBounds ?? Rect.zero).inflate(_reach);

  double get _reach => _effects.reach(spread: false, shadows: _castsShadows);

  @override
  Rect boundsWithChild(Rect childBounds) => super.boundsWithChild(childBounds).inflate(_reach + boundsSlack);

  /// The layer it holds that draws what's below it, if one does: this takes what a frame hands over in its place
  /// and hands it on, since its shadows and blurs are cast from what that layer draws.
  RenderDesignBackdropped? _reader({BackdropEffects omittedEffects = .none}) => switch (child) {
    final RenderBox child => backdroppedIn(child, omittedEffects: omittedEffects),
    null => null,
  };

  @override
  bool get drawsBackdrop => _reader() != null;

  @override
  BackdropEffects get backdropEffects => backdropEffectsOf(_reader());

  @override
  bool drawsBackdropIn(BackdropEffects omitted) => _reader(omittedEffects: omitted) != null;

  @override
  bool get drawsGlass => backdropEffects.keeping(.glass) != .none;

  @override
  double get backdropReach => _reader()?.backdropReach ?? 0;

  @override
  set backdrop(BackdropPainter? painter) => _handedBackdrops = painter == null ? null : LayerBackdrops(painter);

  LayerBackdrops? _handedBackdrops;

  @override
  set layerBackdrops(LayerBackdrops? drawings) => _handedBackdrops = drawings;

  @override
  void paint(PaintingContext context, Offset offset) => paintAwaiting(context, offset, _paint);

  void _paint(PaintingContext context, Offset offset) {
    final LayerBackdrops? drawings = _handedBackdrops;
    if (drawings == null) return _paintEffects(context, offset);
    final RenderDesignBackdropped? reader = _reader(omittedEffects: omittedBackdropEffectsIn(context));
    if (reader == null) return _paintEffects(context, offset);
    paintWithBackdrops(
      reader,
      backdropWithin(this, reader, drawings),
      () => _paintEffects(context, offset, (reader, drawings)),
    );
  }

  /// Its child with its shadows and blurs. [reads] is the layer inside that draws what's below it, with what a frame
  /// handed over for it.
  void _paintEffects(PaintingContext context, Offset offset, [(RenderDesignBackdropped, LayerBackdrops)? reads]) {
    final RenderBox? child = this.child;
    final List<EffectFilter> filters = _effects.filters;
    final bool capture =
        child != null &&
        child.needsCompositing &&
        (_castsShadows && _effects.casts ||
            filters.any(
              (EffectFilter filter) =>
                  filter is TextureFilter || filter is BlurFilter && filter.blur is ProgressiveBlur,
            ));
    refreshCapture(context, capture);
    if (child == null) return;
    if (child.needsCompositing && !capture) return _paintComposited(context, child, offset);
    if (omittedBackdropEffectsIn(context) == .none) _blurLayer.layer = null;
    if (!draws) return context.paintChild(child, offset);
    final Rect bounds = paintBounds.shift(offset).inflate(boundsSlack);
    final BlurPass pass = BlurPass.at(this, _blurDrawing);
    if (capture) return _paintCaptured(context, child, offset, bounds, pass, reads);
    if (filters.isEmpty) return _paintShadowed(context, child, offset, bounds, pass);
    paintFiltered(
      ContextDrawing(context, (PaintingContext context) => _paintShadowed(context, child, offset, bounds, pass)),
      filters,
      offset & size,
      bounds,
      pass: pass,
      pixel: screenPixelOf(this),
    );
  }

  /// [child] captured once, its shadows cast from the picture and its blurs drawn over it.
  ///
  /// Its drop shadows lie under its layers, so a layer inside that draws what's below it ([reads]) draws them too:
  /// they're cast from a first picture, and the layers are captured again with those shadows below them.
  void _paintCaptured(
    PaintingContext context,
    RenderBox child,
    Offset offset,
    Rect bounds,
    BlurPass pass,
    (RenderDesignBackdropped, LayerBackdrops)? reads,
  ) {
    final List<EffectFilter> filters = _effects.filters;
    final double pixel = screenPixelOf(this);
    void captured(void Function(ui.Canvas canvas, CapturedPaint draw) paint) => paintCaptured(
      context,
      child,
      offset,
      bounds,
      pixel: pixel,
      refine: filters.any((EffectFilter filter) => filter is TextureFilter),
      paint: paint,
    );
    _ContentShadows shadowsOf(CapturedPaint draw) => _ContentShadows(this, offset, bounds, captured: draw);
    void finish(ui.Canvas canvas, CapturedPaint draw) => paintFiltered(
      CanvasDrawing(
        canvas,
        (ui.Canvas canvas) => _paintShadows(() => canvas, shadowsOf(draw), () => draw(canvas, offset), pass),
      ),
      filters,
      offset & size,
      bounds,
      pass: pass,
      pixel: pixel,
    );
    if (reads == null || !_castsShadows || _effects.dropShadows.isEmpty) return captured(finish);
    final (RenderDesignBackdropped reader, LayerBackdrops handed) = reads;
    captured((ui.Canvas canvas, CapturedPaint first) {
      BackdropPainter withShadow(BackdropPainter paint) => (ui.Canvas below) {
        paint(below);
        below
          ..save()
          ..translate(-offset.dx, -offset.dy);
        _paintDropShadows(below, shadowsOf(first), pass);
        below.restore();
      };
      paintWithBackdrops(reader, backdropWithin(this, reader, handed.map(withShadow)), () => captured(finish));
    });
  }

  void _paintComposited(PaintingContext context, RenderBox child, Offset offset) {
    ui.ImageFilter? filter;
    for (final EffectFilter effect in _effects.filters.reversed) {
      if (effect case BlurFilter(blur: UniformBlur(:final double blur)) when blur > 0) {
        final double sigma = layerBlurSigma(blur);
        final ui.ImageFilter next = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: .decal);
        filter = filter == null ? next : ui.ImageFilter.compose(outer: next, inner: filter);
      }
    }
    final bool keep = omittedBackdropEffectsIn(context) == .none;
    if (filter == null) {
      if (keep) _blurLayer.layer = null;
      return context.paintChild(child, offset);
    }
    final ImageFilterLayer layer = (keep ? _blurLayer.layer : null) ?? ImageFilterLayer();
    layer.imageFilter = filter;
    context.pushLayer(layer, (PaintingContext c, Offset o) => c.paintChild(child, o), offset);
    if (keep) _blurLayer.layer = layer;
  }

  void _paintShadowed(PaintingContext context, RenderBox child, Offset offset, Rect bounds, BlurPass pass) {
    _paintShadows(
      () => context.canvas,
      _ContentShadows(this, offset, bounds, context: context, child: child),
      () => context.paintChild(child, offset),
      pass,
    );
  }

  // A content's shadows mix as normal, and are cut out of it however they're set to show.
  void _paintDropShadows(ui.Canvas canvas, _ContentShadows shadows, BlurPass pass) {
    for (final CastShadow shadow in _effects.dropShadows) {
      paintDropShadow(
        canvas,
        shadows,
        shadow,
        bounds: shadows.bounds,
        pass: pass,
        blendMode: .srcOver,
        knocksOut: true,
      );
    }
  }

  void _paintShadows(ui.Canvas Function() canvas, _ContentShadows shadows, void Function() draw, BlurPass pass) {
    if (!_castsShadows) return draw();
    _paintDropShadows(canvas(), shadows, pass);
    draw();
    for (final CastShadow shadow in _effects.innerShadows) {
      paintInnerShadow(canvas(), shadows, shadow, bounds: shadows.bounds, pass: pass, blendMode: .srcOver);
    }
  }

  @override
  void dispose() {
    _blurLayer.layer = null;
    super.dispose();
  }
}

/// A frame's or group's layers, which its shadows are cast from, as one paint draws [child] at [offset].
final class _ContentShadows implements SilhouetteCaster {
  _ContentShadows(this._owner, this.offset, this.bounds, {this.context, this.child, this.captured});

  final RenderContentEffects _owner;

  /// What this paint paints into.
  final PaintingContext? context;

  /// The layers.
  final RenderBox? child;

  /// Where they're painted.
  final Offset offset;

  /// Everything this paint draws lies within it.
  final Rect bounds;

  final CapturedPaint? captured;

  @override
  bool get recolors => false;

  @override
  void paintBlurred(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  }) {
    final Offset at = offset + shadow.offset;
    final CapturedPaint? draw = captured;
    final EffectDrawing drawing = draw != null
        ? CanvasDrawing(canvas, (ui.Canvas canvas) => draw(canvas, at))
        : ContextDrawing(context!, (PaintingContext context) => context.paintChild(child!, at));
    paintBlur(drawing, pass: pass, blur: shadow.blur, sigma: shadow.sigma, bounds: bounds, paint: paint);
  }

  /// Within the layers as they paint, or outside them or the knock-out, if any.
  @override
  void cut(ui.Canvas canvas, ui.BlendMode mode) {
    if (mode == .dstOut) {
      if (_owner._knockOut case final FrameCorners corners) {
        // At the size the frame is laid out at, never one it was given: its box is where its layers are.
        final RectangleGeometry geometry = RectangleGeometry(
          Offset.zero & _owner.size,
          cornerRadius: corners.radius,
          cornerSmoothing: corners.smoothing,
        );
        return canvas.drawPath(geometry.closedOutline!.shift(offset), ui.Paint()..blendMode = mode);
      }
    }
    canvas.saveLayer(bounds, ui.Paint()..blendMode = mode);
    final CapturedPaint? draw = captured;
    if (draw == null) {
      context!.paintChild(child!, offset);
      context!.canvas.restore();
    } else {
      draw(canvas, offset);
      canvas.restore();
    }
  }
}
