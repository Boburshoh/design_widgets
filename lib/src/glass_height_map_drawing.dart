part of 'glass_drawing.dart';

typedef _GlassGridKey = (ui.Rect pixels, Matrix4 toPixels);

_GlassGridKey _gridKey(PixelGrid grid) => (grid.pixels, grid.toPixels);

final class _HeightMapImages {
  _HeightMapImages(this.height, this.bevel, this.mask);

  final ui.Image height, bevel, mask;

  void dispose() {
    mask.dispose();
    bevel.dispose();
    height.dispose();
  }
}

/// The maps kept by a render object while its coverage and sampling grid stay the same.
final class GlassHeightMapCache {
  /// Creates an empty cache.
  GlassHeightMapCache();

  (_GlassGridKey, _GlassGridKey, _GlassGridKey, double)? _key;
  _HeightMapImages? _images;

  _HeightMapImages _resolve(
    PixelGrid height,
    PixelGrid bevel,
    PixelGrid mask,
    double count,
    _HeightMapImages Function() make,
  ) {
    final (_GlassGridKey, _GlassGridKey, _GlassGridKey, double) key = (
      _gridKey(height),
      _gridKey(bevel),
      _gridKey(mask),
      count,
    );
    if (key != _key) {
      forget();
      _images = make();
      _key = key;
    }
    return _images!;
  }

  /// Releases the maps when the coverage changes or the render object no longer needs them.
  void forget() {
    _images?.dispose();
    _images = null;
    _key = null;
  }
}

/// Blurs one direction to a packed height image.
///
/// The [step] is one texel across or down. With [packed], the input supplies encoded heights.
ui.Image blurGlassHeight(ui.Image image, {required double count, required ui.Offset step, required bool packed}) {
  final ui.FragmentShader shader = heightMapGlassProgram!.fragmentShader();
  try {
    ShaderUniforms<HeightMapGlassUniform>(shader)
      ..setVec2(.blurSize, image.width.toDouble(), image.height.toDouble())
      ..setVec2(.blurDelta, step.dx / image.width, step.dy / image.height)
      ..setFloat(.blurCount, count)
      ..setFloat(.inputIsPacked, packed ? 1 : 0);
    for (int i = 0; i < 7; i++) {
      shader.setImageSampler(i, image, filterQuality: .low);
    }
    return shadePixels(shader, image.width, image.height);
  } finally {
    shader.dispose();
  }
}

ui.Image _captureHeight(PixelGrid grid, CanvasDrawing drawing, double count) {
  final ui.Image mask = grid.capture(drawing);
  final ui.Image across;
  try {
    across = blurGlassHeight(mask, count: count, step: const ui.Offset(1, 0), packed: false);
  } finally {
    mask.dispose();
  }
  try {
    return blurGlassHeight(across, count: count, step: const ui.Offset(0, 1), packed: true);
  } finally {
    across.dispose();
  }
}

ui.Image _captureGlassSamples(PixelGrid grid, double targetScale, CanvasDrawing drawing) {
  final ui.Size tile = ui.Size(grid.width.toDouble(), grid.height.toDouble());
  final CanvasDrawing samples = CanvasDrawing(drawing.canvas, (ui.Canvas canvas) {
    for (final (int i, ui.Offset sample) in _glassSamples.indexed) {
      final ui.Offset shift = sample * (-grid.scale / targetScale);
      canvas
        ..save()
        ..translate(i.isOdd ? tile.width : 0, i >= 2 ? tile.height : 0)
        ..clipRect(ui.Offset.zero & tile)
        ..translate(shift.dx, shift.dy)
        ..transform(grid.toPixels.storage);
      drawing.draw(canvas);
      canvas.restore();
    }
  });
  // The four samples share a capture. Each tile keeps its own raster position.
  return captureDrawing(samples, ui.Offset.zero & (tile * 2), transform: Matrix4.identity());
}

ui.Image _captureBevel(PixelGrid grid, double targetScale, CanvasDrawing drawing, ui.FragmentProgram program) {
  final ui.Image mask = _captureGlassSamples(grid.refined(_captureRefinement), targetScale, drawing);
  try {
    return _Frost._(grid.unit, grid.unit).over(mask, program);
  } finally {
    mask.dispose();
  }
}

ui.Image? _drawHeightMapGlass(
  ui.FragmentProgram program,
  ui.FragmentProgram frostProgram,
  Glass glass, {
  required PixelGrid grid,
  required PixelGrid sourceGrid,
  required List<ui.Image> frosted,
  required ui.Rect box,
  required ui.Rect coverage,
  required double depth,
  required CanvasDrawing drawing,
  required CanvasDrawing? relief,
  required GlassHeightMapCache? cache,
}) {
  final ui.Canvas canvas = drawing.canvas;
  final double tile = _Frost._tileSide / (grid.unit / _shadedRefinement);
  final double radius = depth / 2;
  final double reach = radius + depth.clamp(1.0, 6.0);
  final double heightDensity = math.min(512 / (tile + 2 * reach), 64 / radius);
  final double bevelDensity = 256 / (tile + 2);
  final PixelGrid? heightGrid = PixelGrid.over(
    canvas,
    coverage.inflate(reach),
    pixel: 1,
    unit: (heightDensity * tile).round() / tile,
    transform: grid.toCanvas,
  );
  final PixelGrid? bevelGrid = PixelGrid.over(
    canvas,
    coverage.inflate(1),
    pixel: 1,
    unit: (bevelDensity * tile).round() / tile,
    transform: grid.toCanvas,
  );
  final PixelGrid? maskGrid = PixelGrid.over(
    canvas,
    coverage.inflate(1 / grid.unit),
    pixel: 1,
    unit: grid.unit * _captureRefinement,
    transform: grid.toCanvas,
  );
  if (heightGrid == null || bevelGrid == null || maskGrid == null) return null;
  final double count = heightDensity * radius;
  _HeightMapImages make() => _heightMapImages(
    heightGrid,
    bevelGrid,
    maskGrid,
    drawing,
    relief ?? drawing,
    count,
    grid.scale / _shadedRefinement,
    frostProgram,
  );
  final _HeightMapImages maps = cache?._resolve(heightGrid, bevelGrid, maskGrid, count, make) ?? make();
  try {
    final ui.FragmentShader shader = _heightMapShader(
      program,
      glass,
      grid: grid,
      sourceGrid: sourceGrid,
      heightGrid: heightGrid,
      bevelGrid: bevelGrid,
      maskGrid: maskGrid,
      frosted: frosted,
      maps: maps,
      box: box,
      depth: depth,
      textureMask: relief != null,
    );
    return _shadeGlass(shader, grid);
  } finally {
    if (cache == null) maps.dispose();
  }
}

_HeightMapImages _heightMapImages(
  PixelGrid heightGrid,
  PixelGrid bevelGrid,
  PixelGrid maskGrid,
  CanvasDrawing drawing,
  CanvasDrawing relief,
  double count,
  double targetScale,
  ui.FragmentProgram frostProgram,
) {
  final ui.Image height = _captureHeight(heightGrid, relief, count);
  ui.Image? bevel;
  try {
    bevel = _captureBevel(bevelGrid, targetScale, relief, frostProgram);
    final ui.Image mask = _captureGlassSamples(maskGrid, targetScale, drawing);
    assert(countRenderWork((RenderWorkCounts counts) => counts.glassHeightMaps++));
    return _HeightMapImages(height, bevel, mask);
  } on Object {
    bevel?.dispose();
    height.dispose();
    rethrow;
  }
}

ui.FragmentShader _heightMapShader(
  ui.FragmentProgram program,
  Glass glass, {
  required PixelGrid grid,
  required PixelGrid sourceGrid,
  required PixelGrid heightGrid,
  required PixelGrid bevelGrid,
  required PixelGrid maskGrid,
  required List<ui.Image> frosted,
  required _HeightMapImages maps,
  required ui.Rect box,
  required double depth,
  required bool textureMask,
}) {
  final List<double> toPixels = grid.toPixels.storage;
  final List<double> toLocal = (grid.toPixels.clone()..invert()).storage;
  final ui.FragmentShader shader = program.fragmentShader();
  final ShaderUniforms<HeightMapGlassUniform> uniforms = ShaderUniforms<HeightMapGlassUniform>(shader)
    ..setVec4(.toLocal, toLocal[0], toLocal[1], toLocal[4], toLocal[5])
    ..setVec2(.toLocalShift, toLocal[12], toLocal[13])
    ..setVec4(.toPixels, toPixels[0], toPixels[1], toPixels[4], toPixels[5])
    ..setVec2(.center, box.center.dx, box.center.dy)
    ..setFloat(.refraction, glass.refraction / 100)
    ..setFloat(.depth, depth)
    ..setFloat(.dispersion, _Frost._dispersionSpread * glass.dispersion / 100)
    ..setFloat(.splay, glass.splay / 100)
    ..setFloat(.lightAngle, glass.light.angle * math.pi / 180 - math.atan2(toPixels[1], toPixels[0]))
    ..setFloat(.lightIntensity, glass.light.intensity / 100)
    ..setFloat(.textureMask, textureMask ? 1 : 0)
    ..setFloat(.blurCount, 0);
  _setGlassGrid(uniforms, .belowMap, grid, sourceGrid);
  _setGlassGrid(uniforms, .heightMap, grid, heightGrid);
  _setGlassGrid(uniforms, .bevelMap, grid, bevelGrid);
  _setGlassGrid(uniforms, .maskMap, grid, maskGrid);
  for (final (int i, ui.Offset sample) in _glassSamples.indexed) {
    uniforms
      ..setFloatAt(.samplesX, i, sample.dx * _shadedRefinement)
      ..setFloatAt(.samplesY, i, sample.dy * _shadedRefinement);
    shader.setImageSampler(i, frosted[i], filterQuality: .low);
  }
  shader
    ..setImageSampler(4, maps.height, filterQuality: .low)
    ..setImageSampler(5, maps.bevel, filterQuality: .low)
    ..setImageSampler(6, maps.mask, filterQuality: .low);
  return shader;
}

/// The output grid and its inputs share a device transform, with their own sampling scale and origin.
void _setGlassGrid(
  ShaderUniforms<HeightMapGlassUniform> uniforms,
  HeightMapGlassUniform field,
  PixelGrid output,
  PixelGrid input,
) {
  final double ratio = input.scale / output.scale;
  uniforms.setVec4(
    field,
    ratio / input.width,
    ratio / input.height,
    (output.pixels.left * ratio - input.pixels.left) / input.width,
    (output.pixels.top * ratio - input.pixels.top) / input.height,
  );
}
