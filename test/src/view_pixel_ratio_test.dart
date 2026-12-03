import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const Key _boundary = Key('scene');
const HexColor _black = HexColor(0x000000);

Widget _host(Widget scene) => Directionality(
  textDirection: .ltr,
  child: Align(
    alignment: .topLeft,
    child: RepaintBoundary(key: _boundary, child: scene),
  ),
);

/// The scene as the view shows it at two device pixels a logical pixel.
Future<Uint8List> _drawn(WidgetTester tester) async =>
    (await capturePixels(tester, find.byKey(_boundary), pixelRatio: 2)).rgba;

/// [layer] off the pixel grid over stripes two pixels wide, which a drawing made for coarser pixels blurs.
Widget _overStripes(Widget layer) => DesignFrame(
  width: 100,
  height: 80,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    for (int i = 0; i < 50; i++)
      FrameChild(
        x: i * 2,
        child: DesignRectangle(width: 2, height: 80, fill: <Fill>[.solid(HexColor(i.isEven ? 0xFF2020 : 0x2020FF))]),
      ),
    FrameChild(x: 20.3, y: 20.3, child: layer),
  ],
);

void main() {
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
  });

  final Map<String, Widget> scenes = <String, Widget>{
    'a glass': _overStripes(
      const DesignRectangle(
        width: 60,
        height: 40,
        effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0)],
      ),
    ),
    'a Soft light layer': _overStripes(
      const DesignRectangle(
        width: 60,
        height: 40,
        appearance: ShapeAppearance(blendMode: .softLight),
        fill: <Fill>[.solid(HexColor(0xE0B080))],
      ),
    ),
    'a background blur': _overStripes(
      const DesignRectangle(
        width: 60,
        height: 40,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 50))],
        effects: <ShapeEffect>[BackgroundBlur(UniformBlur(4))],
      ),
    ),
    'a noise on a rectangle outside any frame': const Padding(
      padding: EdgeInsets.all(8.3),
      child: DesignRectangle(
        width: 80,
        height: 24,
        fill: <Fill>[.solid(HexColor(0xFFFFFF))],
        effects: <ShapeEffect>[.noise(.mono(size: NoiseSize(0.6, 0.6), color: _black))],
      ),
    ),
    'a texture on a text': const Padding(
      padding: EdgeInsets.all(8.3),
      child: DesignText(
        'Texture',
        typography: DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 32),
        fill: <Fill>[.solid(_black)],
        effects: <TextEffect>[.texture(size: NoiseSize(0.6, 0.6), radius: 4)],
      ),
    ),
  };

  for (final MapEntry<String, Widget>(key: name, value: scene) in scenes.entries) {
    testWidgets("$name draws again at its view's new pixel ratio", (WidgetTester tester) async {
      addTearDown(tester.view.reset);
      // The same logical size at both ratios, so that nothing is laid out again.
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_host(scene));
      await tester.pump();

      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 2;
      await tester.pump();
      await tester.pump();
      final Uint8List moved = await _drawn(tester);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_host(scene));
      await tester.pump();
      expect(moved, orderedEquals(await _drawn(tester)));
    });
  }
}
