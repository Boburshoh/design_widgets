import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  setUpAll(DesignShaders.load);

  testWidgets('a shape without texture does not query a transform for the texture origin', (tester) async {
    final int walks = debugRenderWorkCounts.textureOriginWalks;
    final int transforms = debugRenderWorkCounts.textureOriginTransforms;
    await tester.pumpWidget(
      const Align(
        alignment: Alignment.topLeft,
        child: DesignFrame(
          width: 40,
          height: 40,
          children: <Widget>[
            FrameChild(
              x: 8,
              y: 8,
              child: DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(HexColor(0xFFFFFF))]),
            ),
          ],
        ),
      ),
    );
    final int queried = debugRenderWorkCounts.textureOriginTransforms - transforms;
    final int walked = debugRenderWorkCounts.textureOriginWalks - walks;
    await tester.pumpWidget(const SizedBox.shrink());
    expect(queried, 0);
    expect(walked, 0);
  });

  testWidgets('a texture resolves more distinct pixels along its edge at 2x', (WidgetTester tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<int> distinctAlphaLevels(double ratio) async {
      tester.view.devicePixelRatio = ratio;
      final GlobalKey boundary = GlobalKey();
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: boundary,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: DesignRectangle(
                width: 80,
                height: 24,
                fill: <Fill>[.solid(HexColor(0xFFFFFF))],
                effects: <ShapeEffect>[.texture(size: NoiseSize(0.6, 0.6), radius: 4)],
              ),
            ),
          ),
        ),
      );
      // Capture both views at the same resolution so interpolating an unchanged texture cannot pass.
      final Pixels pixels = await capturePixels(tester, find.byKey(boundary), pixelRatio: 2, premultiplied: true);
      return <int>{for (int x = 24; x < 168; x++) pixels.pixelAt(x, 16)[3]}.length;
    }

    final int logicalPixels = await distinctAlphaLevels(1);
    expect(logicalPixels, greaterThan(1));
    expect(await distinctAlphaLevels(2), greaterThan(logicalPixels));
  });

  testWidgets('moving a frame keeps its child texture and displaced shadow', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    const Key boundary = Key('boundary');
    Future<Uint8List> capture(Offset move) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox(
                width: 220,
                height: 150,
                child: Align(
                  alignment: .topLeft,
                  child: Transform.translate(
                    offset: move,
                    child: const DesignFrame(
                      width: 140,
                      height: 100,
                      children: <Widget>[
                        FrameChild(
                          x: 30,
                          y: 30,
                          child: DesignRectangle(
                            width: 40,
                            height: 30,
                            fill: <Fill>[.solid(HexColor(0xFFFFFF))],
                            effects: <ShapeEffect>[
                              .texture(size: NoiseSize(8, 8), radius: 12, clipToShape: true),
                              .dropShadow(x: 12, y: 8, blur: 4, color: HexColor(0x0000FF)),
                            ],
                          ),
                        ),
                      ],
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

    final Uint8List original = await capture(Offset.zero);
    final Uint8List moved = await capture(const Offset(37, 13));
    final Uint8List expected = Uint8List(original.length);
    for (int y = 0; y < 150 - 13; y++) {
      for (int x = 0; x < 220 - 37; x++) {
        final int source = (y * 220 + x) * 4;
        final int target = ((y + 13) * 220 + x + 37) * 4;
        expected.setRange(target, target + 4, original, source);
      }
    }
    expect(original.any((int value) => value != 0), isTrue);
    expect(moved, expected);
  });

  test('texture defaults and factories agree for shapes and text', () {
    const DesignTexture texture = DesignTexture();
    const ShapeEffect shape = .texture();
    const TextEffect text = .texture();
    expect(shape, texture);
    expect(text, texture);
    expect(texture.size, const NoiseSize(4, 4));
    expect(texture.radius, 4);
    expect(texture.clipToShape, isFalse);
    expect(texture.seed, isNull);
  });

  test('copying keeps the seed unless explicitly changed or cleared', () {
    const DesignTexture texture = DesignTexture(
      size: NoiseSize(6, 9),
      radius: 9.5,
      clipToShape: true,
      seed: 4294967295,
    );
    expect(texture.copyWith(), texture);
    expect(texture.copyWith().hashCode, texture.hashCode);
    expect(
      texture.copyWith(radius: 8),
      const DesignTexture(size: NoiseSize(6, 9), radius: 8, clipToShape: true, seed: 4294967295),
    );
    expect(texture.copyWith(seed: 0).seed, 0);
    expect(texture.copyWith(clear: {.seed}).seed, isNull);
    expect(texture.copyWith(clipToShape: false).clipToShape, isFalse);
    expect(texture.copyWith(size: const NoiseSize(2, 3)).size, const NoiseSize(2, 3));
  });

  test('radius and size reject values beyond their panel ranges', () {
    expect(() => DesignTexture(radius: -1), throwsAssertionError);
    expect(() => DesignTexture(radius: 100.01), throwsAssertionError);
    expect(() => DesignTexture(size: NoiseSize(101, 4)), throwsAssertionError);
    expect(const DesignTexture(radius: 0).radius, 0);
    expect(const DesignTexture(radius: 100).radius, 100);
  });
}
