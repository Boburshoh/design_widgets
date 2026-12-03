#include <flutter/runtime_effect.glsl>

uniform vec4 uBelowMap;
uniform vec4 uHeightMap;
uniform vec4 uBevelMap;
uniform vec4 uMaskMap;
uniform vec4 uToLocal;
uniform vec2 uToLocalShift;
uniform vec4 uToPixels;
uniform vec2 uCenter;
uniform float uRefraction;
uniform float uDepth;
uniform float uDispersion;
uniform float uSplay;
uniform float uLightAngle;
uniform float uLightIntensity;
uniform float uTextureMask;
uniform vec4 uSamplesX;
uniform vec4 uSamplesY;

uniform vec2 uBlurSize;
uniform vec2 uBlurDelta;
uniform float uBlurCount;
uniform float uInputIsPacked;

uniform sampler2D uBelow;
uniform sampler2D uBelowSecond;
uniform sampler2D uBelowThird;
uniform sampler2D uBelowFourth;
uniform sampler2D uHeight;
uniform sampler2D uBevel;
uniform sampler2D uMask;

out vec4 fragColor;

const vec4 kHeightWeights = vec4(1.0, 1.0 / 255.0, 1.0 / 65025.0, 1.0 / 16581375.0);
const float kShown = 254.0 / 255.0;

vec2 splitHeight(float height) {
  float high = floor(height * 255.0) / 255.0;
  return vec2(high, (height - high) * 255.0);
}

vec4 packHeight(float height) {
  vec2 high = splitHeight(height);
  float remainder = (height - (high.x + high.y / 255.0)) * 65025.0;
  return vec4(high, splitHeight(remainder));
}

float blurInput(vec2 coordinate) {
  vec4 stored = texture(uBelow, coordinate);
  return uInputIsPacked > 0.5 ? dot(stored, kHeightWeights) : clamp(stored.a, 0.0, 1.0);
}

float blurredHeight(vec2 coordinate) {
  float weight = uBlurCount;
  float sum = blurInput(coordinate) * weight;
  for (int i = 1; i < 64; i += 2) {
    float first = float(i);
    if (first >= uBlurCount) break;
    float second = min(first + 1.0, uBlurCount);
    float a = uBlurCount - first;
    float b = uBlurCount - second;
    float pair = a + b;
    vec2 delta = uBlurDelta * ((first * a + second * b) / pair);
    sum += pair * (blurInput(coordinate - delta) + blurInput(coordinate + delta));
    weight += 2.0 * pair;
  }
  return sum / weight;
}

float heightAt(vec2 pixel) {
  return dot(texture(uHeight, pixel * uHeightMap.xy + uHeightMap.zw), kHeightWeights);
}

vec2 slopeAt(vec2 pixel, mat2 toPixels) {
  float reach = clamp(uDepth, 1.0, 6.0);
  vec2 right = toPixels[0] * reach;
  vec2 down = toPixels[1] * reach;
  return vec2(heightAt(pixel + right) - heightAt(pixel - right),
      heightAt(pixel + down) - heightAt(pixel - down)) / (2.0 * reach);
}

vec2 direction(vec2 value) {
  return value * inversesqrt(max(dot(value, value), 1e-12));
}

vec2 bend(vec2 slope, float lip) {
  vec2 scaled = slope * ((uDepth - 1.0) * 0.5);
  vec2 power = sign(scaled) * pow(abs(scaled), vec2(1.4));
  float peak = 0.999 * uDepth;
  vec2 inner = clamp(uRefraction * uDepth * power, vec2(-peak), vec2(peak));
  return mix(inner, uRefraction * 0.2 * peak * power, lip);
}

vec4 below(vec2 pixel, int sampleIndex) {
  vec2 uv = pixel * uBelowMap.xy + uBelowMap.zw;
  if (sampleIndex == 0) return texture(uBelow, uv);
  if (sampleIndex == 1) return texture(uBelowSecond, uv);
  if (sampleIndex == 2) return texture(uBelowThird, uv);
  return texture(uBelowFourth, uv);
}

vec4 dispersed(vec2 pixel, vec2 offset, int sampleIndex) {
  if (uDispersion < 0.001) return below(pixel + offset, sampleIndex);
  vec4 total = vec4(0.0);
  float weight = 0.0;
  for (int i = 0; i < 8; ++i) {
    float t = float(i) / 7.0 - 0.5;
    float w = 1.0 - abs(2.0 * t);
    vec4 red = below(pixel + offset * (1.0 + (t + 0.5) * uDispersion), sampleIndex);
    vec4 green = below(pixel + offset * (1.0 + t * uDispersion), sampleIndex);
    vec4 blue = below(pixel + offset * (1.0 + (t - 0.5) * uDispersion), sampleIndex);
    total += w * vec4(red.r, green.g, blue.b, max(max(red.a, green.a), blue.a));
    weight += w;
  }
  return total / weight;
}

vec4 glassAt(vec2 pixel, vec2 sampleOffset, int sampleIndex) {
  vec2 at = pixel + sampleOffset;
  float tileIndex = float(sampleIndex);
  vec2 tile = vec2(mod(tileIndex, 2.0), floor(tileIndex * 0.5));
  vec2 maskPoint = pixel * uMaskMap.xy + uMaskMap.zw;
  if (any(lessThan(maskPoint, vec2(0.0))) || any(greaterThan(maskPoint, vec2(1.0)))) return vec4(0.0);
  float coverage = texture(uMask, (maskPoint + tile) * 0.5).a;
  if (coverage <= 0.0) return vec4(0.0);
  mat2 toPixels = mat2(uToPixels.xy, uToPixels.zw);
  vec2 local = mat2(uToLocal.xy, uToLocal.zw) * at + uToLocalShift;
  vec2 slope = slopeAt(at, toPixels);
  if (uSplay > 0.0) {
    slope = length(slope) * mix(direction(slope), direction(uCenter - local), uSplay);
  }
  float alpha = texture(uBevel, (pixel * uBevelMap.xy + uBevelMap.zw + tile) * 0.5).a;
  float lip = smoothstep(0.0, 0.5, 2.0 - 2.0 * alpha);
  vec4 color = dispersed(pixel, toPixels * bend(slope, lip), sampleIndex);
  vec2 light = vec2(-sin(uLightAngle), cos(uLightAngle));
  float facing = dot(-direction(slope), light);
  float rim = smoothstep(0.35, 1.0, facing) + 0.6 * smoothstep(0.35, 1.0, -facing);
  // The outline stencil only lights samples whose centers are inside it.
  rim *= max(uTextureMask, step(0.5, coverage));
  return coverage * vec4(kShown * clamp(color.rgb + rim * lip * uLightIntensity, 0.0, 1.0), color.a);
}

void main() {
  vec2 pixel = FlutterFragCoord().xy;
  if (uBlurCount > 0.0) {
    fragColor = packHeight(blurredHeight(pixel / uBlurSize));
    return;
  }
  vec4 sum = vec4(0.0);
  for (int i = 0; i < 4; ++i) {
    sum += glassAt(pixel, vec2(uSamplesX[i], uSamplesY[i]), i);
  }
  fragColor = sum * 0.25;
}
