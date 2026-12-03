import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';
import '../support/test_picture.dart';

const ui.Color _midtone = ui.Color(0xFF705C9C);
const ui.Color _light = ui.Color(0xFFC8B44C);

Future<Pixels> _draw(
  WidgetTester tester,
  ImageFill fill,
  Size size, {
  double ratio = 1,
  bool premultiplied = false,
}) async {
  final TestPicture provider = fill.image as TestPicture;
  final int configurations = provider.configurations.length;
  final int paints = debugRenderWorkCounts.imagePaints;
  tester.view.devicePixelRatio = ratio;
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: Align(
        alignment: .topLeft,
        child: RepaintBoundary(
          key: captureKey,
          child: DesignRectangle(width: size.width, height: size.height, fill: <Fill>[fill]),
        ),
      ),
    ),
  );
  if (provider.configurations.length > configurations) {
    await finishPicture(tester, painted: () => debugRenderWorkCounts.imagePaints > paints);
  }
  return capturePixels(tester, find.byKey(captureKey), pixelRatio: ratio, premultiplied: premultiplied);
}

ui.Image _stripes() => makePicture(4, 4, (ui.Canvas canvas) {
  for (final (int x, int red) in <int>[20, 80, 140, 200].indexed) {
    canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(), 0, 1, 4), ui.Paint()..color = ui.Color.fromARGB(255, red, 0, 0));
  }
});

ui.Image _large() => makePicture(2000, 2000, (ui.Canvas canvas) {
  canvas.drawColor(const ui.Color(0xFF1432D7), .src);
  canvas.drawRect(const ui.Rect.fromLTRB(1001, 0, 2000, 2000), ui.Paint()..color = const ui.Color(0xFFE83819));
});

void main() {
  setUpAll(DesignShaders.load);

  final List<(String, ImageFilters Function(double), ui.Color, List<int>, List<int>)>
  filters = <(String, ImageFilters Function(double), ui.Color, List<int>, List<int>)>[
    ('Exposure', (v) => ImageFilters(exposure: v), _midtone, <int>[14, 12, 21, 255], <int>[249, 246, 255, 255]),
    ('Contrast', (v) => ImageFilters(contrast: v), _midtone, <int>[116, 96, 160, 255], <int>[102, 83, 146, 255]),
    ('Saturation', (v) => ImageFilters(saturation: v), _midtone, <int>[103, 103, 103, 255], <int>[120, 80, 193, 255]),
    ('Temperature', (v) => ImageFilters(temperature: v), _midtone, <int>[48, 96, 207, 255], <int>[136, 89, 108, 255]),
    ('Tint', (v) => ImageFilters(tint: v), _midtone, <int>[28, 109, 155, 255], <int>[160, 64, 157, 255]),
    ('Highlights', (v) => ImageFilters(highlights: v), _light, <int>[164, 144, 27, 255], <int>[225, 210, 138, 255]),
    ('Shadows', (v) => ImageFilters(shadows: v), _midtone, <int>[100, 82, 141, 255], <int>[124, 103, 171, 255]),
  ];
  for (final (String name, ImageFilters Function(double) slider, ui.Color color, List<int> low, List<int> high)
      in filters) {
    testWidgets('$name on its own at both ends and at zero', (tester) async {
      addTearDown(tester.view.resetDevicePixelRatio);
      final ImageFill fill = ImageFill(TestPicture(() => colorPicture(color)));
      const Size box = Size(4, 4);
      final Pixels plain = await _draw(tester, fill, box);
      final Pixels zero = await _draw(tester, fill.copyWith(filters: slider(0)), box);
      expect(zero.pixelAt(1, 1), color == _light ? <int>[200, 180, 76, 255] : <int>[112, 92, 156, 255]);
      expect(zero.rgba, orderedEquals(plain.rgba));
      expect((await _draw(tester, fill.copyWith(filters: slider(-1)), box)).pixelAt(1, 1), low);
      expect((await _draw(tester, fill.copyWith(filters: slider(1)), box)).pixelAt(1, 1), high);
    });
  }

  testWidgets('Temperature and Exposure combine before the final gamma encoding', (tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final ImageFill fill = ImageFill(
      TestPicture(() => colorPicture(_midtone)),
      filters: const ImageFilters(exposure: 0.4, temperature: 0.6),
    );
    expect((await _draw(tester, fill, const Size(4, 4))).pixelAt(1, 1), <int>[213, 172, 211, 255]);
  });

  testWidgets('the seven adjustments combine and retain their color when paint opacity scales all channels', (
    tester,
  ) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final ImageFill fill = ImageFill(
      TestPicture(() => colorPicture(_midtone)),
      filters: const ImageFilters(
        exposure: 0.4,
        contrast: -0.35,
        saturation: 0.5,
        temperature: 0.6,
        tint: -0.7,
        highlights: 0.45,
        shadows: -0.4,
      ),
    );
    expect((await _draw(tester, fill, const Size(4, 4))).pixelAt(1, 1), <int>[162, 182, 229, 255]);
    final Pixels faded = await _draw(tester, fill.copyWith(opacity: 40), const Size(4, 4), premultiplied: true);
    final List<int> rgba = faded.pixelAt(1, 1);
    expect(rgba, <int>[65, 73, 92, 102]);
    // The PNG stores straight RGBA and rounds half bytes up.
    expect(<int>[for (final int c in rgba.take(3)) (c * 255 / rgba[3]).round(), rgba[3]], <int>[163, 183, 230, 102]);
  });

  testWidgets('enlarging four texels uses sixteen samples at the output density', (tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final ImageFill fill = ImageFill(TestPicture(_stripes));
    final Pixels five = await _draw(tester, fill, const Size(5, 5));
    expect(<int>[for (int x = 0; x < 5; x++) five.pixelAt(x, 0).first], <int>[20, 65, 110, 155, 200]);
    final Pixels six = await _draw(tester, fill, const Size(6, 6));
    expect(<int>[for (int x = 0; x < 6; x++) six.pixelAt(x, 0).first], <int>[20, 50, 80, 140, 170, 200]);
    final Pixels twenty = await _draw(tester, fill, const Size(5, 5), ratio: 4);
    expect(
      <int>[for (int x = 0; x < 20; x++) twenty.pixelAt(x, 0).first],
      <int>[
        for (final int red in <int>[20, 80, 140, 200]) ...List<int>.filled(5, red),
      ],
    );
  });

  testWidgets('Tile wraps a fractional repeat and Crop keeps uncovered subpixels clear', (tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final ImageFill fill = ImageFill(TestPicture(_stripes), scaleMode: .tile, scalingFactor: 137.5);
    final Pixels tile = await _draw(tester, fill, const Size(12, 8));
    expect(
      <int>[
        for (final int x in <int>[4, 5, 6]) tile.pixelAt(x, 0).first,
      ],
      <int>[193, 110, 28],
    );
    final ImageFill crop = fill.copyWith(
      scaleMode: .crop,
      imageTransform: const ImageTransform(m00: 7 / 5, m02: -1.4 / 5),
    );
    expect((await _draw(tester, crop, const Size(7, 5))).pixelAt(1, 2).last, 160);
    expect((await _draw(tester, crop, const Size(7, 5), ratio: 4)).pixelAt(5, 8).last, 96);
  });

  testWidgets('a 2000-pixel picture reduced into 200 output pixels uses the settled 500-pixel texture', (tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final ImageFill fill = ImageFill(TestPicture(_large));
    final Pixels reduced = await _draw(tester, fill, const Size(50, 50), ratio: 4);
    expect(reduced.pixelAt(99, 0), <int>[20, 50, 215, 255]);
    expect(reduced.pixelAt(100, 0), <int>[212, 56, 43, 255]);
    expect(reduced.pixelAt(101, 0), <int>[232, 56, 25, 255]);
  });
}
