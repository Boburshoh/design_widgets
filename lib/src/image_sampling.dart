import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show Matrix4, RenderObject;

import 'design_shaders.dart';
import 'fill.dart';
import 'image_placement.dart';
import 'pixel_grid.dart';
import 'render_work_counts.dart';
import 'shader_uniforms.dart';

/// The two axes of a device pixel in the layer's units.
typedef ImagePixelAxes = ({ui.Offset across, ui.Offset down});

/// Pixel axes for a layer drawn unscaled and upright.
const ImagePixelAxes unitImagePixels = (across: ui.Offset(1, 0), down: ui.Offset(0, 1));

/// The output pixel's axes at [object], including ancestor scaling and turning.
ImagePixelAxes imagePixelsOf(RenderObject object) {
  final List<double> m = screenTransformOf(object).storage;
  final double ratio = viewPixelRatioOf(object);
  final double determinant = (m[0] * m[5] - m[1] * m[4]) * ratio;
  if (determinant == 0 || !determinant.isFinite) return unitImagePixels;
  return (
    across: ui.Offset(m[5] / determinant, -m[1] / determinant),
    down: ui.Offset(-m[4] / determinant, m[0] / determinant),
  );
}

/// The pixel footprint in the coordinates of a canvas drawing.
ImagePixelAxes imagePixelsOn(ui.Canvas canvas, double pixel) {
  final List<double> m = canvas.getTransform();
  final double determinant = m[0] * m[5] - m[1] * m[4];
  if (determinant == 0 || !determinant.isFinite) {
    return (across: ui.Offset(pixel, 0), down: ui.Offset(0, pixel));
  }
  final double scale = math.sqrt(determinant.abs()) * pixel / determinant;
  return (across: ui.Offset(m[5], -m[1]) * scale, down: ui.Offset(-m[4], m[0]) * scale);
}

/// Creates the shader for the selected picture texture and output pixel grid.
ui.FragmentShader? imagePaintShader(
  ImageFill fill,
  ui.Rect box,
  ui.Image original,
  ui.Image? thumbnail, {
  required double density,
  required ImagePixelAxes pixels,
}) {
  final ui.FragmentProgram? program = imageProgram;
  if (program == null) return null;
  final ui.Size size = ui.Size(original.width.toDouble(), original.height.toDouble());
  final Matrix4? toPicture = layerToPicture(fill, box, size, density: density);
  if (toPicture == null) return null;
  final ui.Image texture = _textureFor(toPicture, pixels, original, thumbnail);
  return _sampledPicture(program, texture, toPicture, pixels, tile: fill.scaleMode == .tile, filters: fill.filters);
}

/// Samples a picture that covers [box], over the output [pixels].
ui.FragmentShader? fittedPictureShader(ui.Image image, ui.Rect box, ImagePixelAxes pixels) {
  final ui.FragmentProgram? program = imageProgram;
  if (program == null || box.isEmpty) return null;
  final Matrix4 toPicture = Matrix4.translationValues(-box.left / box.width, -box.top / box.height, 0)
    ..scaleByDouble(1 / box.width, 1 / box.height, 1, 1);
  return _sampledPicture(program, image, toPicture, pixels);
}

ui.FragmentShader _sampledPicture(
  ui.FragmentProgram program,
  ui.Image texture,
  Matrix4 toPicture,
  ImagePixelAxes pixels, {
  bool tile = false,
  ImageFilters filters = const ImageFilters(),
}) {
  final List<double> m = toPicture.storage;
  ui.Offset sampleStep(ui.Offset step) => ui.Offset(m[0] * step.dx + m[4] * step.dy, m[1] * step.dx + m[5] * step.dy);
  final ui.Offset across = sampleStep(pixels.across), down = sampleStep(pixels.down);
  final bool adjusted = filters != const ImageFilters();
  final ui.FragmentShader shader = program.fragmentShader();
  ShaderUniforms<ImageUniform>(shader)
    ..setVec2(.textureSize, texture.width.toDouble(), texture.height.toDouble())
    ..setVec4(.toPicture, m[0], m[1], m[4], m[5])
    ..setVec2(.pictureShift, m[12], m[13])
    ..setVec4(.sampleAxes, across.dx, across.dy, down.dx, down.dy)
    ..setFloat(.tile, tile ? 1 : 0)
    ..setFloat(.adjusted, adjusted ? 1 : 0);
  if (adjusted) {
    assert(countRenderWork((RenderWorkCounts counts) => counts.imageAdjustments++));
    ShaderUniforms<ImageUniform>(shader)
      ..setVec4(.tone, filters.exposure, filters.contrast, filters.saturation, filters.temperature)
      ..setUniforms(.color, .color, <double>[filters.tint, filters.highlights, filters.shadows]);
  }
  shader.setImageSampler(0, texture, filterQuality: .none);
  return shader;
}

ui.Image _textureFor(Matrix4 toPicture, ImagePixelAxes pixels, ui.Image original, ui.Image? thumbnail) {
  if (thumbnail == null) return original;
  final Matrix4? placed = Matrix4.tryInvert(toPicture);
  if (placed == null) return original;
  final List<double> m = placed.storage;
  final ImagePixelAxes(:across, :down) = pixels;
  final double determinant = across.dx * down.dy - across.dy * down.dx;
  double outputLength(double x, double y) =>
      ui.Offset((x * down.dy - y * down.dx) / determinant, (y * across.dx - x * across.dy) / determinant).distance;
  final double width = outputLength(m[0], m[1]);
  final double height = outputLength(m[4], m[5]);
  return 2 * width <= thumbnail.width && 2 * height <= thumbnail.height ? thumbnail : original;
}
