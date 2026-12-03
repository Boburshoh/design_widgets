#include <flutter/runtime_effect.glsl>

uniform vec2 uImageSize; // Source image width and height in pixels.
uniform vec4 uToLocal; // Output pixels to layer units, linear transform.
uniform vec2 uLocalShift; // Output pixels to layer units, translation.
uniform vec4 uToSource; // Layer units to source pixels, linear transform.
uniform vec2 uSourceShift; // Layer units to source pixels, translation.
uniform vec2 uBoxCenter; // Layer box centre in layer units.
uniform vec2 uGrain; // Grain width and height in layer units.
uniform float uRadius; // Displacement radius in layer units.
uniform float uClip; // One to retain the original silhouette, zero otherwise.
uniform float uHasCoverage; // One when geometry coverage is separate from paint alpha.
uniform vec4 uSeeds0; // Four channel hashes for octave zero.
uniform vec4 uXFrequency0; // Four X direction frequencies for octave zero.
uniform vec4 uYFrequency0; // Four Y direction frequencies for octave zero.
uniform vec4 uSeeds1; // Four channel hashes for octave one.
uniform vec4 uXFrequency1; // Four X direction frequencies for octave one.
uniform vec4 uYFrequency1; // Four Y direction frequencies for octave one.
uniform vec4 uSeeds2; // Four channel hashes for octave two.
uniform vec4 uXFrequency2; // Four X direction frequencies for octave two.
uniform vec4 uYFrequency2; // Four Y direction frequencies for octave two.
uniform sampler2D uSource; // Premultiplied content to displace.
uniform sampler2D uMask; // The original geometry's coverage, or the source when shared.

out vec4 fragColor;
#include "noise_field.glsl"

vec4 sourceAt(vec2 at) {
  vec2 pixel = mat2(uToSource.xy, uToSource.zw) * at + uSourceShift;
  if (pixel.x < 0.0 || pixel.y < 0.0 || pixel.x > uImageSize.x || pixel.y > uImageSize.y) return vec4(0.0);
  return texture(uSource, pixel / uImageSize);
}

float coverageAt(vec2 at) {
  vec2 pixel = mat2(uToSource.xy, uToSource.zw) * at + uSourceShift;
  return texture(uMask, pixel / uImageSize).a;
}

vec4 paintAt(vec2 at) {
  vec4 color = sourceAt(at);
  float coverage = coverageAt(at);
  return coverage > 0.0 ? clamp(color / coverage, 0.0, 1.0) : vec4(0.0);
}

vec4 sampleTexture(vec2 pixel) {
  vec2 at = mat2(uToLocal.xy, uToLocal.zw) * pixel + uLocalShift;
  vec2 delta = (field(at - uBoxCenter).rg * 2.0 - 1.0) * uRadius;
  vec4 moved = sourceAt(at + delta);
  if (uClip > 0.5) {
    bool separate = uHasCoverage > 0.5;
    vec4 original = separate ? paintAt(at) : sourceAt(at);
    if (separate) moved = paintAt(at + delta);
    float strength = pow(original.a, 0.2) * pow(moved.a, 0.2);
    moved = separate ? paintAt(at + delta * strength) : sourceAt(at + delta * strength);
    if (original.a <= 0.0 || moved.a <= 0.0) moved = original;
    float coverage = coverageAt(at);
    if (separate) moved *= coverage;
    else if (coverage == 0.0) moved = vec4(0.0);
  }
  return clamp(moved, 0.0, 1.0);
}

void main() {
  vec2 corner = floor(FlutterFragCoord().xy) * 4.0;
  vec4 total = vec4(0.0);
  for (int j = 0; j < 4; j++) {
    for (int i = 0; i < 4; i++) {
      vec2 cell = corner + vec2(float(i), float(j));
      vec2 jitter = vec2(1.0 - 2.0 * mod(cell.y, 2.0), 2.0 * mod(cell.x, 2.0) - 1.0);
      total += sampleTexture((cell + 0.5 + jitter * 0.25) * 0.25);
    }
  }
  fragColor = total * 0.0625;
}
