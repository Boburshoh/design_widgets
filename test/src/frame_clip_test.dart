import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show CornerRadiusRendering;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  /// The alpha of each pixel [frame] draws.
  Future<Uint8List> alphas(WidgetTester tester, DesignFrame frame) async {
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: RepaintBoundary(key: key, child: frame),
        ),
      ),
    );
    final Uint8List bytes = (await capturePixels(tester, find.byKey(key), premultiplied: true)).rgba;
    return Uint8List.fromList(<int>[for (int i = 3; i < bytes.length; i += 4) bytes[i]]);
  }

  for (final (String corners, CornerRadius radius, int smoothing) in <(String, CornerRadius, int)>[
    ('smoothed', const .all(40), 60),
    ('round', const .all(40), 0),
    ('square', CornerRadius.zero, 60),
  ]) {
    testWidgets('a frame with $corners corners cuts its layers along the outline its fills follow', (
      WidgetTester tester,
    ) async {
      // Big enough that the corners' smoothing isn't cut short by the sides.
      final ShapeAppearance appearance = ShapeAppearance(cornerRadius: radius, cornerSmoothing: smoothing);
      final Uint8List filled = await alphas(
        tester,
        DesignFrame(width: 200, height: 200, appearance: appearance, fill: const <Fill>[.solid(HexColor(0xFFFFFF))]),
      );
      final Uint8List clipped = await alphas(
        tester,
        DesignFrame(
          width: 200,
          height: 200,
          appearance: appearance,
          children: const <Widget>[
            FrameChild(
              x: -10,
              y: -10,
              child: DesignRectangle(width: 220, height: 220, fill: <Fill>[.solid(HexColor(0xFF0000))]),
            ),
          ],
        ),
      );
      int most = 0;
      for (int i = 0; i < filled.length; i++) {
        final int d = (filled[i] - clipped[i]).abs();
        if (d > most) most = d;
      }
      // A cut and a fill along the same outline smooth its edge pixels a little apart.
      expect(most, lessThanOrEqualTo(8), reason: 'the most an edge pixel\'s coverage differs');
      expect(filled.where((int a) => a < 255).isNotEmpty, !radius.isZero, reason: 'whether the corners are cut');
    });
  }
}
