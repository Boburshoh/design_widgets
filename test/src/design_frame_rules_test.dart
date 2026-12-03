import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// `DesignFrame`'s auto layout and grid: wrapping, min and max limits, a layer ignoring auto layout, inside strokes,
/// and a group drawn at another size. Layers are rectangles, 20 × 20 unless said; places are from the frame's top-left.
void main() {
  /// A rectangle [width] × [height] found by [key].
  Widget rect(Key key, [double width = 20, double height = 20]) =>
      DesignRectangle(key: key, width: width, height: height);

  /// The frame [frame] drawn [size] big, or its own size; its size, and each of [keys]' layers' box in it.
  Future<(Size, List<Rect>)> laidOut(WidgetTester tester, Widget frame, List<Key> keys, {Size? size}) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: size == null ? frame : SizedBox.fromSize(size: size, child: frame),
        ),
      ),
    );
    final Finder outer = find.byWidget(frame);
    final Offset origin = tester.getTopLeft(outer);
    return (tester.getSize(outer), <Rect>[for (final Key k in keys) tester.getRect(find.byKey(k)).shift(-origin)]);
  }

  List<Key> keys(int count) => <Key>[for (int i = 0; i < count; i++) ValueKey<int>(i)];

  testWidgets('a row with padding, gap, filling along and across, and a layer ignoring auto layout', (
    WidgetTester tester,
  ) async {
    final List<Key> k = keys(4);
    final (Size size, List<Rect> at) = await laidOut(
      tester,
      DesignFrame(
        width: 300,
        height: 10,
        autoLayout: const AutoLayout(
          direction: .horizontal,
          gap: 7,
          leftPadding: 10,
          topPadding: 20,
          rightPadding: 30,
          bottomPadding: 40,
          alignment: .bottomCenter,
          horizontalResizing: .fixed,
        ),
        children: <Widget>[
          FrameChild(child: rect(k[0], 40, 30)),
          FrameChild(horizontalResizing: .fillContainer, child: rect(k[1])),
          FrameChild(verticalResizing: .fillContainer, child: rect(k[2], 25, 10)),
          FrameChild(x: 5, y: 5, ignoreAutoLayout: true, child: rect(k[3], 15, 15)),
        ],
      ),
      k,
    );
    expect(size, const Size(300, 90));
    expect(at, const <Rect>[
      Rect.fromLTWH(10, 20, 40, 30),
      Rect.fromLTWH(57, 30, 181, 20),
      Rect.fromLTWH(245, 20, 25, 30),
      Rect.fromLTWH(5, 5, 15, 15),
    ]);
  });

  testWidgets('a layer ignoring auto layout keeps its place, out of the flow the frame hugs', (
    WidgetTester tester,
  ) async {
    final List<Key> k = keys(3);
    final (Size size, List<Rect> at) = await laidOut(
      tester,
      DesignFrame(
        width: 10,
        height: 10,
        autoLayout: const AutoLayout(direction: .horizontal, gap: 10),
        children: <Widget>[
          FrameChild(child: rect(k[0])),
          FrameChild(x: 30, ignoreAutoLayout: true, horizontalResizing: .fillContainer, child: rect(k[1])),
          FrameChild(child: rect(k[2])),
        ],
      ),
      k,
    );
    expect(size, const Size(50, 20));
    expect(at, const <Rect>[Rect.fromLTWH(0, 0, 20, 20), Rect.fromLTWH(30, 0, 20, 20), Rect.fromLTWH(30, 0, 20, 20)]);
  });

  group('wrapping', () {
    // A row 100 wide, gap 5, gap between lines 8, centered across, of 30 wide layers 20, 10, 30, 16 and 12 tall.
    const List<double> heights = <double>[20, 10, 30, 16, 12];
    Future<(Size, List<Rect>)> wrapped(
      WidgetTester tester, {
      double height = 10,
      Resizing verticalResizing = .hugContents,
      AutoLayoutAlignment alignment = .centerLeft,
    }) {
      final List<Key> k = keys(heights.length);
      return laidOut(
        tester,
        DesignFrame(
          width: 100,
          height: height,
          autoLayout: AutoLayout(
            direction: .horizontal,
            wrap: true,
            gap: 5,
            gapBetweenRows: 8,
            alignment: alignment,
            horizontalResizing: .fixed,
            verticalResizing: verticalResizing,
          ),
          children: <Widget>[for (final (int i, double h) in heights.indexed) FrameChild(child: rect(k[i], 30, h))],
        ),
        k,
      );
    }

    testWidgets('hugging its height, the lines go down at the gap between them, each layer centered in its line', (
      WidgetTester tester,
    ) async {
      final (Size size, List<Rect> at) = await wrapped(tester);
      expect(size, const Size(100, 54));
      expect(at.map((Rect r) => r.topLeft), const <Offset>[
        Offset(0, 5),
        Offset(35, 10),
        Offset(70, 0),
        Offset(0, 38),
        Offset(35, 40),
      ]);
    });

    testWidgets('150 tall, the lines aren\'t spread: centered, or at the bottom', (WidgetTester tester) async {
      final (_, List<Rect> centered) = await wrapped(tester, height: 150, verticalResizing: .fixed);
      expect(centered.map((Rect r) => r.top), <double>[53, 58, 48, 86, 88]);
      final (_, List<Rect> bottom) = await wrapped(
        tester,
        height: 150,
        verticalResizing: .fixed,
        alignment: .bottomLeft,
      );
      expect(bottom.map((Rect r) => r.top), <double>[106, 116, 96, 134, 138]);
    });

    testWidgets('spaced between along with the lines spread, the last line goes to the bottom', (
      WidgetTester tester,
    ) async {
      final List<Key> k = keys(5);
      final (_, List<Rect> at) = await laidOut(
        tester,
        DesignFrame(
          width: 100,
          height: 120,
          autoLayout: const AutoLayout(
            direction: .horizontal,
            wrap: true,
            gap: 5,
            gapBetweenRows: 9,
            autoSpacing: .between,
            autoGapBetweenRows: true,
            horizontalResizing: .fixed,
            verticalResizing: .fixed,
          ),
          children: <Widget>[for (final Key key in k) FrameChild(child: rect(key, 30, 20))],
        ),
        k,
      );
      expect(at.map((Rect r) => r.topLeft), const <Offset>[
        Offset(0, 0),
        Offset(35, 0),
        Offset(70, 0),
        Offset(0, 100),
        Offset(70, 100),
      ]);
    });

    testWidgets('hugging its width, a wrapping row lays its layers on one line', (WidgetTester tester) async {
      final List<Key> k = keys(5);
      final (Size size, List<Rect> at) = await laidOut(
        tester,
        DesignFrame(
          width: 100,
          height: 20,
          autoLayout: const AutoLayout(direction: .horizontal, wrap: true, gap: 5),
          children: <Widget>[for (final Key key in k) FrameChild(child: rect(key, 30, 20))],
        ),
        k,
      );
      expect(size.width, 170);
      expect(at.map((Rect r) => r.top).toSet(), <double>{0});
    });

    testWidgets('a layer filling along counts as its least where the lines break, then shares its line\'s room', (
      WidgetTester tester,
    ) async {
      Future<List<Rect>> row(List<double?> widths, {double? minWidth}) async {
        final List<Key> k = keys(widths.length);
        final (_, List<Rect> at) = await laidOut(
          tester,
          DesignFrame(
            width: 100,
            height: 20,
            autoLayout: const AutoLayout(direction: .horizontal, wrap: true, gap: 5, horizontalResizing: .fixed),
            children: <Widget>[
              for (final (int i, double? w) in widths.indexed)
                w == null
                    ? FrameChild(
                        horizontalResizing: .fillContainer,
                        minWidth: i == 0 ? minWidth : null,
                        child: rect(k[i], 20),
                      )
                    : FrameChild(child: rect(k[i], w)),
            ],
          ),
          k,
        );
        return at;
      }

      final List<Rect> one = await row(<double?>[30, null, 30, null]);
      expect(<double>[one[1].left, one[1].width, one[3].left, one[3].width], <double>[35, 12.5, 87.5, 12.5]);
      final List<Rect> two = await row(<double?>[60, null, null, 30]);
      expect(<double>[two[1].left, two[1].width, two[2].left, two[2].width], <double>[65, 15, 85, 15]);
      expect(two[3].top, greaterThan(two[0].top), reason: 'the 30 on the second line');
      final List<Rect> least = await row(<double?>[null, null, null], minWidth: 50);
      expect(least.map((Rect r) => r.width), <double>[50, 20, 20]);
    });
  });

  group('filling, stretched, and limits', () {
    Future<List<Rect>> filling(
      WidgetTester tester,
      double width, {
      double? minWidth,
      double? maxWidth,
      double beside = 0,
    }) async {
      final List<Key> k = keys(2);
      final (_, List<Rect> at) = await laidOut(
        tester,
        DesignFrame(
          width: width,
          height: 20,
          autoLayout: const AutoLayout(direction: .horizontal, horizontalResizing: .fixed),
          children: <Widget>[
            FrameChild(horizontalResizing: .fillContainer, minWidth: minWidth, maxWidth: maxWidth, child: rect(k[0])),
            if (beside > 0)
              FrameChild(child: rect(k[1], beside))
            else
              FrameChild(horizontalResizing: .fillContainer, child: rect(k[1])),
          ],
        ),
        k,
      );
      return at;
    }

    testWidgets('a filling layer keeps within its max and min width, the other taking the rest', (
      WidgetTester tester,
    ) async {
      expect((await filling(tester, 200, maxWidth: 50)).map((Rect r) => r.width), <double>[50, 150]);
      expect((await filling(tester, 100, minWidth: 80)).map((Rect r) => r.width), <double>[80, 20]);
    });

    testWidgets('filling, a layer is at least 1 wide however little room is left', (WidgetTester tester) async {
      for (final double beside in <double>[59.5, 59.996, 63]) {
        expect((await filling(tester, 60, beside: beside)).first.width, 1, reason: 'beside $beside');
      }
      expect((await filling(tester, 60, beside: 59.5, minWidth: 0.5)).first.width, 1);
    });

    testWidgets('stretched across a row hugging its height, a layer takes the row\'s height, within its min', (
      WidgetTester tester,
    ) async {
      Future<(Size, Rect)> stretched({double? minHeight}) async {
        final List<Key> k = keys(2);
        final (Size size, List<Rect> at) = await laidOut(
          tester,
          DesignFrame(
            width: 10,
            height: 10,
            autoLayout: const AutoLayout(direction: .horizontal),
            children: <Widget>[
              FrameChild(verticalResizing: .fillContainer, minHeight: minHeight, child: rect(k[0], 10, 50)),
              FrameChild(child: rect(k[1], 10, 30)),
            ],
          ),
          k,
        );
        return (size, at.first);
      }

      final (Size row, Rect layer) = await stretched();
      expect((row.height, layer.height), (30, 30));
      final (Size rowAtLeast, Rect layerAtLeast) = await stretched(minHeight: 40);
      expect((rowAtLeast.height, layerAtLeast.height), (40, 40));
    });

    testWidgets('a hugging frame keeps within its own min and max width as a layer of another', (
      WidgetTester tester,
    ) async {
      final List<Key> k = keys(1);
      Future<Size> hugged({double? minWidth, double? maxWidth}) async {
        const Key inner = Key('inner');
        await laidOut(
          tester,
          DesignFrame(
            width: 200,
            height: 100,
            children: <Widget>[
              FrameChild(
                minWidth: minWidth,
                maxWidth: maxWidth,
                child: DesignFrame(
                  key: inner,
                  width: 10,
                  height: 10,
                  autoLayout: const AutoLayout(direction: .horizontal),
                  children: <Widget>[FrameChild(child: rect(k[0], 36))],
                ),
              ),
            ],
          ),
          k,
        );
        return tester.getSize(find.byKey(inner));
      }

      expect(await hugged(), const Size(36, 20));
      expect(await hugged(minWidth: 50), const Size(50, 20));
      expect(await hugged(maxWidth: 30), const Size(30, 20));
    });
  });

  group('inside strokes', () {
    Future<(Size, List<Rect>)> withStroke(
      WidgetTester tester,
      Stroke? stroke, {
      InsideStroke insideStroke = .included,
      bool grid = false,
    }) {
      final List<Key> k = keys(grid ? 3 : 2);
      return laidOut(
        tester,
        DesignFrame(
          width: 10,
          height: 10,
          stroke: stroke,
          autoLayout: grid ? null : AutoLayout(direction: .horizontal, insideStroke: insideStroke),
          gridLayout: grid
              ? GridLayout(horizontalResizing: .hugContents, verticalResizing: .hugContents, insideStroke: insideStroke)
              : null,
          children: <Widget>[for (final Key key in k) FrameChild(child: rect(key))],
        ),
        k,
      );
    }

    Stroke stroke(StrokePosition position, double weight) =>
        Stroke.color(const HexColor(0x000000), position: position, weight: weight);

    testWidgets('a row\'s own inside stroke, included, keeps its layers inside it; nothing else takes room', (
      WidgetTester tester,
    ) async {
      final (Size included, List<Rect> at) = await withStroke(tester, stroke(.inside, 5));
      expect(included, const Size(50, 30));
      expect(at.first.topLeft, const Offset(5, 5));
      expect((await withStroke(tester, stroke(.inside, 5), insideStroke: .excluded)).$1, const Size(40, 20));
      expect((await withStroke(tester, stroke(.outside, 5))).$1, const Size(40, 20));
      expect((await withStroke(tester, stroke(.center, 4))).$1, const Size(40, 20));
    });

    testWidgets('a grid\'s own inside stroke, included, takes room as padding does', (WidgetTester tester) async {
      final (Size included, List<Rect> at) = await withStroke(tester, stroke(.inside, 6), grid: true);
      expect(included, const Size(52, 52));
      expect(at.map((Rect r) => r.topLeft), const <Offset>[Offset(6, 6), Offset(26, 6), Offset(6, 26)]);
      for (final (Stroke s, InsideStroke inside) in <(Stroke, InsideStroke)>[
        (stroke(.center, 6), .included),
        (stroke(.outside, 6), .included),
        (stroke(.inside, 6), .excluded),
      ]) {
        expect((await withStroke(tester, s, insideStroke: inside, grid: true)).$1, const Size(40, 40));
      }
    });
  });

  testWidgets('a layer filling its cell keeps within its min and max width', (WidgetTester tester) async {
    Future<Rect> filling({double? minWidth, double? maxWidth}) async {
      final List<Key> k = keys(2);
      final (_, List<Rect> at) = await laidOut(
        tester,
        DesignFrame(
          width: 200,
          height: 100,
          gridLayout: const GridLayout(),
          children: <Widget>[
            FrameChild(child: rect(k[0])),
            FrameChild(horizontalResizing: .fillContainer, minWidth: minWidth, maxWidth: maxWidth, child: rect(k[1])),
          ],
        ),
        k,
      );
      return at[1];
    }

    expect(await filling(), const Rect.fromLTWH(100, 0, 100, 20));
    expect((await filling(maxWidth: 30)).width, 30);
    expect(await filling(minWidth: 150), const Rect.fromLTWH(100, 0, 150, 20));
  });

  testWidgets('a group drawn at another size scales its layers both ways, whatever their constraints', (
    WidgetTester tester,
  ) async {
    final List<Key> k = keys(2);
    final DesignGroup group = DesignGroup(
      width: 40,
      height: 40,
      children: <Widget>[
        FrameChild(x: 20, y: 30, child: rect(k[0], 20, 10)),
        FrameChild(
          x: 0,
          y: 0,
          constraints: const LayoutConstraints(horizontal: .right, vertical: .bottom),
          child: rect(k[1], 10, 10),
        ),
      ],
    );
    final (Size size, List<Rect> at) = await laidOut(tester, group, k, size: const Size(80, 20));
    expect(size, const Size(80, 20));
    expect(at, const <Rect>[Rect.fromLTWH(40, 15, 40, 5), Rect.fromLTWH(0, 0, 20, 5)]);
  });
}
