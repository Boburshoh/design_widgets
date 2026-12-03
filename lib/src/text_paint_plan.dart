import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show Matrix4;

import 'appearance.dart';
import 'backdrop_effects.dart';
import 'backdrop_painter.dart';
import 'blur_quality.dart';
import 'corner_radius.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'effect_plan.dart';
import 'effect_reach.dart' show boundsSlack;
import 'fill.dart';
import 'glass_drawing.dart';
import 'hex_color.dart';
import 'noise_drawing.dart';
import 'paints.dart';
import 'pattern_resources.dart';
import 'pixel_grid.dart';
import 'render_work_counts.dart';
import 'shadow_painting.dart';
import 'stroke.dart';
import 'stroke_dashes.dart' show dashesNothing;
import 'stroke_painting.dart';
import 'stroke_rendering.dart';
import 'styled_text_segment.dart';
import 'text_glyphs.dart';
import 'text_style.dart';
import 'texture_drawing.dart';

/// How the stroke is drawn around the letters.
enum _StrokeMode { none, under, center, outside, inside }

/// The paint of the fill [layer] of a text's letters in a box of [box], by a screen [pixel] as [paintFor] says, and
/// what names it.
KeyedPaint textFillPaint(Fill layer, ui.Size box, {double pixel = 1, bool sampleCoverage = false}) {
  final ui.Rect placement =
      (layer is PatternFill ? PatternPaints.current?.textFillInk : null) ?? (ui.Offset.zero & box);
  final bool sampleTogether = sampleCoverage && layer is PatternFill;
  final ui.Paint paint;
  if (sampleCoverage && layer is PatternFill) {
    paint = ui.Paint()
      ..blendMode = layer.blendMode.canvasBlendMode ?? .srcOver
      ..color = const ui.Color(0x00000000);
    if (layer.opacity > 0) PatternPaints.current?.paint(layer, placement, paint, pixel: pixel, pointSamples: true);
  } else {
    paint = paintFor(layer, placement, pixel: pixel);
  }
  return KeyedPaint(
    key: (#fill, layer, placesPaint(layer) ? placement : null, pixel, pictureKey(layer, paint)),
    paint: paint,
    sampleCoverage: sampleTogether && paint.shader != null,
  );
}

/// A text's letters' shape in black, and what names it.
final KeyedPaint textMaskPaint = KeyedPaint(
  key: (#shape, const ui.Color(0xFF000000), ui.BlendMode.srcOver),
  paint: ui.Paint()..color = const ui.Color(0xFF000000),
);

final KeyedPaint _glassMaskPaint = KeyedPaint(
  key: #glassCoverage,
  paint: ui.Paint()..color = const ui.Color(0xFFFFFFFF),
);

/// Whether the runs can draw glass with the text's default size and paints.
bool textRunsDrawGlass(List<StyledTextSegment> runs, double size, List<Fill> fill, Stroke? stroke) =>
    !runs.any((run) => (run.typography?.fontSize ?? size) != size) ||
    runs.any((run) => (run.fill ?? fill).any((Fill paint) => paint.shows)) ||
    (stroke?.shows ?? false);

typedef _TextGlass = ({
  BackdropPainter below,
  Matrix4? transform,
  GlassHeightMapCache? maps,
  ({TextGlyphs coverage, TextGlyphs? filled})? glyphs,
});

/// Paints a text's fill, stroke and effects in order.
///
/// Drop shadows, the fill (and over it a decoration of its own color), inner shadows, the stroke, then noise over
/// the filled and stroked letters; layer blurs blur all of it.
final class TextPaintPlan {
  /// Plans the painting of letters drawn at [at] in a box of [box], whose ink lies within [ink]; the decorations of a
  /// color of their own in each of [decorationColors], over the fill.
  TextPaintPlan({
    required ui.Size box,
    required this.at,
    required ui.Rect ink,
    required List<Fill> fill,
    required Stroke? stroke,
    required List<TextEffect> effects,
    List<HexColor> decorationColors = const <HexColor>[],
    double pixel = 1,
  }) {
    assert(countRenderWork((RenderWorkCounts counts) => counts.textPaintPlans++));
    _decorations = <(Object, ui.Paint, HexColor)>[
      for (final HexColor color in decorationColors) ((#decoration, color), ui.Paint()..color = color.toColor(), color),
    ];
    final ui.Rect rect = ui.Offset.zero & box;
    _box = rect;
    final EffectPlan<TextEffect> plan = EffectPlan<TextEffect>(effects, layer: .text);
    _ownsBlends = ownsBlends(fill, stroke, plan);
    final bool hasStroke = stroke != null && stroke.weight > 0 && stroke.fill.any(hasPaintCommand);
    final bool inside = hasStroke && stroke.position == .inside;
    _fills = <KeyedPaint>[
      for (final Fill layer in fill.reversed)
        if (hasPaintCommand(layer)) textFillPaint(layer, box, pixel: pixel, sampleCoverage: !inside),
    ];
    final bool fillOpaque = fill.any((Fill layer) => isOpaque(layer, box: rect));
    final List<CastShadow> inner = plan.innerShadows;

    double extent = 0;
    if (!hasStroke) {
      _mode = .none;
    } else {
      final double w = stroke.weight;
      // Outside and inside strokes are drawn twice as wide, then cut to one side of the outline.
      final double width = stroke.position == .center ? w : 2 * w;
      _mode = switch (stroke.position) {
        .center => .center,
        // An opaque fill hides the stroke's inner half, so drawn beneath it no cut is needed.
        .outside when fillOpaque && inner.isEmpty => .under,
        .outside => .outside,
        .inside => .inside,
      };
      _strokes = <KeyedPaint>[
        for (final Fill layer in stroke.fill.reversed)
          if (hasPaintCommand(layer)) _textStrokePaint(layer, rect, pixel, width, stroke.drawnSettings),
      ];
      final List<double> dashes = stroke.drawnSettings.dashes;
      _strokeDashes = dashes.isNotEmpty && dashesNothing(dashes, pixel: pixel) ? const <double>[] : dashes;
      _stroke = stroke;
      _strokeWidth = width;
      extent = stroke.outset;
      if (extent > 0) _silhouetteStroke = 2 * extent;
      // The shadows see the stroke's outer edge; an opaque one covers them.
      _covered = fillOpaque && (extent == 0 || stroke.fill.any(isOpaque));
    }
    if (_mode == .none) _covered = fillOpaque;
    final bool filled = fill.any(showsForPaint);
    _castByStroke = _mode != .none && !filled;
    // Letters with neither fill nor stroke draw nothing for a shadow to fall from.
    final bool inkless = _fills.isEmpty && _mode == .none;
    _innerShadows = inkless ? const <CastShadow>[] : inner;
    _dropShadows = inkless ? const <CastShadow>[] : plan.dropShadows;
    _filters = plan.filters;
    _noises = plan.noises;
    _pixel = pixel;
    _glass = plan.glass;
    _glassHasStroke = stroke != null && stroke.outset > 0 && stroke.fill.any(showsForPaint);
    _hasShowingFill = filled;
    _backgroundBlur = plan.backgroundBlur;
    _bounds = ink.inflate(extent + plan.reach() + boundsSlack);
    _placesPaints =
        _glass != null || _noises.isNotEmpty || fill.any(placesPaint) || (stroke?.fill.any(placesPaint) ?? false);
  }

  static KeyedPaint _textStrokePaint(
    Fill layer,
    ui.Rect rect,
    double pixel,
    double width,
    BasicStrokeSettings settings,
  ) {
    final ui.Rect placement = (layer is PatternFill ? PatternPaints.current?.textStrokeInk : null) ?? rect;
    final ui.Paint paint = strokePaint(paintFor(layer, placement, pixel: pixel), width, settings);
    return KeyedPaint(
      key: (
        #stroke,
        layer,
        width,
        placesPaint(layer) ? placement : null,
        pixel,
        settings.dashCap,
        settings.join,
        settings.miterLimit,
        pictureKey(layer, paint),
      ),
      paint: paint,
    );
  }

  /// Where the letters are drawn.
  final ui.Offset at;

  late final List<KeyedPaint> _fills;

  /// Each own color's paint for the decorations of it, and what names it; none when the fill paints them all.
  late final List<(Object, ui.Paint, HexColor)> _decorations;
  List<KeyedPaint> _strokes = const <KeyedPaint>[];
  List<double> _strokeDashes = const <double>[];
  Stroke? _stroke;
  double _strokeWidth = 0;
  late final _StrokeMode _mode;

  /// Whether no fill shows, so the drop shadows are cast by the stroke as drawn.
  bool _castByStroke = false;
  late final List<CastShadow> _dropShadows;
  late final List<CastShadow> _innerShadows;
  late final List<EffectFilter> _filters;
  late final List<Noise> _noises;
  late final double _pixel;
  late final BackgroundBlur? _backgroundBlur;
  late final Glass? _glass;
  late final bool _glassHasStroke;
  late final bool _hasShowingFill;

  /// The box, where a progressive blur's handles are placed.
  late final ui.Rect _box;

  /// The width of a stroke drawn along the outline to reach the stroke's outer edge, or `null` when it doesn't.
  double? _silhouetteStroke;

  /// Whether the layer hides its drop shadows beneath it, so they need no cut.
  bool _covered = false;

  /// Whether a paint or shadow has a blend mode of its own.
  late final bool _ownsBlends;

  /// Everything the plan paints lies within it.
  late final ui.Rect _bounds;

  /// Whether a paint is placed in the box, so the canvas must move to it rather than the letters alone.
  late final bool _placesPaints;

  /// Where this paint draws the letters, and everything it paints lies within.
  ui.Offset _at = ui.Offset.zero;
  ui.Rect _within = ui.Rect.zero;

  /// What this paint casts the shadows from.
  late final _TextShadows _shadows = _TextShadows(this);

  /// Paints the text's layers in a box whose top-left corner is at [offset], faded as one by [opacity] and mixed
  /// with what's below by [blendMode]; its shadows and blurs drawn as [pass] draws them, its background blur blurring
  /// what [below] draws, if anything.
  ///
  /// [glassBelow] supplies the backdrop with lower glass effects omitted. [glassTransform] includes ancestors'
  /// transforms, and [glassHeightMaps] keeps the maps across paints. When this plan paints one group of runs,
  /// [glassGlyphs] has the glass coverage of the full text and the filled glyphs that take a background blur.
  /// [textureOrigin] anchors a separate textured drop shadow.
  void paint(
    ui.Canvas canvas,
    TextGlyphs glyphs,
    ui.Offset offset, {
    double opacity = 1,
    LayerBlendMode blendMode = .passThrough,
    BlurPass pass = .screen,
    BackdropPainter? below,
    BackdropPainter? glassBelow,
    Matrix4? glassTransform,
    GlassHeightMapCache? glassHeightMaps,
    ({TextGlyphs coverage, TextGlyphs? filled})? glassGlyphs,
    ui.Offset Function()? textureOrigin,
  }) {
    if (opacity <= 0) return;
    final _TextGlass? glass = glassBelow == null
        ? null
        : (below: glassBelow, transform: glassTransform, maps: glassHeightMaps, glyphs: glassGlyphs);
    final ui.Rect bounds = _bounds.shift(offset);
    // A layer, rather than faded paints, so a fade reuses the laid-out letters; a normal one keeps its paints' and
    // shadows' blend modes inside it.
    final bool layered = drawsAsLayer(blendMode, opacity, keepsBlends: blendMode == .normal && _ownsBlends);
    if (layered) canvas.saveLayer(bounds, layerPaint(blendMode, opacity));
    if (_filters.isEmpty) {
      _paintLayers(canvas, glyphs, offset, pass: pass, below: below, glass: glass);
    } else {
      final bool separateDrops =
          _dropShadows.isNotEmpty &&
          _filters.any((EffectFilter filter) => filter is TextureFilter && filter.texture.clipToShape);
      if (separateDrops) {
        paintFiltered(
          CanvasDrawing(canvas, (ui.Canvas canvas) => _paintLayers(canvas, glyphs, offset, pass: pass, content: false)),
          _filters,
          _box,
          bounds,
          pass: pass,
          pixel: _pixel,
          shadow: true,
          textureOrigin: textureOrigin?.call() ?? ui.Offset.zero,
        );
      }
      paintFiltered(
        CanvasDrawing(
          canvas,
          (ui.Canvas canvas) =>
              _paintLayers(canvas, glyphs, offset, pass: pass, below: below, glass: glass, drops: !separateDrops),
        ),
        _filters,
        _box.shift(offset),
        bounds,
        pass: pass,
        pixel: _pixel,
        paintCoverage: _dropShadows.isNotEmpty && !separateDrops
            ? null
            : (ui.Canvas canvas) =>
                  _paintCoverage(canvas, glass?.glyphs?.coverage ?? glyphs, at + offset, glass: glass != null),
      );
    }
    if (layered) canvas.restore();
  }

  void _paintCoverage(ui.Canvas canvas, TextGlyphs glyphs, ui.Offset where, {bool glass = false}) {
    final bool filled = glass || _fills.isNotEmpty;
    final KeyedPaint coverage = glass ? _glassMaskPaint : textMaskPaint;
    if (filled) glyphs.draw(canvas, TextGlyphDraw(key: coverage.key, paint: coverage.paint, at: where));
    if (!filled) {
      for (final (_, _, HexColor color) in _decorations) {
        glyphs.draw(
          canvas,
          TextGlyphDraw(
            key: (#coverageDecoration, color),
            paint: textMaskPaint.paint,
            at: where,
            parts: .decoration,
            decorationColor: color,
          ),
        );
      }
    }
    // An inside stroke adds no coverage to letters that are already filled.
    if (_strokes.isEmpty || filled && _mode == .inside || glass && !_glassHasStroke) return;
    canvas.saveLayer(_bounds.shift(where - at), ui.Paint());
    for (final KeyedPaint(:ui.Paint paint) in _strokes) {
      glyphs.draw(
        canvas,
        TextGlyphDraw(
          key: (#coverage, paint.strokeWidth, _strokeDashes),
          paint: ui.Paint.from(paint)
            ..color = coverage.paint.color
            ..shader = null
            ..blendMode = .srcOver,
          at: where,
          dashes: _strokeDashes,
          stroke: _stroke,
        ),
      );
    }
    if (_mode == .inside) _mask(canvas, glyphs, .dstIn, where);
    if (!filled && (_mode == .outside || _mode == .under)) _mask(canvas, glyphs, .dstOut, where);
    canvas.restore();
  }

  void _paintLayers(
    ui.Canvas canvas,
    TextGlyphs glyphs,
    ui.Offset offset, {
    required BlurPass pass,
    BackdropPainter? below,
    _TextGlass? glass,
    bool drops = true,
    bool content = true,
  }) {
    if (_placesPaints && offset != ui.Offset.zero) {
      canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      _paintAt(canvas, glyphs, ui.Offset.zero, pass: pass, below: below, glass: glass, drops: drops, content: content);
      canvas.restore();
    } else {
      // Solid paints need no moved canvas: the letters are drawn where they belong.
      _paintAt(canvas, glyphs, offset, pass: pass, below: below, glass: glass, drops: drops, content: content);
    }
  }

  void _paintAt(
    ui.Canvas canvas,
    TextGlyphs glyphs,
    ui.Offset offset, {
    required BlurPass pass,
    BackdropPainter? below,
    _TextGlass? glass,
    bool drops = true,
    bool content = true,
  }) {
    _at = at + offset;
    _within = _bounds.shift(offset);
    _shadows.glyphs = glyphs;
    final bool intrinsic = glyphs.hasIntrinsicColors;
    for (final CastShadow shadow in drops ? _dropShadows : const <CastShadow>[]) {
      if (_castByStroke) {
        paintStrokeShadow(canvas, _shadows, shadow, bounds: _within, pass: pass);
      } else if (!intrinsic &&
          _covered &&
          (_silhouetteStroke == null || shadow.blur == 0 && shadow.color.opacity == 100) &&
          !(shadow.blur > 0 && pass.exports)) {
        // One shape carries the blur and alpha itself; opaque shapes overlap as their union.
        _shadowInOneGo(canvas, glyphs, shadow);
      } else {
        paintDropShadow(canvas, _shadows, shadow, bounds: _within, pass: pass, covered: _covered);
      }
    }
    if (!content) return;
    final TextGlyphs? blurred = switch (glass?.glyphs) {
      (:final filled, coverage: _) => filled,
      null => _hasShowingFill ? glyphs : null,
    };
    _backdrop(canvas, blurred, offset, pass, below);
    if (_glass case final Glass effect when glass != null) _glassBackdrop(canvas, glyphs, offset, glass, effect);
    if (!intrinsic && _noises.isNotEmpty && (_mode == .none || _mode == .inside) && _decorations.isEmpty) {
      canvas.saveLayer(_within, ui.Paint());
      paintContentWithNoise(
        canvas,
        _noises,
        _box.size,
        _within,
        _pixel,
        (ui.Canvas canvas) => _paintWithinMask(canvas, glyphs, pass: pass, shadows: true),
        paintMask: (ui.Canvas canvas) => _paintWithinMask(canvas, glyphs, pass: pass, shadows: false),
      );
      _mask(canvas, glyphs, .dstIn);
      canvas.restore();
    } else if (_noises.isEmpty) {
      _paintContent(canvas, glyphs, pass: pass, shadows: true);
    } else {
      paintContentWithNoise(
        canvas,
        _noises,
        _box.size,
        _within,
        _pixel,
        (ui.Canvas canvas) => _paintContent(canvas, glyphs, pass: pass, shadows: true),
        paintMask: (ui.Canvas canvas) => _paintContent(canvas, glyphs, pass: pass, shadows: false),
      );
    }
  }

  /// The filled and stroked letters, with their decorations, for the layer or a noise's alpha mask.
  void _paintContent(ui.Canvas canvas, TextGlyphs glyphs, {required BlurPass pass, required bool shadows}) {
    final Iterable<CastShadow> inners = shadows ? _innerShadows : const <CastShadow>[];
    final TextGlyphs? images = glyphs.imageGlyphs;
    if (_glass != null && !_hasShowingFill && images != null) {
      images.draw(canvas, TextGlyphDraw(key: _glassMaskPaint.key, paint: _glassMaskPaint.paint, at: _at));
    }
    if (_mode == .inside && images != null) {
      _paintContent(canvas, glyphs.outlineGlyphs, pass: pass, shadows: shadows);
      if (inners.isNotEmpty) {
        // Neighboring outline strokes can overlap an image's box beneath its artwork.
        canvas.saveLayer(_within, ui.Paint());
        _drawAll(canvas, glyphs.outlineGlyphs, _strokes, dashes: _strokeDashes);
        canvas.saveLayer(_within, ui.Paint()..blendMode = .dstIn);
        images.draw(canvas, TextGlyphDraw(key: textMaskPaint.key, paint: textMaskPaint.paint, at: _at, images: .boxes));
        canvas.restore();
        canvas.restore();
      }
      _drawAll(canvas, images, _fills, parts: _decorations.isEmpty ? .all : .letters);
      _drawDecoration(canvas, images);
      // Images retain their colors and coverage; a text stroke applies only to outline glyphs.
      if (shadows) {
        _shadows.cutGlyphs = images;
        for (final CastShadow shadow in inners) {
          paintInnerShadow(canvas, _shadows, shadow, bounds: _within, pass: pass);
        }
        _shadows.cutGlyphs = null;
      }
      return;
    }
    if (_mode == .inside) {
      // The stroke covers the fill and the letters' edge cuts both at once: cut apart, the edge's pixels would show
      // the fill through the stroke.
      canvas.saveLayer(_within, ui.Paint());
      _paintWithinMask(canvas, glyphs, pass: pass, shadows: shadows);
      _mask(canvas, glyphs, .dstIn);
      canvas.restore();
      return;
    }
    final bool outsideDecoration =
        (_mode == .under || _mode == .outside) && !glyphs.boundsOf(parts: .decoration).isEmpty;
    if (_mode == .under) {
      _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes, parts: outsideDecoration ? .letterOutlines : .all);
    }
    _drawAll(canvas, glyphs, _fills, parts: _decorations.isEmpty ? .all : .letters);
    _drawDecoration(canvas, glyphs);
    for (final CastShadow shadow in inners) {
      paintInnerShadow(canvas, _shadows, shadow, bounds: _within, pass: pass);
    }
    if (_mode == .center) {
      _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes);
    } else if (outsideDecoration) {
      _outsideDecorated(canvas, glyphs);
    } else if (_mode == .outside) {
      canvas.saveLayer(_within, ui.Paint());
      _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes);
      _mask(canvas, glyphs, .dstOut);
      canvas.restore();
    }
  }

  // Resolve letters first. Their resolve rectangle clears the fill knockout for the decoration's later pass.
  void _outsideDecorated(ui.Canvas canvas, TextGlyphs glyphs) {
    final ui.Rect cleared = glyphs.boundsOf(stroke: _stroke, parts: .letterOutlines).shift(_at);
    if (_mode == .outside) {
      canvas.saveLayer(_within, ui.Paint());
      _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes, parts: .letterOutlines);
      _mask(canvas, glyphs, .dstOut);
      canvas.restore();
    }
    canvas.saveLayer(_within, ui.Paint());
    _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes, parts: .decoration);
    canvas.save();
    canvas.clipPath(
      ui.Path()
        ..fillType = .evenOdd
        ..addRect(_within)
        ..addRect(cleared),
      doAntiAlias: false,
    );
    _mask(canvas, glyphs, .dstOut);
    canvas.restore();
    canvas.restore();
  }

  /// Paints before the letters' coverage cuts the layer, keeping paint opacity separate from edge coverage.
  void _paintWithinMask(ui.Canvas canvas, TextGlyphs glyphs, {required BlurPass pass, required bool shadows}) {
    for (final KeyedPaint(:ui.Paint paint) in _fills) {
      canvas.drawRect(_within, paint);
    }
    _drawDecoration(canvas, glyphs);
    if (shadows) {
      for (final CastShadow shadow in _innerShadows) {
        paintInnerShadow(canvas, _shadows, shadow, bounds: _within, pass: pass);
      }
    }
    _drawAll(canvas, glyphs, _strokes, dashes: _strokeDashes);
  }

  /// What's below, blurred within the text's box as a background blur blurs it, under the letters alone.
  void _backdrop(ui.Canvas canvas, TextGlyphs? glyphs, ui.Offset offset, BlurPass pass, BackdropPainter? below) {
    final BackgroundBlur? blur = _backgroundBlur;
    if (blur == null || below == null || glyphs == null) return;
    final ui.Rect box = _box.shift(offset);
    canvas.saveLayer(_within, ui.Paint());
    paintBackdrop(
      canvas,
      (ui.Canvas canvas) {
        canvas
          ..save()
          ..translate(offset.dx, offset.dy);
        below(canvas);
        canvas.restore();
      },
      box: box,
      outline: () => ui.Path()..addRect(box),
      pass: pass,
      blur: blur,
    );
    _mask(canvas, glyphs, .dstIn);
    canvas.restore();
  }

  void _glassBackdrop(ui.Canvas canvas, TextGlyphs glyphs, ui.Offset offset, _TextGlass glass, Glass effect) {
    final TextGlyphs coverage = glass.glyphs?.coverage ?? glyphs;
    final ui.Rect bounds = coverage.boundsOf(stroke: _glassHasStroke ? _stroke : null).shift(_at);
    if (bounds.isEmpty) return;
    paintGlass(
      canvas,
      effect,
      box: _box.shift(offset),
      cornerRadius: const CornerRadius.all(0),
      below: (ui.Canvas under) {
        under
          ..save()
          ..translate(offset.dx, offset.dy);
        glass.below(under);
        under.restore();
      },
      pixel: _pixel,
      transform: glass.transform ?? Matrix4.fromFloat64List(canvas.getTransform()),
      paintCoverage: (ui.Canvas mask) => _paintCoverage(mask, coverage, _at, glass: true),
      paintRelief: _glassHasStroke || coverage.hasIntrinsicColors
          ? (ui.Canvas mask) => coverage.draw(
              mask,
              TextGlyphDraw(key: _glassMaskPaint.key, paint: _glassMaskPaint.paint, at: _at, images: .boxes),
            )
          : null,
      coverageBounds: bounds,
      heightMaps: glass.maps,
    );
  }

  void _drawAll(
    ui.Canvas canvas,
    TextGlyphs glyphs,
    List<KeyedPaint> paints, {
    List<double> dashes = const <double>[],
    TextParts parts = .all,
  }) {
    for (final KeyedPaint(:Object key, :ui.Paint paint, :bool sampleCoverage) in paints) {
      final Stroke? stroke = paint.style == ui.PaintingStyle.stroke ? _stroke : null;
      TextGlyphDraw drawing(ui.Paint brush, Object paintKey) =>
          TextGlyphDraw(key: paintKey, paint: brush, at: _at, dashes: dashes, parts: parts, stroke: stroke);

      final PixelGrid? grid = sampleCoverage
          ? PixelGrid.over(canvas, glyphs.boundsOf(parts: parts).shift(_at).inflate(_pixel), pixel: _pixel)
          : null;
      if (grid == null) {
        glyphs.draw(canvas, drawing(paint, key));
        continue;
      }
      final ui.Paint source = ui.Paint.from(paint)..blendMode = .srcOver;
      final TextGlyphDraw sampled = drawing(source, (#samples, key));
      if (glyphs is LaidOutTextGlyphs && glyphs.hasIntrinsicColors) {
        grid.paintWithCoverageSamples(
          CanvasDrawing(canvas, (ui.Canvas target) => glyphs.drawWithoutImages(target, sampled)),
          paint.blendMode,
        );
        glyphs.drawImages(canvas, drawing(paint, key), pixel: _pixel);
      } else {
        grid.paintWithCoverageSamples(
          CanvasDrawing(canvas, (ui.Canvas target) => glyphs.draw(target, sampled)),
          paint.blendMode,
        );
      }
    }
  }

  /// The decorations of a color of their own, each in it, over the fill.
  void _drawDecoration(ui.Canvas canvas, TextGlyphs glyphs) {
    for (final (Object key, ui.Paint paint, HexColor color) in _decorations) {
      glyphs.draw(canvas, TextGlyphDraw(key: key, paint: paint, at: _at, parts: .decoration, decorationColor: color));
    }
  }

  /// [shadow] drawn as the letters and the stroke's outer edge in its own paint, blurred by a mask.
  void _shadowInOneGo(ui.Canvas canvas, TextGlyphs glyphs, CastShadow shadow) {
    final ui.Offset shifted = _at + shadow.offset;
    final ui.Paint paint = shadowPaint(shadow);
    glyphs.draw(canvas, TextGlyphDraw(key: (#shadow, shadow.color, shadow.blur), paint: paint, at: shifted));
    final double? width = _silhouetteStroke;
    if (width != null) {
      glyphs.draw(
        canvas,
        TextGlyphDraw(
          key: (#shadowStroke, shadow.color, width),
          paint: _strokePaint(paint.color, width),
          at: shifted,
          stroke: _stroke,
        ),
      );
    }
  }

  /// The letters and the stroke's outer edge, in [color].
  void _silhouette(
    ui.Canvas canvas,
    TextGlyphs glyphs,
    ui.Color color,
    ui.BlendMode mode,
    ui.Offset where, {
    bool hard = false,
  }) {
    glyphs.draw(
      canvas,
      TextGlyphDraw(
        key: (#shape, color, mode),
        paint: ui.Paint()
          ..color = color
          ..blendMode = mode,
        at: where,
        images: hard ? .hardAlpha : .artwork,
      ),
    );
    final double? width = _silhouetteStroke;
    if (width != null) {
      glyphs.draw(
        canvas,
        TextGlyphDraw(
          key: (#shapeStroke, color, mode, width),
          paint: _strokePaint(color, width)..blendMode = mode,
          at: where,
          stroke: _stroke,
        ),
      );
    }
  }

  /// Cuts what is drawn to outside the letters ([ui.BlendMode.dstOut]) or within them ([ui.BlendMode.dstIn]);
  /// blending only touches where letters are drawn, so keeping what's within takes a layer of the letters.
  void _mask(ui.Canvas canvas, TextGlyphs glyphs, ui.BlendMode mode, [ui.Offset? where]) {
    final ui.Offset at = where ?? _at;
    final KeyedPaint(:Object key, :ui.Paint paint) = textMaskPaint;
    if (mode == .dstIn) {
      canvas.saveLayer(_within, ui.Paint()..blendMode = mode);
      glyphs.draw(canvas, TextGlyphDraw(key: key, paint: paint, at: at));
      canvas.restore();
      return;
    }
    glyphs.draw(
      canvas,
      TextGlyphDraw(key: (#shape, const ui.Color(0xFF000000), mode), paint: ui.Paint()..blendMode = mode, at: at),
    );
  }

  /// [color] stroking the letters' outline [width] wide, with sharp corners.
  static ui.Paint _strokePaint(ui.Color color, double width) => strokePaint(ui.Paint()..color = color, width);
}

/// A text's letters and stroke, which its shadows are cast from, as one paint of the plan draws [glyphs].
final class _TextShadows implements SilhouetteCaster, StrokeCaster {
  _TextShadows(this._plan);

  final TextPaintPlan _plan;

  /// The letters this paint draws.
  late TextGlyphs glyphs;

  /// A subset to clip to, while the blurred silhouette still includes every glyph.
  TextGlyphs? cutGlyphs;

  @override
  bool get recolors => !glyphs.hasIntrinsicColors;

  @override
  ui.Path? get around => null;

  ui.Offset _moved(CastShadow shadow) => _plan._at + shadow.offset;

  @override
  void paintBlurred(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  }) {
    final ui.Offset shifted = _moved(shadow);
    pass.paint(
      canvas,
      blur: shadow.blur,
      sigma: shadow.sigma,
      bounds: bounds,
      paint: paint,
      draw: (ui.Canvas canvas) => _plan._silhouette(canvas, glyphs, color, .srcOver, shifted, hard: !recolors),
    );
  }

  /// Within the letters and the stroke's outer edge, or outside them.
  @override
  void cut(ui.Canvas canvas, ui.BlendMode mode) {
    const ui.Color black = ui.Color(0xFF000000);
    if (mode != .dstIn) return _plan._silhouette(canvas, cutGlyphs ?? glyphs, black, mode, _plan._at, hard: !recolors);
    canvas.saveLayer(_plan._within, ui.Paint()..blendMode = mode);
    _plan._silhouette(canvas, cutGlyphs ?? glyphs, black, .srcOver, _plan._at, hard: !recolors);
    canvas.restore();
  }

  @override
  void paintStroke(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  }) {
    final ui.Offset shifted = _moved(shadow);
    final BasicStrokeSettings settings = _plan._stroke!.drawnSettings;
    final double width = _plan._strokeWidth;
    pass.paint(
      canvas,
      blur: shadow.blur,
      sigma: shadow.sigma,
      bounds: bounds,
      paint: paint,
      draw: (ui.Canvas canvas) {
        glyphs.draw(
          canvas,
          TextGlyphDraw(
            key: (#strokeShape, color, width, settings.dashCap, settings.join, settings.miterLimit),
            paint: strokePaint(ui.Paint()..color = color, width, settings),
            at: shifted,
            dashes: _plan._strokeDashes,
            stroke: _plan._stroke,
          ),
        );
        if (_plan._mode == .inside) _plan._mask(canvas, glyphs, .dstIn, shifted);
        if (_plan._mode == .outside) _plan._mask(canvas, glyphs, .dstOut, shifted);
      },
    );
  }

  /// Outside the letters, the stroke left out.
  @override
  void cutShape(ui.Canvas canvas) => _plan._mask(canvas, glyphs, .dstOut);
}
