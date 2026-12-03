import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// [widget] in a 10 × 10 box, captured: the color at its middle.
Future<(int, int, int, int)> _middle(WidgetTester tester, Widget widget) async {
  final Pixels pixels = await captureWidget(tester, widget, size: const Size.square(10), alignment: Alignment.center);
  final Uint8List middle = pixels.pixelAt(5, 5);
  return (middle[0], middle[1], middle[2], middle[3]);
}

Widget _solid(int rgb, {double opacity = 100}) => DesignRectangle(
  width: 10,
  height: 10,
  appearance: ShapeAppearance(opacity: opacity),
  fill: <Fill>[.solid(HexColor(rgb))],
);

Matcher _near(int r, int g, int b, int a) => predicate<(int, int, int, int)>(
  (c) => (c.$1 - r).abs() <= 1 && (c.$2 - g).abs() <= 1 && (c.$3 - b).abs() <= 1 && (c.$4 - a).abs() <= 1,
  'within a level of ($r, $g, $b, $a)',
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignShaders.load();
  });

  testWidgets('Plus darker adds the colors and takes away white; faded, it adds the layer\'s darkness '
      'by its opacity', (WidgetTester tester) async {
    expect(
      await _middle(tester, DesignBlend(blendMode: .plusDarker, backdrop: _solid(0xC08040), child: _solid(0x808080))),
      _near(65, 1, 0, 255),
    );
    expect(
      await _middle(
        tester,
        DesignBlend(blendMode: .plusDarker, backdrop: _solid(0xC08040), child: _solid(0x808080, opacity: 50)),
      ),
      _near(129, 65, 1, 255),
    );
  });

  testWidgets('Soft light is the W3C formula with its branches swapped', (WidgetTester tester) async {
    expect(
      await _middle(tester, DesignBlend(blendMode: .softLight, backdrop: _solid(0x808080), child: _solid(0x40C080))),
      _near(102, 160, 128, 255),
    );
  });

  testWidgets('over nothing, a layer shows as it is; a mode a canvas draws mixes as a canvas does', (
    WidgetTester tester,
  ) async {
    expect(
      await _middle(tester, DesignBlend(blendMode: .plusDarker, backdrop: const SizedBox(), child: _solid(0x336699))),
      _near(0x33, 0x66, 0x99, 255),
    );
    expect(
      await _middle(tester, DesignBlend(blendMode: .multiply, backdrop: _solid(0x808080), child: _solid(0xFF8000))),
      _near(128, 64, 0, 255),
    );
  });

  group('a paint\'s or shadow\'s own blend mode', () {
    Widget over(Widget backdrop, Widget child) => Stack(children: <Widget>[backdrop, child]);

    testWidgets('a fill mixes with what\'s below while its layer passes through; a normal '
        'layer keeps it inside', (WidgetTester tester) async {
      const Fill orange = Fill.solid(HexColor(0xFF8000), blendMode: .multiply);
      expect(
        await _middle(
          tester,
          over(_solid(0x808080), const DesignRectangle(width: 10, height: 10, fill: <Fill>[orange])),
        ),
        _near(128, 64, 0, 255),
      );
      expect(
        await _middle(
          tester,
          over(
            _solid(0x808080),
            const DesignRectangle(
              width: 10,
              height: 10,
              appearance: ShapeAppearance(blendMode: .normal),
              fill: <Fill>[orange],
            ),
          ),
        ),
        _near(255, 128, 0, 255),
      );
    });

    testWidgets('a fill mixes with the layer\'s fills below it', (WidgetTester tester) async {
      expect(
        await _middle(
          tester,
          const DesignRectangle(
            width: 10,
            height: 10,
            appearance: ShapeAppearance(blendMode: .normal),
            fill: <Fill>[
              Fill.solid(HexColor(0xFF8000), blendMode: .multiply),
              Fill.solid(HexColor(0x808080)),
            ],
          ),
        ),
        _near(128, 64, 0, 255),
      );
    });

    testWidgets('a shadow mixes with what\'s below it', (WidgetTester tester) async {
      // The rectangle sits just left of the captured box, its shadow moved onto it.
      expect(
        await _middle(
          tester,
          Stack(
            clipBehavior: .none,
            children: <Widget>[
              _solid(0x808080),
              const Positioned(
                left: -10,
                top: 0,
                width: 10,
                height: 10,
                child: DesignRectangle(
                  fill: <Fill>[Fill.solid(HexColor(0xFFFFFF))],
                  effects: <ShapeEffect>[
                    ShapeEffect.dropShadow(x: 10, y: 0, blur: 0, color: HexColor(0xFF8000), blendMode: .multiply),
                  ],
                ),
              ),
            ],
          ),
        ),
        _near(128, 64, 0, 255),
      );
    });
  });
}
