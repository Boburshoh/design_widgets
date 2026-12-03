import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show Matrix4;

import 'backdrop_painter.dart';
import 'corner_radius.dart';
import 'design_shaders.dart';
import 'effect.dart';
import 'effect_drawing.dart';
import 'pixel_grid.dart';
import 'render_work_counts.dart';
import 'shader_uniforms.dart';

part 'glass_height_map_drawing.dart';

/// Where in a pixel of the screen the glass's four samples lie, in pixels from its middle.
const List<ui.Offset> _glassSamples = <ui.Offset>[
  ui.Offset(1 / 16, 3 / 16),
  ui.Offset(-1 / 16, -3 / 16),
  ui.Offset(-3 / 16, 1 / 16),
  ui.Offset(3 / 16, -1 / 16),
];

/// How many times finer than the screen's pixels the glass is shaded before it's put down at them.
const double _shadedRefinement = 2;

/// How many times finer than the frost's source pixels what's below is captured; the frost's first pass halves it.
const double _captureRefinement = 2;

/// How far past a shape's box [glass] reads what's below, in the shape's units, its pixels [pixel] long.
double glassReach(Glass glass, double pixel) => math.max(1, glass.frost) + pixel;

/// The reach of glass using a height map, including its maximum bend and dispersion.
double heightMapGlassReach(Glass glass, double pixel, ui.Size box) =>
    glassReach(glass, pixel) +
    _heightMapDepth(glass, box) * (glass.refraction / 100 + _Frost._dispersionSpread * glass.dispersion / 100);

double _heightMapDepth(Glass glass, ui.Size box) => math.max(1, math.min(glass.depth, box.shortestSide / 2));

/// Paints [glass] over [box], whose corners are [cornerRadius], on [canvas]: what [below] draws there, frosted, bent
/// and lit, at pixels [pixel] long in [canvas]'s units. [clip], when given, cuts it to a shape the corners alone
/// don't make. [paintCoverage] supplies the drawn coverage of the glass over [coverageBounds].
/// [paintRelief] can give the height and bevel a smaller silhouette than the coverage.
void paintGlass(
  ui.Canvas canvas,
  Glass glass, {
  required ui.Rect box,
  required CornerRadius cornerRadius,
  int cornerSmoothing = 0,
  required BackdropPainter below,
  required double pixel,
  required Matrix4 transform,
  ui.Path? clip,
  BackdropPainter? paintCoverage,
  BackdropPainter? paintRelief,
  ui.Rect? coverageBounds,
  GlassHeightMapCache? heightMaps,
}) {
  final ui.FragmentProgram? program = glassProgram;
  if (program == null) return;
  final ui.FragmentProgram? heightProgram = paintCoverage == null ? null : heightMapGlassProgram;
  if (paintCoverage != null && heightProgram == null) return;
  final double? unit = PixelGrid.over(canvas, box, pixel: pixel, transform: transform)?.unit;
  if (unit == null) return;
  final double depth = paintCoverage == null
      ? math.min(glass.depth, box.shortestSide / 2)
      : _heightMapDepth(glass, box.size);
  final _Frost frost = _Frost(glass, depth, unit);
  final ui.Rect coverage = coverageBounds ?? box;
  final ui.Rect bounds = coverage.inflate(
    paintCoverage == null ? glassReach(glass, pixel) : heightMapGlassReach(glass, pixel, box.size),
  );
  final PixelGrid? targetGrid = PixelGrid.over(canvas, bounds, pixel: pixel, transform: transform);
  if (targetGrid == null) return;
  final PixelGrid grid = targetGrid.refined(_shadedRefinement);
  final PixelGrid? sourceGrid = PixelGrid.over(canvas, bounds, pixel: pixel, unit: frost.unit, transform: transform);
  if (sourceGrid == null) return;
  final List<ui.Image> frosted = frost.capture(CanvasDrawing(canvas, below), sourceGrid, targetGrid.scale, program);
  try {
    final ui.Image? drawn = heightProgram == null
        ? _shadeGlass(
            _glassShader(
              program,
              glass,
              grid: grid,
              sourceGrid: sourceGrid,
              frosted: frosted,
              box: box,
              cornerRadius: cornerRadius,
              cornerSmoothing: cornerSmoothing,
              depth: depth,
            ),
            grid,
          )
        : _drawHeightMapGlass(
            heightProgram,
            program,
            glass,
            grid: grid,
            sourceGrid: sourceGrid,
            frosted: frosted,
            box: box,
            coverage: coverage,
            depth: depth,
            drawing: CanvasDrawing(canvas, paintCoverage!),
            relief: paintRelief == null ? null : CanvasDrawing(canvas, paintRelief),
            cache: heightMaps,
          );
    if (drawn != null) _putGlass(canvas, grid, drawn, clip);
  } finally {
    for (final ui.Image image in frosted) {
      image.dispose();
    }
  }
}

void _putGlass(ui.Canvas canvas, PixelGrid grid, ui.Image drawn, ui.Path? clip) {
  if (clip != null) {
    canvas
      ..save()
      ..clipPath(clip);
  }
  try {
    grid.put(canvas, drawn, ui.Paint());
  } finally {
    if (clip != null) canvas.restore();
    drawn.dispose();
  }
}

ui.Image _shadeGlass(ui.FragmentShader shader, PixelGrid grid) {
  try {
    return grid.shade(shader);
  } finally {
    shader.dispose();
  }
}

ui.FragmentShader _glassShader(
  ui.FragmentProgram program,
  Glass glass, {
  required PixelGrid grid,
  required PixelGrid sourceGrid,
  required List<ui.Image> frosted,
  required ui.Rect box,
  required CornerRadius cornerRadius,
  required int cornerSmoothing,
  required double depth,
}) {
  final List<double> toPixels = grid.toPixels.storage;
  final List<double> toLocal = (grid.toPixels.clone()..invert()).storage;
  final List<double> toBelow = (sourceGrid.toPixels.clone()..multiply(grid.toPixels.clone()..invert())).storage;
  final ui.RRect corners = cornerRadius.toRRect(ui.Offset.zero & box.size);
  final ui.FragmentShader shader = program.fragmentShader();
  final ShaderUniforms<GlassUniform> uniforms = ShaderUniforms<GlassUniform>(shader)
    ..setVec2(.belowSize, frosted.first.width.toDouble(), frosted.first.height.toDouble())
    ..setVec4(.toLocal, toLocal[0], toLocal[1], toLocal[4], toLocal[5])
    ..setVec2(.toLocalShift, toLocal[12] - box.left, toLocal[13] - box.top)
    ..setVec4(.toPixels, toPixels[0], toPixels[1], toPixels[4], toPixels[5])
    ..setVec4(.toBelow, toBelow[0], toBelow[1], toBelow[4], toBelow[5])
    ..setVec2(.toBelowShift, toBelow[12], toBelow[13])
    ..setVec2(.box, box.width, box.height)
    ..setVec4(.radii, corners.tlRadiusX, corners.trRadiusX, corners.brRadiusX, corners.blRadiusX)
    ..setFloat(.smoothing, cornerSmoothing / 100)
    ..setFloat(.scale, grid.unit)
    ..setFloat(.refraction, glass.refraction / 100)
    ..setFloat(.depth, depth)
    ..setFloat(.dispersion, glass.dispersion / 100)
    ..setFloat(.splay, glass.splay / 100)
    ..setFloat(.lightAngle, glass.light.angle * math.pi / 180 + math.atan2(toPixels[1], toPixels[0]))
    ..setFloat(.lightIntensity, glass.light.intensity / 100)
    ..setVec2(.frostStep, 0, 0)
    ..setFloat(.frostCount, 0);
  for (final (int i, ui.Offset sample) in _glassSamples.indexed) {
    uniforms.setFloatAt(.samplesX, i, sample.dx * _shadedRefinement);
  }
  for (final (int i, ui.Offset sample) in _glassSamples.indexed) {
    uniforms.setFloatAt(.samplesY, i, sample.dy * _shadedRefinement);
  }
  for (int sample = 0; sample < frosted.length; sample++) {
    shader.setImageSampler(sample, frosted[sample], filterQuality: .low);
  }
  return shader;
}

/// A two-pass triangular blur, captured at the resolution its expanded region leaves available.
final class _Frost {
  factory _Frost(Glass glass, double depth, double targetUnit) {
    final double radius = math.max(1, glass.frost);
    final double displacement = depth * (glass.refraction / 100 + _dispersionSpread * glass.dispersion / 100);
    final double side = radius <= 4 && displacement >= 10 ? _bentPoolSide : _poolSide;
    final double tile = _tileSide / targetUnit;
    final double unit = math.min(side / (2 * (tile + 2 * (radius + displacement))), _halfTaps / radius);
    // The expansion is rounded in the doubled source pool; the kernel keeps its unrounded count.
    final double samplingUnit = (unit * tile * 2).round() / (tile * 2);
    return _Frost._(samplingUnit, radius * unit);
  }

  const _Frost._(this.unit, this.count);

  /// The side, in pixels, of the pool a small frost under a large bend is captured in.
  static const double _bentPoolSide = 1024;

  /// The side, in pixels, of the pool any other frost is captured in.
  static const double _poolSide = 512;

  /// The side, in pixels of the screen, of the tile the frost's resolution is chosen for.
  static const double _tileSide = 256;

  /// The most source pixels a frost pass's kernel reaches on each side of its middle.
  static const double _halfTaps = 32;

  /// The share of the bend that full dispersion adds for the color bent farthest.
  static const double _dispersionSpread = 0.2;

  /// Source pixels per layer unit, kept even across the whole drawing rather than rounded separately in tiles.
  final double unit;

  /// The triangular kernel's half-width in source pixels.
  final double count;

  List<ui.Image> capture(CanvasDrawing below, PixelGrid source, double targetScale, ui.FragmentProgram program) {
    final PixelGrid grid = source.refined(_captureRefinement);
    final List<ui.Image> frosted = <ui.Image>[];
    try {
      for (final ui.Offset sample in _glassSamples) {
        final ui.Image under = grid.capture(below, shift: sample * (-grid.scale / targetScale));
        assert(countRenderWork((RenderWorkCounts counts) => counts.glassCaptures++));
        try {
          frosted.add(over(under, program));
          assert(countRenderWork((RenderWorkCounts counts) => counts.glassFrostPasses += 2));
        } finally {
          under.dispose();
        }
      }
      return frosted;
    } on Object {
      for (final ui.Image image in frosted) {
        image.dispose();
      }
      rethrow;
    }
  }

  ui.Image over(ui.Image image, ui.FragmentProgram program) {
    final ui.Image across = _pass(image, program, const ui.Offset(1, 0), downscale: _captureRefinement);
    try {
      return _pass(across, program, const ui.Offset(0, 1));
    } finally {
      across.dispose();
    }
  }

  ui.Image _pass(ui.Image image, ui.FragmentProgram program, ui.Offset step, {double downscale = 1}) {
    final ui.FragmentShader shader = program.fragmentShader();
    ShaderUniforms<GlassUniform>(shader)
      ..setVec2(.belowSize, image.width.toDouble(), image.height.toDouble())
      ..setFloat(.scale, downscale)
      ..setVec2(.frostStep, step.dx, step.dy)
      ..setFloat(.frostCount, count);
    for (int sample = 0; sample < _glassSamples.length; sample++) {
      shader.setImageSampler(sample, image, filterQuality: .low);
    }
    final int width = (image.width / downscale).round();
    final int height = (image.height / downscale).round();
    try {
      return shadePixels(shader, width, height);
    } finally {
      shader.dispose();
    }
  }
}
