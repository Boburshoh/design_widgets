import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'blur_quality.dart';
import 'design_shaders.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'effect_plan.dart';
import 'noise_coefficients.dart';
import 'paints.dart' show paintLayerBlurred;
import 'pixel_grid.dart';
import 'render_work_counts.dart';
import 'shader_uniforms.dart';

/// A texture whose radius, in layer units, is less than this leaves its content as it is.
const double _leastRadius = 0.5;

/// How many times finer than the output's pixels the content is captured to be displaced.
const double _sourceRefinement = 2;

/// A frame that can anchor the texture of its descendants.
abstract interface class TextureOriginFrame {
  /// Whether this frame scales its layers and leaves their origin to another ancestor.
  bool get scalesLayers;
}

/// The origin of a separate textured drop shadow in the layer's paint coordinates.
/// Uses the outermost non-scaling frame's top-left corner, or [offset] for a layer outside one.
ui.Offset textureOriginOf(RenderBox layer, ui.Offset offset) {
  assert(countRenderWork((RenderWorkCounts counts) => counts.textureOriginWalks++));
  RenderBox? frame;
  for (RenderObject? ancestor = layer.parent; ancestor != null; ancestor = ancestor.parent) {
    if (ancestor case final RenderBox box && TextureOriginFrame(scalesLayers: false)) frame = box;
  }
  assert(
    countRenderWork((RenderWorkCounts counts) {
      if (frame != null) counts.textureOriginTransforms++;
    }),
  );
  final Matrix4? toLayer = frame == null ? null : Matrix4.tryInvert(layer.getTransformTo(frame));
  return offset + (toLayer == null ? ui.Offset.zero : MatrixUtils.transformPoint(toLayer, ui.Offset.zero));
}

/// Displaces [draw]'s rendered content through [texture], with a screen [pixel] in layer units.
/// [paintCoverage] paints opaque geometry separately so clipping keeps paint transparency apart from edge coverage.
void paintTexture(
  EffectDrawing draw,
  DesignTexture texture,
  ui.Rect box,
  ui.Rect bounds,
  double pixel, {
  void Function(ui.Canvas canvas)? paintCoverage,
}) {
  if (texture.radius < _leastRadius || texture.size.x == 0 || texture.size.y == 0) return draw.paint();
  final ui.FragmentProgram? program = textureProgram;
  final NoiseCoefficients? coefficients = noiseCoefficients;
  if (program == null || coefficients == null) return draw.paint();
  final ui.Canvas canvas = draw.canvas;
  final PixelGrid? grid = PixelGrid.over(canvas, bounds, pixel: pixel);
  if (grid == null) return;
  final PixelGrid sourceGrid = grid.refined(_sourceRefinement);
  final PixelGrid outputGrid = grid;
  final ui.Image source = sourceGrid.capture(draw);
  final EffectDrawing coverage = paintCoverage == null ? draw : CanvasDrawing(canvas, paintCoverage);
  final ui.Image mask = texture.clipToShape ? sourceGrid.capture(coverage) : source;
  final List<double> local = (outputGrid.toPixels.clone()..invert()).storage;
  final List<double> input = sourceGrid.toPixels.storage;
  final ui.FragmentShader shader = program.fragmentShader();
  ShaderUniforms<TextureUniform>(shader)
    ..setVec2(.imageSize, source.width.toDouble(), source.height.toDouble())
    ..setVec4(.toLocal, local[0], local[1], local[4], local[5])
    ..setVec2(.localShift, local[12], local[13])
    ..setVec4(.toSource, input[0], input[1], input[4], input[5])
    ..setVec2(.sourceShift, input[12], input[13])
    ..setVec2(.boxCenter, box.center.dx, box.center.dy)
    ..setVec2(.grain, texture.size.x, texture.size.y)
    ..setFloat(.radius, texture.radius)
    ..setFloat(.clip, texture.clipToShape ? 1 : 0)
    ..setFloat(.hasCoverage, paintCoverage == null ? 0 : 1)
    ..setUniforms(.seeds0, .yFrequency2, coefficients.of(texture.seed ?? 0));
  shader
    ..setImageSampler(0, source, filterQuality: .low)
    ..setImageSampler(1, mask, filterQuality: paintCoverage == null ? .none : .low);
  final ui.Image output = outputGrid.shade(shader);
  grid.put(canvas, output, ui.Paint());
  shader.dispose();
  if (!identical(mask, source)) mask.dispose();
  source.dispose();
  output.dispose();
}

/// Paints the ordered image filters, topmost first.
void paintFiltered(
  EffectDrawing draw,
  List<EffectFilter> filters,
  ui.Rect box,
  ui.Rect bounds, {
  BlurPass pass = .screen,
  double pixel = 1,
  void Function(ui.Canvas canvas)? paintCoverage,
  bool shadow = false,
  ui.Offset textureOrigin = ui.Offset.zero,
}) {
  final ui.Rect textureBox = shadow ? box.shift(textureOrigin) : box;
  EffectDrawing filtered = draw;
  for (int index = filters.length - 1; index >= 0; index--) {
    final EffectFilter filter = filters[index];
    final bool innermost = index == filters.length - 1;
    filtered = filtered.wrapped((EffectDrawing inner) {
      switch (filter) {
        case BlurFilter(:final Blur blur):
          paintLayerBlurred(inner, blur, box, bounds, pass: pass);
        case TextureFilter(:final DesignTexture texture):
          paintTexture(
            inner,
            shadow ? texture.copyWith(clipToShape: false) : texture,
            textureBox,
            bounds,
            pixel,
            paintCoverage: innermost ? paintCoverage : null,
          );
      }
    });
  }
  filtered.paint();
}
