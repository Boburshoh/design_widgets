import 'dart:math' as math;

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// An angular gradient's seam, drawn zoomed: smoothed over one pixel of the screen at every zoom.
void main() {
  // A black to white angular gradient on a 100 × 100 rectangle, its end handle turned 30°.
  final double cos = math.cos(math.pi / 6), sin = math.sin(math.pi / 6);
  final Fill seamed = AngularGradientFill(
    center: const GradientHandle(0.5, 0.5),
    end: GradientHandle(0.5 + cos / 2, 0.5 + sin / 2),
    width: GradientHandle(0.5 - sin / 2, 0.5 + cos / 2),
    stops: const <GradientStop>[GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
  );

  /// The red of each screen pixel in [row] from [from], 13 across, with the rectangle drawn at [zoom] on a 2× screen.
  Future<List<int>> reds(WidgetTester tester, double zoom, int row, int from) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(1000, 1000);
    addTearDown(tester.view.reset);
    final Pixels pixels = await captureWidget(
      tester,
      Transform.scale(
        scale: zoom,
        alignment: Alignment.topLeft,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 0,
          minHeight: 0,
          maxWidth: 100,
          maxHeight: 100,
          child: DesignRectangle(width: 100, height: 100, fill: <Fill>[seamed]),
        ),
      ),
      size: Size.square(100 * zoom),
      pixelRatio: 2,
      premultiplied: true,
    );
    return <int>[for (int x = from; x < from + 13; x++) pixels.pixelAt(x, row)[0]];
  }

  setUpAll(DesignShaders.load);

  // The red of 13 screen pixels across the seam, 35 along it from the center, the rectangle on whole screen pixels.
  for (final (double zoom, int row, int from, List<int> expected) in <(double, int, int, List<int>)>[
    (0.5, 67, 74, <int>[4, 3, 3, 2, 1, 33, 159, 254, 254, 253, 253, 252, 252]),
    (1, 135, 154, <int>[2, 2, 2, 1, 2, 0, 1, 128, 255, 255, 254, 254, 254]),
    (2, 270, 315, <int>[1, 1, 1, 0, 1, 1, 33, 175, 254, 255, 255, 254, 254]),
  ]) {
    testWidgets('at zoom $zoom the seam is smoothed over one screen pixel', (WidgetTester tester) async {
      final List<int> drawn = await reds(tester, zoom, row, from);
      for (final (int i, int level) in expected.indexed) {
        expect(drawn[i], closeTo(level, 3), reason: 'pixel ${from + i}');
      }
    });
  }
}
