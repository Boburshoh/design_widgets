import 'dart:math' show max;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'awaited_resource.dart';
import 'backdrop_effects.dart';
import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'blend_drawing.dart' show DrawingSoFar, devicePixelsOver;
import 'blur_quality.dart';
import 'corner_radius.dart';
import 'effect.dart';
import 'layer_wrapper.dart';
import 'paint_version.dart';
import 'pixel_grid.dart' show DrawsAtViewPixels, screenPixelOf, viewPixelRatioOf;
import 'rectangle_geometry.dart';

/// Supplies the background slot whose picture can mask a backdrop.
abstract interface class FrameBackdropFill {
  /// The slot that paints the frame's own fill.
  RenderBox? get backdropFill;
}

/// A frame's [blur] and [glass] of what's below it, under all it draws ([child]), within its outline, rounded by
/// [corners]: the blur when [filled], a fill of its own showing, and otherwise under its
/// layers alone, wherever they draw; the glass filled or not.
final class FrameBackdrop extends SingleChildRenderObjectWidget {
  /// Draws [blur] and [glass] under [child], a frame's fills and layers.
  const FrameBackdrop({
    super.key,
    this.blur,
    this.glass,
    required this.corners,
    required this.filled,
    this.picture = false,
    super.child,
  });

  /// The frame's background blur.
  final BackgroundBlur? blur;

  /// The frame's glass.
  final Glass? glass;

  /// The frame's corner radii and smoothing.
  final FrameCorners corners;

  /// Whether one of the frame's own fills shows.
  final bool filled;

  /// Whether the frame's own picture masks both backdrop effects.
  final bool picture;

  @override
  RenderFrameBackdrop createRenderObject(BuildContext context) => RenderFrameBackdrop(
    blur: blur,
    glass: glass,
    corners: corners,
    filled: filled,
    picture: picture,
    blurDrawing: DesignBlurQuality.blursOf(context),
  )..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderFrameBackdrop renderObject) => renderObject
    ..blur = blur
    ..glass = glass
    ..corners = corners
    ..filled = filled
    ..picture = picture
    ..blurDrawing = DesignBlurQuality.blursOf(context)
    ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);
}

/// Draws a frame's background blur and its glass under its child, while the frame holding it hands over what's
/// below.
final class RenderFrameBackdrop extends RenderProxyBox
    with AwaitsDesignResources, DrawsDesignBackdrop, DrawsAtViewPixels, WrapsLayer, KeepsPaintVersion
    implements HandsBackdropToLayers, LayerWrapper, SelectsBlurSources {
  /// Draws [blur] and [glass] under its child, within the frame's [corners].
  RenderFrameBackdrop({
    required this._blur,
    required this._glass,
    required this._corners,
    required this._filled,
    this._picture = false,
    required this._blurDrawing,
  });

  /// The frame's background blur, or null for none.
  BackgroundBlur? get blur => _blur;
  BackgroundBlur? _blur;
  set blur(BackgroundBlur? value) {
    if (_blur == value) return;
    _blur = value;
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// The frame's glass, or null for none.
  Glass? get glass => _glass;
  Glass? _glass;
  set glass(Glass? value) {
    if (_glass == value) return;
    _glass = value;
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// The frame's corner radii and smoothing, which the blur and the glass are cut to.
  FrameCorners get corners => _corners;
  FrameCorners _corners;
  set corners(FrameCorners value) {
    if (_corners == value) return;
    _corners = value;
    markNeedsPaint();
  }

  /// Whether one of the frame's own fills shows: the blur then lies under its whole box.
  bool get filled => _filled;
  bool _filled;
  set filled(bool value) {
    if (_filled == value) return;
    _filled = value;
    markNeedsPaint();
  }

  /// Whether the backdrop is masked to the frame's own picture.
  bool get picture => _picture;
  bool _picture;
  set picture(bool value) {
    if (_picture == value) return;
    _picture = value;
    markNeedsPaint();
  }

  /// How the blur is drawn.
  BlurQuality get blurDrawing => _blurDrawing;
  BlurQuality _blurDrawing;
  set blurDrawing(BlurQuality value) {
    if (_blurDrawing == value) return;
    _blurDrawing = value;
    markNeedsPaint();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<BackgroundBlur>('blur', _blur, defaultValue: null));
    properties.add(DiagnosticsProperty<Glass>('glass', _glass, defaultValue: null));
    properties.add(DiagnosticsProperty<CornerRadius>('cornerRadius', _corners.radius));
    properties.add(IntProperty('cornerSmoothing', _corners.smoothing));
    properties.add(FlagProperty('filled', value: _filled, ifTrue: 'under a fill', ifFalse: 'under the layers'));
    properties.add(EnumProperty<BlurQuality>('blurDrawing', _blurDrawing));
  }

  final KeptRectangleGeometry _geometry = KeptRectangleGeometry();

  RectangleGeometry get _shape => _geometry.forBox(Offset.zero & size, _corners);

  @override
  void reassemble() {
    _geometry.forget();
    super.reassemble();
  }

  @override
  bool get drawsBackgroundBlur => _blur != null || backdropEffectsOf(_reader()).keeping(.backgroundBlur) != .none;

  @override
  Glass? get backdropGlass => _glass;

  RenderDesignBackdropped? _reader({BackdropEffects omittedEffects = .none}) => switch (child) {
    final RenderBox child => backdroppedIn(child, omittedEffects: omittedEffects),
    null => null,
  };

  @override
  bool get drawsGlass => super.drawsGlass || backdropEffectsOf(_reader()).keeping(.glass) != .none;

  @override
  bool get drawsBackdrop => backdropEffects != .none || _reader() != null;

  @override
  bool drawsBackdropIn(BackdropEffects omitted) =>
      BackdropEffects.of(glass: _glass != null, backgroundBlur: _blur != null).removing(omitted) != .none ||
      _reader(omittedEffects: omitted) != null;

  @override
  double get backdropReach {
    final double read = max(super.backdropReach, _reader()?.backdropReach ?? 0);
    return usesNearestBlurSource ? max(read, 2 * screenPixelOf(this)) : read;
  }

  @override
  Rect? get blurSourceIntersection => null;

  @override
  bool get usesNearestBlurSource => _usesSampledBlur;

  bool get _usesSampledBlur => _blurDrawing == .export && _blur != null && !drawsGlass;

  @override
  bool get blocksPassThrough => true;

  // Any coverage at all counts whole: under a faint fill the blur is as strong as under an opaque one.
  static const List<double> _anyCoverage = <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0];

  @override
  void paint(PaintingContext context, Offset offset) => paintAwaiting(context, offset, _paint);

  void _paint(PaintingContext context, Offset offset) {
    mixingPainted();
    final LayerBackdrops? drawings = handedBackdrops;
    final RenderBox? child = this.child;
    if (drawings == null || child == null) return super.paint(context, offset);
    final BackdropEffects omitted = omittedBackdropEffectsIn(context);
    final Glass? glass = omitted.keeping(.glass) == .none ? _glass : null;
    final BackgroundBlur? blur = omitted.keeping(.backgroundBlur) == .none ? _blur : null;
    final RenderDesignBackdropped? reader = _reader(omittedEffects: omitted);
    final BlurPass pass = BlurPass.at(this, _blurDrawing);
    if (reader == null) {
      return _paintWithoutReaders(context, offset, child, drawings, pass, blur, glass);
    }
    _paintForReaders(context, offset, child, reader, drawings, pass, blur, glass);
  }

  void _paintForReaders(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    RenderDesignBackdropped reader,
    LayerBackdrops drawings,
    BlurPass pass,
    BackgroundBlur? blur,
    Glass? glass,
  ) {
    final _CoverageMask? coverage = _picture
        ? _pictureCoverage(context, offset, child)
        : blur != null && !_filled
        ? _coverageOfFills(context, offset, child)
        : null;
    final bool drawsBlur = blur != null && (coverage != null || _filled && !_picture);
    final Map<BackdropPainter, ui.Picture> blurs = <BackdropPainter, ui.Picture>{};
    final Map<BackdropPainter, ui.Picture> glasses = <BackdropPainter, ui.Picture>{};
    ui.Picture? blurOmitting(BackdropEffects omitted) {
      if (!drawsBlur || omitted.keeping(.backgroundBlur) != .none) return null;
      final BackdropPainter read = omitted == .none
          ? drawings.blur
          : drawings.omitting(omitted.adding(.backgroundBlur));
      return blurs.putIfAbsent(
        read,
        () => _record((ui.Canvas canvas) => _drawBlur(canvas, Offset.zero, read, pass, blur, coverage)),
      );
    }

    ui.Picture? glassOmitting(BackdropEffects omitted) {
      if (glass == null || _picture && coverage == null || omitted.keeping(.glass) != .none) return null;
      final BackdropPainter read = drawings.omitting(omitted.adding(.glass));
      return glasses.putIfAbsent(
        read,
        () => _record(
          (ui.Canvas canvas) =>
              _drawMaskedEffect(canvas, Offset.zero, read, pass, _picture ? coverage : null, glass: glass),
        ),
      );
    }

    try {
      final ui.Picture? blurred = blurOmitting(.none);
      final ui.Picture? glazed = glassOmitting(.none);
      final ui.Canvas canvas = context.canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      if (blurred != null) canvas.drawPicture(blurred);
      if (glazed != null) canvas.drawPicture(glazed);
      canvas.restore();

      // The body draws the frame's fill. The wrapper supplies the effects each reader sees below that fill.
      final BackdropEffects below = drawings.effectsWithAlternates.adding(
        BackdropEffects.of(glass: glass != null, backgroundBlur: drawsBlur),
      );
      final List<BackdropEffects> scopes = backdropScopesFor(reader, omittedBackdropEffectsIn(context), below);
      final Map<BackdropEffects, BackdropPainter> painters = <BackdropEffects, BackdropPainter>{
        for (final BackdropEffects omit in scopes)
          omit: _overEffects(drawings.omitting(omit), blurOmitting(omit), glassOmitting(omit)),
      };
      final LayerBackdrops passed = LayerBackdrops(painters.remove(scopes.first)!, painters);
      paintWithBackdrops(reader, backdropWithin(this, reader, passed), () => super.paint(context, offset));
    } finally {
      for (final ui.Picture picture in <ui.Picture>[...blurs.values, ...glasses.values]) {
        picture.dispose();
      }
      coverage?.image.dispose();
    }
  }

  void _paintWithoutReaders(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    LayerBackdrops drawings,
    BlurPass pass,
    BackgroundBlur? blur,
    Glass? glass,
  ) {
    if (_picture) return _paintWithPicture(context, offset, child, drawings, pass, blur, glass);
    final ui.Canvas canvas = context.canvas;
    DrawingSoFar? layers;
    if (blur != null) {
      final BackdropPainter read = drawings.blur;
      if (_filled) {
        _drawBlur(canvas, offset, read, pass, blur, null);
      } else if (_coveragePixels(context, offset) case (final Rect bounds, final double scale)) {
        // With no backdrop readers, the drawing used for coverage can also be drawn over the effects.
        layers = DrawingSoFar(context, bounds)..paintChild(child, offset);
        final ui.Image coverage = layers.imageOver(bounds, scale);
        try {
          _drawBlur(canvas, offset, read, pass, blur, (bounds: bounds, image: coverage));
        } finally {
          coverage.dispose();
        }
      }
    }
    if (glass != null) _drawEffect(canvas, offset, drawings.omitting(.glass), pass, glass: glass);
    if (layers != null) return layers.drawOnScreen();
    super.paint(context, offset);
  }

  void _paintWithPicture(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    LayerBackdrops drawings,
    BlurPass pass,
    BackgroundBlur? blur,
    Glass? glass,
  ) {
    final _CoverageMask? coverage = blur == null && glass == null ? null : _pictureCoverage(context, offset, child);
    if (coverage != null) {
      final _CoverageMask at = (bounds: coverage.bounds.shift(offset), image: coverage.image);
      try {
        if (blur != null) _drawBlur(context.canvas, offset, drawings.blur, pass, blur, at);
        if (glass != null) _drawMaskedEffect(context.canvas, offset, drawings.omitting(.glass), pass, at, glass: glass);
      } finally {
        coverage.image.dispose();
      }
    }
    super.paint(context, offset);
  }

  _CoverageMask? _pictureCoverage(PaintingContext context, Offset offset, RenderBox child) {
    if (child case FrameBackdropFill(:final RenderBox backdropFill)) {
      return _coverageOfFills(context, offset, backdropFill);
    }
    return null;
  }

  (Rect, double)? _coveragePixels(PaintingContext context, Offset offset) =>
      devicePixelsOver(context.canvas, _shape.box.shift(offset), viewPixelRatioOf(this));

  _CoverageMask? _coverageOfFills(PaintingContext context, Offset offset, RenderBox child) {
    final (Rect, double)? pixels = _coveragePixels(context, offset);
    if (pixels == null) return null;
    final (Rect bounds, double scale) = pixels;
    // Glass and the handed backdrop are left out of the mask so it follows the layers' own coverage.
    final DrawingSoFar layers = DrawingSoFar(context, bounds, omittedEffects: .glass);
    try {
      layers.paintChild(child, offset);
      return (bounds: bounds.shift(-offset), image: layers.imageOver(bounds, scale));
    } finally {
      layers.discard();
    }
  }

  void _drawBlur(
    ui.Canvas canvas,
    Offset offset,
    BackdropPainter below,
    BlurPass pass,
    BackgroundBlur blur,
    _CoverageMask? coverage,
  ) => _drawMaskedEffect(canvas, offset, below, pass, coverage, blur: blur);

  void _drawMaskedEffect(
    ui.Canvas canvas,
    Offset offset,
    BackdropPainter below,
    BlurPass pass,
    _CoverageMask? coverage, {
    BackgroundBlur? blur,
    Glass? glass,
  }) {
    if (coverage == null) return _drawEffect(canvas, offset, below, pass, blur: blur, glass: glass);
    final Rect bounds = coverage.bounds;
    final ui.Image image = coverage.image;
    canvas.saveLayer(bounds, Paint());
    _drawEffect(canvas, offset, below, pass, blur: blur, glass: glass);
    canvas
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        bounds,
        Paint()
          ..blendMode = .dstIn
          ..colorFilter = const ui.ColorFilter.matrix(_anyCoverage),
      )
      ..restore();
  }

  void _drawEffect(
    ui.Canvas canvas,
    Offset offset,
    BackdropPainter below,
    BlurPass pass, {
    BackgroundBlur? blur,
    Glass? glass,
  }) {
    final RectangleGeometry shape = _shape;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    paintBackdrop(
      canvas,
      below,
      box: shape.box,
      outline: () => shape.closedOutline!,
      pass: pass,
      blur: blur,
      blurSampleBounds: _usesSampledBlur ? shape.box : null,
      glass: glass == null ? null : (effect: glass, geometry: shape, owner: this),
    );
    canvas.restore();
  }

  static ui.Picture _record(void Function(ui.Canvas) paint) {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder));
    return recorder.endRecording();
  }

  static BackdropPainter _overEffects(BackdropPainter below, ui.Picture? blur, ui.Picture? glass) =>
      (ui.Canvas canvas) {
        below(canvas);
        if (blur != null) canvas.drawPicture(blur);
        if (glass != null) canvas.drawPicture(glass);
      };
}

typedef _CoverageMask = ({Rect bounds, ui.Image image});
