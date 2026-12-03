import 'dart:ui' as ui;

/// A float uniform of one of the package's shaders: where its floats start among the shader's and how many it takes.
abstract interface class ShaderUniform {
  /// The index of its first float among the shader's floats.
  int get at;

  /// How many floats it takes: a float 1, a vec2 2, a vec4 4, an array its element's times its length.
  int get floats;
}

/// The index of each of [uniforms]' first float, each starting where the one before it ends.
List<int> _startsOf(List<ShaderUniform> uniforms) {
  final List<int> starts = <int>[];
  int next = 0;
  for (final ShaderUniform uniform in uniforms) {
    starts.add(next);
    next += uniform.floats;
  }
  return starts;
}

/// Writes [shader]'s float uniforms by their names in [U], which lists them in the shader's order.
extension type const ShaderUniforms<U extends ShaderUniform>(ui.FragmentShader shader) {
  /// Sets [uniform], a float, to [value].
  void setFloat(U uniform, double value) {
    assert(uniform.floats == 1, '$uniform is not a float');
    shader.setFloat(uniform.at, value);
  }

  /// Sets [uniform], a vec2, to ([x], [y]).
  void setVec2(U uniform, double x, double y) {
    assert(uniform.floats == 2, '$uniform is not a vec2');
    shader
      ..setFloat(uniform.at, x)
      ..setFloat(uniform.at + 1, y);
  }

  /// Sets [uniform], a vec4, to ([x], [y], [z], [w]).
  void setVec4(U uniform, double x, double y, double z, double w) {
    assert(uniform.floats == 4, '$uniform is not a vec4');
    shader
      ..setFloat(uniform.at, x)
      ..setFloat(uniform.at + 1, y)
      ..setFloat(uniform.at + 2, z)
      ..setFloat(uniform.at + 3, w);
  }

  /// Sets the float at [index] among [uniform]'s floats to [value].
  void setFloatAt(U uniform, int index, double value) {
    assert(index >= 0 && index < uniform.floats, '$uniform has no float $index');
    shader.setFloat(uniform.at + index, value);
  }

  /// Sets the uniforms from [first] through [last], in the shader's order, to [values].
  void setUniforms(U first, U last, List<double> values) {
    assert(values.length == last.at + last.floats - first.at, '${values.length} floats from $first through $last');
    for (int i = 0; i < values.length; i++) {
      shader.setFloat(first.at + i, values[i]);
    }
  }
}

/// `blend_modes.frag`'s floats: `uSize`, `uMode`; its samplers are `uBackdrop` (0) and `uLayer` (1).
enum BlendUniform implements ShaderUniform {
  /// The images' width and height in pixels.
  size(2),

  /// 0 mixes Plus darker, 1 Soft light.
  mode(1);

  const BlendUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `angular_diamond_gradients.frag`'s floats: `uCenter`, `uInverse`, `uMode`, `uPixel`, `uCount`, `uPositions[16]`,
/// `uColors[16]`.
enum GradientUniform implements ShaderUniform {
  /// Where the gradient's center is.
  center(2),

  /// The inverse of the matrix whose columns are the gradient's two axes, column by column.
  inverse(4),

  /// 0 draws an angular gradient, 1 a diamond one.
  mode(1),

  /// How long a pixel of the screen is.
  pixel(1),

  /// How many stops are set.
  count(1),

  /// The stops' positions, `0`–`1`.
  positions(mostStops),

  /// The stops' colors, unpremultiplied red, green, blue and alpha each.
  colors(4 * mostStops);

  const GradientUniform(this.floats);

  /// The most stops the shader takes; a gradient with more is resampled to this many.
  static const int mostStops = 16;

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// The blur shader's image grid, weights and optional local sampling bounds.
enum BlurUniform implements ShaderUniform {
  /// The image's width and height in pixels.
  size(2),

  /// A pixel's step along the blur: (1, 0) across, (0, 1) down.
  step(2),

  /// The Gaussian's sigma in pixels.
  sigma(1),

  /// How far from the middle, in pixels, the taps end.
  cut(1),

  /// The local x coordinate of a sample, given its position on the image grid.
  localX(4),

  /// The local y coordinate of a sample, given its position on the image grid.
  localY(4),

  /// The rectangle that contains the background blur's taps.
  bounds(4),

  /// The linear part of the transform from local coordinates back to the pixel grid.
  toPixels(4);

  const BlurUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// The blur resolve shader's transforms from the output grid to each of its four source images.
enum BlurResolveUniform implements ShaderUniform {
  /// The source pixels per output pixel, shared by all samples.
  scale(1),

  /// The first sample's offset in source pixels and image size.
  first(4),

  /// The second sample's offset in source pixels and image size.
  second(4),

  /// The third sample's offset in source pixels and image size.
  third(4),

  /// The fourth sample's offset in source pixels and image size.
  fourth(4);

  const BlurResolveUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `noise.frag`'s floats: `uBox`, `uGrain`, `uDensity`, `uScale`, `uPrimary`, `uSecondary`, `uMode`, `uOpacity`, then
/// `uSeeds`, `uXFrequency` and `uYFrequency` of octaves 0, 1 and 2.
enum NoiseUniform implements ShaderUniform {
  /// The layer's width and height in layer units.
  box(2),

  /// A grain's width and height in layer units.
  grain(2),

  /// The grains' density as a fraction of one.
  density(1),

  /// Supersampled pixels per layer unit.
  scale(1),

  /// The premultiplied primary color.
  primary(4),

  /// The premultiplied secondary color.
  secondary(4),

  /// Mono 0, Duo 1, Multi 2.
  mode(1),

  /// Multi's opacity as a fraction of one.
  opacity(1),

  /// Four channel hashes for octave zero.
  seeds0(4),

  /// Four across frequencies for octave zero.
  xFrequency0(4),

  /// Four down frequencies for octave zero.
  yFrequency0(4),

  /// Four channel hashes for octave one.
  seeds1(4),

  /// Four across frequencies for octave one.
  xFrequency1(4),

  /// Four down frequencies for octave one.
  yFrequency1(4),

  /// Four channel hashes for octave two.
  seeds2(4),

  /// Four across frequencies for octave two.
  xFrequency2(4),

  /// Four down frequencies for octave two.
  yFrequency2(4);

  const NoiseUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `texture.frag`'s floats: `uImageSize`, `uToLocal`, `uLocalShift`, `uToSource`, `uSourceShift`, `uBoxCenter`,
/// `uGrain`, `uRadius`, `uClip`, `uHasCoverage`, then `uSeeds`, `uXFrequency` and `uYFrequency` of octaves 0, 1 and
/// 2; its samplers are `uSource` (0) and `uMask` (1).
enum TextureUniform implements ShaderUniform {
  /// The source image's width and height in pixels.
  imageSize(2),

  /// From output pixels to layer units: the linear part, column by column.
  toLocal(4),

  /// From output pixels to layer units: the shift.
  localShift(2),

  /// From layer units to source pixels: the linear part, column by column.
  toSource(4),

  /// From layer units to source pixels: the shift.
  sourceShift(2),

  /// The layer box's centre in layer units.
  boxCenter(2),

  /// A grain's width and height in layer units.
  grain(2),

  /// The displacement's radius in layer units.
  radius(1),

  /// One to keep the original silhouette, zero otherwise.
  clip(1),

  /// One when the geometry's coverage is apart from the paint's alpha.
  hasCoverage(1),

  /// Four channel hashes for octave zero.
  seeds0(4),

  /// Four across frequencies for octave zero.
  xFrequency0(4),

  /// Four down frequencies for octave zero.
  yFrequency0(4),

  /// Four channel hashes for octave one.
  seeds1(4),

  /// Four across frequencies for octave one.
  xFrequency1(4),

  /// Four down frequencies for octave one.
  yFrequency1(4),

  /// Four channel hashes for octave two.
  seeds2(4),

  /// Four across frequencies for octave two.
  xFrequency2(4),

  /// Four down frequencies for octave two.
  yFrequency2(4);

  const TextureUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `glass.frag`'s floats: `uBelowSize`, `uToLocal`, `uToLocalShift`, `uToPixels`, `uToBelow`, `uToBelowShift`, `uBox`,
/// `uRadii`, `uSmoothing`, `uScale`, `uRefraction`, `uDepth`, `uDispersion`, `uSplay`, `uLightAngle`,
/// `uLightIntensity`, `uFrostStep`, `uFrostCount`, `uSamplesX`, `uSamplesY`; its samplers are `uBelow`,
/// `uBelowSecond`, `uBelowThird` and `uBelowFourth` (0 to 3). A frost pass sets only `uBelowSize`, `uScale`,
/// `uFrostStep` and `uFrostCount`.
enum GlassUniform implements ShaderUniform {
  /// The image of what's below: its width and height in pixels.
  belowSize(2),

  /// From a pixel to the box's own units: the linear part, column by column.
  toLocal(4),

  /// From a pixel to the box's own units: the shift.
  toLocalShift(2),

  /// From a step in the box's units back to pixels, column by column.
  toPixels(4),

  /// From a pixel of this pass to a pixel of the frosted source: the linear part, column by column.
  toBelow(4),

  /// From a pixel of this pass to a pixel of the frosted source: the shift.
  toBelowShift(2),

  /// The box's width and height.
  box(2),

  /// The corners' radii: top left, top right, bottom right, bottom left.
  radii(4),

  /// The corners' smoothing as a fraction of one.
  smoothing(1),

  /// How many pixels a unit of the box spans; a frost pass's downscale.
  scale(1),

  /// The refraction as a fraction of one.
  refraction(1),

  /// The bevel's depth in the box's units.
  depth(1),

  /// The dispersion as a fraction of one.
  dispersion(1),

  /// The splay as a fraction of one.
  splay(1),

  /// The light's direction in radians.
  lightAngle(1),

  /// The light's intensity as a fraction of one.
  lightIntensity(1),

  /// A frost pass's step: (1, 0) across, (0, 1) down.
  frostStep(2),

  /// A frost pass's kernel half-width in source pixels; nonzero draws a frost pass instead of the glass.
  frostCount(1),

  /// The four samples' offsets across, in the doubled output grid.
  samplesX(4),

  /// The four samples' offsets down, in the doubled output grid.
  samplesY(4);

  const GlassUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `glass_height_map.frag`'s floats, with backdrop samples 0–3 and height, bevel and mask textures 4–6.
enum HeightMapGlassUniform implements ShaderUniform {
  /// The scale and translation from output pixels to normalized backdrop coordinates.
  belowMap(4),

  /// The scale and translation from output pixels to normalized height coordinates.
  heightMap(4),

  /// The scale and translation from output pixels to normalized bevel coordinates.
  bevelMap(4),

  /// The scale and translation from output pixels to normalized mask coordinates.
  maskMap(4),

  /// The linear part of the transform from output pixels to layer coordinates.
  toLocal(4),

  /// The translation from output pixels to layer coordinates.
  toLocalShift(2),

  /// The linear part of the transform from layer coordinates to output pixels.
  toPixels(4),

  /// The point toward which splay bends the rays, in layer coordinates.
  center(2),

  /// The refraction as a fraction of one.
  refraction(1),

  /// The depth in layer units.
  depth(1),

  /// The fraction of the displacement by which to spread the colors.
  dispersion(1),

  /// The fraction of the slope direction mixed toward the center.
  splay(1),

  /// The light angle in radians after accounting for layer rotation.
  lightAngle(1),

  /// The rim lights' intensity as a fraction of one.
  lightIntensity(1),

  /// Whether an image or stroke supplies texture alpha for the rim.
  textureMask(1),

  /// The four sample offsets across in output pixels.
  samplesX(4),

  /// The four sample offsets down in output pixels.
  samplesY(4),

  /// A height pass's input width and height in pixels.
  blurSize(2),

  /// A height pass's step in normalized input coordinates.
  blurDelta(2),

  /// A height pass's kernel half-width in input pixels, zero when drawing glass.
  blurCount(1),

  /// Whether a height pass reads packed height components.
  inputIsPacked(1);

  const HeightMapGlassUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// `image_paint.frag`'s float uniforms. Its source texture is sampler 0.
enum ImageUniform implements ShaderUniform {
  /// The selected texture's size in pixels.
  textureSize(2),

  /// From layer units to normalized picture coordinates, column by column.
  toPicture(4),

  /// The translation into normalized picture coordinates.
  pictureShift(2),

  /// A step across and down an output pixel, in normalized picture coordinates.
  sampleAxes(4),

  /// Whether to wrap samples at the texture's edges.
  tile(1),

  /// Whether any color adjustment is active.
  adjusted(1),

  /// Exposure, contrast, saturation, and temperature.
  tone(4),

  /// Tint, highlights, and shadows.
  color(3);

  const ImageUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}

/// The floats of `pattern_paint.frag`; sampler 0 is the repeat cell.
enum PatternUniform implements ShaderUniform {
  /// The repeat cell's size in texels.
  textureSize(2),

  /// The repeat cell's texels per layer unit on each axis.
  texelsPerUnit(2),

  /// The first tile's position in layer units.
  origin(2),

  /// The paint's coverage bounds in layer units.
  bounds(4),

  /// The width of an output pixel in layer units.
  pixel(1),

  /// The distance from the sample center to each footprint probe.
  filterRadius(1);

  const PatternUniform(this.floats);

  @override
  final int floats;

  @override
  int get at => _starts[index];

  static final List<int> _starts = _startsOf(values);
}
