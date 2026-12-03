#include <flutter/runtime_effect.glsl>

uniform vec2 uTextureSize;
uniform vec4 uToPicture;
uniform vec2 uPictureShift;
uniform vec4 uSampleAxes;
uniform float uTile;
uniform float uAdjusted;
uniform vec4 uTone;
uniform vec3 uColor;
uniform sampler2D uImage;

out vec4 fragColor;

const vec3 luma = vec3(0.2126, 0.7152, 0.0722);
const vec3 whitePoint = vec3(0.95047, 1.0, 1.08883);

float contrastLightness(float light, float contrast) {
  if (contrast < 0.0) return mix(0.2 * (light - 50.0) + 50.0, light, 1.0 + contrast);
  float t = clamp((light - 20.0) / 60.0, 0.0, 1.0);
  float curved = 100.0 * t * t * t * (t * (6.0 * t - 15.0) + 10.0);
  return mix(light, curved, contrast);
}

vec3 adjustLab(vec3 rgb) {
  vec3 xyz = vec3(
    dot(rgb, vec3(0.4124564, 0.3575761, 0.1804375)),
    dot(rgb, vec3(0.2126729, 0.7151522, 0.0721750)),
    dot(rgb, vec3(0.0193339, 0.1191920, 0.9503041))
  );
  vec3 root = pow(xyz / whitePoint, vec3(1.0 / 3.0));
  float light = contrastLightness(116.0 * root.y - 16.0, 0.3 * uTone.y);
  float a = 500.0 * (root.x - root.y) + 30.0 * uColor.x;
  float b = 200.0 * (root.y - root.z) + 30.0 * uTone.w;
  float y = (light + 16.0) / 116.0;
  vec3 inverse = vec3(y + a / 500.0, y, y - b / 200.0);
  xyz = inverse * inverse * inverse * whitePoint;
  return clamp(vec3(
    dot(xyz, vec3(3.2404542, -1.5371385, -0.4985314)),
    dot(xyz, vec3(-0.9692660, 1.8760108, 0.0415560)),
    dot(xyz, vec3(0.0556434, -0.2040259, 1.0572252))
  ), 0.0, 1.0);
}

vec3 liftExposure(vec3 rgb, float exposure) {
  float n = dot(rgb, luma);
  float negative = min(0.0, exposure);
  float correction = 3.0 * (1.0 + n * n * negative / (0.2 - negative));
  float gain = pow(10.0, 2.0 * exposure);
  float scale = 1.0 + negative / 16.0;
  vec4 levels = vec4(mix(rgb, vec3(n), 0.75), n) * scale;
  levels = levels * gain / (levels * (gain - 1.0) + 1.0);
  return clamp(levels.rgb + correction * (levels.rgb - levels.a), 0.0, 1.0);
}

vec3 adjustSaturation(vec3 rgb, float saturation) {
  float n = dot(rgb, luma);
  if (saturation <= 0.0) return rgb - (n - rgb) * saturation;
  float lo = min(rgb.r, min(rgb.g, rgb.b));
  float hi = max(rgb.r, max(rgb.g, rgb.b));
  float reach = min(n / (n - lo + 1e-6), (1.0 - n) / (hi - n + 1e-6));
  return n + (rgb - n) * min(2.0, mix(1.0, reach, saturation));
}

vec3 adjustedColor(vec3 rgb) {
  vec3 linear = pow(rgb, vec3(2.2));
  float h = dot(linear, luma) - pow(0.5, 2.2);
  float amount = h > 0.0 ? uColor.y : -0.999 * uColor.z;
  float shift = 0.75 * h * inversesqrt(1.0 + 4.0 * h * h) * amount;
  vec3 exposed = liftExposure(adjustLab(linear), uTone.x + shift);
  return pow(clamp(adjustSaturation(exposed, uTone.z), 0.0, 1.0), vec3(1.0 / 2.2));
}

vec4 atTexel(vec2 point) {
  if (uTile > 0.5) {
    point = fract(point);
  } else if (any(lessThan(point, vec2(0.0))) || any(greaterThanEqual(point, vec2(1.0)))) {
    return vec4(0.0);
  }
  vec2 texel = floor(point * uTextureSize) + 0.5;
  vec4 color = texture(uImage, texel / uTextureSize);
  if (uAdjusted > 0.5 && color.a > 0.0) {
    color.rgb = adjustedColor(clamp(color.rgb / color.a, 0.0, 1.0)) * color.a;
  }
  return color;
}

vec2 passOffset(int passIndex) {
  if (passIndex == 0) return vec2(1.0, 3.0) / 16.0;
  if (passIndex == 1) return vec2(-1.0, -3.0) / 16.0;
  if (passIndex == 2) return vec2(-3.0, 1.0) / 16.0;
  return vec2(3.0, -1.0) / 16.0;
}

vec4 samplePass(vec2 center, mat2 axes, int passIndex) {
  vec2 shift = passOffset(passIndex);
  return (
    atTexel(center + axes * (shift + vec2(-0.25, -0.25))) +
    atTexel(center + axes * (shift + vec2(0.25, -0.25))) +
    atTexel(center + axes * (shift + vec2(-0.25, 0.25))) +
    atTexel(center + axes * (shift + vec2(0.25, 0.25)))
  ) * 0.25;
}

vec4 byteLevels(vec4 color) {
  vec4 value = clamp(color, 0.0, 1.0);
  vec4 lower = floor(value * 255.0);
  // Compare 255 × value with the half step without rounding the product onto that step first.
  vec4 upper = step(value, value * 256.0 - (lower + 0.5));
  return (lower + upper) / 255.0;
}

void main() {
  vec2 center = mat2(uToPicture.xy, uToPicture.zw) * FlutterFragCoord().xy + uPictureShift;
  mat2 axes = mat2(uSampleAxes.xy, uSampleAxes.zw);
  vec4 result = byteLevels(samplePass(center, axes, 0));
  for (int passIndex = 1; passIndex < 4; passIndex++) {
    result = byteLevels(mix(result, samplePass(center, axes, passIndex), 1.0 / float(passIndex + 1)));
  }
  fragColor = result;
}
