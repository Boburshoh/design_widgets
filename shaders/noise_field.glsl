// Preserve single rounding even when a backend expands the builtin fma into separate operations.
float fusedMultiplyAdd(float a, float b, float c) {
  precise float aSplit = a * 4097.0;
  precise float aHigh = aSplit - (aSplit - a);
  precise float aLow = a - aHigh;
  precise float bSplit = b * 4097.0;
  precise float bHigh = bSplit - (bSplit - b);
  precise float bLow = b - bHigh;
  precise float product = a * b;
  precise float productError = ((aHigh * bHigh - product) + aHigh * bLow + aLow * bHigh) + aLow * bLow;
  precise float sum = product + c;
  precise float cPart = sum - product;
  precise float productPart = sum - cPart;
  precise float sumError = (product - productPart) + (c - cPart);
  return sum + (productError + sumError);
}
vec4 fusedMultiplyAdd(vec4 a, vec4 b, vec4 c) {
  return vec4(
      fusedMultiplyAdd(a.x, b.x, c.x), fusedMultiplyAdd(a.y, b.y, c.y),
      fusedMultiplyAdd(a.z, b.z, c.z), fusedMultiplyAdd(a.w, b.w, c.w));
}

// Split-period reduction avoids backend-dependent sine approximations in the gradient hashes.
float accurateSin(float value) {
  if (abs(value) > 6588397.5) return 0.0;
  float cycles = floor(value * 0.3183098861837907 + 0.5);
  float x = ((value - cycles * 3.140625) - cycles * 0.0009670257568359375) - cycles * 0.000000627832957301;
  float xx = x * x;
  float p = fusedMultiplyAdd(xx, 1.5896910177e-10, -2.5050759689e-8);
  p = fusedMultiplyAdd(xx, p, 2.7557314297e-6);
  p = fusedMultiplyAdd(xx, p, -1.9841270114e-4);
  p = fusedMultiplyAdd(xx, p, 8.3333337680e-3);
  p = fusedMultiplyAdd(xx, p, -1.6666667163e-1);
  float sine = fusedMultiplyAdd(x * xx, p, x);
  return mod(cycles, 2.0) == 0.0 ? sine : -sine;
}
vec4 accurateSin(vec4 value) {
  return vec4(accurateSin(value.x), accurateSin(value.y), accurateSin(value.z), accurateSin(value.w));
}

vec2 twoSum(float a, float b) {
  precise float sum = a + b;
  precise float bPart = sum - a;
  precise float error = (a - (sum - bPart)) + (b - bPart);
  return vec2(sum, error);
}
vec2 twoProduct(float a, float b) {
  precise float aSplit = a * 4097.0;
  precise float aHigh = aSplit - (aSplit - a);
  precise float aLow = a - aHigh;
  precise float bSplit = b * 4097.0;
  precise float bHigh = bSplit - (bSplit - b);
  precise float bLow = b - bHigh;
  precise float product = a * b;
  precise float error = ((aHigh * bHigh - product) + aHigh * bLow + aLow * bHigh) + aLow * bLow;
  return vec2(product, error);
}
vec2 doubleAdd(vec2 a, vec2 b) {
  vec2 sum = twoSum(a.x, b.x);
  return twoSum(sum.x, sum.y + a.y + b.y);
}
vec2 doubleMultiply(vec2 a, vec2 b) {
  vec2 product = twoProduct(a.x, b.x);
  return twoSum(product.x, product.y + a.x * b.y + a.y * b.x);
}
// Compensated evaluation is needed where one ulp would wrap a fractional hash or rotate a short vector.
float preciseSin(float value) {
  if (abs(value) > 6588397.5) return 0.0;
  float cycles = floor(value * 0.3183098861837907 + 0.5);
  vec2 period = doubleMultiply(vec2(cycles, 0.0), vec2(3.1415927410125732, -8.742277657347586e-8));
  vec2 x = doubleAdd(vec2(value, 0.0), -period);
  vec2 xx = doubleMultiply(x, x);
  vec2 polynomial = vec2(-8.220635078476521e-18, -1.681478096855898e-25);
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(2.8114573589663704e-15, -1.0462084739763658e-22));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(-7.647163609812713e-13, -1.2200710471178288e-20));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(1.6059044372074283e-10, -5.352526511562726e-18));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(-2.5052107943679403e-08, -4.4176230446483665e-16));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(2.7557318844628753e-06, 3.793571224297229e-14));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(-0.00019841270113829523, 2.725596874933456e-12));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(0.008333333767950535, -4.34617203337595e-10));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(-0.1666666716337204, 4.967053879312289e-09));
  polynomial = doubleAdd(doubleMultiply(polynomial, xx), vec2(1.0, 0.0));
  vec2 result = doubleMultiply(polynomial, x);
  float sine = result.x + result.y;
  return mod(cycles, 2.0) == 0.0 ? sine : -sine;
}
float sineFraction(float angle, float multiplier, float addend) {
  float value = fusedMultiplyAdd(accurateSin(angle), multiplier, addend);
  float fraction = fract(value);
  if (fraction < 0.00025 || fraction > 0.99975) {
    value = fusedMultiplyAdd(preciseSin(angle), multiplier, addend);
    fraction = fract(value);
  }
  return fraction;
}
vec4 sineFraction(vec4 angle, vec4 multiplier) {
  return vec4(sineFraction(angle.x, multiplier.x, 0.0), sineFraction(angle.y, multiplier.y, 0.0),
      sineFraction(angle.z, multiplier.z, 0.0), sineFraction(angle.w, multiplier.w, 0.0));
}

float cellHash(vec2 cell) {
  float phase = fusedMultiplyAdd(cell.y, 78.233, cell.x * 12.9898);
  phase = fusedMultiplyAdd(-floor(phase / 3.14159), 3.14159, phase);
  return sineFraction(phase * 2.71828, 438.5453, 1.73205);
}

struct Gradients {
  vec4 x;
  vec4 y;
};

// Re-evaluate a short gradient where a rounding error would change its direction substantially.
vec2 refinedGradient(vec2 original, float seed, float cellSeed, vec2 dotAt) {
  if (original.x * original.x + original.y * original.y < 0.0025) {
    float xs = fusedMultiplyAdd(seed * cellSeed, 1.61803, 18.345);
    float ys = fusedMultiplyAdd(seed * cellSeed, 0.61803, 21.543);
    return vec2(
        2.0 * (fract(preciseSin(dotAt.x * 0.0625) * (xs + 312.0)) - 0.5),
        2.0 * (fract(preciseSin(dotAt.y * 0.0625) * (ys + 312.0)) - 0.5));
  }
  return original;
}

Gradients gradientsAt(vec2 cell, vec4 octaveSeeds, vec4 xFrequency, vec4 yFrequency) {
  float cellSeed = cellHash(cell);
  vec4 xSeed = fusedMultiplyAdd(octaveSeeds * cellSeed, vec4(1.61803), vec4(18.345));
  vec4 ySeed = fusedMultiplyAdd(octaveSeeds * cellSeed, vec4(0.61803), vec4(21.543));
  vec4 xDot = fusedMultiplyAdd(vec4(cell.y), 78.23 * xFrequency, cell.x * (12.42 * xFrequency));
  vec4 yDot = fusedMultiplyAdd(vec4(cell.y), 31.21 * yFrequency, cell.x * (-19.98 * yFrequency));
  vec4 x = 2.0 * (sineFraction(xDot * 0.0625, xSeed + 312.0) - 0.5);
  vec4 y = 2.0 * (sineFraction(yDot * 0.0625, ySeed + 312.0) - 0.5);
  if (any(lessThan(x * x + y * y, vec4(0.0025)))) {
    float phase = fusedMultiplyAdd(cell.y, 78.233, cell.x * 12.9898);
    phase = fusedMultiplyAdd(-floor(phase / 3.14159), 3.14159, phase);
    float preciseCellSeed = fract(fusedMultiplyAdd(preciseSin(phase * 2.71828), 438.5453, 1.73205));
    vec2 a = refinedGradient(vec2(x.x, y.x), octaveSeeds.x, preciseCellSeed, vec2(xDot.x, yDot.x));
    vec2 b = refinedGradient(vec2(x.y, y.y), octaveSeeds.y, preciseCellSeed, vec2(xDot.y, yDot.y));
    vec2 c = refinedGradient(vec2(x.z, y.z), octaveSeeds.z, preciseCellSeed, vec2(xDot.z, yDot.z));
    vec2 d = refinedGradient(vec2(x.w, y.w), octaveSeeds.w, preciseCellSeed, vec2(xDot.w, yDot.w));
    x = vec4(a.x, b.x, c.x, d.x);
    y = vec4(a.y, b.y, c.y, d.y);
  }
  vec4 length = sqrt(fusedMultiplyAdd(y, y, x * x));
  return Gradients(x / length, y / length);
}

vec4 gradientDot(vec2 cell, vec2 offset, vec4 octaveSeeds, vec4 xFrequency, vec4 yFrequency) {
  Gradients gradient = gradientsAt(cell, octaveSeeds, xFrequency, yFrequency);
  return fusedMultiplyAdd(vec4(offset.y), gradient.y, offset.x * gradient.x);
}

vec4 gradientNoise(vec2 at, vec4 octaveSeeds, vec4 xFrequency, vec4 yFrequency) {
  vec2 cell = floor(at);
  vec2 f = fract(at);
  vec2 fade = f * f * (3.0 - 2.0 * f);
  vec4 a = gradientDot(cell, f, octaveSeeds, xFrequency, yFrequency);
  vec4 b = gradientDot(cell + vec2(1.0, 0.0), f - vec2(1.0, 0.0), octaveSeeds, xFrequency, yFrequency);
  vec4 c = gradientDot(cell + vec2(0.0, 1.0), f - vec2(0.0, 1.0), octaveSeeds, xFrequency, yFrequency);
  vec4 d = gradientDot(cell + vec2(1.0, 1.0), f - vec2(1.0, 1.0), octaveSeeds, xFrequency, yFrequency);
  vec4 bottom = fusedMultiplyAdd(vec4(fade.x), b - a, a);
  vec4 top = fusedMultiplyAdd(vec4(fade.x), d - c, c);
  return fusedMultiplyAdd(vec4(fade.y), top - bottom, bottom);
}

vec4 field(vec2 at) {
  vec2 p = at / uGrain;
  vec4 value = gradientNoise(p, uSeeds0, uXFrequency0, uYFrequency0);
  value += gradientNoise(p * 2.0, uSeeds1, uXFrequency1, uYFrequency1) * 0.5;
  value += gradientNoise(p * 4.0, uSeeds2, uXFrequency2, uYFrequency2) * 0.25;
  return value * 0.5 + 0.5;
}

