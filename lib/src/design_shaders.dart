import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'awaited_resource.dart';
import 'noise_coefficients.dart';

/// The shaders that draw what a canvas can't: the Plus darker and Soft light blend modes, angular and diamond
/// gradients, exported blurs, noise, texture, glass, and image paints.
///
/// `DesignWidgets.load` loads them with the fonts. A design widget painted before they're loaded loads them itself and
/// paints again once they're there; until then those gradients paint their last stop's color, exported blurs are the
/// canvas's own, the two blend modes draw as normal, and noise, glass, and image paints wait.
abstract final class DesignShaders {
  /// Loads them all, once: later calls wait for the same load. A load that fails is reported through
  /// [FlutterError.reportError] and completes with its error, and the next call tries again.
  static Future<void> load() async {
    await Future.wait<void>(<Future<void>>[shaderPrograms.load(), _coefficients.load()]);
  }
}

/// The loader and cache for the package's fragment programs.
@visibleForTesting
final ShaderPrograms shaderPrograms = ShaderPrograms();
final _NoiseCoefficientTable _coefficients = _NoiseCoefficientTable();

/// The noise channels' seed and direction coefficients, or null until loaded.
NoiseCoefficients? get noiseCoefficients {
  if (_coefficients.value == null) AwaitedResource.readUnready(_coefficients);
  return _coefficients.value;
}

/// The shader that mixes Plus darker and Soft light.
ui.FragmentProgram? get blendProgram => _read(shaderPrograms._blend);

/// The shader that draws angular and diamond gradients.
ui.FragmentProgram? get gradientProgram => _read(shaderPrograms._gradient);

/// The shader that blurs an image one direction at a time.
ui.FragmentProgram? get blurProgram => _read(shaderPrograms._blur);

/// The shader that combines background blur samples at output pixels.
ui.FragmentProgram? get blurResolveProgram => _read(shaderPrograms._blurResolve);

/// The shader that draws a noise's grains.
ui.FragmentProgram? get noiseProgram => _read(shaderPrograms._noise);

/// The shader that draws a glass over what's below it.
ui.FragmentProgram? get glassProgram => _read(shaderPrograms._glass);

/// The glass shader for drawn coverage, including its packed height passes.
ui.FragmentProgram? get heightMapGlassProgram => _read(shaderPrograms._heightMapGlass);

/// The shader that displaces a texture's rendered content.
ui.FragmentProgram? get textureProgram => _read(shaderPrograms._texture);

/// The shader that samples an image and applies its color adjustments.
ui.FragmentProgram? get imageProgram => _read(shaderPrograms._image);

/// The shader that samples a pattern cell on the output pixel grid.
ui.FragmentProgram? get patternProgram => _read(shaderPrograms._pattern);

ui.FragmentProgram? _read(ui.FragmentProgram? program) {
  if (program == null) AwaitedResource.readUnready(shaderPrograms);
  return program;
}

/// The programs, loaded together: a render object that reads one before they're loaded paints again once they
/// are.
final class ShaderPrograms extends LoadedResource {
  Future<ui.FragmentProgram> Function(String asset) _loadProgram = ui.FragmentProgram.fromAsset;

  /// Replaces the program reader so a test can control load success or failure.
  @visibleForTesting
  void replaceLoader(Future<ui.FragmentProgram> Function(String asset) load) => _loadProgram = load;

  ui.FragmentProgram? _blend;
  ui.FragmentProgram? _gradient;
  ui.FragmentProgram? _blur;
  ui.FragmentProgram? _blurResolve;
  ui.FragmentProgram? _noise;
  ui.FragmentProgram? _glass;
  ui.FragmentProgram? _heightMapGlass;
  ui.FragmentProgram? _texture;
  ui.FragmentProgram? _image;
  ui.FragmentProgram? _pattern;

  @override
  String get description => 'the design shaders';

  @override
  Future<void> fetch() async {
    final Future<List<ui.FragmentProgram>> loading = Future.wait(<Future<ui.FragmentProgram>>[
      for (final String name in const <String>[
        'blend_modes.frag',
        'angular_diamond_gradients.frag',
        'gaussian_blur.frag',
        'noise.frag',
        'glass.frag',
        'glass_height_map.frag',
        'texture.frag',
        'image_paint.frag',
        'pattern_paint.frag',
        'background_blur_resolve.frag',
      ])
        _fromAsset(name),
    ]);
    final List<ui.FragmentProgram> programs = await loading;
    _blend = programs[0];
    _gradient = programs[1];
    _blur = programs[2];
    _noise = programs[3];
    _glass = programs[4];
    _heightMapGlass = programs[5];
    _texture = programs[6];
    _image = programs[7];
    _pattern = programs[8];
    _blurResolve = programs[9];
  }

  Future<ui.FragmentProgram> _fromAsset(String name) async {
    final String shader = 'shaders/$name';
    try {
      return await _loadProgram('packages/design_widgets/$shader');
    } on Exception {
      // This package's own app and tests know it without the package's prefix.
      return _loadProgram(shader);
    }
  }

  @override
  void forget() {
    super.forget();
    _blend = _gradient = _blur = _noise = _glass = _heightMapGlass = _texture = _image = _pattern = null;
  }
}

/// The numeric noise table, shared by the noise and displacement shaders.
final class _NoiseCoefficientTable extends LoadedResource {
  NoiseCoefficients? value;

  @override
  String get description => 'the noise coefficients';

  @override
  Future<void> fetch() async {
    const String asset = 'assets/noise_seed_coefficients.bin';
    try {
      value = NoiseCoefficients(await rootBundle.load('packages/design_widgets/$asset'));
    } on FlutterError {
      // This package's own app and tests know it without the package's prefix.
      value = NoiseCoefficients(await rootBundle.load(asset));
    }
  }

  @override
  void forget() {
    super.forget();
    value = null;
  }
}

/// Forgets the loaded shaders, as if none had been loaded, for tests.
@visibleForTesting
void debugForgetDesignShaders() {
  shaderPrograms.forget();
  _coefficients.forget();
}
