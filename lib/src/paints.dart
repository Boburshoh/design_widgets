import 'dart:ui' as ui;

import 'effect.dart';
import 'fill.dart';

/// [fill] as a paint; gradient handles resolve against [bounds]: the box, never a stroke band.
ui.Paint paintFor(Fill fill, ui.Rect bounds) {
  final ui.Paint paint = ui.Paint();
  switch (fill) {
    case SolidFill(:final color):
      paint.color = color.toColor();
    case LinearGradientFill(:final begin, :final end, :final stops, :final opacity):
      assert(stops.length >= 2, 'LinearGradientFill needs at least two stops');
      final List<GradientStop> sorted = _sorted(stops);
      paint.shader = ui.Gradient.linear(_point(begin, bounds), _point(end, bounds), _colors(sorted, opacity), <double>[
        for (final GradientStop s in sorted) s.position / 100,
      ]);
    case RadialGradientFill(:final center, :final end, :final width, :final stops, :final opacity):
      assert(stops.length >= 2, 'RadialGradientFill needs at least two stops');
      final List<GradientStop> sorted = _sorted(stops);
      final ui.Offset origin = _point(center, bounds);
      final ui.Offset axisA = _point(end, bounds) - origin;
      final ui.Offset axisB = _point(width, bounds) - origin;
      // A unit circle mapped so (1, 0) lands on end and (0, 1) on width.
      // Collinear axes have no area: use the last stop's color, as SVG does.
      if ((axisA.dx * axisB.dy - axisA.dy * axisB.dx).abs() < 1e-9) {
        paint.color = _colors(<GradientStop>[sorted.last], opacity).single;
      } else {
        paint.shader = ui.Gradient.radial(
          ui.Offset.zero,
          1,
          _colors(sorted, opacity),
          <double>[for (final GradientStop s in sorted) s.position / 100],
          ui.TileMode.clamp,
          .fromList(<double>[
            axisA.dx,
            axisA.dy,
            0,
            0,
            axisB.dx,
            axisB.dy,
            0,
            0,
            0,
            0,
            1,
            0,
            origin.dx,
            origin.dy,
            0,
            1,
          ]),
        );
      }
  }
  return paint;
}

/// Stop colors with unquantised alpha, as the gradient blends between them.
List<ui.Color> _colors(List<GradientStop> stops, double opacity) => <ui.Color>[
  for (final GradientStop s in stops)
    ui.Color.from(
      alpha: s.color.opacity / 100 * opacity / 100,
      red: ((s.color.hex >> 16) & 0xFF) / 255,
      green: ((s.color.hex >> 8) & 0xFF) / 255,
      blue: (s.color.hex & 0xFF) / 255,
    ),
];

List<GradientStop> _sorted(List<GradientStop> stops) =>
    List<GradientStop>.of(stops)..sort((a, b) => a.position.compareTo(b.position));

ui.Offset _point(GradientHandle handle, ui.Rect bounds) =>
    ui.Offset(bounds.left + handle.x * bounds.width, bounds.top + handle.y * bounds.height);

/// A layer's paint that fades everything drawn in the layer to [opacity], `0`–`1`.
ui.Paint fadePaint(double opacity) => ui.Paint()..color = ui.Color.from(alpha: opacity, red: 0, green: 0, blue: 0);

/// The shadow's color, blurred by a mask when it has a blur.
ui.Paint shadowPaint(ShadowEffect effect) {
  final ui.Paint paint = ui.Paint()..color = effect.color.toColor();
  if (effect.blur > 0) paint.maskFilter = .blur(.normal, shadowSigma(effect));
  return paint;
}

/// A blur is the full width at half the peak of its Gaussian, which is 2.3548σ.
double shadowSigma(ShadowEffect effect) => effect.blur / 2.3548;

/// The shadow's blur as an image filter, for a layer drawn blurred as a whole.
ui.ImageFilter shadowBlur(ShadowEffect effect) {
  final double sigma = shadowSigma(effect);
  return ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: .decal);
}

/// A layer blur's Gaussian, measured as a shadow's: its full width at half its peak, which is 2.3548σ.
double layerBlurSigma(double blur) => blur / 2.3548;

/// Paints what [draw] paints, blurred by each of [blurs] in turn, within [bounds]; a progressive blur's handles are
/// placed in [box].
void paintLayerBlurred(ui.Canvas canvas, List<LayerBlur> blurs, ui.Rect box, ui.Rect bounds, void Function() draw) {
  if (blurs.isEmpty) return draw();
  final List<LayerBlur> inner = blurs.sublist(1);
  void drawInner() => paintLayerBlurred(canvas, inner, box, bounds, draw);
  switch (blurs.first) {
    case UniformBlur(:final blur):
      _paintUniform(canvas, blur, bounds, drawInner);
    case final ProgressiveBlur progressive:
      _paintProgressive(canvas, progressive, box, bounds, drawInner);
  }
}

void _paintUniform(ui.Canvas canvas, double blur, ui.Rect bounds, void Function() draw) {
  final double sigma = layerBlurSigma(blur);
  if (sigma <= 0) return draw();
  canvas.saveLayer(bounds, ui.Paint()..imageFilter = .blur(sigmaX: sigma, sigmaY: sigma, tileMode: .decal));
  draw();
  canvas.restore();
}

/// Draws the layer at a few blur levels between the ends and adds them up, each weighted by a linear gradient
/// by how near its blur is to the one wanted there; the weights sum to one everywhere.
void _paintProgressive(ui.Canvas canvas, ProgressiveBlur blur, ui.Rect box, ui.Rect bounds, void Function() draw) {
  final ui.Offset from = _point(blur.start, box);
  final ui.Offset to = _point(blur.end, box);
  // Alike ends, or handles on one spot with no line between them, blur alike everywhere.
  if (blur.startBlur == blur.endBlur || (to - from).distanceSquared < 1e-12) {
    return _paintUniform(canvas, blur.endBlur, bounds, draw);
  }
  final int levels = progressiveLevels(blur);
  const ui.Color weighed = ui.Color(0xFF000000);
  const ui.Color unweighed = ui.Color(0x00000000);
  canvas.saveLayer(bounds, ui.Paint());
  for (int k = 0; k < levels; k++) {
    final double t = k / (levels - 1);
    final double step = 1 / (levels - 1);
    final (List<ui.Color> colors, List<double> stops) = switch (k) {
      0 => (const <ui.Color>[weighed, unweighed], <double>[0, step]),
      _ when k == levels - 1 => (const <ui.Color>[unweighed, weighed], <double>[1 - step, 1]),
      _ => (const <ui.Color>[unweighed, weighed, unweighed], <double>[t - step, t, t + step]),
    };
    canvas.saveLayer(bounds, ui.Paint()..blendMode = .plus);
    _paintUniform(canvas, blur.startBlur + (blur.endBlur - blur.startBlur) * t, bounds, draw);
    canvas.drawRect(
      bounds,
      ui.Paint()
        ..blendMode = .dstIn
        ..shader = ui.Gradient.linear(from, to, colors, stops),
    );
    canvas.restore();
  }
  canvas.restore();
}

/// How many blurs a progressive blur is drawn at: its blurs' sigmas at most half a pixel apart, from 2 to 16.
int progressiveLevels(ProgressiveBlur blur) {
  final double apart = (layerBlurSigma(blur.endBlur) - layerBlurSigma(blur.startBlur)).abs();
  return ((apart / 0.5).ceil() + 1).clamp(2, 16);
}

/// How far past the silhouette [effect] can paint, grown by [spread]: a shadow as far as it's moved, grown and
/// blurred, a layer blur as far as its blur.
double effectReach(Effect effect, {double spread = 0}) => switch (effect) {
  ShadowEffect(:final position, :final blur) => position.x.abs() + position.y.abs() + spread.abs() + blur * 1.5,
  LayerBlur(:final maxBlur) => maxBlur * 1.5,
};

/// How far past the silhouette [effects] can paint together: the farthest shadow, with each shape shadow's spread
/// unless [spread] is false, then blurred further by the layer blurs.
double effectsReach(Iterable<Effect> effects, {bool spread = true}) {
  double shadows = 0;
  double blurs = 0;
  for (final Effect e in effects) {
    switch (e) {
      case ShadowEffect():
        final double r = effectReach(e, spread: spread && e is ShapeShadow ? e.spread : 0);
        if (r > shadows) shadows = r;
      case LayerBlur():
        blurs += effectReach(e);
    }
  }
  return shadows + blurs;
}

/// The layer blurs among [effects], topmost first.
List<LayerBlur> layerBlursOf(Iterable<Effect> effects) => <LayerBlur>[
  for (final Effect e in effects)
    if (e is LayerBlur) e,
];

/// Whether [layer] covers what is beneath it completely.
bool isOpaque(Fill layer) => switch (layer) {
  SolidFill(:final color) => color.opacity == 100,
  GradientFill(:final stops, :final opacity) =>
    opacity == 100 && stops.every((GradientStop stop) => stop.color.opacity == 100),
};
