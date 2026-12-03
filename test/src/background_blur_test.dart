import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// [widget] in a 200 × 100 box, captured as straight RGBA.
Future<Uint8List> _drawn(WidgetTester tester, Widget widget) async =>
    (await captureWidget(tester, widget, size: const Size(200, 100))).rgba;

int _red(Uint8List rgba, int x, int y) => rgba[(y * 200 + x) * 4];

const BackgroundBlur _blur = BackgroundBlur(UniformBlur(10));
const Fill _half = .solid(HexColor(0xFFFFFF, opacity: 50));

const Widget _black = DesignRectangle(width: 100, height: 100, fill: <Fill>[.solid(HexColor(0x000000))]);

/// A white 200 × 100 frame with [_black] at its left and [glass] at 50, 20.
Widget _scene(Widget glass) => DesignFrame(
  width: 200,
  height: 100,
  fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
  children: <Widget>[
    const FrameChild(child: _black),
    FrameChild(x: 50, y: 20, child: glass),
  ],
);

const BackgroundBlur _stripedBlur = BackgroundBlur(UniformBlur(12));
const HexColor _translucentWhite = HexColor(0xFFFFFF, opacity: 35);

Widget _stripeScene(Widget reader, {required double y, required bool horizontal}) => DesignBlurQuality(
  blurs: .export,
  child: DesignFrame(
    width: 200,
    height: 140,
    fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
    children: <Widget>[
      for (int i = 0; i < (horizontal ? 12 : 9); i++)
        FrameChild(
          x: horizontal ? 0 : i * 24.0,
          y: horizontal ? i * 12.0 : 0,
          child: DesignRectangle(
            width: horizontal ? 200 : 12,
            height: horizontal ? 6 : 140,
            fill: <Fill>[
              .solid(HexColor(horizontal ? 0xF25933 : <int>[0xF25933, 0xF26633, 0xF27333][i % 3])),
            ],
          ),
        ),
      FrameChild(x: 45, y: y, child: reader),
    ],
  ),
);

Future<Pixels> _stripePixels(WidgetTester tester, Widget reader, {required double y, required bool horizontal}) {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  return captureWidget(
    tester,
    _stripeScene(reader, y: y, horizontal: horizontal),
    size: const Size(200, 140),
  );
}

void _expectGreen(Pixels image, Map<(int, int), int> samples) {
  for (final MapEntry<(int, int), int> sample in samples.entries) {
    final (int x, int y) = sample.key;
    expect(image.pixelAt(x, y)[1], closeTo(sample.value, 2), reason: 'green at ($x, $y)');
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignShaders.load();
  });

  testWidgets('a frame\'s own background blur draws under its fills as a rectangle\'s, its layers sharp over '
      'it', (WidgetTester tester) async {
    final Uint8List rectangle = await _drawn(
      tester,
      _scene(const DesignRectangle(width: 100, height: 60, fill: <Fill>[_half], effects: <ShapeEffect>[_blur])),
    );
    final Uint8List frame = await _drawn(
      tester,
      _scene(
        const DesignFrame(
          width: 100,
          height: 60,
          fill: <Fill>[_half],
          effects: <ShapeEffect>[_blur],
          children: <Widget>[
            FrameChild(
              x: 40,
              y: 20,
              child: DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(HexColor(0xFF0000))]),
            ),
          ],
        ),
      ),
    );
    for (final int x in <int>[88, 94, 98, 100, 104, 110]) {
      expect(_red(frame, x, 30), closeTo(_red(rectangle, x, 30), 1), reason: 'at $x');
    }
    expect(_red(rectangle, 98, 30), greaterThan(140), reason: 'the black blurred under the glass');
    expect((frame[(50 * 200 + 100) * 4], frame[(50 * 200 + 100) * 4 + 1]), (255, 0), reason: 'its layer sharp');
  });

  testWidgets('A line samples beyond its painted band along and across its axis', (WidgetTester tester) async {
    const DesignLine line = DesignLine(
      width: 110,
      stroke: Stroke.color(_translucentWhite, position: .center, weight: 14),
      effects: <ShapeEffect>[_stripedBlur],
    );
    final Pixels along = await _stripePixels(tester, line, y: 70, horizontal: false);
    _expectGreen(along, <(int, int), int>{(46, 63): 220, (48, 63): 206, (50, 63): 195});
    final Pixels across = await _stripePixels(tester, line, y: 70, horizontal: true);
    _expectGreen(across, <(int, int), int>{(100, 56): 230, (100, 63): 208, (100, 69): 230});
  });

  testWidgets('A thin rectangle weights stripe samples inside its own bounds', (WidgetTester tester) async {
    const DesignRectangle rectangle = DesignRectangle(
      width: 110,
      height: 14,
      fill: <Fill>[.solid(_translucentWhite)],
      effects: <ShapeEffect>[_stripedBlur],
    );
    final Pixels across = await _stripePixels(tester, rectangle, y: 56, horizontal: true);
    _expectGreen(across, <(int, int), int>{(100, 56): 214, (100, 63): 202, (100, 69): 215});
  });

  testWidgets('an unfilled frame\'s background blur lies under its layers\' fills alone', (WidgetTester tester) async {
    final Uint8List drawn = await _drawn(
      tester,
      _scene(
        const DesignFrame(
          width: 100,
          height: 60,
          effects: <ShapeEffect>[_blur],
          children: <Widget>[
            FrameChild(x: 30, y: 20, child: DesignRectangle(width: 30, height: 20, fill: <Fill>[_half])),
          ],
        ),
      ),
    );
    expect(_red(drawn, 98, 50), greaterThan(140), reason: 'under the layer, blurred');
    expect(_red(drawn, 98, 30), 0, reason: 'beside the layer, the black stays sharp');
  });

  testWidgets('a DesignBackdrop hands a layer in no frame what\'s below it, drawn or not', (WidgetTester tester) async {
    const Widget glass = Padding(
      padding: EdgeInsets.only(left: 50, top: 20),
      child: Align(
        alignment: .topLeft,
        child: DesignRectangle(width: 100, height: 60, fill: <Fill>[_half], effects: <ShapeEffect>[_blur]),
      ),
    );
    final Widget below = const DesignFrame(
      width: 200,
      height: 100,
      fill: <Fill>[.solid(HexColor(0xFFFFFF))],
      children: <Widget>[FrameChild(child: _black)],
    );
    final Uint8List handed = await _drawn(tester, DesignBackdrop(below: below, child: glass));
    expect(_red(handed, 98, 50), greaterThan(140));
    expect(_red(handed, 40, 50), 0, reason: 'what\'s below is drawn too');
    final Uint8List hidden = await _drawn(tester, DesignBackdrop(drawsBelow: false, below: below, child: glass));
    expect(hidden[(50 * 200 + 40) * 4 + 3], 0, reason: 'only blurred, not drawn');
    expect(hidden[(50 * 200 + 60) * 4 + 3], 255, reason: 'the glass over the blurred black');
    expect(_red(hidden, 98, 50), closeTo(_red(handed, 98, 50), 1));
    final Uint8List alone = await _drawn(tester, Stack(children: <Widget>[below, glass]));
    expect(_red(alone, 98, 50), 128, reason: 'with nothing handed over, nothing is blurred');
    final Uint8List inStack = await _drawn(
      tester,
      DesignBackdrop(
        below: below,
        child: const Stack(children: <Widget>[glass]),
      ),
    );
    expect(_red(inStack, 98, 50), 128, reason: 'a widget made for several children hands nothing on');
  });
}
