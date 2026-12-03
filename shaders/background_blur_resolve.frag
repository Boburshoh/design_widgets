// Averages the four shifted blur grids in one operation, without quantizing each grid's share.
#include <flutter/runtime_effect.glsl>

uniform float uScale;
uniform vec4 uFirst;
uniform vec4 uSecond;
uniform vec4 uThird;
uniform vec4 uFourth;
uniform sampler2D uFirstImage;
uniform sampler2D uSecondImage;
uniform sampler2D uThirdImage;
uniform sampler2D uFourthImage;

out vec4 fragColor;

void main() {
  vec2 pixel = FlutterFragCoord().xy * uScale;
  fragColor = 0.25 * (texture(uFirstImage, (pixel + uFirst.xy) / uFirst.zw) +
      texture(uSecondImage, (pixel + uSecond.xy) / uSecond.zw) +
      texture(uThirdImage, (pixel + uThird.xy) / uThird.zw) +
      texture(uFourthImage, (pixel + uFourth.xy) / uFourth.zw));
}
