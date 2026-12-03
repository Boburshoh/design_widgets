import 'dart:math' as math;
import 'dart:ui' as ui;

import 'blur_quality.dart';
import 'draw_commands.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'hex_color.dart';
import 'noise_drawing.dart';
import 'paints.dart';
import 'pixel_grid.dart' show PixelGrid;
import 'rectangle_stroke_sides.dart' show uncutStrokeBox;
import 'render_work_counts.dart';
import 'shadow_painting.dart';
import 'shape_geometry.dart';
import 'sided_outline.dart';
import 'stroke.dart';
import 'stroke_dashes.dart' show dashesNothing;
import 'stroke_painting.dart';
import 'stroke_rendering.dart';
import 'texture_drawing.dart';

/// What a shape paints at one size: its fill's outline, its shadows and its stroke's band, and the blurs over them
/// all. Made again when the shape, its stroke or its effects change; its fills are made apart ([fillsFor]).
///
/// Closed contours take fills, strokes and shadows; open contours take centered strokes and their drop shadows.
final class ShapePaintPlan {
  /// Plans [geometry]'s shape with [stroke] and [effects], its angular gradients smoothed over a screen [pixel] and its
  /// shadows and blurs drawn as [pass] draws them.
  factory ShapePaintPlan({
    required ShapeGeometry geometry,
    required Stroke? stroke,
    required EffectPlan effects,
    required double pixel,
    required BlurPass pass,
  }) => ShapePaintPlan._planned(
    geometry,
    stroke == null ? null : _strokeDrawn(stroke, geometry, pixel),
    effects,
    pixel,
    pass,
  );

  /// [stroke] as it's drawn along [geometry]: solid where its dashes are too fine for a screen [pixel] to show.
  static Stroke _strokeDrawn(Stroke stroke, ShapeGeometry geometry, double pixel) {
    final Stroke drawn = _drawn(stroke, geometry);
    final BasicStrokeSettings settings = drawn.drawnSettings;
    if (settings.dashes.isEmpty || !dashesNothing(settings.dashes, pixel: pixel)) return drawn;
    return drawn.copyWith(settings: settings.copyWith(style: const .solid()));
  }

  factory ShapePaintPlan._planned(
    ShapeGeometry geometry,
    Stroke? stroke,
    EffectPlan effects,
    double pixel,
    BlurPass pass,
  ) {
    assert(countRenderWork((RenderWorkCounts counts) => counts.shapePlans++));
    final ui.Path? fill = geometry.closedOutline;
    final ui.Path? closed = geometry.closedStrokeOutline;
    final ui.Path? shape = fill ?? closed;
    final bool sharedEdge = fill != null && identical(fill, closed);
    final bool hasOpen = geometry.openOutline != null;
    final Stroke? closedStroke = closed == null ? null : stroke;
    final double outset = closedStroke?.outset ?? 0;
    final StrokeBand? closedBand = closedStroke == null ? null : geometry.closedBand(closedStroke);
    final bool splitPaints =
        sharedEdge &&
        stroke != null &&
        stroke.sides != null &&
        geometry.sidedOutline?.hasSmoothedCorners == true &&
        stroke.position != .center &&
        closedBand is FilledBand &&
        stroke.fill.any(isOpaque) &&
        stroke.fill.every(_blendsNormally);
    final OutlineShadows? shadows = shape == null
        ? null
        : _closedShadows(geometry, shape, closedStroke, closedBand, effects, pass);
    final StrokeBand? openBand = hasOpen && stroke != null ? geometry.openBand(stroke) : null;
    final bool usesStrokeSurface = geometry is StrokeSurfaceGeometry;
    final List<DrawCommand> strokes = closedStroke == null
        ? const <DrawCommand>[]
        : _paintsOf(closedBand, closedStroke, geometry.box, pixel);
    final List<DrawCommand> openStrokes = stroke == null
        ? const <DrawCommand>[]
        : _paintsOf(openBand, stroke, geometry.box, pixel);
    final OutlineShadows? openShadows = _openShadowsFor(geometry, openBand, stroke, effects, pass, openStrokes.isEmpty);
    ui.Rect bounds = shadows?.bounds ?? openShadows?.bounds ?? geometry.box;
    if (shadows != null && openShadows != null) bounds = bounds.expandToInclude(openShadows.bounds);
    bounds = bounds.inflate(effects.reach(shadows: false));
    // The stroke's own shadows are cast from its band in one opaque paint: the band it has, but for a width profile's.
    final bool ownBand = stroke != null && stroke.drawnSettings.widthProfile.points.isEmpty;
    List<DrawCommand> inked(Stroke stroke, StrokeBand? band, {required bool closed}) => ownBand
        ? _paintsOf(band, _inked(stroke), geometry.box, pixel)
        : _strokeCommands(geometry, _inked(stroke), pixel, closed: closed);
    return ShapePaintPlan._(
      geometry: geometry,
      layer: effects.layer,
      stroke: stroke,
      closedBand: closedBand,
      openBand: openBand,
      bounds: bounds,
      filters: effects.filters,
      noises: shape != null || usesStrokeSurface ? effects.noises : const <Noise>[],
      outset: outset,
      fillShape: !sharedEdge
          ? fill
          : splitPaints && stroke.position == .inside
          ? ui.Path.combine(.difference, fill, closedBand.path)
          : _fillOutline(geometry, fill, stroke),
      splitPaints: splitPaints,
      shadows: shadows,
      openShadows: openShadows,
      strokes: strokes,
      openStrokes: openStrokes,
      strokeShadows: shape == null || shadows == null || stroke == null || strokes.isEmpty || shadows.drops.isEmpty
          ? null
          : _StrokeShadows(inked(stroke, closedBand, closed: true), outsideOf(shape, bounds)),
      openStrokeShadows: stroke == null || usesStrokeSurface || openShadows == null || openShadows.drops.isEmpty
          ? null
          : _StrokeShadows(inked(stroke, openBand, closed: false), ui.Path()..addRect(bounds)),
      pixel: pixel,
      pass: pass,
    );
  }

  static OutlineShadows? _openShadowsFor(
    ShapeGeometry geometry,
    StrokeBand? band,
    Stroke? stroke,
    EffectPlan effects,
    BlurPass pass,
    bool noPaint,
  ) {
    if (geometry.openOutline == null) return null;
    if (geometry is StrokeSurfaceGeometry) {
      if (band is! FilledBand || noPaint) return null;
      return OutlineShadows(
        effects: effects,
        silhouette: band.path,
        silhouetteRect: band.bounds,
        grown: (_) => band.path,
        pass: pass,
      );
    }
    final List<CastShadow> drops = _openEffects(stroke, effects);
    return OutlineShadows.ofStroke(
      drops: noPaint ? const <CastShadow>[] : drops,
      silhouetteRect: band?.bounds ?? geometry.box,
    );
  }

  /// This plan with [stroke]'s paints in place of its own stroke's: its bands, shadows and fill outline are kept, and
  /// only the stroke's commands are made again. Null when [stroke] is drawn along other bands, or when its paints
  /// differ in what the plan made from them; the plan is then made anew.
  ShapePaintPlan? withStrokePaints(Stroke stroke) {
    final Stroke? own = _stroke;
    if (own == null) return null;
    final Stroke drawn = _strokeDrawn(stroke, geometry, _pixel);
    if (!_sameBands(own, drawn)) return null;
    return ShapePaintPlan._(
      geometry: geometry,
      layer: _layer,
      stroke: drawn,
      closedBand: _closedBand,
      openBand: _openBand,
      bounds: bounds,
      filters: _filters,
      noises: _noises,
      outset: _outset,
      fillShape: _fillShape,
      splitPaints: _splitPaints,
      shadows: _shadows,
      openShadows: _openShadows,
      strokes: _paintsOf(_closedBand, drawn, geometry.box, _pixel),
      openStrokes: _paintsOf(_openBand, drawn, geometry.box, _pixel),
      strokeShadows: _strokeShadows,
      openStrokeShadows: _openStrokeShadows,
      pixel: _pixel,
      pass: _pass,
    );
  }

  /// Whether [a] and [b] are drawn along the same bands, their paints alike in all a plan makes from them: whether
  /// there are any, whether one is opaque, and whether all blend normally.
  static bool _sameBands(Stroke a, Stroke b) =>
      a.position == b.position &&
      a.weight == b.weight &&
      a.sides == b.sides &&
      a.settings == b.settings &&
      a.fill.isEmpty == b.fill.isEmpty &&
      a.fill.any(isOpaque) == b.fill.any(isOpaque) &&
      a.fill.every(_blendsNormally) == b.fill.every(_blendsNormally);

  static bool _blendsNormally(Fill layer) => layer.blendMode == .normal;

  /// The shadows of the closed contours, grown from the outer edge, including any outside stroke.
  static OutlineShadows _closedShadows(
    ShapeGeometry geometry,
    ui.Path shape,
    Stroke? stroke,
    StrokeBand? band,
    EffectPlan effects,
    BlurPass pass,
  ) {
    final ui.Rect rect = geometry.roundedBox?.roundedBoxAt(0)?.outerRect ?? geometry.box;
    final double outset = stroke?.outset ?? 0;
    final SidedOutline? sided = stroke?.sides == null ? null : geometry.sidedOutline;
    final SideOffsets? outer = sided == null ? null : outerOffsets(stroke!);
    final bool smoothed = sided?.hasSmoothedCorners ?? false;
    // The outer edge grown by [spread], as a shadow sees it.
    ui.Path grown(double spread) {
      if (sided == null || outer == null) {
        return spread == 0 ? _strokeOutlineAt(geometry, outset) : geometry.outlineAt(outset + spread);
      }
      if (smoothed && outset == 0) return spread == 0 ? shape : geometry.outlineAt(spread);
      if (smoothed && spread == 0 && band is FilledBand) {
        return ui.Path.combine(.union, shape, band.path);
      }
      return sided.outlineBySides(
        plus(outer, spread),
        stroke!.drawnSettings.join,
        bevel: stroke.drawnSettings.miterLimit < math.sqrt2,
      );
    }

    final ui.Rect silhouetteRect = outer == null
        ? rect.inflate(outset)
        : ui.Rect.fromLTRB(
            rect.left - outer.left,
            rect.top - outer.top,
            rect.right + outer.right,
            rect.bottom + outer.bottom,
          );
    final ui.Path silhouette = outset == 0 ? shape : grown(0);
    return OutlineShadows(
      effects: effects,
      silhouette: silhouette,
      silhouetteRect: silhouetteRect,
      grown: grown,
      pass: pass,
    );
  }

  /// The drop shadows open contours can cast, and reports for what an open contour leaves out.
  static List<CastShadow> _openEffects(Stroke? stroke, EffectPlan effects) {
    void leftOut(String what) => effectReports.report(effects.layer, '$what on an open outline');
    if (stroke != null && stroke.position != .center) {
      final String what = stroke.position == .inside ? 'an inside stroke' : 'an outside stroke';
      effectReports.report(effects.layer, '$what on an open outline', fallback: 'drawn on the middle');
    }
    final List<CastShadow> drops = <CastShadow>[
      for (final CastShadow shadow in effects.dropShadows)
        if (shadow.spread == 0) shadow,
    ];
    if (drops.length < effects.dropShadows.length) leftOut('a $DropShadow with a spread');
    if (effects.innerShadows.isNotEmpty) leftOut('$InnerShadow');
    if (effects.backgroundBlur != null) leftOut('$BackgroundBlur');
    // Without a fill there are no grains, and an open outline has no fill.
    if (effects.noises.isNotEmpty) leftOut('$Noise');
    if (effects.glass != null) leftOut('$Glass');
    return drops;
  }

  ShapePaintPlan._({
    required this.geometry,
    required this._layer,
    required this._stroke,
    required this._closedBand,
    required this._openBand,
    required this.bounds,
    required this._filters,
    required this._noises,
    required this._outset,
    required this._fillShape,
    required this._splitPaints,
    required this._shadows,
    required this._openShadows,
    required this._strokes,
    required this._openStrokes,
    required this._strokeShadows,
    required this._openStrokeShadows,
    required this._pixel,
    required this._pass,
  });

  /// The shape's outline and box.
  final ShapeGeometry geometry;

  /// The kind of layer it draws, for what it reports it leaves out.
  final EffectLayer _layer;

  /// The stroke as drawn: sides of one weight are a weight; null for none.
  final Stroke? _stroke;

  /// The stroke's bands along the closed and the open contours, kept while only its paints change.
  final StrokeBand? _closedBand;
  final StrokeBand? _openBand;

  /// Everything the plan paints lies within it, blurred and all.
  final ui.Rect bounds;

  /// Topmost first; each blurs or displaces everything below it, including the next filter's result.
  final List<EffectFilter> _filters;

  /// Bottommost first, each over the fill and stroke.
  final List<Noise> _noises;

  final double _outset;

  /// What the fill fills; null on an open outline, which draws none.
  final ui.Path? _fillShape;
  final bool _splitPaints;
  final OutlineShadows? _shadows;
  final OutlineShadows? _openShadows;

  /// The stroke's band, one per paint, the last painting first.
  final List<DrawCommand> _strokes;
  final List<DrawCommand> _openStrokes;

  /// The stroke as drawn in one opaque paint, what drop shadows are cast from when no fill shows; null without both.
  final _StrokeShadows? _strokeShadows;
  final _StrokeShadows? _openStrokeShadows;
  final double _pixel;

  /// How the shadows and blurs are drawn.
  final BlurPass _pass;

  /// [stroke]'s band along [geometry]'s outline, one per paint, the last painting first.
  static List<DrawCommand> _strokeCommands(
    ShapeGeometry geometry,
    Stroke stroke,
    double pixel, {
    required bool closed,
  }) => _paintsOf(closed ? geometry.closedBand(stroke) : geometry.openBand(stroke), stroke, geometry.box, pixel);

  /// [band] in each of [stroke]'s paints placed in [box], the last painting first; none without a band.
  static List<DrawCommand> _paintsOf(StrokeBand? band, Stroke stroke, ui.Rect box, double pixel) {
    if (band == null) return const <DrawCommand>[];
    assert(countRenderWork((RenderWorkCounts counts) => counts.strokeCommands++));
    late final ui.Rect uncut = uncutStrokeBox(box, stroke);
    return <DrawCommand>[
      for (final Fill layer in stroke.fill.reversed)
        if (hasPaintCommand(layer))
          strokeBandCommand(band, paintFor(layer, layer is PatternFill ? uncut : box, pixel: pixel)),
    ];
  }

  /// [stroke] as [geometry] draws it: sides of one weight are a weight, and a shape whose sides take no weights of
  /// their own takes the stroke's weight all round.
  static Stroke _drawn(Stroke stroke, ShapeGeometry geometry) => switch (stroke.sides) {
    null => stroke,
    final StrokeSides sides when sides.even => _withWeight(stroke, sides.top),
    _ when geometry.sidedOutline == null => stroke.copyWith(clear: {.sides}),
    _ => stroke,
  };

  /// [stroke] [weight] wide all round, without a width profile.
  static Stroke _withWeight(Stroke stroke, double weight) =>
      Stroke(fill: stroke.fill, position: stroke.position, weight: weight, settings: _unprofiled(stroke));

  /// [stroke] in one opaque paint, without a width profile.
  static Stroke _inked(Stroke stroke) => Stroke(
    fill: const <Fill>[SolidFill(HexColor(0x000000))],
    position: stroke.position,
    weight: stroke.weight,
    sides: stroke.sides,
    settings: _unprofiled(stroke),
  );

  /// The basic settings [stroke] is drawn with, its width uniform.
  static BasicStrokeSettings _unprofiled(Stroke stroke) {
    final BasicStrokeSettings drawn = stroke.drawnSettings;
    return BasicStrokeSettings(
      style: drawn.style,
      dashCap: drawn.dashCap,
      join: drawn.join,
      miterAngle: drawn.miterAngle,
    );
  }

  /// Under an opaque stroke, the fill ends at the stroke's centre line so no fringe shows past it.
  static ui.Path _fillOutline(ShapeGeometry geometry, ui.Path shape, Stroke? stroke) {
    final SidedOutline? sided = stroke?.sides == null ? null : geometry.sidedOutline;
    if (stroke != null && sided != null) {
      if (sided.hasSmoothedCorners || !_coversEdge(stroke)) return shape;
      final SideOffsets outer = outerOffsets(stroke), inner = innerOffsets(stroke);
      final SideOffsets middle = (
        top: (outer.top + inner.top) / 2,
        right: (outer.right + inner.right) / 2,
        bottom: (outer.bottom + inner.bottom) / 2,
        left: (outer.left + inner.left) / 2,
      );
      return sided.outlineBySides(middle, .miter);
    }
    final double fillOffset = stroke == null || !_coversEdge(stroke) ? 0 : stroke.outset - stroke.weight / 2;
    return fillOffset == 0 || geometry.box.inflate(fillOffset).isEmpty ? shape : _strokeOutlineAt(geometry, fillOffset);
  }

  static ui.Path _strokeOutlineAt(ShapeGeometry geometry, double distance) => switch (geometry) {
    final StrokeOutlineGeometry outline => outline.strokeOutlineAt(distance),
    _ => geometry.outlineAt(distance),
  };

  static bool _coversEdge(Stroke stroke) =>
      stroke.drawnSettings.dashes.isEmpty && !stroke.profiled && stroke.fill.any(isOpaque);

  /// [fill]'s paints over these shapes, topmost first, faded to [opacity] when one paint can carry it.
  /// An open outline draws no fill.
  ShapeFills fillsFor(List<Fill> fill, {double opacity = 1}) {
    assert(countRenderWork((RenderWorkCounts counts) => counts.fillPaints++));
    if (_openShadows != null && geometry is! StrokeSurfaceGeometry && fill.any(showsForPaint)) {
      effectReports.report(_layer, 'a fill on an open outline');
    }
    final ui.Path? fillShape = _fillShape;
    if (fillShape == null) {
      return ShapeFills(const <DrawCommand>[], _shadows?.knockOut, castByStroke: _strokeShadows != null);
    }
    final OutlineShadows shadows = _shadows!;
    final ui.Rect rect = geometry.box;
    // An opaque layer covers its drop shadows anyway, and a clip is costly to draw.
    final bool opaque = fill.any((Fill layer) => isOpaque(layer, box: rect)) && (_outset == 0 || _coversEdge(_stroke!));
    // A single paint fades as the layer does: its alpha times the opacity.
    final bool faded =
        opacity < 1 &&
        _noises.isEmpty &&
        fill.length == 1 &&
        _strokes.isEmpty &&
        _openStrokes.isEmpty &&
        shadows.dropCommands.isEmpty &&
        shadows.innerCommands.isEmpty;
    ui.Paint paintOf(Fill layer) {
      final ui.Paint paint = shapeFillPaint(layer, rect, pixel: _pixel);
      return faded ? _fade(paint, opacity) : paint;
    }

    final List<DrawCommand> commands = <DrawCommand>[
      for (final Fill layer in fill.reversed)
        if (hasPaintCommand(layer)) PathCommand(fillShape, paintOf(layer)),
    ];
    final bool pictureMask =
        !opaque &&
        fill.any((Fill layer) => isPicturePaint(layer) && showsForPaint(layer)) &&
        fill.every((Fill layer) => isPicturePaint(layer) || !layer.shows);
    return ShapeFills(
      commands,
      opaque ? null : shadows.knockOut,
      faded: faded,
      castByStroke: _strokeShadows != null && !fill.any(showsForPaint),
      picture: pictureMask ? _silhouette(commands) : null,
    );
  }

  PaintedSilhouette _silhouette(List<DrawCommand> commands) {
    final List<(DrawCommand, ui.Paint)> masks = <(DrawCommand, ui.Paint)>[
      for (final DrawCommand command in commands) (command, coveragePaint(command.paint)),
    ];
    return PaintedSilhouette(bounds, (ui.Canvas canvas) {
      for (final (DrawCommand command, ui.Paint paint) in masks) {
        command.draw(canvas, withPaint: paint);
      }
    });
  }

  static ui.Paint _fade(ui.Paint paint, double opacity) =>
      paint..color = paint.color.withValues(alpha: paint.color.a * opacity);

  /// Whether the glass and the outside stroke share a layer for edge coverage.
  bool get joinsOutsideStrokeToGlass =>
      _splitPaints &&
      _stroke?.position == .outside &&
      _filters.isEmpty &&
      _noises.isEmpty &&
      _shadows!.dropCommands.isEmpty &&
      _shadows.innerCommands.isEmpty;

  /// Whether the stroke and background blur can share one edge coverage.
  bool get canJoinStrokeBackdrop =>
      geometry is StrokeSurfaceGeometry && _openBand is FilledBand && _filters.isEmpty && _noises.isEmpty;

  /// Drop shadows, the fill, inner shadows, then the stroke over them: a shadow darkens the fill, never the stroke.
  /// Noise over the fill and stroke, then all of it blurred.
  void paint(
    ui.Canvas canvas,
    ShapeFills fills, {
    bool joinedBackdrop = false,
    void Function(ui.Canvas)? strokeBackdrop,
    ui.Offset Function()? textureOrigin,
  }) {
    if (_filters.isEmpty) {
      return _paintLayers(canvas, fills, joinedBackdrop: joinedBackdrop, strokeBackdrop: strokeBackdrop);
    }
    final bool hasDrops = (_shadows?.drops.isNotEmpty ?? false) || (_openShadows?.drops.isNotEmpty ?? false);
    final bool separateDrops =
        hasDrops && _filters.any((EffectFilter filter) => filter is TextureFilter && filter.texture.clipToShape);
    if (separateDrops) {
      final ui.Offset origin = textureOrigin?.call() ?? ui.Offset.zero;
      _paintDrops(
        canvas,
        fills,
        filter: (ui.Canvas canvas, CastShadow shadow, void Function(ui.Canvas canvas) draw) => paintFiltered(
          CanvasDrawing(canvas, draw),
          _filters,
          geometry.box,
          bounds,
          pass: _pass,
          pixel: _pixel,
          shadow: true,
          textureOrigin: origin,
        ),
      );
    }
    paintFiltered(
      CanvasDrawing(canvas, (ui.Canvas canvas) => _paintLayers(canvas, fills, drops: !separateDrops)),
      _filters,
      geometry.box,
      bounds,
      pass: _pass,
      pixel: _pixel,
      paintCoverage: hasDrops && !separateDrops
          ? null
          : (ui.Canvas canvas) {
              for (final DrawCommand command in <DrawCommand>[...fills.commands, ..._strokes, ..._openStrokes]) {
                command.draw(
                  canvas,
                  withPaint: ui.Paint.from(command.paint)
                    ..color = const ui.Color(0xFF000000)
                    ..shader = null
                    ..blendMode = .srcOver,
                );
              }
            },
    );
  }

  void _paintDrops(
    ui.Canvas canvas,
    ShapeFills fills, {
    void Function(ui.Canvas canvas, CastShadow shadow, void Function(ui.Canvas canvas) draw)? filter,
  }) {
    if (fills.picture case final PaintedSilhouette picture when _shadows != null) {
      final PaintedSilhouette silhouette = _strokes.isEmpty
          ? picture
          : PaintedSilhouette(bounds, (ui.Canvas canvas) {
              picture.draw(canvas);
              _silhouette(_strokes).draw(canvas);
            });
      for (final CastShadow shadow in _shadows.drops) {
        void draw(ui.Canvas canvas) => paintDropShadow(canvas, silhouette, shadow, bounds: bounds, pass: _pass);
        filter == null ? draw(canvas) : filter(canvas, shadow, draw);
      }
    } else {
      _shadows?.paintDrops(
        canvas,
        clip: fills.shadowClip,
        stroke: fills.castByStroke ? _strokeShadows : null,
        bounds: bounds,
        pass: _pass,
        filter: filter,
      );
    }
    _openShadows?.paintDrops(
      canvas,
      clip: _openShadows.knockOut,
      stroke: _openStrokeShadows,
      bounds: bounds,
      pass: _pass,
      filter: filter,
    );
  }

  void _paintLayers(
    ui.Canvas canvas,
    ShapeFills fills, {
    bool drops = true,
    bool joinedBackdrop = false,
    void Function(ui.Canvas)? strokeBackdrop,
  }) {
    if (drops) _paintDrops(canvas, fills);
    void paintContent(ui.Canvas canvas) {
      if (_splitPaints &&
          fills.commands.isNotEmpty &&
          fills.commands.every((DrawCommand command) => command.paint.blendMode == .srcOver)) {
        // The fill and stroke cover disjoint parts of a pixel along their shared edge.
        if (!joinedBackdrop) canvas.saveLayer(bounds, ui.Paint());
        drawAll(canvas, fills.commands);
        _paintInners(canvas, fills.picture);
        canvas.saveLayer(bounds, ui.Paint()..blendMode = .plus);
        drawAll(canvas, _strokes);
        canvas.restore();
        if (!joinedBackdrop) canvas.restore();
        return;
      }
      drawAll(canvas, fills.commands);
      _paintInners(canvas, fills.picture);
      drawAll(canvas, _strokes);
      _paintOpenStroke(canvas, strokeBackdrop);
      _openShadows?.paintInners(canvas);
    }

    if (_noises.isEmpty) {
      paintContent(canvas);
    } else {
      paintContentWithNoise(
        canvas,
        _noises,
        geometry is StrokeSurfaceGeometry ? (_openBand?.bounds.size ?? geometry.box.size) : geometry.box.size,
        bounds,
        _pixel,
        paintContent,
        paintMask: (ui.Canvas canvas) {
          drawAll(canvas, fills.commands);
          drawAll(canvas, _strokes);
          if (geometry is StrokeSurfaceGeometry) drawAll(canvas, _openStrokes);
        },
      );
    }
  }

  void _paintOpenStroke(ui.Canvas canvas, void Function(ui.Canvas)? backdrop) {
    final StrokeBand? band = _openBand;
    if (backdrop == null || band is! FilledBand) return drawAll(canvas, _openStrokes);
    final ui.Rect output = band.bounds.inflate(_pixel);
    final PixelGrid? grid = _pass.drawing == .export ? PixelGrid.over(canvas, output, pixel: _pixel) : null;
    canvas.save();
    if (grid == null) {
      canvas.clipPath(band.path);
      if (band.clip case final ui.Path clip) canvas.clipPath(clip);
    }
    canvas.saveLayer(output, ui.Paint());
    backdrop(canvas);
    for (final DrawCommand command in _openStrokes) {
      canvas.drawRect(output, command.paint);
    }
    if (grid != null) {
      grid.paintWithCoverageSamples(
        CanvasDrawing(canvas, (ui.Canvas sample) {
          if (band.clip case final ui.Path clip) sample.clipPath(clip);
          sample.drawPath(band.path, ui.Paint());
        }),
        .dstIn,
      );
    }
    canvas
      ..restore()
      ..restore();
  }

  void _paintInners(ui.Canvas canvas, PaintedSilhouette? picture) {
    final OutlineShadows? shadows = _shadows;
    if (shadows == null) return;
    if (picture == null) return shadows.paintInners(canvas);
    final PaintedSilhouette inner = PaintedSilhouette(picture.bounds, picture.draw, inner: true);
    for (final CastShadow shadow in shadows.inners) {
      paintInnerShadow(canvas, inner, shadow, bounds: bounds, pass: _pass);
    }
  }
}

/// A shape's stroke as drawn in one opaque paint, its dashes and joins and each side's weight, casting drop shadows
/// when no fill shows; they're clipped to [around], everything around a closed shape's outline, or all of an open
/// one's bounds.
final class _StrokeShadows implements StrokeCaster {
  _StrokeShadows(this._stroke, this.around);

  final List<DrawCommand> _stroke;

  @override
  final ui.Path around;

  @override
  bool get recolors => false;

  @override
  void paintStroke(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  }) => pass.paint(
    canvas,
    blur: shadow.blur,
    sigma: shadow.sigma,
    bounds: bounds,
    paint: paint,
    draw: (ui.Canvas canvas) {
      canvas
        ..save()
        ..translate(shadow.offset.dx, shadow.offset.dy);
      drawAll(canvas, _stroke);
      canvas.restore();
    },
  );

  /// Never asked: there's always [around] to clip to instead.
  @override
  void cutShape(ui.Canvas canvas) {}
}

/// A shape's fill's draw commands, the first entry topmost so painting last, and the clip its drop shadows need.
final class ShapeFills {
  /// The fill's [commands], its drop shadows clipped to [shadowClip] when there is one.
  const ShapeFills(this.commands, this.shadowClip, {this.faded = false, this.castByStroke = false, this.picture});

  /// What draws each paint, the last painting first.
  final List<DrawCommand> commands;

  /// Where its drop shadows show; null for everywhere.
  final ui.Path? shadowClip;

  /// Whether the layer's opacity is already in its one paint.
  final bool faded;

  /// Whether no fill shows, so the drop shadows are cast by the stroke as drawn.
  final bool castByStroke;

  /// The picture's coverage where a fill leaves some of its outline clear.
  final PaintedSilhouette? picture;
}
