#include <flutter/runtime_effect.glsl>

uniform vec2 uTextureSize;
uniform vec2 uTexelsPerUnit;
uniform vec2 uOrigin;
uniform vec4 uBounds;
uniform float uPixel;
uniform float uFilterRadius;
uniform sampler2D uImage;

out vec4 fragColor;

vec4 texel(vec2 index) {
  return texture(uImage, (mod(index, uTextureSize) + 0.5) / uTextureSize);
}

vec4 sampleTile(vec2 at) {
  vec2 centre = (at - uOrigin) * uTexelsPerUnit - 0.5;
  vec2 first = floor(centre);
  vec2 f = fract(centre);
  vec4 top = mix(texel(first), texel(first + vec2(1.0, 0.0)), f.x);
  vec4 bottom = mix(texel(first + vec2(0.0, 1.0)), texel(first + vec2(1.0)), f.x);
  return mix(top, bottom, f.y);
}

void main() {
  // At the outer edge, sample only the footprint covered by the paint geometry.
  vec2 inset = min(vec2(uPixel * 0.5), (uBounds.zw - uBounds.xy) * 0.5);
  vec2 at = clamp(FlutterFragCoord().xy, uBounds.xy + inset, uBounds.zw - inset);
  float d = uFilterRadius;
  if (d == 0.0) {
    fragColor = sampleTile(at);
    return;
  }
  fragColor = (sampleTile(at + vec2(-d, -d)) + sampleTile(at + vec2(d, -d)) +
               sampleTile(at + vec2(-d, d)) + sampleTile(at + vec2(d, d))) * 0.25;
}
