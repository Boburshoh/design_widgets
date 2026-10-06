import 'dart:ui' as ui;

import 'effect.dart';
import 'fill.dart';
import 'paints.dart';
import 'stroke.dart';

/// The letters of a text, drawn with any paint: laid-out paragraphs, or outlines.
abstract interface class TextGlyphs {
  /// Draws the letters with [paint] at [at]. [key] names what [paint] draws, so an alike paint can reuse the work.
  void draw(ui.Canvas canvas, Object key, ui.Paint paint, ui.Offset at);
}

/// How the stroke is drawn around the letters.
enum _StrokeMode { none, under, center, outside, inside }

/// Paints a text's fill, stroke and effects in order: drop shadows, the fill, inner shadows, then the stroke over
/// them; then all of it blurred by its layer blurs.
final class TextPaintPlan {
  /// Plans the painting of letters drawn at [at] in a box of [box], whose ink lies within [ink].
  TextPaintPlan({
    required ui.Size box,
    required this.at,
    required ui.Rect ink,
    required List<Fill> fill,
    required Stroke? stroke,
    required List<TextEffect> effects,
  }) {
    final ui.Rect rect = ui.Offset.zero & box;
    _box = rect;
    _fills = <(Object, ui.Paint)>[for (final Fill layer in fill.reversed) fillPaint(layer, box)];
    final bool fillOpaque = fill.any(isOpaque);
    final List<TextInnerShadow> inner = effects.isEmpty
        ? const <TextInnerShadow>[]
        : <TextInnerShadow>[
            for (final TextEffect e in effects.reversed)
              if (e is TextInnerShadow) e,
          ];
    _innerShadows = inner;

    double extent = 0;
    if (stroke == null || stroke.weight == 0 || stroke.fill.isEmpty) {
      _mode = .none;
    } else {
      final double w = stroke.weight;
      // Outside and inside strokes are drawn twice as wide, then cut to one side of the outline.
      final double width = stroke.align == .center ? w : 2 * w;
      _mode = switch (stroke.align) {
        .center => .center,
        // An opaque fill hides the stroke's inner half, so drawn beneath it no cut is needed.
        .outside when fillOpaque && inner.isEmpty => .under,
        .outside => .outside,
        .inside => .inside,
      };
      _strokes = <(Object, ui.Paint)>[
        for (final Fill layer in stroke.fill.reversed)
          ((#stroke, layer, width, _placed(layer, box)), _stroking(paintFor(layer, rect), width)),
      ];
      extent = stroke.outset;
      if (extent > 0) _silhouetteStroke = 2 * extent;
      // The shadows see the stroke's outer edge; an opaque one covers them.
      _covered = fillOpaque && (extent == 0 || stroke.fill.any(isOpaque));
    }
    if (_mode == .none) _covered = fillOpaque;

    _dropShadows = effects.isEmpty
        ? const <TextDropShadow>[]
        : <TextDropShadow>[
            for (final TextEffect e in effects.reversed)
              if (e is TextDropShadow) e,
          ];
    _blurs = layerBlursOf(effects);
    _bounds = ink.inflate(extent + effectsReach(effects) + 1);
    _placesPaints = !fill.every(_isSolid) || !(stroke?.fill.every(_isSolid) ?? true);
  }

  /// The paint of the fill [layer] in a box of [box], and what names it.
  static (Object, ui.Paint) fillPaint(Fill layer, ui.Size box) =>
      ((#fill, layer, _placed(layer, box)), paintFor(layer, ui.Offset.zero & box));

  /// The letters' shape in black, and what names it.
  static final (Object, ui.Paint) maskPaint = (
    (#shape, const ui.Color(0xFF000000), ui.BlendMode.srcOver),
    ui.Paint()..color = const ui.Color(0xFF000000),
  );

  /// Where the letters are drawn.
  final ui.Offset at;

  late final List<(Object, ui.Paint)> _fills;
  List<(Object, ui.Paint)> _strokes = const <(Object, ui.Paint)>[];
  late final _StrokeMode _mode;
  late final List<TextDropShadow> _dropShadows;
  late final List<TextInnerShadow> _innerShadows;
  late final List<LayerBlur> _blurs;

  /// The box, where a progressive blur's handles are placed.
  late final ui.Rect _box;

  /// The width of a stroke drawn along the outline to reach the stroke's outer edge, or `null` when it doesn't.
  double? _silhouetteStroke;

  /// Whether the layer hides its drop shadows beneath it, so they need no cut.
  bool _covered = false;

  /// Everything the plan paints lies within it.
  late final ui.Rect _bounds;

  /// Whether a paint is placed in the box, so the canvas must move to it rather than the letters alone.
  late final bool _placesPaints;

  /// Where this paint draws the letters, and everything it paints lies within.
  ui.Offset _at = ui.Offset.zero;
  ui.Rect _within = ui.Rect.zero;

  /// Paints the text's layers in a box whose top-left corner is at [offset], faded as one by [opacity].
  void paint(ui.Canvas canvas, TextGlyphs glyphs, ui.Offset offset, {double opacity = 1}) {
    if (opacity <= 0) return;
    final ui.Rect bounds = _bounds.shift(offset);
    // A layer, rather than faded paints, so a fade reuses the laid-out letters.
    if (opacity < 1) canvas.saveLayer(bounds, fadePaint(opacity));
    if (_blurs.isEmpty) {
      _paintLayers(canvas, glyphs, offset);
    } else {
      paintLayerBlurred(canvas, _blurs, _box.shift(offset), bounds, () => _paintLayers(canvas, glyphs, offset));
    }
    if (opacity < 1) canvas.restore();
  }

  void _paintLayers(ui.Canvas canvas, TextGlyphs glyphs, ui.Offset offset) {
    if (_placesPaints && offset != ui.Offset.zero) {
      canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      _paintAt(canvas, glyphs, ui.Offset.zero);
      canvas.restore();
    } else {
      // Solid paints need no moved canvas: the letters are drawn where they belong.
      _paintAt(canvas, glyphs, offset);
    }
  }

  void _paintAt(ui.Canvas canvas, TextGlyphs glyphs, ui.Offset offset) {
    _at = at + offset;
    _within = _bounds.shift(offset);
    for (final TextDropShadow shadow in _dropShadows) {
      _dropShadow(canvas, glyphs, shadow);
    }
    if (_mode == .under) _drawAll(canvas, glyphs, _strokes);
    _drawAll(canvas, glyphs, _fills);
    for (final TextInnerShadow shadow in _innerShadows) {
      _innerShadow(canvas, glyphs, shadow);
    }
    if (_mode == .center) {
      _drawAll(canvas, glyphs, _strokes);
    } else if (_mode == .outside || _mode == .inside) {
      canvas.saveLayer(_within, ui.Paint());
      _drawAll(canvas, glyphs, _strokes);
      _mask(canvas, glyphs, _mode == .outside ? .dstOut : .dstIn);
      canvas.restore();
    }
  }

  void _drawAll(ui.Canvas canvas, TextGlyphs glyphs, List<(Object, ui.Paint)> paints) {
    for (final (Object key, ui.Paint paint) in paints) {
      glyphs.draw(canvas, key, paint, _at);
    }
  }

  void _dropShadow(ui.Canvas canvas, TextGlyphs glyphs, TextDropShadow shadow) {
    final ui.Offset shifted = _at.translate(shadow.position.x, shadow.position.y);
    final bool single = _silhouetteStroke == null;
    if (_covered && (single || shadow.blur == 0 && shadow.color.opacity == 100)) {
      // One shape carries the blur and alpha itself; opaque shapes overlap as their union.
      final ui.Paint paint = shadowPaint(shadow);
      glyphs.draw(canvas, (#shadow, shadow.color, shadow.blur), paint, shifted);
      final double? width = _silhouetteStroke;
      if (width != null) {
        glyphs.draw(canvas, (#shadowStroke, shadow.color, width), _strokePaint(paint.color, width), shifted);
      }
      return;
    }
    if (!_covered) canvas.saveLayer(_within, ui.Paint());
    final ui.Paint layer = fadePaint(shadow.color.opacity / 100);
    if (shadow.blur > 0) layer.imageFilter = shadowBlur(shadow);
    canvas.saveLayer(_within, layer);
    _silhouette(canvas, glyphs, shadow.color.toColor().withValues(alpha: 1), .srcOver, shifted);
    canvas.restore();
    if (!_covered) {
      // A see-through layer doesn't show its own shadow through it.
      _silhouette(canvas, glyphs, const ui.Color(0xFF000000), .dstOut, _at);
      canvas.restore();
    }
  }

  void _innerShadow(ui.Canvas canvas, TextGlyphs glyphs, TextInnerShadow shadow) {
    canvas.saveLayer(_within, ui.Paint());
    canvas.drawRect(_within, ui.Paint()..color = shadow.color.toColor());
    final ui.Paint hole = ui.Paint()..blendMode = .dstOut;
    if (shadow.blur > 0) hole.imageFilter = shadowBlur(shadow);
    canvas.saveLayer(_within, hole);
    final ui.Offset shifted = _at.translate(shadow.position.x, shadow.position.y);
    _silhouette(canvas, glyphs, const ui.Color(0xFF000000), .srcOver, shifted);
    canvas.restore();
    // Within the letters and the stroke's outer edge.
    canvas.saveLayer(_within, ui.Paint()..blendMode = .dstIn);
    _silhouette(canvas, glyphs, const ui.Color(0xFF000000), .srcOver, _at);
    canvas.restore();
    canvas.restore();
  }

  /// The letters and the stroke's outer edge, in [color].
  void _silhouette(ui.Canvas canvas, TextGlyphs glyphs, ui.Color color, ui.BlendMode mode, ui.Offset where) {
    glyphs.draw(
      canvas,
      (#shape, color, mode),
      ui.Paint()
        ..color = color
        ..blendMode = mode,
      where,
    );
    final double? width = _silhouetteStroke;
    if (width != null) {
      glyphs.draw(canvas, (#shapeStroke, color, mode, width), _strokePaint(color, width)..blendMode = mode, where);
    }
  }

  /// Cuts what is drawn to outside the letters ([ui.BlendMode.dstOut]) or within them ([ui.BlendMode.dstIn]);
  /// blending only touches where letters are drawn, so keeping what's within takes a layer of the letters.
  void _mask(ui.Canvas canvas, TextGlyphs glyphs, ui.BlendMode mode) {
    final (Object key, ui.Paint paint) = maskPaint;
    if (mode == .dstIn) {
      canvas.saveLayer(_within, ui.Paint()..blendMode = mode);
      glyphs.draw(canvas, key, paint, _at);
      canvas.restore();
      return;
    }
    glyphs.draw(canvas, (#shape, const ui.Color(0xFF000000), mode), ui.Paint()..blendMode = mode, _at);
  }

  static ui.Paint _strokePaint(ui.Color color, double width) => _stroking(ui.Paint()..color = color, width);

  /// [paint] set to stroke the letters' outline [width] wide, with sharp corners.
  static ui.Paint _stroking(ui.Paint paint, double width) => paint
    ..style = .stroke
    ..strokeWidth = width
    ..strokeJoin = .miter
    ..strokeMiterLimit = 4;

  /// A gradient is placed in the box, so its paint changes with the box's size; a solid color doesn't.
  static ui.Size? _placed(Fill layer, ui.Size box) => layer is SolidFill ? null : box;

  static bool _isSolid(Fill layer) => layer is SolidFill;
}
