import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'dart_literal.dart';
import 'design_shaders.dart';
import 'effect_drawing.dart';
import 'pixel_grid.dart';
import 'shader_uniforms.dart';

/// How the design widgets draw their blurs: layer and background blurs, drop and inner shadows.
enum BlurQuality {
  /// The canvas's own Gaussian, fast enough to draw every frame.
  screen,

  /// The exported blur: a Gaussian of `blur / 2.19` whose taps end past `0.95 × blur`, drawn away from the canvas a
  /// direction at a time. Slower; for exports.
  export,
}

/// Has the design widgets below draw their blurs as [blurs] says; without one they draw [BlurQuality.screen].
final class DesignBlurQuality extends InheritedWidget {
  /// Draws [child]'s design widgets' blurs as [blurs].
  const DesignBlurQuality({super.key, required this.blurs, required super.child});

  /// How the blurs below are drawn.
  final BlurQuality blurs;

  /// How the design widgets at [context] draw their blurs.
  static BlurQuality blursOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignBlurQuality>()?.blurs ?? .screen;

  @override
  bool updateShouldNotify(DesignBlurQuality oldWidget) => blurs != oldWidget.blurs;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Key>('key', key, defaultValue: null))
      ..add(EnumProperty<BlurQuality>('blurs', blurs))
      ..add(DiagnosticsProperty<Widget>('child', child));
  }
}

/// How one layer's blurs are drawn: as [drawing] says, a pixel of the drawing being [pixel] long in the layer's units.
@immutable
final class BlurPass {
  /// Draws blurs as [drawing], [pixel] long pixels.
  const BlurPass(this.drawing, {this.pixel = 1});

  /// How [object]'s blurs are drawn as [drawing]: an export's at the pixels [object] is drawn at.
  factory BlurPass.at(RenderObject object, BlurQuality drawing) =>
      drawing == .export ? BlurPass(.export, pixel: screenPixelOf(object)) : screen;

  /// The canvas's own blurs.
  static const BlurPass screen = BlurPass(.screen);

  /// How the blurs are drawn.
  final BlurQuality drawing;

  /// How long a pixel of the drawing is in the layer's units; an export's blurs are drawn at its pixels.
  final double pixel;

  /// Whether the blurs are drawn as exported, and the shader is there to draw them.
  bool get exports => drawing == .export && blurProgram != null;

  /// What [draw] paints in [bounds], blurred by [blur] and put down through [paint]; [afterBlur] colors the blurred
  /// paint before it's put down. On the screen the blur is a Gaussian of [sigma].
  void paint(
    ui.Canvas canvas, {
    required double blur,
    required double sigma,
    required ui.Rect bounds,
    required void Function(ui.Canvas canvas) draw,
    ui.Paint? paint,
    ui.ColorFilter? afterBlur,
  }) => paintBlur(
    CanvasDrawing(canvas, draw),
    pass: this,
    blur: blur,
    sigma: sigma,
    bounds: bounds,
    paint: paint,
    afterBlur: afterBlur,
  );

  @override
  bool operator ==(Object other) => other is BlurPass && other.drawing == drawing && other.pixel == pixel;

  @override
  int get hashCode => Object.hash(drawing, pixel);

  @override
  String toString() => dartConstructor(
    'BlurPass',
    positional: <Object?>[drawing],
    named: <String, Object?>{if (pixel != 1) 'pixel': pixel},
  );
}

/// Draws a canvas or context through one screen or export blur pass.
void paintBlur(
  EffectDrawing draw, {
  required BlurPass pass,
  required double blur,
  required double sigma,
  required ui.Rect bounds,
  ui.Paint? paint,
  ui.ColorFilter? afterBlur,
}) {
  final ui.Paint layer = paint ?? ui.Paint();
  final ui.Canvas canvas = draw.canvas;
  if (blur <= 0 || !pass.exports) {
    if (blur <= 0) {
      if (afterBlur != null) layer.colorFilter = afterBlur;
    } else {
      final ui.ImageFilter blurred = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: .decal);
      layer.imageFilter = afterBlur == null ? blurred : ui.ImageFilter.compose(outer: afterBlur, inner: blurred);
    }
    canvas.saveLayer(bounds, layer);
    draw.paint();
    draw.canvas.restore();
    return;
  }
  final PixelGrid? grid = PixelGrid.over(canvas, bounds, pixel: pass.pixel, cut: blurCut(blur));
  if (grid == null) return;
  final ui.Image source = grid.capture(draw);
  final ui.Image blurred = blurredImage(source, sigma: blurSigma(blur) * grid.unit, cut: blurCut(blur) * grid.unit);
  source.dispose();
  grid.put(
    canvas,
    blurred,
    ui.Paint()
      ..blendMode = layer.blendMode
      ..colorFilter = afterBlur ?? layer.colorFilter
      ..color = layer.color,
  );
  blurred.dispose();
}

/// [image] blurred across then down by a Gaussian of [sigma] pixels whose taps end [cut] pixels away, taking in
/// nothing beyond its edges.
ui.Image blurredImage(ui.Image image, {required double sigma, required double cut}) {
  final ui.Image across = _blurPass(image, const ui.Offset(1, 0), sigma, cut);
  final ui.Image blurred = _blurPass(across, const ui.Offset(0, 1), sigma, cut);
  across.dispose();
  return blurred;
}

ui.Image _blurPass(ui.Image image, ui.Offset step, double sigma, double cut) {
  final ui.FragmentShader shader = blurProgram!.fragmentShader();
  ShaderUniforms<BlurUniform>(shader)
    ..setVec2(.size, image.width.toDouble(), image.height.toDouble())
    ..setVec2(.step, step.dx, step.dy)
    ..setFloat(.sigma, sigma)
    ..setFloat(.cut, cut);
  shader.setImageSampler(0, image, filterQuality: .none);
  final ui.Image blurred = shadePixels(shader, image.width, image.height);
  shader.dispose();
  return blurred;
}

/// The Gaussian's sigma of the exported blur of [blur]; a blur of 1 reaches a little further than its share.
double blurSigma(double blur) => math.max(blur / 2.19, 0.61);

/// Where the taps of the exported blur of [blur] end: they fade out over the pixel past it.
double blurCut(double blur) => 0.95 * blur;
