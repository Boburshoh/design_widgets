import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

// A 200 × 100 scene: black on the left half, white on the right, and a 120 × 80 frame at 40, 10 over the edge.
const Rect _box = Rect.fromLTWH(40, 10, 120, 80);

const Widget _halves = Row(
  children: <Widget>[
    SizedBox(width: 100, height: 100, child: ColoredBox(color: Color(0xFF000000))),
    SizedBox(width: 100, height: 100, child: ColoredBox(color: Color(0xFFFFFFFF))),
  ],
);

/// A frame with [effects] and [fill] over [_halves], a 20 × 20 layer of [layer] at its top-left inside it, as straight
/// RGBA rows of 200 pixels; or a rectangle with the same where [rectangle].
Future<Uint8List> _drawn(
  WidgetTester tester,
  List<ShapeEffect> effects, {
  List<Fill> fill = const <Fill>[],
  Fill? layer,
  bool rectangle = false,
}) async {
  addTearDown(tester.view.reset);
  await tester.runAsync(DesignShaders.load);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(200, 100);
  const Key boundary = Key('capture');
  final Widget drawn = rectangle
      ? DesignRectangle(width: _box.width, height: _box.height, fill: fill, effects: effects)
      : DesignFrame(
          width: _box.width,
          height: _box.height,
          fill: fill,
          effects: effects,
          children: <Widget>[
            if (layer != null) FrameChild(child: DesignRectangle(width: 20, height: 20, fill: <Fill>[layer])),
          ],
        );
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: DesignBlurQuality(
        blurs: .export,
        child: RepaintBoundary(
          key: boundary,
          child: DesignBackdrop(
            below: _halves,
            child: Padding(
              padding: EdgeInsets.only(left: _box.left, top: _box.top),
              child: Align(alignment: .topLeft, child: drawn),
            ),
          ),
        ),
      ),
    ),
  );
  return (await capturePixels(tester, find.byKey(boundary))).rgba;
}

int _red(Uint8List rgba, int x, int y) => rgba[(y * 200 + x) * 4];

const BackgroundBlur _blur = BackgroundBlur(UniformBlur(10));
const Glass _still = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0);

void main() {
  group('a frame\'s background blur', () {
    testWidgets('with a fill that shows, blurs what\'s below all over its box, as a rectangle\'s does', (
      WidgetTester tester,
    ) async {
      const List<Fill> half = <Fill>[.solid(HexColor(0xFFFFFF, opacity: 50))];
      final Uint8List frame = await _drawn(tester, const <ShapeEffect>[_blur], fill: half);
      final Uint8List rectangle = await _drawn(tester, const <ShapeEffect>[_blur], fill: half, rectangle: true);
      for (final int x in <int>[60, 90, 96, 100, 104, 110, 140]) {
        expect(_red(frame, x, 50), closeTo(_red(rectangle, x, 50), 1), reason: 'at $x');
      }
      expect(_red(frame, 96, 50), inExclusiveRange(140, 230), reason: 'the edge blurred, under the fill');
      expect(_red(frame, 20, 50), 0, reason: 'outside the frame, sharp');
    });

    testWidgets('without one, or with one that doesn\'t show, blurs only under its layers', (
      WidgetTester tester,
    ) async {
      for (final List<Fill> fill in <List<Fill>>[
        const <Fill>[],
        const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 0))],
      ]) {
        final Uint8List drawn = await _drawn(
          tester,
          const <ShapeEffect>[_blur],
          fill: fill,
          layer: const .solid(HexColor(0xFFFFFF, opacity: 50)),
        );
        expect(
          _red(drawn, 50, 20),
          inExclusiveRange(127, 255),
          reason: 'under the layer: black blurred, then the layer',
        );
        expect(_red(drawn, 96, 50), 0, reason: 'beside the layer, what\'s below stays sharp: $fill');
        expect(_red(drawn, 104, 50), 255, reason: 'beside the layer, what\'s below stays sharp: $fill');
      }
    });

    testWidgets('without a layer or a fill that shows, draws nothing', (WidgetTester tester) async {
      final Uint8List drawn = await _drawn(tester, const <ShapeEffect>[_blur]);
      expect(
        <int>[
          for (final int x in <int>[50, 96, 104, 150]) _red(drawn, x, 50),
        ],
        <int>[0, 0, 255, 255],
      );
    });
  });

  group('a frame\'s glass', () {
    testWidgets('unfilled and still, shows what\'s below it, at most a level darker', (WidgetTester tester) async {
      final Uint8List drawn = await _drawn(tester, const <ShapeEffect>[_still]);
      expect(_red(drawn, 70, 50), lessThanOrEqualTo(1));
      expect(_red(drawn, 130, 50), greaterThanOrEqualTo(254));
    });

    testWidgets('with no fill, or any fill, as a rectangle\'s of its box, its fill over it', (
      WidgetTester tester,
    ) async {
      for (final List<Fill> fill in <List<Fill>>[
        const <Fill>[],
        const <Fill>[.solid(HexColor(0xFF0000, opacity: 0))],
        const <Fill>[.solid(HexColor(0xFF0000, opacity: 50))],
        const <Fill>[.solid(HexColor(0xFF0000))],
        const <Fill>[.solid(HexColor(0xFFFFFF))],
        const <Fill>[.solid(HexColor(0xFF0000, opacity: 50)), .solid(HexColor(0xFFFFFF))],
        const <Fill>[
          .linearGradient(
            stops: <GradientStop>[GradientStop(0, HexColor(0xFFFFFF)), GradientStop(1, HexColor(0xFF0000))],
          ),
        ],
      ]) {
        final Uint8List frame = await _drawn(tester, const <ShapeEffect>[_still], fill: fill);
        final Uint8List rectangle = await _drawn(tester, const <ShapeEffect>[_still], fill: fill, rectangle: true);
        for (final int x in <int>[45, 70, 99, 101, 130, 155]) {
          for (final int channel in <int>[0, 1, 2]) {
            final int i = (50 * 200 + x) * 4 + channel;
            expect(frame[i], closeTo(rectangle[i], 2), reason: '$fill at $x, channel $channel');
          }
        }
      }
    });

    testWidgets('its layers draw over it, sharp', (WidgetTester tester) async {
      final Uint8List drawn = await _drawn(tester, const <ShapeEffect>[
        _still,
      ], layer: const .solid(HexColor(0x00FF00)));
      final int i = (20 * 200 + 50) * 4;
      expect((drawn[i], drawn[i + 1], drawn[i + 2]), (0, 255, 0));
    });
  });
}
