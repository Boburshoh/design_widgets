// A glass over a rounded box: what's below (already frosted) seen through a bevel that bends it inwards near the
// edge, each color bent by its own amount, lit along a rim and shaded across the bevel. Drawn one pixel per pixel of
// the image of what's below.
#include <flutter/runtime_effect.glsl>

// The image's size in pixels; what's below is sampled by the share of it.
uniform vec2 uBelowSize;
// From a pixel to the box's own units: the linear part, column by column, then the shift.
uniform vec4 uToLocal;
uniform vec2 uToLocalShift;
// From a step in the box's units back to pixels.
uniform vec4 uToPixels;
// From a pixel of this pass to a pixel of the frosted source.
uniform vec4 uToBelow;
uniform vec2 uToBelowShift;
// The box's size and its corners' radii: top left, top right, bottom right, bottom left.
uniform vec2 uBox;
uniform vec4 uRadii;
uniform float uSmoothing;
// How many pixels a unit of the box spans, for the edge's smoothing.
uniform float uScale;
uniform float uRefraction;
uniform float uDepth;
uniform float uDispersion;
uniform float uSplay;
// The light's direction (0 from above, 90 from the right), in radians, and its intensity, 0 to 1.
uniform float uLightAngle;
uniform float uLightIntensity;
// A nonzero count draws one triangular frost pass instead of the glass.
uniform vec2 uFrostStep;
uniform float uFrostCount;
// The four samples' offsets in the doubled output grid, across then down.
uniform vec4 uSamplesX;
uniform vec4 uSamplesY;
uniform sampler2D uBelow;
uniform sampler2D uBelowSecond;
uniform sampler2D uBelowThird;
uniform sampler2D uBelowFourth;

out vec4 fragColor;

// The rim's brightest light on sides facing the light and on those facing away.
const float kRimLit = 1.0;
const float kRimAway = 0.6;
const float kShade = 0.05;
const float kShown = 254.0 / 255.0;
const float kBevel = 1.0;
const float kPi = 3.141592653589793;

// Signed distance to a box of [halfSize] with corners of [radius], negative inside.
float boxDistance(vec2 p, vec2 halfSize, float radius) {
  vec2 q = abs(p) - halfSize + radius;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

// A cubic's signed distance, using three starting points and two closest-point iterations at each.
float cubicDistance(vec2 p, vec2 p0, vec2 p1, vec2 p2, vec2 p3) {
  vec2 c0 = p0 - p;
  vec2 c1 = 3.0 * (p1 - p0);
  vec2 c2 = 3.0 * (p0 - 2.0 * p1 + p2);
  vec2 c3 = p3 - p0 + 3.0 * (p1 - p2);
  float best = 1e30;
  float signedBest = best;
  for (int seed = 0; seed < 3; seed++) {
    float t = float(seed) * 0.5;
    for (int iteration = 0; iteration < 2; iteration++) {
      vec2 delta = c0 + t * (c1 + t * (c2 + t * c3));
      vec2 tangent = c1 + t * (2.0 * c2 + 3.0 * t * c3);
      t -= dot(delta, tangent) / max(dot(tangent, tangent), 1e-12);
    }
    t = clamp(t, 0.0, 1.0);
    vec2 delta = c0 + t * (c1 + t * (c2 + t * c3));
    float distance = length(delta);
    if (distance < best) {
      vec2 tangent = c1 + t * (2.0 * c2 + 3.0 * t * c3);
      signedBest = distance * sign(-dot(delta, vec2(-tangent.y, tangent.x)));
      best = distance;
    }
  }
  return signedBest;
}

float smoothedBoxDistance(vec2 p, vec2 halfSize, float radius) {
  float budget = min(halfSize.x, halfSize.y);
  float smoothing = max(0.0, uSmoothing - max(0.0, radius * (1.0 + uSmoothing) - budget) / max(radius, 1e-6));
  radius = min(radius, budget);
  if (smoothing <= 1e-6 || radius <= 1e-6) return boxDistance(p, halfSize, radius);
  vec2 corner = abs(p) - halfSize;
  corner = vec2(min(corner.x, corner.y), max(corner.x, corner.y));
  float spread = radius * (1.0 + smoothing);
  if (corner.x < -spread) return corner.y;
  float angle = kPi * 0.25 * smoothing;
  float c = radius * tan(angle * 0.5) * cos(angle);
  float d = c * tan(angle);
  float arcLength = radius * sqrt(2.0) * sin(kPi * 0.25 * (1.0 - smoothing));
  float b = (spread - arcLength - c - d) / 3.0;
  float curved = cubicDistance(corner, vec2(-spread, 0.0), vec2(-spread + 2.0 * b, 0.0),
      vec2(-spread + 3.0 * b, 0.0), vec2(-spread + 3.0 * b + c, -d));
  vec2 fromCenter = corner + radius;
  float arcAngle = clamp(atan(fromCenter.y, fromCenter.x), kPi * 0.25, kPi * 0.5 - angle);
  vec2 normal = vec2(cos(arcAngle), sin(arcAngle));
  vec2 delta = fromCenter - normal * radius;
  float arc = length(delta) * sign(dot(delta, normal));
  return abs(arc) < abs(curved) ? arc : curved;
}

float cornersDistance(vec2 p, vec2 halfSize, vec4 radii, bool smoothed) {
  vec2 large = halfSize * 2.0;
  vec2 tl = p * vec2(-1.0, -1.0) + halfSize;
  vec2 tr = p * vec2(1.0, -1.0) + halfSize;
  vec2 br = p + halfSize;
  vec2 bl = p * vec2(-1.0, 1.0) + halfSize;
  if (smoothed) {
    return max(max(smoothedBoxDistance(tl, large, radii.x), smoothedBoxDistance(tr, large, radii.y)),
        max(smoothedBoxDistance(br, large, radii.z), smoothedBoxDistance(bl, large, radii.w)));
  }
  return max(max(boxDistance(tl, large, radii.x), boxDistance(tr, large, radii.y)),
      max(boxDistance(br, large, radii.z), boxDistance(bl, large, radii.w)));
}

float outlineDistance(vec2 p, vec2 halfSize) {
  if (all(equal(uRadii, vec4(uRadii.x)))) return smoothedBoxDistance(p, halfSize, uRadii.x);
  return max(boxDistance(p, halfSize, 0.0), cornersDistance(p, halfSize, uRadii, true));
}

// The outward normal of that box at [p].
vec2 boxNormal(vec2 p, vec2 halfSize, vec4 radii) {
  if (!all(equal(uRadii, vec4(uRadii.x)))) {
    float d = cornersDistance(p, halfSize, radii, false);
    return vec2(cornersDistance(p + vec2(0.1, 0.0), halfSize, radii, false) - d,
        cornersDistance(p + vec2(0.0, 0.1), halfSize, radii, false) - d) / 0.1;
  }
  float radius = min(radii.x, min(halfSize.x, halfSize.y));
  vec2 q = abs(p) - halfSize + radius;
  if (max(q.x, q.y) <= -kBevel * step(radii.x, kBevel)) return vec2(0.0);
  vec2 n = q + max(-min(q.x, q.y), 0.0);
  if (dot(n, n) < 1e-10) return vec2(0.0, sign(p.y));
  return n / max(length(n), 1e-10) * sign(p);
}

// The displacement at [d] inside the edge: a shallow lip joins the capped power curve over the bevel.
float bend(float d, float depth) {
  float peak = 0.999 * depth;
  float profile = pow(clamp((depth + kBevel - d) / max(depth, 1e-5), 0.0, 1.0), 3.5);
  float inner = min(uRefraction * depth * profile, peak);
  float edge = uRefraction * 0.2 * peak;
  float toEdge = clamp((kBevel + 0.0001 - d) / (0.7 * kBevel + 0.0001), 0.0, 1.0);
  return mix(inner, edge, toEdge);
}

vec2 toLocal(vec2 pixel) {
  return mat2(uToLocal.xy, uToLocal.zw) * pixel + uToLocalShift;
}

// The rim's light at [local] (from the box's middle), lit by [light]: it follows the box's own outline, so on a sharp
// corner each side keeps its own light right into the corner.
float rimAt(vec2 local, vec2 halfSize, vec2 light) {
  float d = -outlineDistance(local, halfSize);
  if (d >= kBevel + 0.001) {
    return 0.0;
  }
  float facing = dot(boxNormal(local, halfSize, uRadii), light);
  return (facing > 0.0 ? kRimLit : kRimAway) * smoothstep(0.35, 1.0, abs(facing)) *
      (1.0 - smoothstep(0.2 * kBevel, kBevel + 0.001, d));
}

// A lit color as the glass shows it: at most white, then 254 parts of 255 of it.
vec3 shown(vec3 color) {
  return clamp(color, 0.0, 1.0) * kShown;
}

vec3 below(vec2 pixel, int sampleIndex) {
  vec2 source = mat2(uToBelow.xy, uToBelow.zw) * pixel + uToBelowShift;
  vec2 coordinate = source / uBelowSize;
  if (sampleIndex == 0) return texture(uBelow, coordinate).rgb;
  if (sampleIndex == 1) return texture(uBelowSecond, coordinate).rgb;
  if (sampleIndex == 2) return texture(uBelowThird, coordinate).rgb;
  return texture(uBelowFourth, coordinate).rgb;
}

vec3 dispersed(vec2 pixel, vec2 offset, int sampleIndex) {
  if (uDispersion < 0.005) return below(pixel + offset, sampleIndex);
  vec3 sum = vec3(0.0);
  float weight = 0.0;
  float spread = 0.2 * uDispersion;
  for (int i = 0; i < 8; i++) {
    float t = float(i) / 7.0 - 0.5;
    float w = 1.0 - abs(2.0 * t);
    sum += vec3(below(pixel + offset * (1.0 + (t + 0.5) * spread), sampleIndex).r,
        below(pixel + offset * (1.0 + t * spread), sampleIndex).g,
        below(pixel + offset * (1.0 + (t - 0.5) * spread), sampleIndex).b) * w;
    weight += w;
  }
  return sum / weight;
}

vec4 glassAt(vec2 pixel, vec2 sampleOffset, int sampleIndex) {
  vec2 p = toLocal(pixel + sampleOffset);
  vec2 halfSize = uBox * 0.5;
  vec2 local = p - halfSize;
  float depth = min(uDepth, min(halfSize.x, halfSize.y));
  float d = -outlineDistance(local, halfSize);
  // How far, in the box's units, the points a pixel is taken at lie from its middle.
  float reach = 0.25 * (abs(uToLocal.x) + abs(uToLocal.y) + abs(uToLocal.z) + abs(uToLocal.w));
  // Past the bevel nothing bends, shades or lights.
  if (d >= max(depth, reach) + 1.0) {
    return vec4(shown(below(pixel, sampleIndex)), 1.0);
  }
  // The bevel's corners are never sharper than its depth.
  vec2 normal = boxNormal(local, halfSize, max(uRadii, vec4(max(kBevel, depth))));
  vec2 inwards = -normal;
  if (uSplay > 0.0) {
    vec2 toMiddle = -local / max(length(local), 1e-3);
    inwards = mix(inwards, toMiddle, uSplay);
  }
  vec2 offset = mat2(uToPixels.xy, uToPixels.zw) * (inwards * bend(d, depth));
  vec3 color = dispersed(pixel, offset, sampleIndex);
  vec2 light = vec2(sin(uLightAngle), -cos(uLightAngle));
  float facing = dot(-inwards, light);
  float t = clamp((depth - d) / max(depth - kBevel + 0.0001, 1e-5), 0.0, 1.0);
  float shade = -kShade * facing * t * t;
  color += uLightIntensity * shade * step(0.0, d);
  float alpha = step(0.0, d);
  // The outline, light and captured background share this sample.
  if (uLightIntensity <= 0.0 || d >= 1.0 + reach) {
    return vec4(shown(color), alpha);
  }
  return vec4(shown(color + uLightIntensity * rimAt(local, halfSize, light)), alpha);
}

void main() {
  vec2 pixel = FlutterFragCoord().xy;
  if (uFrostCount > 0.0) {
    pixel *= uScale;
    vec4 sum = texture(uBelow, pixel / uBelowSize) * uFrostCount;
    float weight = uFrostCount;
    for (int i = 1; i < 64; i += 2) {
      float first = float(i);
      if (first > uFrostCount) break;
      float second = min(first + 1.0, uFrostCount);
      float a = uFrostCount - first;
      float b = uFrostCount - second;
      float pair = a + b;
      if (pair > 0.0) {
        vec2 delta = uFrostStep * uScale * ((first * a + second * b) / pair);
        sum += (texture(uBelow, (pixel - delta) / uBelowSize) +
            texture(uBelow, (pixel + delta) / uBelowSize)) * pair;
        weight += 2.0 * pair;
      }
    }
    fragColor = sum / weight;
    return;
  }
  // Four rotated samples include each pass's captured background.
  vec4 sum = vec4(0.0);
  for (int i = 0; i < 4; i++) {
    vec4 g = glassAt(pixel, vec2(uSamplesX[i], uSamplesY[i]), i);
    sum += vec4(g.rgb * g.a, g.a);
  }
  fragColor = sum * 0.25;
}
