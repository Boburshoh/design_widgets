import 'dart:math' as math;
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// Noise has a fixed pattern for its seed and shape size: coverage, scale, coloring and paint alpha stay independent.
void main() {
  const HexColor black = HexColor(0x000000);

  Future<(int, Uint8List)> capture(WidgetTester tester, Widget widget) async {
    // The image is one pixel per unit, as the screen it's drawn for.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    final Pixels pixels = await captureWidget(tester, widget, alignment: Alignment.center);
    return (pixels.width, pixels.rgba);
  }

  Widget noisy(double size, List<ShapeEffect> effects, {List<Fill>? fill, Stroke? stroke}) => DesignRectangle(
    width: size,
    height: size,
    fill: fill ?? const <Fill>[.solid(HexColor(0xFFFFFF))],
    stroke: stroke,
    effects: effects,
  );

  // Coverage needs the whole field: a small centre crop can land on a dense or sparse grain cluster.
  Widget thumbnail(double units, double pixels, List<ShapeEffect> effects) => SizedBox.square(
    dimension: pixels,
    child: OverflowBox(
      alignment: .topLeft,
      minWidth: units,
      maxWidth: units,
      minHeight: units,
      maxHeight: units,
      child: Transform.scale(scale: pixels / units, alignment: .topLeft, child: noisy(units, effects)),
    ),
  );

  // How dark each pixel is, 0 to 1.
  List<double> darkness(Uint8List pixels) => <double>[for (int i = 0; i < pixels.length; i += 4) 1 - pixels[i] / 255];

  double mean(List<double> v) => v.reduce((double a, double b) => a + b) / v.length;

  double autocorrelation(List<double> v, int width, int lag) {
    final double m = mean(v);
    double variance = 0;
    for (final double p in v) {
      variance += (p - m) * (p - m);
    }
    variance /= v.length;
    double sum = 0;
    int count = 0;
    for (int y = 0; y < v.length ~/ width; y++) {
      for (int x = 0; x + lag < width; x++) {
        sum += (v[y * width + x] - m) * (v[y * width + x + lag] - m);
        count++;
      }
    }
    return sum / count / variance;
  }

  testWidgets('a seed reproduces its pattern and another seed changes the grains', (WidgetTester tester) async {
    await tester.runAsync(DesignShaders.load);
    Future<Uint8List> seeded(int? seed) async => (await capture(
      tester,
      noisy(16, <ShapeEffect>[.noise(.mono(size: const NoiseSize(4, 4), color: black, seed: seed))]),
    )).$2;
    final Uint8List zero = await seeded(0);
    expect(await seeded(null), zero);
    final Uint8List one = await seeded(1);
    expect(one, isNot(zero));
    expect(await seeded(1), one);
  });

  testWidgets('multi noise colors vary independently and opacity fades the same pattern', (WidgetTester tester) async {
    await tester.runAsync(DesignShaders.load);
    Future<Uint8List> at(double opacity) async => (await capture(
      tester,
      noisy(16, <ShapeEffect>[.noise(.multi(size: const NoiseSize(4, 4), opacity: opacity, seed: 4380))]),
    )).$2;
    final Uint8List full = await at(100);
    final Uint8List half = await at(50);
    expect(full, isNot(half));
    expect(<int>{for (int i = 0; i < full.length; i += 4) full[i] - full[i + 1]}.length, greaterThan(20));
    expect((await at(0)).every((int value) => value == 255), isTrue);
    expect(await at(100), full);
  });

  testWidgets('a mono noise covers as much of the shape as expected at each density', (tester) async {
    await tester.runAsync(DesignShaders.load);
    // Expected coverage with grains of 10, black at 100% over white.
    final Map<double, double> expected = <double, double>{
      10: 0.0038,
      25: 0.0166,
      50: 0.0804,
      75: 0.2331,
      90: 0.3767,
      100: 0.4949,
    };
    for (final MapEntry<double, double> e in expected.entries) {
      final (_, Uint8List pixels) = await capture(
        tester,
        thumbnail(200, 24, <ShapeEffect>[
          NoiseEffect(Noise.mono(size: const NoiseSize(10, 10), density: e.key, color: black)),
        ]),
      );
      final double covered = mean(darkness(pixels));
      expect(covered, closeTo(e.value, math.max(0.006, e.value * 0.2)), reason: 'density ${e.key}%');
    }
  });

  testWidgets('its grains reach as far as expected at each size', (tester) async {
    await tester.runAsync(DesignShaders.load);
    // Expected: the grains' autocorrelation at lags 1, 2, 4 and 8, and the pixels' spread, at density 100%.
    const List<(double, List<double>, double)> expected = <(double, List<double>, double)>[
      (0.5, <double>[-0.124, -0.003, -0.016, -0.002], 0.132),
      (1, <double>[-0.012, 0.010, -0.001, -0.006], 0.265),
      (2, <double>[0.294, -0.088, 0.005, 0.002], 0.355),
      (4, <double>[0.621, 0.212, -0.087, 0.014], 0.418),
      (10, <double>[0.834, 0.602, 0.267, -0.068], 0.464),
    ];
    for (final (double size, List<double> lags, double spread) in expected) {
      final (int width, Uint8List pixels) = await capture(
        tester,
        noisy(size < 4 ? 24 : math.max(48, size * 8), <ShapeEffect>[
          NoiseEffect(Noise.mono(size: NoiseSize(size, size), color: black)),
        ]),
      );
      final List<double> v = darkness(pixels);
      final double m = mean(v);
      final double sd = math.sqrt(mean(<double>[for (final double p in v) (p - m) * (p - m)]));
      expect(sd, closeTo(spread, 0.02), reason: 'size $size spread');
      for (final (int i, int lag) in <int>[1, 2, 4, 8].indexed) {
        expect(autocorrelation(v, width, lag), closeTo(lags[i], 0.08), reason: 'size $size lag $lag');
      }
    }
  });

  testWidgets('each pixel is the share of 16 points on a grain', (tester) async {
    await tester.runAsync(DesignShaders.load);
    final (_, Uint8List pixels) = await capture(
      tester,
      noisy(16, <ShapeEffect>[const NoiseEffect(Noise.mono(color: black))]),
    );
    for (int i = 0; i < pixels.length; i += 4) {
      final double sixteenths = (255 - pixels[i]) / 255 * 16;
      expect((sixteenths - sixteenths.round()).abs(), lessThan(0.07), reason: 'pixel ${i ~/ 4}');
    }
  });

  testWidgets('the pattern is centred on the shape and lies in its own units', (tester) async {
    await tester.runAsync(DesignShaders.load);
    const NoiseEffect noise = NoiseEffect(Noise.mono(size: NoiseSize(1, 1), color: black));
    final (int wide, Uint8List big) = await capture(tester, noisy(16, <ShapeEffect>[noise]));
    final (int narrow, Uint8List small) = await capture(tester, noisy(8, <ShapeEffect>[noise]));
    final int inset = (wide - narrow) ~/ 2;
    int differ = 0;
    for (int y = 0; y < narrow; y++) {
      for (int x = 0; x < narrow; x++) {
        if ((big[((y + inset) * wide + x + inset) * 4] - small[(y * narrow + x) * 4]).abs() > 2) differ++;
      }
    }
    expect(differ, 0, reason: 'the smaller box is the middle of the larger box');

    final (int doubled, Uint8List twice) = await capture(
      tester,
      SizedBox.square(
        dimension: 16,
        child: Transform.scale(
          scale: 2,
          alignment: Alignment.topLeft,
          child: Align(
            alignment: Alignment.topLeft,
            child: noisy(8, <ShapeEffect>[const NoiseEffect(Noise.mono(color: black))]),
          ),
        ),
      ),
    );
    final (int grown, Uint8List bigger) = await capture(tester, noisy(16, <ShapeEffect>[noise]));
    expect(doubled, grown);
    int apart = 0;
    for (int i = 0; i < twice.length; i += 4) {
      if ((twice[i] - bigger[i]).abs() > 2) apart++;
    }
    expect(apart, 0, reason: 'grains of 0.5 drawn at 2× are grains of 1 on a shape twice the size');
  });

  testWidgets('a duo noise puts its second color on the grains and its color between them', (tester) async {
    await tester.runAsync(DesignShaders.load);
    const HexColor red = HexColor(0xFF0000);
    final (_, Uint8List mono) = await capture(
      tester,
      thumbnail(100, 48, <ShapeEffect>[
        const NoiseEffect(Noise.mono(size: NoiseSize(10, 10), density: 50, color: black)),
      ]),
    );
    final (_, Uint8List duo) = await capture(
      tester,
      thumbnail(100, 48, <ShapeEffect>[
        const NoiseEffect(Noise.duo(size: NoiseSize(10, 10), density: 50, color: black, secondaryColor: red)),
      ]),
    );
    int grains = 0;
    int between = 0;
    for (int i = 0; i < mono.length; i += 4) {
      // Where none of the color between lies, duo's red lies as mono's black: its green matches mono's.
      if (duo[i] == 255) expect(duo[i + 1], mono[i], reason: 'pixel ${i ~/ 4}');
      if (mono[i] == 0) grains++;
      if (duo[i] < 128 && duo[i + 1] < 128) between++;
    }
    expect(grains, greaterThan(0));
    // Expected of a duo at 50%, grains of 10: 8.3% of its pixels mostly black, 7.7% mostly red.
    expect(between / (mono.length ~/ 4), closeTo(0.08, 0.025));
  });

  testWidgets('grains fade with the fill and stroke they lie on, and need one to show', (tester) async {
    await tester.runAsync(DesignShaders.load);
    const NoiseEffect noise = NoiseEffect(Noise.mono(size: NoiseSize(10, 10), color: black));
    final (_, Uint8List half) = await capture(
      tester,
      noisy(32, <ShapeEffect>[noise], fill: const <Fill>[.solid(HexColor(0x0000FF, opacity: 50))]),
    );
    final Set<String> seen = <String>{for (int i = 0; i < half.length; i += 4) half.sublist(i, i + 4).join(',')};
    // Expected: blue at 50% is 0, 0, 255, 128; a whole grain over it 0, 0, 85, 192.
    expect(seen, containsAll(<String>['0,0,255,128', '0,0,85,192']));

    final (_, Uint8List none) = await capture(tester, noisy(32, <ShapeEffect>[noise], fill: const <Fill>[]));
    expect(none.every((int c) => c == 0), isTrue, reason: 'no fill, no grains');
  });
  test('a noise size takes 0 to 100 across and down', () {
    expect(const NoiseSize(0, 0).x, 0);
    expect(const NoiseSize(100, 0.01).x, 100);
    expect(() => NoiseSize(-1, 1), throwsAssertionError);
    expect(() => NoiseSize(1, 101), throwsAssertionError);
  });

  testWidgets('zero size leaves the fill unchanged while a positive 0.01 draws grains', (WidgetTester tester) async {
    await tester.runAsync(DesignShaders.load);
    final (_, Uint8List zero) = await capture(
      tester,
      noisy(16, <ShapeEffect>[const NoiseEffect(Noise.mono(size: NoiseSize(0, 0), density: 50, color: black))]),
    );
    final (_, Uint8List smallest) = await capture(
      tester,
      noisy(16, <ShapeEffect>[const NoiseEffect(Noise.mono(size: NoiseSize(0.01, 0.01), density: 50, color: black))]),
    );
    expect(zero.every((int channel) => channel == 255), isTrue);
    expect(smallest, isNot(zero));
  });
}
