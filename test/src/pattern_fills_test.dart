import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const Color _red = Color(0xFFFF0000);
const Color _blue = Color(0xFF0000FF);
const Color _yellow = Color(0xFFFFFF00);
const List<int> _redPixel = <int>[255, 0, 0, 255];
const List<int> _bluePixel = <int>[0, 0, 255, 255];
const List<int> _clearPixel = <int>[0, 0, 0, 0];

Widget _tile({Color left = _red}) => SizedBox(
  width: 10,
  height: 10,
  child: Row(
    children: <Widget>[
      Expanded(
        child: ColoredBox(color: left, child: const SizedBox.expand()),
      ),
      const Expanded(
        child: ColoredBox(color: _blue, child: SizedBox.expand()),
      ),
    ],
  ),
);

Widget _shape({
  PatternTileType type = .rectangular,
  Alignment alignment = Alignment.topLeft,
  Offset spacing = Offset.zero,
  double scale = 100,
  double opacity = 100,
  PaintBlendMode blendMode = .normal,
  bool background = false,
  Widget? source,
}) => DesignRectangle(
  width: 100,
  height: 60,
  fill: <Fill>[
    Fill.pattern(
      source: source ?? _tile(),
      tileType: type,
      alignment: alignment,
      spacing: spacing,
      scale: scale,
      opacity: opacity,
      blendMode: blendMode,
    ),
    if (background) const Fill.solid(HexColor(0x00FF00)),
  ],
);

void main() {
  test('Pattern values compare sources by widget type and key', () {
    PatternFill fill(Widget source) => PatternFill(source: source, spacing: const Offset(10, -20));
    expect(fill(const SizedBox(width: 10)), fill(const SizedBox(width: 20)));
    expect(fill(const SizedBox(width: 10)).hashCode, fill(const SizedBox(width: 20)).hashCode);
    expect(fill(const SizedBox(key: ValueKey<int>(1))), isNot(fill(const SizedBox(key: ValueKey<int>(2)))));
    expect(fill(const SizedBox()), isNot(fill(const Placeholder())));
    expect(() => PatternFill(source: _tile(), scale: 0), throwsAssertionError);
    expect(() => PatternFill(source: _tile(), spacing: const Offset(-51, 0)), throwsAssertionError);
  });

  testWidgets('Rectangular tiles use signed spacing and the corresponding axis', (WidgetTester tester) async {
    final Pixels gaps = await captureWidget(tester, _shape(spacing: const Offset(50, 20)));
    expect(gaps.pixelAt(1, 1), _redPixel);
    expect(gaps.pixelAt(7, 1), _bluePixel);
    expect(gaps.pixelAt(11, 1), _clearPixel);
    expect(gaps.pixelAt(1, 10), _clearPixel);
    expect(gaps.pixelAt(16, 13), _redPixel);

    final Pixels overlap = await captureWidget(tester, _shape(spacing: const Offset(-20, 0)));
    expect(overlap.pixelAt(7, 2), _bluePixel);
    expect(overlap.pixelAt(8, 2), _redPixel);
    expect(overlap.pixelAt(15, 2), _bluePixel);
  });

  testWidgets('Hexagonal tiles offset each alternating row or column', (WidgetTester tester) async {
    const Offset spacing = Offset(60, 60);
    final Pixels horizontal = await captureWidget(tester, _shape(type: .horizontalHexagonal, spacing: spacing));
    expect(horizontal.pixelAt(9, 1), _bluePixel);
    expect(horizontal.pixelAt(9, 17), _redPixel);
    expect(horizontal.pixelAt(1, 33), _redPixel);
    final Pixels vertical = await captureWidget(tester, _shape(type: .verticalHexagonal, spacing: spacing));
    expect(vertical.pixelAt(17, 2), _clearPixel);
    expect(vertical.pixelAt(17, 9), _redPixel);
    expect(vertical.pixelAt(33, 2), _redPixel);
  });

  testWidgets('Scale and three alignments resolve from the scaled tile box', (WidgetTester tester) async {
    const Offset spacing = Offset(60, 60);
    final Pixels top = await captureWidget(tester, _shape(spacing: spacing, scale: 200));
    expect(top.pixelAt(6, 2), _redPixel);
    expect(top.pixelAt(16, 2), _bluePixel);
    expect(top.pixelAt(23, 2), _clearPixel);
    final Pixels center = await captureWidget(
      tester,
      _shape(spacing: spacing, alignment: Alignment.center, scale: 200),
    );
    expect(center.pixelAt(41, 21), _redPixel);
    expect(center.pixelAt(55, 21), _bluePixel);
    expect(center.pixelAt(63, 21), _clearPixel);
    final Pixels end = await captureWidget(
      tester,
      _shape(spacing: spacing, alignment: Alignment.bottomRight, scale: 50),
    );
    expect(end.pixelAt(96, 56), _redPixel);
    expect(end.pixelAt(99, 56), _bluePixel);
    expect(end.pixelAt(93, 56), _clearPixel);
  });

  testWidgets('Pattern opacity and blend mix the tile with the paint below', (WidgetTester tester) async {
    final Pixels alpha = await captureWidget(tester, _shape(opacity: 50, background: true));
    expect(alpha.pixelAt(1, 1), <int>[128, 127, 0, 255]);
    final Pixels multiply = await captureWidget(
      tester,
      _shape(spacing: const Offset(50, 0), blendMode: .multiply, background: true),
    );
    expect(multiply.pixelAt(1, 1), <int>[0, 0, 0, 255]);
    expect(multiply.pixelAt(12, 1), <int>[0, 255, 0, 255]);
  });

  testWidgets('Only a source repaint or a changed grid captures the source again', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    final ValueNotifier<Color> color = ValueNotifier<Color>(_red);
    addTearDown(color.dispose);
    final Widget source = ValueListenableBuilder<Color>(
      valueListenable: color,
      builder: (BuildContext context, Color value, Widget? child) => _tile(left: value),
    );
    Widget scene(double left, {double opacity = 100}) => SizedBox(
      width: 110,
      height: 65,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: left,
            child: _shape(source: source, opacity: opacity, background: true),
          ),
        ],
      ),
    );
    final int start = debugRenderWorkCounts.patternTiles;
    final Pixels first = await captureWidget(tester, scene(0));
    expect(first.pixelAt(1, 1), _redPixel);
    expect(debugRenderWorkCounts.patternTiles, start + 1);

    final Pixels moved = await captureWidget(tester, scene(4));
    expect(moved.pixelAt(5, 1), _redPixel);
    expect(debugRenderWorkCounts.patternTiles, start + 1);

    final Pixels hidden = await captureWidget(tester, scene(4, opacity: 0));
    expect(hidden.pixelAt(5, 1), <int>[0, 255, 0, 255]);
    final Pixels shown = await captureWidget(tester, scene(4));
    expect(shown.pixelAt(5, 1), _redPixel);
    expect(debugRenderWorkCounts.patternTiles, start + 1);

    color.value = _yellow;
    await tester.pump();
    final Pixels recolored = await capturePixels(tester, find.byKey(captureKey));
    expect(recolored.pixelAt(5, 1), <int>[255, 255, 0, 255]);
    expect(debugRenderWorkCounts.patternTiles, start + 2);

    tester.view.devicePixelRatio = 2;
    await tester.pump();
    await capturePixels(tester, find.byKey(captureKey));
    expect(debugRenderWorkCounts.patternTiles, start + 3);
  });

  testWidgets('A source inside its own repaint boundary updates the tile', (WidgetTester tester) async {
    final ValueNotifier<Color> color = ValueNotifier<Color>(_red);
    addTearDown(color.dispose);
    final Widget source = RepaintBoundary(
      child: ValueListenableBuilder<Color>(
        valueListenable: color,
        builder: (BuildContext context, Color value, Widget? child) => _tile(left: value),
      ),
    );
    final int start = debugRenderWorkCounts.patternTiles;
    expect((await captureWidget(tester, _shape(source: source))).pixelAt(1, 1), _redPixel);
    await tester.pump();
    expect(debugRenderWorkCounts.patternTiles, start + 1);

    color.value = _yellow;
    await tester.pumpAndSettle();
    final Pixels recolored = await capturePixels(tester, find.byKey(captureKey));
    expect(recolored.pixelAt(1, 1), <int>[255, 255, 0, 255]);
    expect(debugRenderWorkCounts.patternTiles, start + 2);
  });

  testWidgets('The mounted source stays outside layout, hit tests and semantics', (WidgetTester tester) async {
    final semantics = tester.ensureSemantics();
    try {
      int taps = 0;
      final Widget source = Semantics(
        label: 'pattern source',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox(width: 140, height: 80, child: ColoredBox(color: _red)),
        ),
      );
      await captureWidget(tester, _shape(source: source));
      final Finder rectangle = find.byType(DesignRectangle);
      expect(tester.getSize(rectangle), const Size(100, 60));
      expect(find.bySemanticsLabel('pattern source'), findsNothing);
      await tester.tapAt(tester.getTopLeft(rectangle) + const Offset(1, 1));
      expect(taps, 0);
    } finally {
      semantics.dispose();
    }
  });
}
