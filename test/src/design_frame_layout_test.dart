import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A frame's dry layout and intrinsics are the size it lays itself out at, and one pass lays each layer out once.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  Widget rect(double w, double h) =>
      DesignRectangle(width: w, height: h, fill: const <Fill>[.solid(HexColor(0xD9D9D9))]);
  const DesignTypography roboto = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 20);

  // A column fixed 100 tall of a 20 × 26 and a 20 × 20, stretched in a row hugging its height beside a 50 × 10.
  Widget stretchedColumn(List<Widget> inside) => FrameChild(
    verticalResizing: .fillContainer,
    child: DesignFrame(
      width: 40,
      height: 100,
      autoLayout: const AutoLayout(direction: .vertical, verticalResizing: .fixed),
      children: inside,
    ),
  );
  Widget huggingRow(List<Widget> inside) => DesignFrame(
    width: 10,
    height: 10,
    autoLayout: const AutoLayout(direction: .horizontal),
    children: inside,
  );
  Widget rowOfStretchedColumn() => huggingRow(<Widget>[
    stretchedColumn(<Widget>[rect(20, 26), rect(20, 20)]),
    rect(50, 10),
  ]);
  Widget nested() => huggingRow(<Widget>[
    stretchedColumn(<Widget>[rowOfStretchedColumn(), rect(20, 20)]),
    rect(50, 10),
  ]);

  final Map<String, Widget Function()> frames = <String, Widget Function()>{
    'a frame without a layout': () =>
        DesignFrame(width: 120, height: 80, children: <Widget>[FrameChild(x: 10, y: 20, child: rect(30, 30))]),
    'a row hugging both ways': () => DesignFrame(
      width: 200,
      height: 100,
      autoLayout: const AutoLayout(
        direction: .horizontal,
        gap: 7.2,
        leftPadding: 3.1,
        topPadding: 3.1,
        rightPadding: 3.1,
        bottomPadding: 3.1,
      ),
      children: <Widget>[rect(10.3, 10.4), rect(20.25, 5)],
    ),
    'a column hugging both ways, centered': () => DesignFrame(
      width: 10,
      height: 10,
      autoLayout: const AutoLayout(
        direction: .vertical,
        gap: 3,
        leftPadding: 4,
        topPadding: 4,
        rightPadding: 4,
        bottomPadding: 4,
        alignment: .topCenter,
      ),
      children: <Widget>[rect(30, 20), rect(50, 10)],
    ),
    'a fixed row wrapping, hugging its height': () => DesignFrame(
      width: 100,
      height: 10,
      autoLayout: const AutoLayout(
        direction: .horizontal,
        wrap: true,
        gap: 5,
        gapBetweenRows: 8,
        alignment: .centerLeft,
        horizontalResizing: .fixed,
      ),
      children: <Widget>[rect(30, 20), rect(30, 10), rect(30, 30), rect(30, 16), rect(30, 12)],
    ),
    'a fixed column stretched in a row hugging its height': rowOfStretchedColumn,
    'that row stretched in another': nested,
    'a text filling a row hugging its height': () => DesignFrame(
      width: 70,
      height: 10,
      autoLayout: const AutoLayout(direction: .horizontal, horizontalResizing: .fixed),
      children: <Widget>[
        const FrameChild(
          horizontalResizing: .fillContainer,
          child: DesignText('Two words', typography: roboto),
        ),
        FrameChild(verticalResizing: .fillContainer, child: rect(10, 5)),
      ],
    ),
    'a text stretched across a column hugging its width': () => DesignFrame(
      width: 10,
      height: 120,
      autoLayout: const AutoLayout(direction: .vertical, verticalResizing: .fixed),
      children: <Widget>[
        rect(40, 10),
        const FrameChild(
          horizontalResizing: .fillContainer,
          child: DesignText('Two lines here', typography: roboto),
        ),
        FrameChild(verticalResizing: .fillContainer, child: rect(10, 10)),
      ],
    ),
    'texts lined up by their baselines': () => DesignFrame(
      width: 10,
      height: 10,
      autoLayout: const AutoLayout(direction: .horizontal, alignTextBaseline: true),
      children: <Widget>[
        const DesignText('Hello', typography: roboto),
        const DesignText('small', typography: DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 12)),
        rect(20, 40),
      ],
    ),
    'a frame hugging within its min width, turned layers': () => huggingRow(<Widget>[
      FrameChild(
        minWidth: 50,
        child: DesignFrame(
          width: 10,
          height: 10,
          autoLayout: const AutoLayout(direction: .horizontal),
          children: <Widget>[rect(36, 10)],
        ),
      ),
      FrameChild(rotation: 30, child: rect(40, 20)),
      FrameChild(rotation: 90, mirrored: true, verticalResizing: .fillContainer, child: rect(20, 20)),
    ]),
    'a grid hugging both ways': () => DesignFrame(
      width: 200,
      height: 100,
      gridLayout: const GridLayout(horizontalResizing: .hugContents, verticalResizing: .hugContents),
      children: <Widget>[rect(30, 20), rect(20, 40), rect(44, 10)],
    ),
  };

  for (final MapEntry<String, Widget Function()> frame in frames.entries) {
    testWidgets('${frame.key}: its dry layout is the size it lays itself out at, each frame in it too', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: UnconstrainedBox(child: frame.value()),
        ),
      );
      final List<RenderDesignFrame> laidOut = tester.allRenderObjects.whereType<RenderDesignFrame>().toList();
      for (final RenderDesignFrame f in laidOut) {
        expect(f.getDryLayout(f.constraints), f.size);
      }
      // Held to its size, it's that size.
      final RenderDesignFrame root = laidOut.first;
      expect(root.getDryLayout(BoxConstraints.tight(root.size)), root.size);
      // Its intrinsics, given no limit the other way, are its size.
      expect(root.getMinIntrinsicWidth(double.infinity), root.size.width);
      expect(root.getMaxIntrinsicWidth(double.infinity), root.size.width);
      expect(root.getMinIntrinsicHeight(double.infinity), root.size.height);
      expect(root.getMaxIntrinsicHeight(double.infinity), root.size.height);
    });
  }

  testWidgets('a frame held to another size is laid out and measured at it alike', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(child: SizedBox(width: 150, height: 90, child: frames['a row hugging both ways']!())),
      ),
    );
    final RenderDesignFrame root = tester.allRenderObjects.whereType<RenderDesignFrame>().first;
    expect(root.size, const Size(150, 90));
    expect(root.getDryLayout(root.constraints), root.size);
  });

  /// How many times each render object is laid out while [frame] is pumped.
  Future<Map<String, int>> layoutsIn(WidgetTester tester, Widget frame) async {
    final Map<String, int> counts = <String, int>{};
    final DebugPrintCallback was = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      final RegExpMatch? m = RegExp(r'Laying out \([^)]*\) (\w+#\w+)').firstMatch(message ?? '');
      if (m != null) counts.update(m.group(1)!, (int n) => n + 1, ifAbsent: () => 1);
    };
    debugPrintLayouts = true;
    try {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: UnconstrainedBox(child: frame),
        ),
      );
    } finally {
      debugPrintLayouts = false;
      debugPrint = was;
    }
    return counts;
  }

  for (final String name in <String>[
    'that row stretched in another',
    'a text filling a row hugging its height',
    'a text stretched across a column hugging its width',
    'texts lined up by their baselines',
    'a grid hugging both ways',
  ]) {
    testWidgets('$name: one pass lays each of its layers out once, measuring them without laying them out', (
      WidgetTester tester,
    ) async {
      final Map<String, int> counts = await layoutsIn(tester, frames[name]!());
      expect(counts.keys.where((String k) => k.startsWith('RenderDesign')), isNotEmpty);
      expect(<String, int>{
        for (final MapEntry<String, int> e in counts.entries)
          if (e.value != 1) e.key: e.value,
      }, isEmpty);
    });
  }
}
