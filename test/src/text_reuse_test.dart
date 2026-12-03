import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/layer_composite.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

/// A text render object given another text, or measured without being laid out, is laid out and painted as a new one
/// for that text would be.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  const DesignTypography tall = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 30);
  const DesignTypography short = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 12);

  for (final bool wrapped in <bool>[false, true]) {
    testWidgets('edited filling text grows a hugging column, wrapped: $wrapped', (WidgetTester tester) async {
      const Key textKey = Key('text');

      Widget column(String content) {
        final Widget text = DesignText(
          content,
          key: textKey,
          typography: short,
          resizing: const .autoHeight(width: 24),
        );
        return Align(
          alignment: .topLeft,
          child: SizedBox(
            width: 80,
            child: DesignFrame(
              width: 80,
              autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed),
              children: <Widget>[
                FrameChild(
                  horizontalResizing: .fillContainer,
                  minHeight: 30,
                  child: wrapped ? LayerComposite(opacity: 100, blendMode: .passThrough, child: text) : text,
                ),
              ],
            ),
          ),
        );
      }

      await tester.pumpWidget(column('A'));
      final RenderDesignText text = tester.renderObject<RenderDesignText>(find.byKey(textKey));
      final bool wasTight = text.constraints.isTight;
      final double before = tester.getSize(find.byType(DesignFrame)).height;
      await tester.pumpWidget(column('A\nA\nA\nA'));
      final double after = tester.getSize(find.byType(DesignFrame)).height;
      final double textHeight = text.size.height;
      await tester.pumpWidget(const SizedBox.shrink());

      expect(wasTight, isTrue);
      expect(after, greaterThan(before));
      expect(after, textHeight);
    });
  }

  final Map<String, TextResizing> resizings = <String, TextResizing>{
    'auto width': TextResizing.autoWidth,
    'auto height': const TextResizing.autoHeight(width: 44),
    'fixed size': const TextResizing.fixedSize(width: 44, height: 50),
  };

  for (final MapEntry<String, TextResizing>(key: name, value: resizing) in resizings.entries) {
    for (final bool fills in <bool>[false, true]) {
      testWidgets('editing one $name text among 25 in a column works out no box of the others, '
          'filling: $fills', (WidgetTester tester) async {
        Widget column(int count, String content) => Align(
          alignment: .topLeft,
          child: DesignFrame(
            autoLayout: const AutoLayout(direction: .vertical),
            children: <Widget>[
              for (int i = 0; i < count; i++)
                FrameChild(
                  horizontalResizing: fills ? .fillContainer : .fixed,
                  child: DesignText(i == count ~/ 2 ? content : 'A', typography: short, resizing: resizing),
                ),
            ],
          ),
        );

        /// The boxes and the layouts that editing the middle text of [count] takes.
        Future<(int, int)> edited(int count) async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(column(count, 'A'));
          final int boxes = debugRenderWorkCounts.textBoxes;
          final int layouts = debugRenderWorkCounts.textLayouts;
          await tester.pumpWidget(column(count, 'A\nA'));
          return (debugRenderWorkCounts.textBoxes - boxes, debugRenderWorkCounts.textLayouts - layouts);
        }

        final (int, int) alone = await edited(1);
        expect(alone.$1, greaterThan(0));
        expect(alone.$2, 1);
        expect(await edited(25), alone);
      });
    }
  }

  /// The ways a text is held: alone, and in frames that lay it out in each way they can.
  final Map<String, Widget Function(Widget text)> holders = <String, Widget Function(Widget text)>{
    'alone': (Widget text) => Align(alignment: .topLeft, child: text),
    'in a frame': (Widget text) => Align(
      alignment: .topLeft,
      child: DesignFrame(width: 200, height: 200, children: <Widget>[FrameChild(x: 5, y: 5, child: text)]),
    ),
    'in a frame drawn wider, kept from both sides': (Widget text) => Align(
      alignment: .topLeft,
      child: SizedBox(
        width: 230,
        height: 200,
        child: DesignFrame(
          width: 200,
          height: 200,
          children: <Widget>[
            FrameChild(
              x: 5,
              y: 5,
              constraints: const LayoutConstraints(horizontal: .leftAndRight),
              child: text,
            ),
          ],
        ),
      ),
    ),
    'in a group drawn at another size': (Widget text) => Align(
      alignment: .topLeft,
      child: SizedBox(
        width: 300,
        height: 150,
        child: DesignGroup(width: 200, height: 200, children: <Widget>[FrameChild(x: 5, y: 5, child: text)]),
      ),
    ),
    'in a column hugging it': (Widget text) => Align(
      alignment: .topLeft,
      child: DesignFrame(
        width: 10,
        height: 10,
        autoLayout: const AutoLayout(direction: .vertical),
        children: <Widget>[FrameChild(child: text)],
      ),
    ),
    'filling a fixed row': (Widget text) => Align(
      alignment: .topLeft,
      child: DesignFrame(
        width: 90,
        height: 20,
        autoLayout: const AutoLayout(direction: .horizontal, horizontalResizing: .fixed),
        children: <Widget>[FrameChild(horizontalResizing: .fillContainer, child: text)],
      ),
    ),
    'filling a fixed column across': (Widget text) => Align(
      alignment: .topLeft,
      child: DesignFrame(
        width: 90,
        height: 300,
        autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed, verticalResizing: .fixed),
        children: <Widget>[
          FrameChild(horizontalResizing: .fillContainer, verticalResizing: .fillContainer, child: text),
        ],
      ),
    ),
  };

  testWidgets('measured at other sizes without being laid out, a text in a frame paints and lays out as before', (
    WidgetTester tester,
  ) async {
    const Key boundary = Key('capture');
    await tester.pumpWidget(
      const Align(
        alignment: .topLeft,
        child: RepaintBoundary(
          key: boundary,
          child: DesignFrame(
            width: 160,
            height: 60,
            children: <Widget>[
              FrameChild(
                x: 4,
                y: 4,
                child: DesignText(
                  'One two three four',
                  typography: short,
                  resizing: .autoHeight(width: 150),
                  fill: <Fill>[.solid(HexColor(0x000000))],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final RenderDesignText text = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    Future<List<int>> pixels() async => (await capturePixels(tester, find.byKey(boundary))).rgba.toList();

    final Size size = text.size;
    final List<DrawnTextGlyph> glyphs = text.drawn.glyphsIn(size);
    final List<DrawnTextLine> lines = text.drawn.linesIn(size);
    final List<int> drawn = await pixels();
    for (final double width in <double>[300, 60, 30, 45, 90]) {
      expect(text.getDryLayout(BoxConstraints.tightFor(width: width)).width, width);
    }
    expect(text.drawn.glyphsIn(size), glyphs);
    expect(text.drawn.linesIn(size), lines);
    text.markNeedsPaint();
    await tester.pump();
    expect(await pixels(), drawn);
    text.markNeedsLayout();
    await tester.pump();
    expect(text.size, size);
    expect(text.drawn.glyphsIn(size), glyphs);
  });

  test('dry alphabetic and ideographic baselines match the laid-out baselines', () {
    final RenderDesignText text = const DesignText(
      'One two',
      typography: tall,
      resizing: .fixedSize(width: 90, height: 100),
    ).toRenderObject();
    addTearDown(text.dispose);
    const BoxConstraints constraints = BoxConstraints.tightFor(width: 90, height: 100);
    final Map<TextBaseline, double?> dry = <TextBaseline, double?>{
      for (final TextBaseline baseline in TextBaseline.values) baseline: text.getDryBaseline(constraints, baseline),
    };
    text.layout(constraints, parentUsesSize: true);
    for (final TextBaseline baseline in TextBaseline.values) {
      expect(dry[baseline], isNotNull);
      expect(text.computeDistanceToActualBaseline(baseline), dry[baseline]);
    }
  });

  testWidgets('a tight width in a Flutter box preserves the authored wrapping width', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Align(
        alignment: .topLeft,
        child: SizedBox(
          width: 30,
          child: DesignText('One two three', typography: short, resizing: .autoHeight(width: 120)),
        ),
      ),
    );

    final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    expect(render.size.width, 30);
    expect(render.drawn.linesIn(render.size), hasLength(1));
  });

  testWidgets('a fixed text keeps its width and height through intrinsic sizing', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(
            child: IntrinsicHeight(
              child: DesignText('One two three', typography: tall, resizing: .fixedSize(width: 44, height: 50)),
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(DesignText)), const Size(44, 50));
  });

  testWidgets('a baseline-aligned row can measure its text through IntrinsicHeight', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                DesignText('Tall', typography: tall),
                DesignText('Short', typography: short),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    double baseline(String content) {
      final RenderDesignText render = tester.renderObject<RenderDesignText>(
        find.byWidgetPredicate((Widget widget) => widget is DesignText && widget.text == content),
      );
      final double dy = render.drawn.linesIn(render.size).first.baseline;
      return render.localToGlobal(Offset(0, dy)).dy;
    }

    expect(baseline('Tall'), baseline('Short'));
  });

  testWidgets('a fixed text moved to the bottom of its box keeps a baseline-aligned row lined up', (
    WidgetTester tester,
  ) async {
    Widget row(VerticalTextAlign vertical) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            DesignText(
              'Tall',
              typography: tall,
              alignment: TextAlignment(vertical: vertical),
              resizing: const .fixedSize(width: 120, height: 160),
            ),
            const DesignText('Short', typography: short),
          ],
        ),
      ),
    );
    double baseline(String content) {
      final RenderDesignText render = tester.renderObject<RenderDesignText>(
        find.byWidgetPredicate((Widget widget) => widget is DesignText && widget.text == content),
      );
      return render.localToGlobal(Offset(0, render.drawn.linesIn(render.size).first.baseline)).dy;
    }

    await tester.pumpWidget(row(.top));
    final double atTop = baseline('Short');
    expect(baseline('Tall'), atTop);
    await tester.pumpWidget(row(.bottom));
    expect(baseline('Tall'), baseline('Short'));
    expect(baseline('Short'), isNot(atTop));
  });

  for (final MapEntry<String, TextResizing>(key: String resizingName, value: TextResizing resizing)
      in resizings.entries) {
    for (final MapEntry<String, Widget Function(Widget)>(key: String holderName, value: Widget Function(Widget) hold)
        in holders.entries) {
      testWidgets('given a shorter text after a tall one, $resizingName, $holderName: as a new one is', (
        WidgetTester tester,
      ) async {
        Widget text(String characters, DesignTypography typography, {Key? key}) => DesignText(
          characters,
          key: key,
          typography: typography,
          resizing: resizing,
          fill: const <Fill>[.solid(HexColor(0x000000))],
        );
        await tester.pumpWidget(hold(text('One two three\nfour five six\nseven', tall)));
        final RenderDesignText reused = tester.renderObject<RenderDesignText>(find.byType(DesignText));
        await tester.pumpWidget(hold(text('One two', short)));
        expect(tester.renderObject<RenderDesignText>(find.byType(DesignText)), same(reused));
        final (Size, Offset) reusedBox = (reused.size, reused.localToGlobal(Offset.zero));
        await tester.pumpWidget(hold(text('One two', short, key: UniqueKey())));
        final RenderDesignText fresh = tester.renderObject<RenderDesignText>(find.byType(DesignText));
        expect(fresh, isNot(same(reused)));
        expect(reusedBox, (fresh.size, fresh.localToGlobal(Offset.zero)));
      });
    }
  }
}
