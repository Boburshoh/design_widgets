import 'dart:math' as math;
import 'dart:ui' as ui;

import 'blur_quality.dart';
import 'draw_commands.dart';
import 'effect_plan.dart';
import 'effect_reach.dart' show boundsSlack;
import 'paints.dart' show fadePaint;
import 'shape_geometry.dart' show outsideOf;

/// [shadow]'s color, blurred by a mask when it has a blur: the screen's blur.
ui.Paint shadowPaint(CastShadow shadow) {
  final ui.Paint paint = ui.Paint()
    ..color = shadow.color.toColor()
    ..blendMode = shadow.canvasBlendMode;
  if (shadow.blur > 0) paint.maskFilter = .blur(.normal, shadow.sigma);
  return paint;
}

/// What drop and inner shadows are cast from when they're drawn from what a layer paints, rather than grown from its
/// outline: a text's letters, a frame's or group's layers. [paintDropShadow] and [paintInnerShadow] draw from it.
abstract interface class SilhouetteCaster {
  /// Whether it paints itself in any one color it's given; otherwise a color filter tints its own paint.
  bool get recolors;

  /// Paints its silhouette on [canvas], moved by [shadow]'s position, in [color] when it [recolors], blurred as [pass]
  /// blurs [shadow]'s blur within [bounds], into a layer put down by [paint].
  void paintBlurred(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  });

  /// Cuts what's drawn on [canvas] to outside its silhouette ([ui.BlendMode.dstOut]) or within it
  /// ([ui.BlendMode.dstIn]), where it lies.
  void cut(ui.Canvas canvas, ui.BlendMode mode);
}

/// Coverage drawn by a picture and cut to the layer it paints.
final class PaintedSilhouette implements SilhouetteCaster {
  /// Keeps the drawing of the mask over [bounds].
  const PaintedSilhouette(this.bounds, this.draw, {this._inner = false});

  /// The area the mask occupies.
  final ui.Rect bounds;

  /// Draws the mask in its unshifted position.
  final void Function(ui.Canvas) draw;

  final bool _inner;

  @override
  bool get recolors => false;

  @override
  void cut(ui.Canvas canvas, ui.BlendMode mode) {
    canvas.saveLayer(bounds, ui.Paint()..blendMode = mode);
    draw(canvas);
    canvas.restore();
  }

  @override
  void paintBlurred(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  }) {
    final double spread = _inner ? -shadow.spread : shadow.spread;
    // The shifted mask can extend past the inner shadow's output. Keep those samples so the blur cannot turn the
    // capture's edge into a shadow inside the shape.
    final ui.Rect sampleBounds = _inner && shadow.blur > 0 && pass.exports
        ? bounds.inflate(blurCut(shadow.blur) + pass.pixel + spread.abs())
        : bounds;
    pass.paint(
      canvas,
      blur: shadow.blur,
      sigma: shadow.sigma,
      bounds: sampleBounds,
      paint: paint,
      draw: (ui.Canvas canvas) {
        final ui.ImageFilter? grow = switch (spread) {
          > 0 => ui.ImageFilter.dilate(radiusX: spread, radiusY: spread),
          < 0 => ui.ImageFilter.erode(radiusX: -spread, radiusY: -spread),
          _ => null,
        };
        canvas.save();
        if (grow != null) canvas.saveLayer(sampleBounds, ui.Paint()..imageFilter = grow);
        canvas.translate(shadow.offset.dx, shadow.offset.dy);
        draw(canvas);
        if (grow != null) canvas.restore();
        canvas.restore();
      },
    );
  }
}

/// What a drop shadow is cast from when no fill shows: a stroke as drawn, its dashes and joins. [paintStrokeShadow]
/// draws from it.
abstract interface class StrokeCaster {
  /// Whether it paints itself in any one color it's given; otherwise a color filter tints its own paint.
  bool get recolors;

  /// Everything around the layer's shape, when that's a path: where the shadow shows, clipped to rather than cut out.
  ui.Path? get around;

  /// Paints the stroke on [canvas], moved by [shadow]'s position, in [color] when it [recolors], blurred as [pass]
  /// blurs [shadow]'s blur within [bounds], into a layer put down by [paint].
  void paintStroke(
    ui.Canvas canvas,
    CastShadow shadow, {
    required BlurPass pass,
    required ui.Rect bounds,
    required ui.Paint paint,
    required ui.Color color,
  });

  /// Cuts what's drawn on [canvas] to outside the layer's shape, the stroke left out: when there's nothing [around].
  void cutShape(ui.Canvas canvas);
}

/// The paint a caster's blurred layer of [shadow] is put down with: faded to its alpha over its own color, or tinted.
ui.Paint _tint(bool recolors, CastShadow shadow) => recolors
    ? fadePaint(shadow.color.opacity / 100)
    : (ui.Paint()..colorFilter = ui.ColorFilter.mode(shadow.color.toColor(), .srcIn));

ui.Color _opaque(CastShadow shadow) => shadow.color.toColor().withValues(alpha: 1);

/// Paints drop [shadow] of [caster] on [canvas], everything within [bounds], blurred as [pass] blurs, mixed by
/// [blendMode], the shadow's own unless given. A [covered] one lies wholly beneath the layer, so it needs no cut;
/// otherwise it's drawn in a layer of its own and cut out of the see-through layer unless it shows behind it
/// ([knocksOut] says otherwise).
void paintDropShadow(
  ui.Canvas canvas,
  SilhouetteCaster caster,
  CastShadow shadow, {
  required ui.Rect bounds,
  required BlurPass pass,
  bool covered = false,
  ui.BlendMode? blendMode,
  bool? knocksOut,
}) {
  // The outermost layer carries the shadow's blend mode out to what's below.
  final ui.BlendMode mode = blendMode ?? shadow.canvasBlendMode;
  if (!covered) canvas.saveLayer(bounds, ui.Paint()..blendMode = mode);
  final ui.Paint layer = _tint(caster.recolors, shadow);
  if (covered) layer.blendMode = mode;
  caster.paintBlurred(canvas, shadow, pass: pass, bounds: bounds, paint: layer, color: _opaque(shadow));
  if (covered) return;
  // A see-through layer doesn't show its own shadow through it, unless told to.
  if (knocksOut ?? !shadow.showBehind) caster.cut(canvas, .dstOut);
  canvas.restore();
}

/// Paints inner [shadow] of [caster] on [canvas], everything within [bounds], blurred as [pass] blurs: its color
/// everywhere but the silhouette moved and blurred, kept within the silhouette, mixed by [blendMode], the shadow's own
/// unless given.
void paintInnerShadow(
  ui.Canvas canvas,
  SilhouetteCaster caster,
  CastShadow shadow, {
  required ui.Rect bounds,
  required BlurPass pass,
  ui.BlendMode? blendMode,
}) {
  canvas
    ..saveLayer(bounds, ui.Paint()..blendMode = blendMode ?? shadow.canvasBlendMode)
    ..drawRect(bounds, ui.Paint()..color = shadow.color.toColor());
  caster.paintBlurred(
    canvas,
    shadow,
    pass: pass,
    bounds: bounds,
    paint: ui.Paint()..blendMode = .dstOut,
    color: const ui.Color(0xFF000000),
  );
  caster.cut(canvas, .dstIn);
  canvas.restore();
}

/// Paints drop [shadow] on [canvas] as [caster]'s stroke casts it when no fill shows, its dashes and joins and all,
/// everything within [bounds], blurred as [pass] blurs; unless shown behind, it doesn't show within the layer's
/// shape, though it does through the stroke's gaps.
void paintStrokeShadow(
  ui.Canvas canvas,
  StrokeCaster caster,
  CastShadow shadow, {
  required ui.Rect bounds,
  required BlurPass pass,
}) {
  final ui.Path? around = caster.around;
  final ui.Paint layer = _tint(caster.recolors, shadow);
  if (around != null) {
    canvas.save();
    if (!shadow.showBehind) canvas.clipPath(around);
    layer.blendMode = shadow.canvasBlendMode;
  } else {
    canvas.saveLayer(bounds, ui.Paint()..blendMode = shadow.canvasBlendMode);
  }
  caster.paintStroke(canvas, shadow, pass: pass, bounds: bounds, paint: layer, color: _opaque(shadow));
  if (around == null && !shadow.showBehind) caster.cutShape(canvas);
  canvas.restore();
}

/// A shape's drop and inner shadows, grown from its outline: each a path in its color, blurred by a mask, or apart
/// from the canvas as an export blurs. Unless it shows behind, a drop shadow doesn't show within the shape's
/// silhouette where the shape is see-through. An open outline's are cast by its stroke alone
/// ([OutlineShadows.ofStroke]).
final class OutlineShadows {
  /// The shadows of [effects], cast from [silhouette], a closed outline's outer edge with its stroke, whose bounds are
  /// [silhouetteRect]; [grown] makes that edge grown by a spread. Each is blurred as [pass] draws blurs.
  factory OutlineShadows({
    required EffectPlan effects,
    required ui.Path silhouette,
    required ui.Rect silhouetteRect,
    required ui.Path Function(double spread) grown,
    required BlurPass pass,
  }) {
    final List<DrawCommand> drops = <DrawCommand>[
      for (final CastShadow shadow in effects.dropShadows)
        _command(grown(shadow.spread).shift(shadow.offset), shadow, pass),
    ];
    // A hard shadow at the silhouette's own position needs positive spread to draw inside it.
    final List<CastShadow> inners = <CastShadow>[
      for (final CastShadow shadow in effects.innerShadows)
        if (shadow.offset != ui.Offset.zero || shadow.blur != 0 || shadow.spread > 0) shadow,
    ];
    final ui.Rect bounds = silhouetteRect.inflate(_reachOf(effects.dropShadows) + boundsSlack);
    return OutlineShadows._(
      drops: effects.dropShadows,
      inners: inners,
      dropCommands: drops,
      bounds: bounds,
      knockOut: drops.isEmpty ? null : outsideOf(silhouette, bounds),
      innerCommands: <DrawCommand>[
        for (final CastShadow shadow in inners)
          _command(_innerShadow(shadow, silhouette, silhouetteRect, grown), shadow, pass),
      ],
      innerClip: silhouette,
    );
  }

  /// An open outline's [drops], each of no spread, all cast by its stroke as drawn, whose bounds are [silhouetteRect]:
  /// none is grown from the outline or hidden within it, and nothing is cast within it.
  factory OutlineShadows.ofStroke({required List<CastShadow> drops, required ui.Rect silhouetteRect}) {
    assert(drops.every((CastShadow s) => s.spread == 0), 'a spread grows an outline, which an open one has none of');
    return OutlineShadows._(
      drops: drops,
      inners: const <CastShadow>[],
      dropCommands: const <DrawCommand>[],
      bounds: silhouetteRect.inflate(_reachOf(drops) + boundsSlack),
      knockOut: null,
      innerCommands: const <DrawCommand>[],
      innerClip: null,
    );
  }

  OutlineShadows._({
    required this.drops,
    required this.inners,
    required this.dropCommands,
    required this.bounds,
    required this.knockOut,
    required this.innerCommands,
    required this.innerClip,
  });

  /// The drop shadows, the bottommost first.
  final List<CastShadow> drops;

  /// The shadows cast inside the silhouette.
  final List<CastShadow> inners;

  /// What draws each of [drops] grown from the outline; none where the stroke casts them all.
  final List<DrawCommand> dropCommands;

  /// The silhouette and everything its drop shadows paint.
  final ui.Rect bounds;

  /// Everything around the silhouette within [bounds]: a drop shadow is clipped to it, so a see-through layer doesn't
  /// show its own; null without drop shadows, or around an open outline.
  final ui.Path? knockOut;

  /// What draws each inner shadow, the bottommost first.
  final List<DrawCommand> innerCommands;

  /// What the inner shadows are clipped to: the silhouette; null for an open outline, which casts none.
  final ui.Path? innerClip;

  /// How far past the silhouette the farthest of [drops] paints.
  static double _reachOf(List<CastShadow> drops) {
    double reach = 0;
    for (final CastShadow shadow in drops) {
      reach = math.max(reach, shadow.reach());
    }
    return reach;
  }

  /// [path] in [shadow]'s color, blurred by its blur as [pass] draws blurs.
  static DrawCommand _command(ui.Path path, CastShadow shadow, BlurPass pass) =>
      shadow.blur > 0 && pass.exports ? BlurredCommand(path, shadow, pass) : PathCommand(path, shadowPaint(shadow));

  /// The outside of [shadow]'s hole, the silhouette shrunk by its spread and moved.
  static ui.Path _innerShadow(
    CastShadow shadow,
    ui.Path silhouette,
    ui.Rect silhouetteRect,
    ui.Path Function(double spread) grown,
  ) {
    final ui.Path hole = grown(-shadow.spread);
    // Spread past the middle leaves no hole: the whole silhouette is in shadow.
    if (hole.getBounds().isEmpty) return silhouette;
    return outsideOf(hole.shift(shadow.offset), silhouetteRect.inflate(shadow.reach() + boundsSlack));
  }

  /// Paints the drop shadows on [canvas], each clipped to [clip] unless it shows behind; with a [stroke], those of no
  /// spread are cast by the stroke as drawn instead, within [bounds] and blurred as [pass] blurs.
  void paintDrops(
    ui.Canvas canvas, {
    required ui.Path? clip,
    StrokeCaster? stroke,
    required ui.Rect bounds,
    required BlurPass pass,
    void Function(ui.Canvas canvas, CastShadow shadow, void Function(ui.Canvas canvas) draw)? filter,
  }) {
    if (filter != null) {
      for (final (int i, CastShadow shadow) in drops.indexed) {
        filter(canvas, shadow, (ui.Canvas canvas) {
          if (stroke != null && shadow.spread == 0) {
            paintStrokeShadow(canvas, stroke, shadow, bounds: bounds, pass: pass);
          } else {
            dropCommands[i].drawWithin(canvas, shadow.showBehind ? null : clip);
          }
        });
      }
      return;
    }
    if (stroke != null) {
      for (final (int i, CastShadow shadow) in drops.indexed) {
        // A spread grows the outline, so a spread shadow is the outline's, as when a fill shows.
        if (shadow.spread == 0) {
          paintStrokeShadow(canvas, stroke, shadow, bounds: bounds, pass: pass);
        } else {
          dropCommands[i].drawWithin(canvas, shadow.showBehind ? null : clip);
        }
      }
    } else if (clip == null || !drops.any((CastShadow s) => s.showBehind)) {
      drawAll(canvas, dropCommands, clip: clip);
    } else {
      for (final (int i, CastShadow shadow) in drops.indexed) {
        dropCommands[i].drawWithin(canvas, shadow.showBehind ? null : clip);
      }
    }
  }

  /// Paints the inner shadows on [canvas], within the silhouette.
  void paintInners(ui.Canvas canvas) => drawAll(canvas, innerCommands, clip: innerClip);
}
