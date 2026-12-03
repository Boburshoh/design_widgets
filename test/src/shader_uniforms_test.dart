import 'dart:io';

import 'package:design_widgets/src/shader_uniforms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final Map<String, List<Enum>> writers = <String, List<Enum>>{
    'blend_modes.frag': BlendUniform.values,
    'angular_diamond_gradients.frag': GradientUniform.values,
    'gaussian_blur.frag': BlurUniform.values,
    'background_blur_resolve.frag': BlurResolveUniform.values,
    'noise.frag': NoiseUniform.values,
    'texture.frag': TextureUniform.values,
    'glass.frag': GlassUniform.values,
    'glass_height_map.frag': HeightMapGlassUniform.values,
    'image_paint.frag': ImageUniform.values,
    'pattern_paint.frag': PatternUniform.values,
  };

  for (final MapEntry<String, List<Enum>>(key: String shader, value: List<Enum> writer) in writers.entries) {
    group(shader, () {
      final List<(String, int)> declared = _floatUniforms(shader);

      test('its writer writes as many floats as the shader declares', () {
        final ShaderUniform last = writer.last as ShaderUniform;
        final int declaredFloats = declared.fold(0, (int sum, (String, int) uniform) => sum + uniform.$2);
        expect(last.at + last.floats, declaredFloats);
      });

      test("its writer's fields are the shader's uniforms, each starting where the shader puts it", () {
        int start = 0;
        final List<(String, int, int)> expected = <(String, int, int)>[];
        for (final (String name, int floats) in declared) {
          expected.add((name, floats, start));
          start += floats;
        }
        expect(<(String, int, int)>[
          for (final Enum field in writer)
            if (field case final ShaderUniform uniform) (_uniformName(field.name), uniform.floats, uniform.at),
        ], expected);
      });
    });
  }

  test(
    "the glass's frost pass writes its downscale over uScale, its step and count over uFrostStep and uFrostCount",
    () {
      final Map<String, int> starts = _starts(_floatUniforms('glass.frag'));
      expect(GlassUniform.belowSize.at, starts['uBelowSize']);
      expect(GlassUniform.scale.at, starts['uScale']);
      expect(GlassUniform.scale.at, 25);
      expect(GlassUniform.frostStep.at, starts['uFrostStep']);
      expect(GlassUniform.frostCount.at, starts['uFrostCount']);
    },
  );

  test("the gradient shader's stops take as many places as the shader's arrays hold", () {
    final Map<String, int> starts = _starts(_floatUniforms('angular_diamond_gradients.frag'));
    expect(GradientUniform.positions.floats, GradientUniform.mostStops);
    expect(GradientUniform.colors.floats, 4 * GradientUniform.mostStops);
    expect(GradientUniform.colors.at, starts['uColors']);
    expect(GradientUniform.colors.at, 9 + GradientUniform.mostStops);
  });

  test('the noise and texture coefficients start at their first octave and end with the floats', () {
    final Map<String, int> noise = _starts(_floatUniforms('noise.frag'));
    final Map<String, int> texture = _starts(_floatUniforms('texture.frag'));
    expect(NoiseUniform.seeds0.at, noise['uSeeds0']);
    expect(TextureUniform.seeds0.at, texture['uSeeds0']);
    expect(NoiseUniform.yFrequency2.at + NoiseUniform.yFrequency2.floats - NoiseUniform.seeds0.at, 36);
    expect(TextureUniform.yFrequency2.at + TextureUniform.yFrequency2.floats - TextureUniform.seeds0.at, 36);
  });
}

/// The shader's own name for the writer's field [name]: `belowSize` is `uBelowSize`.
String _uniformName(String name) => 'u${name[0].toUpperCase()}${name.substring(1)}';

/// Where each of [uniforms]' floats start.
Map<String, int> _starts(List<(String, int)> uniforms) {
  final Map<String, int> starts = <String, int>{};
  int start = 0;
  for (final (String name, int floats) in uniforms) {
    starts[name] = start;
    start += floats;
  }
  return starts;
}

/// The float uniforms `shaders/[shader]` declares, in its order, each with its count of floats; a file it includes
/// by `#include "…"` is read where it stands. Samplers take no float.
List<(String, int)> _floatUniforms(String shader) {
  final RegExp include = RegExp(r'^\s*#include\s+"([^"]+)"');
  final RegExp uniform = RegExp(r'^\s*uniform\s+(\w+)\s+(\w+)\s*(?:\[\s*(\d+)\s*\])?\s*;');
  final List<(String, int)> uniforms = <(String, int)>[];
  for (final String line in File('shaders/$shader').readAsLinesSync()) {
    if (include.firstMatch(line) case final RegExpMatch match) {
      uniforms.addAll(_floatUniforms(match.group(1)!));
    } else if (uniform.firstMatch(line) case final RegExpMatch match) {
      final int floats = switch (match.group(1)!) {
        'float' => 1,
        'vec2' => 2,
        'vec3' => 3,
        'vec4' => 4,
        'sampler2D' => 0,
        final String type => throw StateError('$shader declares a uniform of type $type'),
      };
      if (floats > 0) uniforms.add((match.group(2)!, floats * int.parse(match.group(3) ?? '1')));
    }
  }
  return uniforms;
}
