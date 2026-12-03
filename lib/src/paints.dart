import 'dart:typed_data';
import 'dart:ui' as ui;

import 'appearance.dart';
import 'background_blur_sampling.dart';
import 'blur_quality.dart';
import 'design_shaders.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'hex_color.dart';
import 'image_resources.dart';
import 'pattern_resources.dart';
import 'shader_uniforms.dart';
import 'stroke.dart';

/// A gradient whose two axes span less area than this is drawn as if they lay on one line.
const double _collinearArea = 1e-9;

/// A progressive blur whose handles lie less than this squared distance apart has them on one spot.
const double _sameSpotSquared = 1e-12;

/// [fill] as a paint; gradient handles resolve against [bounds]: the box, never a stroke band. An angular gradient
/// smooths its seam over [pixel], how long a pixel of the screen is in [bounds]' units.
ui.Paint paintFor(Fill fill, ui.Rect bounds, {double pixel = 1}) =>
    _paintFor(fill, bounds, pixel: pixel, clampPattern: false);

/// Paints a closed shape's fill with pattern samples constrained to its box at the outer edges.
ui.Paint shapeFillPaint(Fill fill, ui.Rect bounds, {required double pixel}) =>
    _paintFor(fill, bounds, pixel: pixel, clampPattern: true);

ui.Paint _paintFor(Fill fill, ui.Rect bounds, {required double pixel, required bool clampPattern}) {
  final ui.Paint paint = ui.Paint()..blendMode = fill.blendMode.canvasBlendMode ?? .srcOver;
  switch (fill) {
    case SolidFill(:final color):
      paint.color = color.toColor();
    case GradientFill(:final stops) when stops.isEmpty:
      paint.color = const ui.Color(0x00000000);
    case GradientFill(:final stops, :final opacity) when stops.length == 1:
      paint.color = _colors(stops, opacity).single;
    case LinearGradientFill(:final begin, :final end, :final width, :final stops, :final opacity):
      final List<GradientStop> sorted = _sorted(stops);
      final List<ui.Color> colors = _colors(sorted, opacity);
      final List<double> positions = <double>[for (final GradientStop s in sorted) s.position / 100];
      final ui.Offset origin = _point(begin, bounds);
      final ui.Offset along = _point(end, bounds) - origin;
      final ui.Offset? across = width == null ? null : _point(width, bounds) - origin;
      if (across == null || (along.dx * across.dy - along.dy * across.dx).abs() < _collinearArea) {
        paint.shader = ui.Gradient.linear(origin, origin + along, colors, positions);
      } else {
        // From (0, 0) to (1, 0), mapped so (1, 0) lands on end and (0, 1) on width: the bands run along width.
        paint.shader = ui.Gradient.linear(
          ui.Offset.zero,
          const ui.Offset(1, 0),
          colors,
          positions,
          ui.TileMode.clamp,
          .fromList(<double>[
            along.dx,
            along.dy,
            0,
            0,
            across.dx,
            across.dy,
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
    case final CenteredGradientFill gradient:
      _paintCentered(paint, gradient, bounds, pixel);
    case final ImageFill image:
      paint.color = const ui.Color(0x00000000);
      if (image.opacity > 0) ImagePaints.current?.paint(image, bounds, paint);
    case final PatternFill pattern:
      paint.color = const ui.Color(0x00000000);
      if (pattern.opacity > 0) {
        PatternPaints.current?.paint(pattern, bounds, paint, pixel: pixel, clampInk: clampPattern);
      }
  }
  return paint;
}

void _paintCentered(ui.Paint paint, CenteredGradientFill fill, ui.Rect bounds, double pixel) {
  final CenteredGradientFill(:center, :end, :width, :stops, :opacity) = fill;
  final List<GradientStop> sorted = _sorted(stops);
  final List<ui.Color> colors = _colors(sorted, opacity);
  final List<double> positions = <double>[for (final GradientStop s in sorted) s.position / 100];
  final ui.Offset origin = _point(center, bounds);
  final ui.Offset axisA = _point(end, bounds) - origin;
  final ui.Offset axisB = _point(width, bounds) - origin;
  final double area = axisA.dx * axisB.dy - axisA.dy * axisB.dx;
  // A unit circle mapped so (1, 0) lands on end and (0, 1) on width.
  final Float64List axes = .fromList(<double>[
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
  ]);
  // Collinear axes have no area: use the last stop's color, as SVG does; so do the others until their shader loads.
  final ui.FragmentProgram? program = area.abs() < _collinearArea || fill is RadialGradientFill
      ? null
      : gradientProgram;
  if (area.abs() < _collinearArea || (fill is! RadialGradientFill && program == null)) {
    paint.color = colors.last;
  } else {
    ui.Shader centered(_ShadedGradient shape) => _centered(
      program!,
      shape: shape,
      origin: origin,
      axisA: axisA,
      axisB: axisB,
      area: area,
      positions: positions,
      colors: colors,
      pixel: pixel,
    );
    paint.shader = switch (fill) {
      RadialGradientFill() => ui.Gradient.radial(ui.Offset.zero, 1, colors, positions, .clamp, axes),
      // Clockwise on screen from end towards width, once around.
      AngularGradientFill() => centered(.angular),
      DiamondGradientFill() => centered(.diamond),
    };
  }
}

/// The gradients the gradient shader draws.
enum _ShadedGradient { angular, diamond }

/// The gradient shader's paint for an angular or diamond gradient ([shape]), placed in the space where both axes have
/// length 1, from [origin].
ui.Shader _centered(
  ui.FragmentProgram program, {
  required _ShadedGradient shape,
  required ui.Offset origin,
  required ui.Offset axisA,
  required ui.Offset axisB,
  required double area,
  required List<double> positions,
  required List<ui.Color> colors,
  required double pixel,
}) {
  const int most = GradientUniform.mostStops;
  final bool resample = positions.length > most;
  final List<double> shaderPositions = resample ? <double>[for (int i = 0; i < most; i++) i / (most - 1)] : positions;
  final List<ui.Color> shaderColors = resample
      ? <ui.Color>[for (final double at in shaderPositions) _colorAt(at, positions, colors)]
      : colors;
  final int count = shaderPositions.length;
  final ui.FragmentShader shader = program.fragmentShader();
  final ShaderUniforms<GradientUniform> uniforms = ShaderUniforms<GradientUniform>(shader)
    ..setVec2(.center, origin.dx, origin.dy)
    // The inverse of [axisA axisB], column by column.
    ..setVec4(.inverse, axisB.dy / area, -axisA.dy / area, -axisB.dx / area, axisA.dx / area)
    ..setFloat(.mode, switch (shape) {
      .angular => 0,
      .diamond => 1,
    })
    ..setFloat(.pixel, pixel)
    ..setFloat(.count, count.toDouble());
  for (int i = 0; i < count; i++) {
    uniforms.setFloatAt(.positions, i, shaderPositions[i]);
    final ui.Color c = shaderColors[i];
    uniforms
      ..setFloatAt(.colors, 4 * i, c.r)
      ..setFloatAt(.colors, 4 * i + 1, c.g)
      ..setFloatAt(.colors, 4 * i + 2, c.b)
      ..setFloatAt(.colors, 4 * i + 3, c.a);
  }
  return shader;
}

ui.Color _colorAt(double at, List<double> positions, List<ui.Color> colors) {
  final int next = positions.indexWhere((double position) => position > at);
  if (next < 0) return colors.last;
  if (next == 0) return colors.first;
  final double start = positions[next - 1];
  return ui.Color.lerp(colors[next - 1], colors[next], (at - start) / (positions[next] - start))!;
}

/// Stop colors with unquantised alpha, as the gradient blends between them.
List<ui.Color> _colors(List<GradientStop> stops, double opacity) => <ui.Color>[
  for (final GradientStop s in stops)
    ui.Color.from(
      alpha: s.color.opacity / 100 * opacity / 100,
      // At its nearest hex level, as HexColor.toColor draws a color.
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

/// Whether a design layer at [opacity] (`0`–`1`), mixed with what's below by [blendMode], is drawn into a layer of
/// its own: to mix by a blend mode the canvas has, to keep blend modes of its own inside it ([keepsBlends]), or to
/// fade when its paint doesn't fade itself ([fadesItself]).
bool drawsAsLayer(LayerBlendMode blendMode, double opacity, {required bool keepsBlends, bool fadesItself = false}) =>
    (blendMode.canvasBlendMode ?? .srcOver) != .srcOver || keepsBlends || opacity < 1 && !fadesItself;

/// The paint a design layer drawn as a layer of its own is put down with: faded to [opacity] (`0`–`1`) and mixed by
/// [blendMode].
ui.Paint layerPaint(LayerBlendMode blendMode, double opacity) =>
    fadePaint(opacity)..blendMode = blendMode.canvasBlendMode ?? .srcOver;

/// Whether [fill], [stroke]'s paints or [effects]' shadows or noises mixes with what's below by its own blend mode,
/// which a layer of [LayerBlendMode.normal] keeps inside it.
bool ownsBlends(List<Fill> fill, Stroke? stroke, EffectPlan effects) =>
    fill.any((Fill f) => f.blendMode != .normal) ||
    (stroke?.fill.any((Fill f) => f.blendMode != .normal) ?? false) ||
    effects.blends;

/// A layer blur's Gaussian: a sigma of `blur / 2.3`, a little wider than a shadow's of the same blur.
double layerBlurSigma(double blur) => blur / 2.3;

/// Paints [draw] blurred by [blur] within [bounds]. A progressive blur's handles are placed in [box].
void paintLayerBlurred(EffectDrawing draw, Blur blur, ui.Rect box, ui.Rect bounds, {BlurPass pass = .screen}) {
  void paintAt(double level) {
    if (layerBlurSigma(level) <= 0) return draw.paint();
    paintBlur(draw, pass: pass, blur: level, sigma: layerBlurSigma(level), bounds: bounds);
  }

  _paintBlur(draw.canvas, blur, box, bounds, paintAt);
}

/// [paintAt] at [blur]'s one level, or at a progressive blur's levels added up.
void _paintBlur(ui.Canvas canvas, Blur blur, ui.Rect box, ui.Rect bounds, void Function(double level) paintAt) {
  switch (blur) {
    case UniformBlur(:final blur):
      paintAt(blur);
    case final ProgressiveBlur progressive:
      _paintLevels(canvas, progressive, box, bounds, paintAt);
  }
}

/// Draws the layer at a few blur levels between the ends and adds them up, each weighted by a linear gradient
/// by how near its blur is to the one wanted there; the weights sum to one everywhere. Alike ends, or handles on one
/// spot, paint the end's level alone.
void _paintLevels(
  ui.Canvas canvas,
  ProgressiveBlur blur,
  ui.Rect box,
  ui.Rect bounds,
  void Function(double blur) paintAt,
) {
  final ui.Offset from = _point(blur.startHandle, box);
  final ui.Offset to = _point(blur.endHandle, box);
  if (blur.start == blur.end || (to - from).distanceSquared < _sameSpotSquared) return paintAt(blur.end);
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
    paintAt(blur.start + (blur.end - blur.start) * t);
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

/// Paints [drawBelow] through [blur] inside [shape].
///
/// [box] places the blur handles. When supplied, [sampleBounds] limits tap positions for sampled exports
/// and clips the source of the canvas blur.
void paintBackgroundBlur(
  ui.Canvas canvas,
  BackgroundBlur blur,
  ui.Rect box,
  ui.Path shape,
  void Function(ui.Canvas canvas) drawBelow, {
  BlurPass pass = .screen,
  ui.Rect? sampleBounds,
}) {
  canvas
    ..save()
    ..clipPath(shape);
  _paintBlur(canvas, blur.blur, box, box, (double level) {
    if (sampleBounds != null &&
        pass.drawing == .export &&
        paintSampledBackgroundBlur(
          CanvasDrawing(canvas, drawBelow),
          pass: pass,
          radius: level,
          output: box,
          sampleBounds: sampleBounds,
        )) {
      return;
    }
    _paintBoxAverage(canvas, level, sampleBounds ?? box, drawBelow, pass);
  });
  canvas.restore();
}

// Matrices act on unpremultiplied colors, so they divide a blur cut off at the box by how much of it fell inside.
const List<double> _opaque = <double>[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 255];
const List<double> _alphaAsRed = <double>[0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255];
const List<double> _redAsAlpha = <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0];

/// [drawBelow] within [box] blurred by [blur] as if nothing lay outside the box: its colors, then its coverage, each
/// blurred cut off at the box and divided by the share of the blur that fell inside.
void _paintBoxAverage(
  ui.Canvas canvas,
  double blur,
  ui.Rect box,
  void Function(ui.Canvas canvas) drawBelow,
  BlurPass pass,
) {
  final double sigma = layerBlurSigma(blur);
  if (sigma <= 0) {
    canvas
      ..save()
      ..clipRect(box);
    drawBelow(canvas);
    canvas.restore();
    return;
  }
  canvas.saveLayer(box, ui.Paint());
  pass.paint(
    canvas,
    blur: blur,
    sigma: sigma,
    bounds: box,
    afterBlur: const ui.ColorFilter.matrix(_opaque),
    draw: (ui.Canvas canvas) {
      canvas
        ..save()
        ..clipRect(box);
      drawBelow(canvas);
      canvas.restore();
    },
  );
  pass.paint(
    canvas,
    blur: blur,
    sigma: sigma,
    bounds: box,
    paint: ui.Paint()..blendMode = .dstIn,
    afterBlur: const ui.ColorFilter.matrix(_redAsAlpha),
    draw: (ui.Canvas canvas) {
      canvas
        ..save()
        ..clipRect(box)
        ..saveLayer(box, ui.Paint()..colorFilter = const ui.ColorFilter.matrix(_alphaAsRed));
      drawBelow(canvas);
      canvas
        ..restore()
        ..restore();
    },
  );
  canvas.restore();
}

/// How many blurs a progressive blur is drawn at: its blurs' sigmas at most half a pixel apart, from 2 to 16.
int progressiveLevels(ProgressiveBlur blur) {
  final double apart = (layerBlurSigma(blur.end) - layerBlurSigma(blur.start)).abs();
  return ((apart / 0.5).ceil() + 1).clamp(2, 16);
}

/// Whether [layer] covers what is beneath it completely.
bool isOpaque(Fill layer, {ui.Rect? box}) => switch (layer) {
  SolidFill(:final color) => color.opacity == 100,
  GradientFill(:final stops, :final opacity) =>
    opacity == 100 && stops.isNotEmpty && stops.every((GradientStop stop) => stop.color.opacity == 100),
  final ImageFill image => image.opacity == 100 && box != null && (ImagePaints.current?.covers(image, box) ?? false),
  PatternFill() => false,
};

/// Visibility determined by a fill's value.
extension FillRendering on Fill {
  /// Whether its value allows it to show. A gradient needs a stop above 0%, and a picture needs opacity above 0%.
  bool get shows => switch (this) {
    SolidFill(:final HexColor color) => color.opacity > 0,
    GradientFill(:final double opacity, :final List<GradientStop> stops) =>
      opacity > 0 && stops.any((GradientStop stop) => stop.color.opacity > 0),
    ImageFill(:final double opacity) || PatternFill(:final double opacity) => opacity > 0,
  };
}

/// Whether a fill could paint a picture once it arrives.
bool isVisibleImage(Fill fill) => fill is ImageFill && fill.shows;

/// Whether the paint draws from a captured or decoded picture.
bool isPicturePaint(Fill fill) => fill is ImageFill || fill is PatternFill;

/// Whether a fill can show in the current paint, subscribing to any picture it needs.
bool showsForPaint(Fill fill) => fill.shows && (fill is! ImageFill || (ImagePaints.current?.canPaint(fill) ?? false));

/// Whether to record a paint command. Transparent colors retain their commands.
bool hasPaintCommand(Fill fill) => fill is! ImageFill || showsForPaint(fill);

/// The identity of a picture's current placement for a caller that keeps what it drew.
ui.Shader? pictureKey(Fill fill, ui.Paint paint) => isPicturePaint(fill) ? paint.shader : null;

/// A mask of a paint's coverage with paint opacity and blend mode removed.
ui.Paint coveragePaint(ui.Paint paint) => ui.Paint.from(paint)
  ..color = const ui.Color(0xFF000000)
  ..colorFilter = const ui.ColorFilter.matrix(<double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0])
  ..blendMode = .srcOver;

/// Whether [fills] paint by the screen's pixel: an angular gradient smooths its seam over it.
bool seamed(Iterable<Fill> fills) => fills.any((Fill f) => f is AngularGradientFill && f.stops.length > 1);

/// Whether the paint is placed in the box and changes when the box's size changes.
bool placesPaint(Fill fill) => switch (fill) {
  SolidFill() => false,
  GradientFill() || ImageFill() || PatternFill() => true,
};
