import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  for (final (String effect, ShapeEffect settings) in const <(String, ShapeEffect)>[
    ('drop shadow', .dropShadow(blur: 0)),
    ('layer blur', .layerBlur(Blur.uniform(4))),
  ]) {
    testWidgets('rebuilding an unchanged unfilled frame with a $effect paints its child zero more times', (
      WidgetTester tester,
    ) async {
      int paints = 0;
      final Widget child = CustomPaint(size: const Size(20, 20), painter: _PaintCounter(() => paints++));
      Widget frame() => Align(
        alignment: Alignment.topLeft,
        child: DesignFrame(
          width: 80,
          height: 60,
          appearance: const ShapeAppearance(cornerRadius: .all(4), cornerSmoothing: 50),
          effects: <ShapeEffect>[settings],
          children: <Widget>[child],
        ),
      );

      await tester.pumpWidget(frame());
      final int initialPaints = paints;
      expect(initialPaints, greaterThan(0));
      await tester.pumpWidget(frame());
      expect(paints - initialPaints, 0);
    });
  }

  for (final (String name, Fill fill) in const <(String, Fill)>[
    ('solid fill at zero opacity', .solid(HexColor(0xFFFF00, opacity: 0))),
    (
      'gradient with every stop at zero opacity',
      .linearGradient(
        stops: <GradientStop>[
          GradientStop(0, HexColor(0xFFFF00, opacity: 0)),
          GradientStop(100, HexColor(0x0000FF, opacity: 0)),
        ],
      ),
    ),
  ]) {
    testWidgets('a frame with a $name casts both shadows from its content', (WidgetTester tester) async {
      final GlobalKey boundary = GlobalKey();
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox(
              width: 104,
              height: 72,
              child: Align(
                alignment: Alignment.topLeft,
                child: DesignFrame(
                  width: 80,
                  height: 60,
                  fill: <Fill>[fill],
                  effects: const <ShapeEffect>[
                    .dropShadow(x: 8, y: 0, blur: 0, color: HexColor(0xFF0000)),
                    .innerShadow(x: 5, y: 0, blur: 0, color: HexColor(0x0000FF)),
                  ],
                  children: const <Widget>[
                    FrameChild(
                      x: 58,
                      y: 20,
                      child: DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(HexColor(0x00FF00))]),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final ByteData pixels = ByteData.sublistView((await capturePixels(tester, find.byKey(boundary))).rgba);
      int pixel(int x, int y) => pixels.getUint32((y * 104 + x) * 4);
      expect(pixel(82, 28), 0xFF0000FF, reason: 'drop shadow beyond the frame, from the rectangle');
      expect(pixel(60, 28), 0x0000FFFF, reason: 'inner shadow on the rectangle');
      expect(pixel(68, 28), 0x00FF00FF, reason: 'unshadowed rectangle');
      expect(pixel(3, 28), 0, reason: 'empty space inside the frame');
      expect(pixel(82, 8), 0, reason: 'empty space beyond the frame');
    });
  }
}

final class _PaintCounter extends CustomPainter {
  _PaintCounter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
    canvas.drawRect(Offset.zero & size, Paint());
  }

  @override
  bool shouldRepaint(_PaintCounter oldDelegate) => false;
}
