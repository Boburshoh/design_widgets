#include <flutter/runtime_effect.glsl>

uniform vec2 uBox; // Layer width and height in layer units.
uniform vec2 uGrain; // Grain width and height in layer units.
uniform float uDensity; // Grain density as a fraction of one.
uniform float uScale; // Supersampled pixels per layer unit.
uniform vec4 uPrimary; // Premultiplied primary color.
uniform vec4 uSecondary; // Premultiplied secondary color.
uniform float uMode; // Mono 0, Duo 1, Multi 2.
uniform float uOpacity; // Multi's opacity as a fraction of one.
uniform vec4 uSeeds0; // Four channel hashes for octave zero.
uniform vec4 uXFrequency0; // Four X direction frequencies for octave zero.
uniform vec4 uYFrequency0; // Four Y direction frequencies for octave zero.
uniform vec4 uSeeds1; // Four channel hashes for octave one.
uniform vec4 uXFrequency1; // Four X direction frequencies for octave one.
uniform vec4 uYFrequency1; // Four Y direction frequencies for octave one.
uniform vec4 uSeeds2; // Four channel hashes for octave two.
uniform vec4 uXFrequency2; // Four X direction frequencies for octave two.
uniform vec4 uYFrequency2; // Four Y direction frequencies for octave two.

out vec4 fragColor;

#include "noise_field.glsl"

float coverage(float value, bool high) {
  float start = 10.0 * ((high ? 0.75 : 0.25) - uDensity / 4.0);
  float end = start + 10.0 * (uDensity / 2.0);
  value *= 10.0;
  return step(start, value) * (1.0 - step(end, value));
}

vec4 sampleNoise(vec2 at) {
  vec4 noise = field(at);
  if (uMode > 1.5) {
    float alpha = coverage(noise.a, false) * uOpacity;
    return vec4((noise.rgb * 2.0 - 0.5) * alpha, alpha);
  }
  float luminance = fusedMultiplyAdd(0.072, noise.b, fusedMultiplyAdd(0.715, noise.g, 0.213 * noise.r));
  float dark = coverage(luminance, false);
  if (uMode < 0.5) return uPrimary * dark;
  return uSecondary * dark + uPrimary * coverage(luminance, true);
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  vec2 cell = floor(at * uScale);
  // Four rotated samples in each pixel quarter, arranged on the supersampled group.
  vec2 jitter = vec2(1.0 - 2.0 * mod(cell.y, 2.0), 2.0 * mod(cell.x, 2.0) - 1.0);
  at += jitter * (0.25 / uScale);
  fragColor = clamp(sampleNoise(at - uBox * 0.5), 0.0, 1.0);
}
