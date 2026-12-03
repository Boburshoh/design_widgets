import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'blur_quality.dart';
import 'design_shaders.dart';
import 'effect_drawing.dart';
import 'pixel_grid.dart';
import 'shader_uniforms.dart';

/// Paints a backdrop on a reduced device-pixel grid, with a triangular average along each local axis.
bool paintSampledBackgroundBlur(
  CanvasDrawing drawing, {
  required BlurPass pass,
  required double radius,
  required ui.Rect output,
  required ui.Rect sampleBounds,
}) {
  final ui.FragmentProgram? program = blurProgram;
  final ui.FragmentProgram? resolve = blurResolveProgram;
  if (program == null || resolve == null || radius <= 0) return false;
  final ui.Canvas canvas = drawing.canvas;
  final Matrix4 device = Matrix4.fromFloat64List(canvas.getTransform());
  final List<double> m = device.storage;
  final double scale = math.sqrt((m[0] * m[5] - m[1] * m[4]).abs());
  if (!(scale > 0) || !scale.isFinite) return false;
  final double deviceScale = math.max(1, 1 / (scale * pass.pixel));
  final double reach = radius * deviceScale * math.max(m[0].abs() + m[4].abs(), m[1].abs() + m[5].abs());
  // Reserve space for the kernel on both sides of the tile before sampling it.
  const double tile = 256;
  final double density = (tile * tile / (tile + 2 * reach)).roundToDouble().clamp(1, tile) / tile;
  final double unit = math.min(blurReach / radius, scale * deviceScale * density);
  final ui.Rect source = output
      .inflate(radius + 2 / unit)
      .intersect(sampleBounds.inflate(2 / unit))
      .expandToInclude(output);
  final double phase = (tile / 2 * (1 - density)) % 1;
  const List<ui.Offset> offsets = <ui.Offset>[
    ui.Offset(-0.0625, -0.1875),
    ui.Offset(0.0625, 0.1875),
    ui.Offset(0.1875, -0.0625),
    ui.Offset(-0.1875, 0.0625),
  ];
  final PixelGrid? target = PixelGrid.over(canvas, output, pixel: pass.pixel);
  if (target == null) return false;
  final Matrix4? fromTarget = Matrix4.tryInvert(target.toPixels);
  if (fromTarget == null) return false;
  final ui.FragmentShader shader = resolve.fragmentShader();
  final List<ui.Image> images = <ui.Image>[];
  try {
    final ShaderUniforms<BlurResolveUniform> uniforms = ShaderUniforms<BlurResolveUniform>(shader);
    for (final (int index, ui.Offset offset) in offsets.indexed) {
      final PixelGrid? grid = PixelGrid.over(
        canvas,
        source,
        pixel: pass.pixel,
        unit: unit,
        phase: ui.Offset(phase, phase) + offset * density,
      );
      if (grid == null) return false;
      final Matrix4? local = Matrix4.tryInvert(grid.toPixels);
      if (local == null) return false;
      final ui.Image result = _blurSample(drawing, program, grid, local, sampleBounds, radius);
      images.add(result);
      final List<double> relative = (grid.toPixels.clone()..multiply(fromTarget)).storage;
      uniforms
        ..setFloat(.scale, relative[0])
        ..setVec4(
          BlurResolveUniform.values[index + 1],
          relative[12],
          relative[13],
          grid.width.toDouble(),
          grid.height.toDouble(),
        );
      shader.setImageSampler(index, result, filterQuality: .low);
    }
    final ui.Image resolved = target.shade(shader);
    try {
      target.put(canvas, resolved, ui.Paint());
    } finally {
      resolved.dispose();
    }
  } finally {
    shader.dispose();
    for (final ui.Image image in images) {
      image.dispose();
    }
  }
  return true;
}

ui.Image _blurSample(
  CanvasDrawing drawing,
  ui.FragmentProgram program,
  PixelGrid grid,
  Matrix4 local,
  ui.Rect sampleBounds,
  double radius,
) {
  final ui.Image source = grid.capture(drawing);
  try {
    final ui.Image along = _blurAxis(program, grid, local, source, sampleBounds, radius, horizontal: true);
    try {
      return _blurAxis(program, grid, local, along, sampleBounds, radius, horizontal: false);
    } finally {
      along.dispose();
    }
  } finally {
    source.dispose();
  }
}

ui.Image _blurAxis(
  ui.FragmentProgram program,
  PixelGrid grid,
  Matrix4 local,
  ui.Image source,
  ui.Rect sampleBounds,
  double radius, {
  required bool horizontal,
}) {
  final List<double> pixels = grid.toPixels.storage;
  final List<double> layer = local.storage;
  final int axis = horizontal ? 0 : 4;
  final ui.FragmentShader shader = program.fragmentShader();
  ShaderUniforms<BlurUniform>(shader)
    ..setVec2(.size, grid.width.toDouble(), grid.height.toDouble())
    ..setVec2(.step, pixels[axis] / grid.unit, pixels[axis + 1] / grid.unit)
    ..setFloat(.sigma, 0)
    ..setFloat(.cut, radius * grid.unit)
    ..setVec4(.localX, layer[0], layer[4], layer[12], 0)
    ..setVec4(.localY, layer[1], layer[5], layer[13], 0)
    ..setVec4(.bounds, sampleBounds.left, sampleBounds.top, sampleBounds.right, sampleBounds.bottom)
    ..setVec4(.toPixels, pixels[0], pixels[1], pixels[4], pixels[5]);
  shader.setImageSampler(0, source, filterQuality: .low);
  try {
    return grid.shade(shader);
  } finally {
    shader.dispose();
  }
}
