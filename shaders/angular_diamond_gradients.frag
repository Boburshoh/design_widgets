// Angular and diamond gradients, in the space where both axes have length 1: an angular one's stop place is the turn
// from the first axis towards the second; a diamond one's, the distance along one axis plus the distance along the
// other. Colors mix unpremultiplied and aren't dithered. Where an angular one's last stop meets its first, a pixel
// takes the average of 16 places, as drawing at twice the size with 4 samples a pixel, then halving, does. The seam
// is smoothed the same over each pixel of the screen, at any zoom.
#include <flutter/runtime_effect.glsl>

// Where the center is, and the inverse of the matrix whose columns are the two axes.
uniform vec2 uCenter;
uniform vec4 uInverse;
// 0: angular, 1: diamond.
uniform float uMode;
// How long a pixel of the screen is here.
uniform float uPixel;
uniform float uCount;
uniform float uPositions[16];
uniform vec4 uColors[16];

out vec4 fragColor;

float place(vec2 at) {
  vec2 p = at - uCenter;
  vec2 uv = vec2(uInverse.x * p.x + uInverse.z * p.y, uInverse.y * p.x + uInverse.w * p.y);
  if (uMode > 0.5) return abs(uv.x) + abs(uv.y);
  float a = atan(uv.y, uv.x) / 6.283185307179586;
  // Which side of the seam a place is on goes by the sign across the first axis, which atan's approximation can
  // miss right by it; a place on the seam itself starts the turn.
  if (uv.y < 0.0) return a < 0.0 ? a + 1.0 : 0.9999999;
  return max(a, 0.0);
}

// The color at stop place [t], premultiplied.
vec4 colorAt(float t) {
  vec4 color = uColors[0];
  for (int i = 1; i < 16; i++) {
    if (float(i) >= uCount) break;
    float from = uPositions[i - 1];
    float to = uPositions[i];
    if (t >= to) {
      color = uColors[i];
    } else if (t > from) {
      color = mix(uColors[i - 1], uColors[i], (t - from) / (to - from));
      break;
    } else {
      break;
    }
  }
  return vec4(color.rgb * color.a, color.a);
}

// The standard 4-sample pattern, in a pixel drawn at twice the size: a quarter of the pixel.
vec2 sample4(int k) {
  if (k == 0) return vec2(-1.0, -3.0) / 16.0;
  if (k == 1) return vec2(3.0, -1.0) / 16.0;
  if (k == 2) return vec2(-3.0, 1.0) / 16.0;
  return vec2(1.0, 3.0) / 16.0;
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  if (uMode < 0.5) {
    // The seam crosses this pixel when its corners' places run from near the end back to near the start; every
    // place meets at the center, which a pixel around it may hold.
    float a = place(at + vec2(-0.5, -0.5) * uPixel);
    float b = place(at + vec2(0.5, -0.5) * uPixel);
    float c = place(at + vec2(-0.5, 0.5) * uPixel);
    float d = place(at + vec2(0.5, 0.5) * uPixel);
    if (max(max(a, b), max(c, d)) - min(min(a, b), min(c, d)) > 0.5 || length(at - uCenter) < 0.75 * uPixel) {
      vec4 sum = vec4(0.0);
      for (int y = 0; y < 2; y++) {
        for (int x = 0; x < 2; x++) {
          vec2 quarter = vec2(float(x), float(y)) * 0.5 - 0.25;
          for (int k = 0; k < 4; k++) {
            sum += colorAt(place(at + (quarter + sample4(k)) * uPixel));
          }
        }
      }
      fragColor = sum / 16.0;
      return;
    }
  }
  fragColor = colorAt(place(at));
}
