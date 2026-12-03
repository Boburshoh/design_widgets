import 'dart:typed_data';
import 'dart:ui' as ui;

import 'appearance.dart' show PaintBlendModeRendering;
import 'design_shaders.dart';
import 'effect.dart';
import 'hex_color.dart';
import 'noise_coefficients.dart';
import 'shader_uniforms.dart';

/// How many pixels across each pixel of the screen the content and its grains are drawn at, before two halvings.
const double _supersample = 4;

/// Paints the content and its [noises] together, using [paintMask] for their alpha when supplied.
///
/// A grain's alpha includes its paint's opacity. Content and grains share one supersampled group, reduced once
/// after compositing, so their geometric edge coverage is not compounded. Each screen [pixel] uses sixteen
/// rotated subpixel samples. Without loaded shaders or visible grains, paints the content alone.
void paintContentWithNoise(
  ui.Canvas canvas,
  Iterable<Noise> noises,
  ui.Size size,
  ui.Rect bounds,
  double pixel,
  void Function(ui.Canvas canvas) paintContent, {
  void Function(ui.Canvas canvas)? paintMask,
}) {
  final ui.FragmentProgram? program = noiseProgram;
  final NoiseCoefficients? coefficients = noiseCoefficients;
  if (program == null || coefficients == null || !noises.any(_paints)) {
    paintContent(canvas);
    return;
  }
  final ui.ImageFilter downsample = ui.ImageFilter.matrix(
    Float64List.fromList(<double>[0.5, 0, 0, 0, 0, 0.5, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
    filterQuality: .low,
  );
  canvas.saveLayer(
    ui.Rect.fromLTRB(bounds.left * 2, bounds.top * 2, bounds.right * 2, bounds.bottom * 2),
    ui.Paint()..imageFilter = downsample,
  );
  canvas.saveLayer(
    ui.Rect.fromLTRB(
      bounds.left * _supersample,
      bounds.top * _supersample,
      bounds.right * _supersample,
      bounds.bottom * _supersample,
    ),
    ui.Paint()..imageFilter = downsample,
  );
  canvas.scale(_supersample);
  paintContent(canvas);
  for (final Noise noise in noises) {
    if (!_paints(noise)) continue;
    final (HexColor? primary, HexColor? secondary, double opacity) = switch (noise) {
      MonoNoise(:final HexColor color) => (color, null, 100),
      DuoNoise(:final HexColor color, :final HexColor secondaryColor) => (color, secondaryColor, 100),
      MultiNoise(:final double opacity) => (null, null, opacity),
    };
    final ui.FragmentShader shader = program.fragmentShader();
    final ShaderUniforms<NoiseUniform> uniforms = ShaderUniforms<NoiseUniform>(shader)
      ..setVec2(.box, size.width, size.height)
      ..setVec2(.grain, noise.size.x, noise.size.y)
      ..setFloat(.density, noise.density / 100)
      ..setFloat(.scale, _supersample / pixel);
    _setColor(uniforms, .primary, primary);
    _setColor(uniforms, .secondary, secondary);
    uniforms
      ..setFloat(.mode, switch (noise) {
        MonoNoise() => 0,
        DuoNoise() => 1,
        MultiNoise() => 2,
      })
      ..setFloat(.opacity, opacity / 100)
      ..setUniforms(.seeds0, .yFrequency2, coefficients.of(noise.seed ?? 0));
    canvas.saveLayer(bounds, ui.Paint()..blendMode = noise.blendMode.canvasBlendMode ?? .srcOver);
    (paintMask ?? paintContent)(canvas);
    canvas.drawRect(
      bounds,
      ui.Paint()
        ..shader = shader
        ..blendMode = .srcIn,
    );
    canvas.restore();
    shader.dispose();
  }
  canvas.restore();
  canvas.restore();
}

bool _paints(Noise noise) => noise.density > 0 && noise.size.x > 0 && noise.size.y > 0;

void _setColor(ShaderUniforms<NoiseUniform> uniforms, NoiseUniform uniform, HexColor? color) {
  final ui.Color c = color?.toColor() ?? const ui.Color(0x00000000);
  uniforms.setVec4(uniform, c.r * c.a, c.g * c.a, c.b * c.a, c.a);
}
