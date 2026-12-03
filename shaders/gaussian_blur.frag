// One direction of a blur over a premultiplied image: a Gaussian whose taps fade out over the pixel past its cut,
// nothing beyond the image's edge.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
// A pixel's step along the blur: (1, 0) across, (0, 1) down.
uniform vec2 uStep;
uniform float uSigma;
uniform float uCut;
uniform vec4 uLocalX;
uniform vec4 uLocalY;
uniform vec4 uBounds;
uniform vec4 uToPixels;
uniform sampler2D uImage;

out vec4 fragColor;

// The farthest tap from the middle; a wider blur is drawn smaller first.
const int kMost = 256;

vec2 localAt(vec2 pixel) {
  return vec2(dot(uLocalX.xyz, vec3(pixel, 1.0)), dot(uLocalY.xyz, vec3(pixel, 1.0)));
}

vec4 backdropAverage(vec2 at) {
  vec2 local = localAt(at);
  vec2 center = clamp(local, uBounds.xy, uBounds.zw);
  vec2 sampleAt = at + mat2(uToPixels) * (center - local);
  vec2 localStep = vec2(dot(uLocalX.xy, uStep), dot(uLocalY.xy, uStep));
  float reach = min(ceil(uCut) - 1.0, float(kMost));
  vec4 sum = vec4(0.0);
  float total = 0.0;
  for (int k = 0; k <= 2 * kMost; k++) {
    float i = float(k) - reach;
    if (i > reach) break;
    vec2 point = center + localStep * i;
    if (any(lessThan(point, uBounds.xy)) || any(greaterThan(point, uBounds.zw))) continue;
    float weight = uCut - abs(i);
    sum += weight * texture(uImage, (sampleAt + uStep * i) / uSize);
    total += weight;
  }
  return sum / max(total, 0.00001);
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  if (uSigma == 0.0) {
    fragColor = backdropAverage(at);
    return;
  }
  float reach = min(floor(uCut) + 1.0, float(kMost));
  float spread = 2.0 * uSigma * uSigma;
  vec4 sum = vec4(0.0);
  float total = 0.0;
  for (int k = 0; k <= 2 * kMost; k++) {
    float i = float(k) - reach;
    if (i > reach) {
      break;
    }
    float weight = exp(-i * i / spread) * clamp(uCut - abs(i) + 1.0, 0.0, 1.0);
    total += weight;
    vec2 tap = at + uStep * i;
    if (tap.x > 0.0 && tap.y > 0.0 && tap.x < uSize.x && tap.y < uSize.y) {
      sum += weight * texture(uImage, tap / uSize);
    }
  }
  fragColor = sum / total;
}
