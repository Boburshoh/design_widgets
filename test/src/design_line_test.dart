import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const Stroke _ink = Stroke.color(HexColor(0), position: .center, weight: 4);
const Rect _box = Rect.fromLTWH(0, 0, 100, 0);

void main() {
  test('Line keeps its fill geometry empty and paints the band above its axis', () {
    const DesignLine line = DesignLine(width: 100, stroke: _ink, fill: <Fill>[.solid(HexColor(0xFF0000))]);
    final ShapeGeometry geometry = line.geometryIn(_box);
    expect(geometry.fillRegions, isEmpty);
    for (final StrokePosition position in StrokePosition.values) {
      expect(geometry.openBand(_ink.copyWith(position: position))!.bounds, const Rect.fromLTWH(0, -4, 100, 4));
    }
  });

  test('Line body is shortened for round caps and length is preserved', () {
    const DesignLine line = DesignLine(width: 100, stroke: _ink, startPoint: .round, endPoint: .round);
    expect(line.geometryIn(_box).openBand(_ink)!.bounds, const Rect.fromLTWH(0, -4, 100, 4));
  });

  test('Line arrow paint bounds follow both ends', () {
    const DesignLine line = DesignLine(width: 100, stroke: _ink, startPoint: .lineArrow, endPoint: .lineArrow);
    final Rect ink = line.geometryIn(_box).openBand(_ink)!.bounds;
    expect(ink.left, closeTo(0, 0.001));
    expect(ink.right, closeTo(100, 0.001));
    expect(ink.top, closeTo(-16.7279, 0.001));
    expect(ink.bottom, closeTo(12.7279, 0.001));
  });

  test('Matching inset caps paint nothing when the line length equals its weight', () {
    for (final LineCap cap in LineCap.values) {
      final DesignLine line = DesignLine(width: 4, stroke: _ink, startPoint: cap, endPoint: cap);
      final ShapeGeometry geometry = line.geometryIn(const Rect.fromLTWH(0, 0, 4, 0));
      if (cap == .none || cap == .triangleArrow) {
        expect(geometry.widthBand(_ink, closed: false).contains(const Offset(2, -2)), isTrue, reason: cap.name);
      } else {
        expect(geometry.openBand(_ink), isNull, reason: cap.name);
      }
    }
  });

  test('Short reversed triangles start at the reversed half-weight insets', () {
    final Stroke ink = _ink.copyWith(weight: 12);
    final DesignLine line = DesignLine(
      width: 6,
      stroke: ink,
      startPoint: .reversedTriangle,
      endPoint: .reversedTriangle,
    );
    final Path band = line.geometryIn(const Rect.fromLTWH(0, 0, 6, 0)).widthBand(ink, closed: false);
    expect((band.getBounds().left, band.getBounds().right), (-54, 60));
    expect(band.contains(const Offset(3, -32)), isTrue);
    expect(band.contains(const Offset(-45, -32)), isFalse);
  });

  testWidgets('Background blur reads the backdrop above the zero-height line axis', (WidgetTester tester) async {
    final Pixels image = await captureWidget(
      tester,
      const DesignFrame(
        width: 160,
        height: 80,
        fill: <Fill>[.solid(HexColor(0x1A26E6))],
        children: <FrameChild>[
          FrameChild(child: DesignRectangle(width: 40, height: 80, fill: <Fill>[.solid(HexColor(0xE6261A))])),
          FrameChild(
            x: 20,
            y: 40,
            child: DesignLine(
              width: 120,
              startPoint: .lineArrow,
              endPoint: .lineArrow,
              stroke: Stroke.color(HexColor(0xFFFFFF, opacity: 40), position: .center, weight: 12),
              effects: <ShapeEffect>[BackgroundBlur(Blur.uniform(8))],
            ),
          ),
        ],
      ),
      size: const Size(160, 80),
    );
    await tester.pumpWidget(const SizedBox());
    expect(image.pixelAt(39, 34)[0], closeTo(185, 2));
    expect(image.pixelAt(40, 34)[2], closeTo(186, 2));
    expect(image.pixelAt(39, 76), <int>[230, 38, 26, 255]);
    expect(image.pixelAt(40, 76), <int>[26, 38, 230, 255]);
  });

  testWidgets('Line lays out with zero height and hits its painted stroke', (WidgetTester tester) async {
    await tester.pumpWidget(const Center(child: DesignLine(width: 100, stroke: _ink)));
    final RenderBox line = tester.renderObject<RenderBox>(find.byType(DesignLine));
    expect(line.size, const Size(100, 0));
    expect(line.hitTest(BoxHitTestResult(), position: const Offset(50, -3)), isTrue);
    expect(line.hitTest(BoxHitTestResult(), position: const Offset(50, -8)), isFalse);
  });

  testWidgets('Line draws shadows from its stroke and ignores their spread', (WidgetTester tester) async {
    Future<Pixels> paint(List<ShapeEffect> effects) => captureWidget(
      tester,
      Center(
        child: DesignLine(width: 100, stroke: _ink, effects: effects),
      ),
      size: const Size(120, 50),
    );
    final Pixels plain = await paint(const <ShapeEffect>[]);
    final Pixels inner = await paint(const <ShapeEffect>[InnerShadow(y: 2, blur: 0, color: HexColor(0xFF0000))]);
    expect(inner.pixelAt(60, 21), <int>[255, 0, 0, 255]);
    expect(plain.pixelAt(60, 21), <int>[0, 0, 0, 255]);
    final Pixels cast = await paint(const <ShapeEffect>[DropShadow(y: 7, blur: 0)]);
    final Pixels spread = await paint(const <ShapeEffect>[DropShadow(y: 7, blur: 0, spread: 6)]);
    await tester.pumpWidget(const SizedBox());
    expect(cast.pixelAt(60, 30)[3], greaterThan(0));
    expect(spread.rgba, orderedEquals(cast.rgba));
  });
}
