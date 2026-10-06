import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('corner smoothing', () {
    ui.Path pathFor(double radius, int smoothing) =>
        buildCornerPath(const .fromLTWH(0, 0, 400, 400), CornerRadius.all(radius), smoothing);

    test('each whole percent draws its own shape', () {
      double perimeter(int smoothing) => pathFor(80, smoothing).computeMetrics().fold(0, (sum, m) => sum + m.length);
      expect(perimeter(63), isNot(closeTo(perimeter(62), 0.01)));
      expect(perimeter(63), isNot(closeTo(perimeter(64), 0.01)));
    });

    test('rejects values outside 0-100', () {
      expect(() => ShapeAppearance(cornerSmoothing: 101), throwsAssertionError);
      expect(() => ShapeAppearance(cornerSmoothing: -1), throwsAssertionError);
    });

    test('never spills outside its rect, however extreme', () {
      for (final double radius in <double>[10, 200, 400]) {
        for (final int smoothing in <int>[0, 50, 100]) {
          final Rect bounds = pathFor(radius, smoothing).getBounds();
          expect(
            bounds.left >= -0.01 && bounds.top >= -0.01 && bounds.right <= 400.01 && bounds.bottom <= 400.01,
            isTrue,
            reason: 'r$radius s$smoothing spilled to $bounds',
          );
        }
      }
    });

    test('a corner at half the side has no room to smooth', () {
      const Rect r = .fromLTWH(0, 0, 60, 60);
      const CornerRadius radius = CornerRadius.all(30);
      final ui.Path smoothed = buildCornerPath(r, radius, 100);
      final ui.Path plain = buildCornerPath(r, radius, 0);
      expect(smoothed.getBounds(), plain.getBounds());
      for (final Offset probe in const <Offset>[Offset(5, 5), Offset(30, 1), Offset(55, 55), Offset(2, 30)]) {
        expect(smoothed.contains(probe), plain.contains(probe), reason: '$probe');
      }
    });

    test('a sharp corner stays sharp at any smoothing', () {
      final ui.Path path = buildCornerPath(const .fromLTWH(0, 0, 400, 400), .zero, 100);
      expect(path.contains(const Offset(1, 1)), isTrue);
    });

    testWidgets('more smoothing removes more area', (tester) async {
      Future<double> area(int smoothing) async {
        const Key boundary = Key('b');
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: boundary,
              child: DesignRectangle(
                layout: const ShapeLayout(width: 200, height: 200),
                appearance: ShapeAppearance(cornerRadius: const CornerRadius.all(60), cornerSmoothing: smoothing),
                fill: const [Fill.solid(HexColor(0x000000))],
              ),
            ),
          ),
        );
        final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        late double total;
        await tester.runAsync(() async {
          final ui.Image image = await render.toImage();
          final ByteData px = (await image.toByteData())!;
          double sum = 0;
          for (int i = 3; i < px.lengthInBytes; i += 4) {
            sum += px.getUint8(i);
          }
          total = sum / 255;
          image.dispose();
        });
        return total;
      }

      final double a0 = await area(0);
      final double a60 = await area(60);
      final double a100 = await area(100);
      expect(a0, greaterThan(a60));
      expect(a60, greaterThan(a100));
    });
  });
}
