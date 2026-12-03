import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/effect_drawing.dart';
import 'package:design_widgets/src/noise_drawing.dart';
import 'package:design_widgets/src/texture_drawing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(DesignShaders.load);

  Future<Uint8List> image(void Function(ui.Canvas canvas) paint) async => (await drawingPixels(12, 12, paint)).rgba;

  void content(ui.Canvas canvas) =>
      canvas.drawRect(const ui.Rect.fromLTWH(0.25, 0.75, 10, 10), ui.Paint()..color = const ui.Color(0x800000FF));

  test('a zero grain side keeps content and its edge coverage unchanged', () async {
    final Uint8List original = await image(content);
    const ui.Rect bounds = ui.Rect.fromLTWH(-4, -4, 20, 20);
    for (final NoiseSize size in const <NoiseSize>[NoiseSize(0, 4), NoiseSize(4, 0), NoiseSize(0, 0)]) {
      for (final Noise noise in <Noise>[
        Noise.mono(size: size, color: const HexColor(0xFF0000)),
        Noise.duo(size: size, color: const HexColor(0xFF0000), secondaryColor: const HexColor(0x00FF00)),
        Noise.multi(size: size, opacity: 100),
      ]) {
        expect(
          await image(
            (ui.Canvas canvas) =>
                paintContentWithNoise(canvas, <Noise>[noise], const ui.Size(12, 12), bounds, 1, content),
          ),
          original,
        );
      }
      expect(
        await image(
          (ui.Canvas canvas) => paintTexture(
            CanvasDrawing(canvas, content),
            DesignTexture(size: size),
            const ui.Rect.fromLTWH(0, 0, 12, 12),
            bounds,
            1,
          ),
        ),
        original,
      );
    }
  });
  test('omitting a seed is exactly the fixed zero-seed field', () async {
    const ui.Size size = ui.Size(12, 12);
    const ui.Rect bounds = ui.Rect.fromLTWH(-4, -4, 20, 20);
    for (final Noise noise in const <Noise>[
      Noise.mono(color: HexColor(0xFF0000)),
      Noise.duo(color: HexColor(0xFF0000), secondaryColor: HexColor(0x00FF00)),
      Noise.multi(opacity: 55),
    ]) {
      expect(
        await image((ui.Canvas c) => paintContentWithNoise(c, <Noise>[noise], size, bounds, 1, content)),
        await image(
          (ui.Canvas c) => paintContentWithNoise(c, <Noise>[noise.copyWith(seed: 0)], size, bounds, 1, content),
        ),
      );
    }
    expect(
      await image(
        (ui.Canvas c) =>
            paintTexture(CanvasDrawing(c, content), const DesignTexture(), ui.Offset.zero & size, bounds, 1),
      ),
      await image(
        (ui.Canvas c) =>
            paintTexture(CanvasDrawing(c, content), const DesignTexture(seed: 0), ui.Offset.zero & size, bounds, 1),
      ),
    );
  });

  test('clipping an opaque fill preserves its solid interior', () async {
    void opaque(ui.Canvas canvas) => canvas.drawRRect(
      ui.RRect.fromRectAndRadius(const ui.Rect.fromLTWH(1, 1, 10, 10), const ui.Radius.circular(2)),
      ui.Paint(),
    );
    final Uint8List pixels = await image(
      (ui.Canvas canvas) => paintTexture(
        CanvasDrawing(canvas, opaque),
        const DesignTexture(size: NoiseSize(8, 8), radius: 8, clipToShape: true),
        const ui.Rect.fromLTWH(1, 1, 10, 10),
        const ui.Rect.fromLTWH(-8, -8, 28, 28),
        1,
        paintCoverage: opaque,
      ),
    );
    for (int y = 3; y < 9; y++) {
      for (int x = 3; x < 9; x++) {
        expect(pixels[(y * 12 + x) * 4 + 3], 255, reason: 'interior alpha at $x, $y');
      }
    }
  });
}
