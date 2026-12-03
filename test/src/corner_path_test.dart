import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/rectangle_geometry.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pixels.dart';

void main() {
  group('corner smoothing', () {
    ui.Path pathFor(double radius, int smoothing) =>
        cornerPath(const .fromLTWH(0, 0, 400, 400), CornerRadius.all(radius), smoothing);

    test('the rounded box and glass agree on oversized corner radii', () {
      final RectangleGeometry shape = RectangleGeometry(
        const Rect.fromLTWH(0, 0, 100, 50),
        cornerRadius: const CornerRadius.only(topLeft: 40, topRight: 10, bottomRight: 10, bottomLeft: 40),
      );
      final RRect box = shape.roundedBox.roundedBoxAt(0)!;
      final CornerRadius glass = shape.roundedBox.glassCorners.radius;
      expect(
        (glass.topLeft, glass.topRight, glass.bottomRight, glass.bottomLeft),
        (box.tlRadiusX, box.trRadiusX, box.brRadiusX, box.blRadiusX),
      );
    });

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
      final ui.Path smoothed = cornerPath(r, radius, 100);
      final ui.Path plain = cornerPath(r, radius, 0);
      expect(smoothed.getBounds(), plain.getBounds());
      for (final Offset probe in const <Offset>[Offset(5, 5), Offset(30, 1), Offset(55, 55), Offset(2, 30)]) {
        expect(smoothed.contains(probe), plain.contains(probe), reason: '$probe');
      }
    });

    test('a sharp corner stays sharp at any smoothing', () {
      final ui.Path path = cornerPath(const .fromLTWH(0, 0, 400, 400), .zero, 100);
      expect(path.contains(const Offset(1, 1)), isTrue);
    });

    testWidgets('more smoothing removes more area', (tester) async {
      Future<double> area(int smoothing) async {
        final Pixels pixels = await captureWidget(
          tester,
          DesignRectangle(
            width: 200,
            height: 200,
            appearance: ShapeAppearance(cornerRadius: const CornerRadius.all(60), cornerSmoothing: smoothing),
            fill: const [Fill.solid(HexColor(0x000000))],
          ),
          alignment: Alignment.center,
          premultiplied: true,
        );
        double sum = 0;
        for (int i = 3; i < pixels.rgba.length; i += 4) {
          sum += pixels.rgba[i];
        }
        return sum / 255;
      }

      final double a0 = await area(0);
      final double a60 = await area(60);
      final double a100 = await area(100);
      expect(a0, greaterThan(a60));
      expect(a60, greaterThan(a100));
    });
  });
}
