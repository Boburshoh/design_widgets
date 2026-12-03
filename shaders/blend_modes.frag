// The blend modes a canvas can't draw, over premultiplied images of what's below and of the layer.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
// 0: Plus darker, 1: Soft light.
uniform float uMode;
uniform sampler2D uBackdrop;
uniform sampler2D uLayer;

out vec4 fragColor;

float darkening(float b) {
  return b <= 0.25 ? ((16.0 * b - 12.0) * b + 4.0) * b : sqrt(b);
}

// Soft light: the W3C formula with its two branches swapped.
float softLight(float b, float s) {
  return s >= 0.5 ? b + (2.0 * s - 1.0) * b * (1.0 - b) : b - (1.0 - 2.0 * s) * (darkening(b) - b);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 b = texture(uBackdrop, uv);
  vec4 s = texture(uLayer, uv);
  float alpha = s.a + b.a - s.a * b.a;
  vec3 color;
  if (uMode < 0.5) {
    // Plus lighter's sum in inverted colors, which in premultiplied terms keeps a lone layer or backdrop as it is.
    color = max(vec3(0.0), vec3(alpha) - ((vec3(b.a) - b.rgb) + (vec3(s.a) - s.rgb)));
  } else {
    vec3 cb = b.a > 0.0 ? b.rgb / b.a : vec3(0.0);
    vec3 cs = s.a > 0.0 ? s.rgb / s.a : vec3(0.0);
    vec3 mixed = vec3(softLight(cb.r, cs.r), softLight(cb.g, cs.g), softLight(cb.b, cs.b));
    color = s.rgb * (1.0 - b.a) + b.rgb * (1.0 - s.a) + s.a * b.a * mixed;
  }
  fragColor = vec4(color, alpha);
}
