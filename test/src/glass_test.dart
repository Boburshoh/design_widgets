import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

// A 200 × 100 scene: a 120 × 80 glass at 40, 10 over what's below it, drawn as exports draw.
const ui.Rect _box = ui.Rect.fromLTWH(40, 10, 120, 80);
const Glass _still = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0);

/// Black and white stripes 4 wide.
bool _black(int x) => x % 8 < 4;

final Widget _stripes = Row(
  children: <Widget>[
    for (int x = 0; x < 200; x += 4)
      SizedBox(width: 4, height: 100, child: ColoredBox(color: Color(_black(x) ? 0xFF000000 : 0xFFFFFFFF))),
  ],
);

const Widget _halves = Row(
  children: <Widget>[
    SizedBox(width: 100, height: 100, child: ColoredBox(color: Color(0xFF000000))),
    SizedBox(width: 100, height: 100, child: ColoredBox(color: Color(0xFFFFFFFF))),
  ],
);

/// Black-to-white ramps 32 long, one after another [along] the scene: a pixel's level says where in a ramp it was
/// taken from.
Widget _ramps(Axis along) => Flex(
  direction: along,
  children: <Widget>[
    for (int at = 0; at < (along == .horizontal ? 200 : 100); at += 32)
      Expanded(
        flex: math.min(32, (along == .horizontal ? 200 : 100) - at),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: along == .horizontal ? Alignment.centerLeft : Alignment.topCenter,
              end: along == .horizontal ? Alignment.centerRight : Alignment.bottomCenter,
              stops: <double>[0, 32 / math.min(32, (along == .horizontal ? 200 : 100) - at)],
              colors: const <Color>[Color(0xFF000000), Color(0xFFFFFFFF)],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
  ],
);

/// The level a ramp shows [place] along the scene.
double _rampLevel(double place) => 255 * (place % 32) / 32;

/// How far a glass of [refraction] and [depth] bends what's [d] inside its edge, past the first unit: the whole
/// `refraction × depth` 1 in, falling to nothing a unit past the depth.
double _bend(double d, {double refraction = 1, double depth = 20}) =>
    refraction * depth * math.pow(1 - (d - 1) / depth, 3.5);

/// [glass] with [fill] over [below], as straight RGBA rows of 200 pixels.
Future<Uint8List> _drawn(WidgetTester tester, Glass glass, Widget below, {List<Fill> fill = const <Fill>[]}) async {
  addTearDown(tester.view.reset);
  await tester.runAsync(DesignShaders.load);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const ui.Size(200, 100);
  const Key boundary = Key('capture');
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: DesignBlurQuality(
        blurs: .export,
        child: RepaintBoundary(
          key: boundary,
          child: DesignBackdrop(
            below: below,
            child: Padding(
              padding: EdgeInsets.only(left: _box.left, top: _box.top),
              child: Align(
                alignment: .topLeft,
                child: DesignRectangle(
                  width: _box.width,
                  height: _box.height,
                  fill: fill,
                  effects: <ShapeEffect>[glass],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return (await capturePixels(tester, find.byKey(boundary))).rgba;
}

int _red(Uint8List rgba, int x, int y) => rgba[(y * 200 + x) * 4];

/// [scene], 200 × 100, as straight RGBA rows of 200 pixels, drawn as exports draw.
Future<Uint8List> _captured(WidgetTester tester, Widget scene) async {
  addTearDown(tester.view.reset);
  await tester.runAsync(DesignShaders.load);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const ui.Size(200, 100);
  const Key boundary = Key('capture');
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: DesignBlurQuality(
        blurs: .export,
        child: RepaintBoundary(key: boundary, child: scene),
      ),
    ),
  );
  return (await capturePixels(tester, find.byKey(boundary))).rgba;
}

/// A 100 × 60 layer at 20, 5 and a 120 × 80 one at 40, 10 over it, both over black and white stripes.
const ui.Rect _lower = ui.Rect.fromLTWH(20, 5, 100, 60);

DesignRectangle _layer(ui.Rect box, {List<Fill> fill = const <Fill>[], bool glass = true}) =>
    DesignRectangle(width: box.width, height: box.height, fill: fill, effects: <ShapeEffect>[if (glass) const Glass()]);

/// The two as a frame's layers.
Widget _framed({required List<Fill> lowerFill, required bool lowerGlass}) => DesignFrame(
  width: 200,
  height: 100,
  children: <Widget>[
    FrameChild(child: SizedBox(width: 200, height: 100, child: _stripes)),
    FrameChild(
      x: _lower.left,
      y: _lower.top,
      child: _layer(_lower, fill: lowerFill, glass: lowerGlass),
    ),
    FrameChild(x: _box.left, y: _box.top, child: _layer(_box)),
  ],
);

/// The two as layers in no frame, each handed what's drawn before it.
Widget _stacked({required List<Fill> lowerFill, required bool lowerGlass}) {
  Widget at(ui.Rect box, Widget layer) => Padding(
    padding: EdgeInsets.only(left: box.left, top: box.top),
    child: Align(alignment: .topLeft, child: layer),
  );
  return DesignBackdrop(
    below: DesignBackdrop(
      below: _stripes,
      child: at(_lower, _layer(_lower, fill: lowerFill, glass: lowerGlass)),
    ),
    child: at(_box, _layer(_box)),
  );
}

void main() {
  test('a glass as added', () {
    const Glass glass = Glass();
    expect(glass.light, const GlassLight(angle: -45, intensity: 80));
    expect((glass.refraction, glass.depth, glass.dispersion, glass.frost, glass.splay), (80, 20, 50, 4, 0));
  });

  test('a glass\'s settings stay within their sliders\' ranges', () {
    expect(() => Glass(refraction: 101), throwsAssertionError);
    expect(() => Glass(depth: 0), throwsAssertionError);
    expect(() => Glass(depth: 101), throwsAssertionError);
    expect(() => Glass(dispersion: -1), throwsAssertionError);
    expect(() => Glass(frost: 101), throwsAssertionError);
    expect(() => Glass(splay: 101), throwsAssertionError);
    expect(() => GlassLight(intensity: 101), throwsAssertionError);
  });

  // What's below is softened by a fraction of a pixel even unfrosted, so it's read away from the halves' edge.
  testWidgets('a glass that neither bends, lights nor frosts shows what\'s below it, at most a level darker', (
    WidgetTester tester,
  ) async {
    final Uint8List rgba = await _drawn(tester, _still, _halves);
    for (int y = 0; y < 100; y++) {
      for (int x = 0; x < 200; x++) {
        if ((x - 100).abs() <= 2) continue;
        final ui.Offset pixel = ui.Offset(x + 0.5, y + 0.5);
        final int below = x < 100 ? 0 : 255;
        if (_box.deflate(1).contains(pixel)) {
          expect(_red(rgba, x, y), closeTo(below, 1), reason: 'inside at $x, $y');
        } else if (!_box.inflate(1).contains(pixel)) {
          expect(_red(rgba, x, y), below, reason: 'outside at $x, $y');
        }
      }
    }
  });

  testWidgets('inside, a level shows as 254 parts in 255 of itself', (WidgetTester tester) async {
    for (final (int level, int shown) in <(int, int)>[(0, 0), (32, 32), (64, 64), (128, 127), (192, 191), (255, 254)]) {
      final Uint8List rgba = await _drawn(
        tester,
        _still,
        SizedBox(width: 200, height: 100, child: ColoredBox(color: Color.fromARGB(255, level, level, level))),
      );
      expect(_red(rgba, 100, 50), shown, reason: '$level inside');
      expect(_red(rgba, 20, 50), level, reason: '$level outside');
    }
  });

  // The bend's depth runs from an edge rounded by the depth itself, so the corners bend a little deeper.
  testWidgets('refraction bends what\'s below near the edge and leaves the middle as it is', (
    WidgetTester tester,
  ) async {
    const Glass glass = Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 0);
    final Uint8List unbent = await _drawn(tester, _still, _stripes);
    final Uint8List rgba = await _drawn(tester, glass, _stripes);
    // The frost's source density depends on depth × refraction even at frost 0. Fine stripes can therefore change
    // without bending. A broad, constant patch tests the flat middle independently of that resampling.
    final Uint8List halves = await _drawn(tester, glass, _halves);
    int bent = 0;
    for (int y = _box.top.toInt(); y < _box.bottom; y++) {
      for (int x = _box.left.toInt(); x < _box.right; x++) {
        final int error = (_red(rgba, x, y) - _red(unbent, x, y)).abs();
        if (_box.deflate(glass.depth + 10).contains(ui.Offset(x + 0.5, y + 0.5))) {
          if ((x - 100).abs() > 2) {
            expect(_red(halves, x, y), closeTo(x < 100 ? 0 : 254, 1), reason: 'at $x, $y');
          }
        } else if (error > 100) {
          bent++;
        }
      }
    }
    expect(bent, greaterThan(500));
  });

  // Along the left edge's middle the bend runs straight across: a pixel d in shows the ramp d + bend further on. A
  // pixel is taken a quarter to each side of its middle.
  for (final (double refraction, double depth) in <(double, double)>[(100, 20), (50, 20), (100, 5), (100, 40)]) {
    testWidgets('the bend is refraction × depth × (1 − (d − 1) / depth)^3.5 from 1 unit in: $refraction, $depth', (
      WidgetTester tester,
    ) async {
      final Glass glass = Glass(
        light: const GlassLight(intensity: 0),
        refraction: refraction,
        depth: depth,
        dispersion: 0,
        frost: 0,
      );
      final Uint8List rgba = await _drawn(tester, glass, _ramps(.horizontal));
      for (final int x in <int>[41, 42, 43, 45, 48, 50, 55, 58, 62, 70]) {
        final double d = x + 0.5 - _box.left;
        double bent(double at) => at > depth + 1 ? 0 : _bend(at, refraction: refraction / 100, depth: depth);
        final double from = x + 0.5 + (bent(d - 0.25) + bent(d + 0.25)) / 2;
        // Near a ramp's end the level jumps: only what's clear of it is read.
        if (from % 32 < 4 || from % 32 > 28) continue;
        expect(_red(rgba, x, 50), closeTo(_rampLevel(from), 2.5), reason: '$d inside, taken from $from');
      }
    });
  }

  // Under the top edge, 30 left of the middle, the bend runs straight down; splay mixes that with the way to the
  // middle, and the mix is not made as long again as the bend was.
  testWidgets('splay turns the bend towards the middle, and shortens it where the two ways part', (
    WidgetTester tester,
  ) async {
    const Glass glass = Glass(light: GlassLight(intensity: 0), refraction: 100, dispersion: 0, frost: 0, splay: 50);
    final Uint8List rgba = await _drawn(tester, glass, _ramps(.vertical));
    const int x = 70;
    for (final int y in <int>[12, 14, 17]) {
      final double d = y + 0.5 - _box.top;
      final ui.Offset toMiddle = _box.center - ui.Offset(x + 0.5, y + 0.5);
      final double down = 0.5 + 0.5 * toMiddle.dy / toMiddle.distance;
      final double from = y + 0.5 + down * (_bend(d - 0.25) + _bend(d + 0.25)) / 2;
      expect(_red(rgba, x, y), closeTo(_rampLevel(from), 2.5), reason: '$d inside, taken from $from');
    }
  });

  testWidgets('a light from above lights the top and bottom rims, not the sides', (WidgetTester tester) async {
    const Glass glass = Glass(light: GlassLight(angle: 0, intensity: 100), refraction: 0, dispersion: 0, frost: 0);
    final Uint8List rgba = await _drawn(
      tester,
      glass,
      const SizedBox(width: 200, height: 100, child: ColoredBox(color: Color(0xFF808080))),
    );
    final int middle = _red(rgba, 100, 50);
    expect(middle, closeTo(0x80, 1));
    expect(_red(rgba, 100, 10), greaterThan(middle + 60), reason: 'top rim');
    expect(_red(rgba, 100, 89), greaterThan(middle + 60), reason: 'bottom rim');
    expect(_red(rgba, 40, 50), closeTo(middle, 2), reason: 'left rim');
    expect(_red(rgba, 159, 50), closeTo(middle, 2), reason: 'right rim');
  });

  // The same glass over 404040 at 1x: the rim's red at points along it.
  testWidgets('the rim stays lit into sharp corners, brighter on the sides facing the light', (
    WidgetTester tester,
  ) async {
    const Glass glass = Glass(refraction: 0, dispersion: 0, frost: 0, light: GlassLight(intensity: 100));
    final Uint8List rgba = await _drawn(
      tester,
      glass,
      const SizedBox(width: 200, height: 100, child: ColoredBox(color: Color(0xFF404040))),
    );
    const List<(String, int, int, int)> measured = <(String, int, int, int)>[
      ('top, its middle', 100, 10, 142),
      ('top, beside the corner across the light', 158, 10, 151),
      ('left, its middle', 40, 50, 142),
      ('bottom, its middle', 100, 89, 125),
      ('bottom, beside the corner across the light', 41, 89, 116),
      ('right, its middle', 159, 50, 125),
      ('the corner facing the light', 40, 10, 170),
    ];
    for (final (String where, int x, int y, int value) in measured) {
      expect(_red(rgba, x, y), closeTo(value, 4), reason: where);
    }
  });

  // Within the upper glass the picture is the one drawn when the lower layer has no glass at all: its fill, if any,
  // over what's below both.
  for (final (String how, Widget Function({required List<Fill> lowerFill, required bool lowerGlass}) scene)
      in <(String, Widget Function({required List<Fill> lowerFill, required bool lowerGlass}))>[
        ('in a frame', _framed),
        ('in no frame', _stacked),
      ]) {
    for (final (String what, List<Fill> lowerFill) in <(String, List<Fill>)>[
      ('unfilled', <Fill>[]),
      ('filled red at 50%', <Fill>[const .solid(HexColor(0xFF0000, opacity: 50))]),
    ]) {
      testWidgets('a glass shows nothing of the glass of a layer below it, $how: the lower one $what', (
        WidgetTester tester,
      ) async {
        final Uint8List over = await _captured(tester, scene(lowerFill: lowerFill, lowerGlass: true));
        final Uint8List alone = await _captured(tester, scene(lowerFill: lowerFill, lowerGlass: false));
        int lowerShows = 0;
        for (int y = 0; y < 100; y++) {
          for (int x = 0; x < 200; x++) {
            final int i = (y * 200 + x) * 4;
            final ui.Offset pixel = ui.Offset(x + 0.5, y + 0.5);
            if (_box.contains(pixel)) {
              for (int c = 0; c < 3; c++) {
                expect(over[i + c], alone[i + c], reason: 'within the upper glass at $x, $y, channel $c');
              }
            } else if (_lower.contains(pixel) && (over[i] - alone[i]).abs() > 40) {
              lowerShows++;
            }
          }
        }
        expect(lowerShows, greaterThan(100), reason: 'outside the upper glass the lower one still bends');
      });
    }
  }

  for (final (String name, Widget layer) in const <(String, Widget)>[
    (
      'rectangle',
      DesignRectangle(width: 120, height: 80, fill: <Fill>[.solid(HexColor(0xFF0000))], effects: <ShapeEffect>[_still]),
    ),
    (
      'frame',
      DesignFrame(width: 120, height: 80, fill: <Fill>[.solid(HexColor(0xFF0000))], effects: <ShapeEffect>[_still]),
    ),
  ]) {
    testWidgets('a 100% red fill over its $name glass draws solid red', (WidgetTester tester) async {
      final Uint8List rgba = await _captured(
        tester,
        DesignBackdrop(
          below: _halves,
          child: Center(child: layer),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      for (final int x in <int>[70, 130]) {
        final int pixel = (50 * 200 + x) * 4;
        expect(rgba.sublist(pixel, pixel + 4), <int>[255, 0, 0, 255], reason: 'at $x, 50');
      }
    });
  }

  // An unlit, unbent, unfrosted glass over black and white halves, a fill over it: the fill's color over the black and
  // over the white.
  const List<(String, List<Fill>, (int, int, int), (int, int, int))> overGlass =
      <(String, List<Fill>, (int, int, int), (int, int, int))>[
        ('white at 10%', <Fill>[.solid(HexColor(0xFFFFFF, opacity: 10))], (26, 26, 26), (255, 255, 255)),
        ('FEFEFE at 20%', <Fill>[.solid(HexColor(0xFEFEFE, opacity: 20))], (51, 51, 51), (255, 255, 255)),
        ('red at 20%', <Fill>[.solid(HexColor(0xFF0000, opacity: 20))], (51, 0, 0), (255, 204, 204)),
        ('black at 20%', <Fill>[.solid(HexColor(0x000000, opacity: 20))], (0, 0, 0), (204, 204, 204)),
        ('808080 at 20%', <Fill>[.solid(HexColor(0x808080, opacity: 20))], (26, 26, 26), (230, 230, 230)),
        ('white at 90%', <Fill>[.solid(HexColor(0xFFFFFF, opacity: 90))], (229, 229, 229), (255, 255, 255)),
        (
          'white at 10% under red at 50%',
          <Fill>[.solid(HexColor(0xFF0000, opacity: 50)), .solid(HexColor(0xFFFFFF, opacity: 10))],
          (140, 13, 13),
          (255, 128, 128),
        ),
        (
          'a white-to-white gradient at 20%',
          <Fill>[
            .linearGradient(
              stops: <GradientStop>[GradientStop(0, HexColor(0xFFFFFF)), GradientStop(1, HexColor(0xFFFFFF))],
              opacity: 20,
            ),
          ],
          (51, 51, 51),
          (255, 255, 255),
        ),
      ];
  for (final (String name, List<Fill> fill, (int, int, int) overBlack, (int, int, int) overWhite) in overGlass) {
    testWidgets('a fill over a glass draws at its own opacity: $name', (WidgetTester tester) async {
      final Uint8List rgba = await _drawn(tester, _still, _halves, fill: fill);
      for (final (int x, (int r, int g, int b)) in <(int, (int, int, int))>[(70, overBlack), (130, overWhite)]) {
        final int i = (50 * 200 + x) * 4;
        expect(rgba[i], closeTo(r, 2), reason: 'red at $x');
        expect(rgba[i + 1], closeTo(g, 2), reason: 'green at $x');
        expect(rgba[i + 2], closeTo(b, 2), reason: 'blue at $x');
      }
    });
  }
}
