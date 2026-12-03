import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

void main() {
  group('copyWith', () {
    test('constraints, an auto layout, a grid and a grid placement change only what is given', () {
      expect(const LayoutConstraints().copyWith(vertical: .bottom), const LayoutConstraints(vertical: .bottom));
      const AutoLayout row = AutoLayout(direction: .horizontal, gap: 8, autoSpacing: .between);
      expect(row.copyWith(), row);
      expect(
        row.copyWith(leftPadding: 4),
        const AutoLayout(direction: .horizontal, gap: 8, autoSpacing: .between, leftPadding: 4),
      );
      expect(row.copyWith(clear: {.autoSpacing}), const AutoLayout(direction: .horizontal, gap: 8));
      expect(const GridLayout().copyWith(gapBetweenRows: 6), const GridLayout(gapBetweenRows: 6));
      const GridPlacement placed = GridPlacement(row: 1, column: 0, columnSpan: 2);
      expect(
        placed.copyWith(horizontalAlign: .right),
        const GridPlacement(row: 1, column: 0, columnSpan: 2, horizontalAlign: .right),
      );
      expect(placed.copyWith(clear: {.row}), const GridPlacement(column: 0, columnSpan: 2));
    });
  });

  group('defaults', () {
    test('a new auto layout hugs both ways, includes its inside stroke and stacks its last layer on top', () {
      const AutoLayout layout = AutoLayout(direction: .vertical);
      expect(
        (layout.horizontalResizing, layout.verticalResizing, layout.insideStroke, layout.canvasStacking),
        (Resizing.hugContents, Resizing.hugContents, InsideStroke.included, CanvasStacking.lastOnTop),
      );
      expect((layout.alignment, layout.autoSpacing, layout.wrap), (AutoLayoutAlignment.topLeft, null, false));
    });

    test('a new grid is 2 × 2 of Fill container tracks, fixed both ways, placed by hand', () {
      const GridLayout grid = GridLayout();
      expect(grid.columns, const <GridTrack>[.fillContainer(), .fillContainer()]);
      expect(grid.rows, const <GridTrack>[GridTrack.fillContainer(1), FillContainerGridTrack()]);
      expect((grid.horizontalResizing, grid.automaticPositioning, grid.autoRows), (Resizing.fixed, false, false));
    });

    test('a layer is Left and Top, its own size, in the next free cell, aligned left and top in it', () {
      const FrameChild child = FrameChild(child: SizedBox());
      expect(child.constraints, const LayoutConstraints(horizontal: .left, vertical: .top));
      expect((child.horizontalResizing, child.verticalResizing), (Resizing.fixed, Resizing.fixed));
      expect((child.ignoreAutoLayout, child.gridPlacement), (false, null));
      const GridPlacement placement = GridPlacement();
      expect((placement.row, placement.column, placement.rowSpan, placement.columnSpan), (null, null, 1, 1));
      expect((placement.horizontalAlign, placement.verticalAlign), (HorizontalGridAlign.left, VerticalGridAlign.top));
    });
  });

  test('a frame child requires nonnegative limits and an ordered range on each axis', () {
    const SizedBox child = SizedBox();
    for (final (String message, FrameChild Function() build) in <(String, FrameChild Function())>[
      ('minWidth must be >= 0', () => FrameChild(minWidth: -1, child: child)),
      ('maxWidth must be >= 0', () => FrameChild(maxWidth: -1, child: child)),
      ('minHeight must be >= 0', () => FrameChild(minHeight: -1, child: child)),
      ('maxHeight must be >= 0', () => FrameChild(maxHeight: -1, child: child)),
      ('minWidth must be <= maxWidth', () => FrameChild(minWidth: 2, maxWidth: 1, child: child)),
      ('minHeight must be <= maxHeight', () => FrameChild(minHeight: 2, maxHeight: 1, child: child)),
    ]) {
      expect(build, throwsA(isA<AssertionError>().having((AssertionError e) => e.message, 'message', message)));
    }
  });

  test('each resizing argument rejects modes that do not apply to it', () {
    Matcher rejects(String owner, String field, String allowed) => throwsA(
      isA<AssertionError>().having(
        (AssertionError error) => error.message,
        'message',
        '$owner $field must be $allowed',
      ),
    );

    expect(
      () => AutoLayout(direction: .horizontal, horizontalResizing: .fillContainer),
      rejects('AutoLayout', 'horizontalResizing', 'fixed or hugContents'),
    );
    expect(
      () => AutoLayout(direction: .horizontal, verticalResizing: .fillContainer),
      rejects('AutoLayout', 'verticalResizing', 'fixed or hugContents'),
    );
    expect(
      () => GridLayout(horizontalResizing: .fillContainer),
      rejects('GridLayout', 'horizontalResizing', 'fixed or hugContents'),
    );
    expect(
      () => GridLayout(verticalResizing: .fillContainer),
      rejects('GridLayout', 'verticalResizing', 'fixed or hugContents'),
    );
    expect(
      () => FrameChild(horizontalResizing: .hugContents, child: const SizedBox()),
      rejects('FrameChild', 'horizontalResizing', 'fixed or fillContainer'),
    );
    expect(
      () => FrameChild(verticalResizing: .hugContents, child: const SizedBox()),
      rejects('FrameChild', 'verticalResizing', 'fixed or fillContainer'),
    );
  });

  group('toString', () {
    test('an auto layout and a grid print what differs from a new one', () {
      expect(const AutoLayout(direction: .vertical).toString(), 'AutoLayout(direction: .vertical)');
      expect(
        const AutoLayout(
          direction: .horizontal,
          gap: 8,
          alignment: .centerLeft,
          canvasStacking: .firstOnTop,
        ).toString(),
        'AutoLayout(direction: .horizontal, gap: 8, alignment: .centerLeft, canvasStacking: .firstOnTop)',
      );
      expect(const GridLayout().toString(), 'GridLayout()');
      expect(
        const GridLayout(columns: <GridTrack>[.fixed(65), .hugContents()], autoRows: true).toString(),
        'GridLayout(columns: [GridTrack.fixed(65), GridTrack.hugContents()], autoRows: true)',
      );
    });
  });

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  const DesignRectangle box = DesignRectangle(width: 20, height: 10);

  /// Where each child is, from the frame's top left, with the frame drawn [size] big.
  Future<List<Rect>> placed(WidgetTester tester, DesignFrame frame, {Size? size}) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: size == null ? frame : SizedBox.fromSize(size: size, child: frame),
        ),
      ),
    );
    final Offset origin = tester.getTopLeft(find.byType(DesignFrame));
    return <Rect>[
      for (final Element e in find.byType(DesignRectangle).evaluate())
        if (e.widget == box) tester.getRect(find.byWidget(e.widget).at(0)).shift(-origin),
    ];
  }

  testWidgets('a frame is its own size and puts each layer at its place', (WidgetTester tester) async {
    final List<Rect> at = await placed(
      tester,
      const DesignFrame(width: 100, height: 60, children: <Widget>[FrameChild(x: 10, y: 15, child: box)]),
    );
    expect(tester.getSize(find.byType(DesignFrame)), const Size(100, 60));
    expect(at.single, const Rect.fromLTWH(10, 15, 20, 10));
  });

  testWidgets('drawn bigger, each layer keeps its place by its constraints, the growth in whole pixels', (
    WidgetTester tester,
  ) async {
    FrameChild child(HorizontalConstraint across) => FrameChild(
      x: 10,
      y: 0,
      constraints: LayoutConstraints(horizontal: across),
      child: box,
    );
    Future<Rect> at(HorizontalConstraint across) async => (await placed(
      tester,
      DesignFrame(width: 100, height: 60, children: <Widget>[child(across)]),
      size: const Size(151, 60),
    )).single;
    expect(await at(.left), const Rect.fromLTWH(10, 0, 20, 10));
    expect(await at(.right), const Rect.fromLTWH(61, 0, 20, 10));
    expect(await at(.center), const Rect.fromLTWH(36, 0, 20, 10), reason: '25.5 grown rounds half up to 26');
    expect(await at(.leftAndRight), const Rect.fromLTWH(10, 0, 71, 10));
    final Rect scaled = await at(.scale);
    expect(scaled.left, closeTo(15.1, 1e-9));
    expect(scaled.width, closeTo(30.2, 1e-9));
  });

  testWidgets('an end-constrained layer uses the supplied baseline even when the frame hugs', (
    WidgetTester tester,
  ) async {
    final GlobalKey boundary = GlobalKey();
    const ValueKey<String> marker = ValueKey<String>('end-constrained layer');

    Future<Uint8List> draw(double? width, {double markerX = 27}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: boundary,
              child: DesignFrame(
                width: width,
                autoLayout: const AutoLayout(direction: .horizontal),
                children: const <Widget>[
                  DesignRectangle(width: 40, height: 16, fill: <Fill>[.solid(HexColor(0xFFFFFF))]),
                  FrameChild(
                    x: 27,
                    y: 3,
                    ignoreAutoLayout: true,
                    constraints: LayoutConstraints(horizontal: .right),
                    child: DesignRectangle(key: marker, width: 8, height: 10, fill: <Fill>[.solid(HexColor(0xFF0000))]),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(DesignFrame)), const Size(40, 16));
      expect(tester.getTopLeft(find.byKey(marker)), Offset(markerX, 3));
      return (await capturePixels(tester, find.byKey(boundary), premultiplied: true)).rgba;
    }

    final Uint8List explicit = await draw(40);
    expect(await draw(null), explicit);
    expect(await draw(36, markerX: 31), isNot(explicit));
  });

  group('the supplied size of a hugging frame', () {
    const DesignRectangle tile = DesignRectangle(width: 20, height: 10, fill: <Fill>[.solid(HexColor(0x3B5BDB))]);
    const AutoLayout row = AutoLayout(direction: .horizontal);

    Future<(Size, Rect, Uint8List)> capture(WidgetTester tester, DesignFrame frame) async {
      final GlobalKey boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox(
                width: 120,
                height: 80,
                child: Align(alignment: .topLeft, child: frame),
              ),
            ),
          ),
        ),
      );
      final RenderBox rendered = tester.renderObject<RenderBox>(find.byWidget(frame));
      final Pixels pixels = await capturePixels(tester, find.byKey(boundary), premultiplied: true);
      return (rendered.size, rendered.paintBounds, pixels.rgba);
    }

    testWidgets('fixed in-flow layers and a left-top pin draw the same without either dimension', (tester) async {
      const List<Widget> children = <Widget>[tile, FrameChild(ignoreAutoLayout: true, x: 5, y: 2, child: tile)];
      final (Size explicit, _, Uint8List explicitPixels) = await capture(
        tester,
        const DesignFrame(width: 20, height: 10, autoLayout: row, children: children),
      );
      final (Size implicit, _, Uint8List implicitPixels) = await capture(
        tester,
        const DesignFrame(autoLayout: row, children: children),
      );
      expect(explicit, const Size(20, 10));
      expect(implicit, explicit);
      expect(implicitPixels, explicitPixels);
    });

    testWidgets('empty auto layout keeps its supplied size, including the cross side of an empty wrap', (tester) async {
      Future<Size> sizeOf(AutoLayout autoLayout, {double? width, double? height}) async {
        await placed(tester, DesignFrame(width: width, height: height, autoLayout: autoLayout));
        return tester.getSize(find.byType(DesignFrame));
      }

      expect(await sizeOf(row, width: 70, height: 40), const Size(70, 40));
      expect(await sizeOf(row), Size.zero);
      final AutoLayout wrap = row.copyWith(wrap: true, topPadding: 4, bottomPadding: 5);
      expect(await sizeOf(wrap, width: 70, height: 40), const Size(70, 40));
      expect(await sizeOf(wrap), const Size(0, 10));
      final AutoLayout spread = wrap.copyWith(autoGapBetweenRows: true);
      expect(await sizeOf(spread, width: 70, height: 40), const Size(70, 9));
      expect(await sizeOf(spread, width: 70), const Size(70, 9));
    });

    testWidgets('non-text Fill along and all Fill across preserve their respective supplied sides', (tester) async {
      const List<Widget> children = <Widget>[
        FrameChild(horizontalResizing: .fillContainer, verticalResizing: .fillContainer, child: tile),
      ];
      await placed(tester, const DesignFrame(width: 70, height: 40, autoLayout: row, children: children));
      expect(tester.getSize(find.byType(DesignFrame)), const Size(70, 40));
      expect(tester.getSize(find.byWidget(tile)), const Size(70, 40));
      await placed(tester, const DesignFrame(width: 70, autoLayout: row, children: children));
      expect(tester.getSize(find.byType(DesignFrame)), const Size(70, 0));
      await placed(tester, const DesignFrame(height: 40, autoLayout: row, children: children));
      expect(tester.getSize(find.byType(DesignFrame)), const Size(0, 40));
    });

    testWidgets('a hugging grid reads the supplied room only for unoccupied non-fixed tracks', (tester) async {
      const GridLayout grid = GridLayout(
        columns: <GridTrack>[.hugContents(), .fillContainer()],
        rows: <GridTrack>[.fixed(18), .fixed(12)],
        horizontalResizing: .hugContents,
        verticalResizing: .hugContents,
      );
      final (Size explicit, _, Uint8List explicitPixels) = await capture(
        tester,
        const DesignFrame(width: 84, height: 30, gridLayout: grid, children: <Widget>[tile]),
      );
      final (Size withoutHeight, _, Uint8List withoutHeightPixels) = await capture(
        tester,
        const DesignFrame(width: 84, gridLayout: grid, children: <Widget>[tile]),
      );
      final (Size withoutWidth, _, _) = await capture(
        tester,
        const DesignFrame(gridLayout: grid, children: <Widget>[tile]),
      );
      expect(explicit, const Size(84, 30));
      expect(withoutHeight, explicit);
      expect(withoutHeightPixels, explicitPixels);
      expect(withoutWidth, const Size(20, 30));
      await placed(tester, const DesignFrame(width: 84, gridLayout: grid, children: <Widget>[tile, tile]));
      expect(tester.getSize(find.byType(DesignFrame)), const Size(40, 30));
    });

    testWidgets('an unfilled frame cuts its drop shadow at the size it is laid out at, whatever it is given', (
      tester,
    ) async {
      const List<ShapeEffect> effects = <ShapeEffect>[.dropShadow(x: 12, y: 0, blur: 0)];
      final (_, _, Uint8List explicit) = await capture(
        tester,
        const DesignFrame(width: 60, autoLayout: row, effects: effects, children: <Widget>[tile]),
      );
      final (_, _, Uint8List implicit) = await capture(
        tester,
        const DesignFrame(autoLayout: row, effects: effects, children: <Widget>[tile]),
      );
      // The shadow shows past the 20 the frame hugs to, within the 60 it was given.
      final int shadowAlpha = (4 * 120 + 24) * 4 + 3;
      expect(explicit[shadowAlpha], greaterThan(0));
      expect(explicit, implicit);
    });

    testWidgets('a frame drawn as a blend layer has the bounds of the size it is laid out at', (tester) async {
      const ShapeAppearance appearance = ShapeAppearance(blendMode: .multiply);
      final (Size explicit, Rect explicitBounds, Uint8List explicitPixels) = await capture(
        tester,
        const DesignFrame(width: 70, height: 40, autoLayout: row, appearance: appearance, children: <Widget>[tile]),
      );
      final (Size implicit, Rect implicitBounds, Uint8List implicitPixels) = await capture(
        tester,
        const DesignFrame(autoLayout: row, appearance: appearance, children: <Widget>[tile]),
      );
      expect(implicit, explicit);
      expect(explicitBounds.size, const Size(20, 10));
      expect(implicitBounds.size, const Size(20, 10));
      expect(explicitPixels, implicitPixels);
    });
  });

  testWidgets('its fills go under its layers and its strokes over them', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 40,
            height: 40,
            fill: <Fill>[Fill.solid(HexColor(0xFF0000))],
            stroke: Stroke.color(HexColor(0x0000FF), weight: 2, position: .inside),
            children: <Widget>[FrameChild(x: 5, y: 5, child: box)],
          ),
        ),
      ),
    );
    final List<DesignRectangle> drawn = tester.widgetList<DesignRectangle>(find.byType(DesignRectangle)).toList();
    expect(
      drawn.map((DesignRectangle r) => (r.fill.isNotEmpty, r.stroke != null, r == box)).toList(),
      <(bool, bool, bool)>[(true, false, false), (false, false, true), (false, true, false)],
    );
  });

  testWidgets('a row lines its layers up with gaps and padding, those that fill sharing the room left', (
    WidgetTester tester,
  ) async {
    const DesignRectangle a = DesignRectangle(width: 20, height: 10);
    const DesignRectangle b = DesignRectangle(width: 30, height: 30);
    const DesignRectangle grow = DesignRectangle(width: 5, height: 5);
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 200,
            height: 60,
            autoLayout: AutoLayout(
              direction: .horizontal,
              gap: 10,
              leftPadding: 8,
              topPadding: 4,
              rightPadding: 12,
              alignment: .centerLeft,
              horizontalResizing: .fixed,
            ),
            children: <Widget>[
              FrameChild(child: a),
              FrameChild(horizontalResizing: .fillContainer, verticalResizing: .fillContainer, child: grow),
              FrameChild(child: b),
            ],
          ),
        ),
      ),
    );
    final Offset origin = tester.getTopLeft(find.byType(DesignFrame));
    Rect at(Widget w) => tester.getRect(find.byWidget(w)).shift(-origin);
    expect(tester.getSize(find.byType(DesignFrame)), const Size(200, 34), reason: 'hugging its height: 4 + 30');
    expect(at(a), const Rect.fromLTWH(8, 14, 20, 10));
    expect(at(grow), const Rect.fromLTWH(38, 4, 110, 30), reason: '200 - 8 - 12 - 20 - 30 - 2 × 10 left, 30 across');
    expect(at(b), const Rect.fromLTWH(158, 4, 30, 30));
  });

  testWidgets('the alignment is a place on screen in a column too, and Auto spacing spreads the '
      'room left', (WidgetTester tester) async {
    const DesignRectangle a = DesignRectangle(width: 20, height: 20);
    const DesignRectangle b = DesignRectangle(width: 20, height: 20);
    Future<(double, double, double, double)> at(AutoLayout layout) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: DesignFrame(
              width: 200,
              height: 100,
              autoLayout: layout,
              children: const <Widget>[
                FrameChild(child: a),
                FrameChild(child: b),
              ],
            ),
          ),
        ),
      );
      final Offset origin = tester.getTopLeft(find.byType(DesignFrame));
      final Offset first = tester.getTopLeft(find.byWidget(a)) - origin,
          second = tester.getTopLeft(find.byWidget(b)) - origin;
      return (first.dx, first.dy, second.dx, second.dy);
    }

    const AutoLayout column = AutoLayout(direction: .vertical, horizontalResizing: .fixed, verticalResizing: .fixed);
    expect(await at(column.copyWith(alignment: .topRight)), (180.0, 0.0, 180.0, 20.0));
    expect(await at(column.copyWith(alignment: .bottomCenter)), (90.0, 60.0, 90.0, 80.0));
    const AutoLayout row = AutoLayout(
      direction: .horizontal,
      leftPadding: 8,
      rightPadding: 8,
      horizontalResizing: .fixed,
    );
    expect(await at(row.copyWith(autoSpacing: .evenly)), (56.0, 0.0, 124.0, 0.0));
    expect(await at(row.copyWith(autoSpacing: .around)), (44.0, 0.0, 136.0, 0.0));
    expect(await at(row.copyWith(autoSpacing: .between, alignment: .bottomRight)), (8.0, 0.0, 172.0, 0.0));
  });

  testWidgets('a grid places a layer in its cell, lined up as its placement says', (WidgetTester tester) async {
    const DesignRectangle a = DesignRectangle(width: 20, height: 20);
    const DesignRectangle b = DesignRectangle(width: 20, height: 20);
    const DesignRectangle c = DesignRectangle(width: 20, height: 20);
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 200,
            height: 100,
            gridLayout: GridLayout(),
            children: <Widget>[
              FrameChild(
                gridPlacement: GridPlacement(row: 0, column: 0, horizontalAlign: .center, verticalAlign: .bottom),
                child: a,
              ),
              FrameChild(
                gridPlacement: GridPlacement(row: 0, column: 1, horizontalAlign: .right, verticalAlign: .center),
                child: b,
              ),
              FrameChild(horizontalResizing: .fillContainer, child: c),
            ],
          ),
        ),
      ),
    );
    final Offset origin = tester.getTopLeft(find.byType(DesignFrame));
    expect(tester.getTopLeft(find.byWidget(a)) - origin, const Offset(40, 30));
    expect(tester.getTopLeft(find.byWidget(b)) - origin, const Offset(180, 15));
    expect(tester.getRect(find.byWidget(c)).shift(-origin), const Rect.fromLTWH(0, 50, 100, 20), reason: 'next free');
  });

  testWidgets('a frame drawn first on top draws its first layer last', (WidgetTester tester) async {
    final Pixels pixels = await captureWidget(
      tester,
      const DesignFrame(
        width: 40,
        height: 40,
        autoLayout: AutoLayout(direction: .horizontal, gap: -5, canvasStacking: .firstOnTop),
        children: <Widget>[
          FrameChild(child: DesignRectangle(width: 10, height: 10, fill: <Fill>[Fill.solid(HexColor(0xFF0000))])),
          FrameChild(child: DesignRectangle(width: 10, height: 10, fill: <Fill>[Fill.solid(HexColor(0x0000FF))])),
        ],
      ),
      premultiplied: true,
    );
    // Where they overlap: 5 to 10 across.
    final Uint8List overlap = pixels.pixelAt(7, 5);
    final int red = overlap[0], blue = overlap[2];
    expect((red, blue), (255, 0), reason: 'the first, red, drawn over the second where they overlap');
  });

  testWidgets('a text filling a row wraps at the room it gets, and what stretches across takes its new '
      'height', (WidgetTester tester) async {
    const DesignText text = DesignText(
      'Two words',
      typography: DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 20),
    );
    const DesignRectangle beside = DesignRectangle(width: 10, height: 5);
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 70,
            height: 10,
            autoLayout: AutoLayout(direction: .horizontal, horizontalResizing: .fixed),
            children: <Widget>[
              FrameChild(horizontalResizing: .fillContainer, child: text),
              FrameChild(verticalResizing: .fillContainer, child: beside),
            ],
          ),
        ),
      ),
    );
    final Size wrapped = tester.getSize(find.byType(DesignText));
    expect(wrapped.width, 60, reason: '70 less the 10 beside it');
    expect(wrapped.height, greaterThan(30), reason: 'two lines at 60 wide');
    expect(tester.getSize(find.byWidget(beside)).height, wrapped.height, reason: 'stretched to the text\'s lines');
    expect(tester.getSize(find.byType(DesignFrame)).height, wrapped.height, reason: 'hugging them');
  });

  testWidgets('a fixed size text a frame stretches keeps its vertical alignment in its new box', (
    WidgetTester tester,
  ) async {
    Future<double> baseline(Widget child) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(alignment: .topLeft, child: child),
        ),
      );
      final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
      return render.localToGlobal(Offset(0, render.drawn.linesIn(render.size).last.baseline)).dy;
    }

    DesignText text(VerticalTextAlign vertical, double width, double height) => DesignText(
      'Hello',
      typography: const DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 24),
      alignment: TextAlignment(vertical: vertical),
      resizing: .fixedSize(width: width, height: height),
    );
    for (final VerticalTextAlign vertical in VerticalTextAlign.values) {
      // Filling a row 300 wide, from 200 x 100.
      expect(
        await baseline(
          DesignFrame(
            width: 300,
            height: 120,
            autoLayout: const AutoLayout(direction: .horizontal, horizontalResizing: .fixed),
            children: <Widget>[FrameChild(horizontalResizing: .fillContainer, child: text(vertical, 200, 100))],
          ),
        ),
        await baseline(text(vertical, 300, 100)),
        reason: '$vertical, stretched across',
      );
      // Filling a column 120 tall, from 300 x 100.
      expect(
        await baseline(
          DesignFrame(
            width: 300,
            height: 120,
            autoLayout: const AutoLayout(direction: .vertical, verticalResizing: .fixed),
            children: <Widget>[FrameChild(verticalResizing: .fillContainer, child: text(vertical, 300, 100))],
          ),
        ),
        await baseline(text(vertical, 300, 120)),
        reason: '$vertical, stretched down',
      );
    }
  });

  group('frame child boundaries', () {
    Widget frame({required bool turned, required bool mixed}) => Align(
      alignment: .topLeft,
      child: DesignFrame(
        width: 80,
        height: 80,
        children: <Widget>[
          if (mixed)
            const FrameChild(
              child: DesignRectangle(
                width: 25,
                height: 15,
                appearance: ShapeAppearance(blendMode: .plusDarker),
                fill: <Fill>[.solid(HexColor(0xFF0000))],
              ),
            ),
          if (turned)
            const FrameChild(
              x: 20,
              y: 40,
              rotation: 90,
              child: RepaintBoundary(
                child: ColoredBox(color: Color(0xFF0000FF), child: SizedBox(width: 20, height: 10)),
              ),
            ),
        ],
      ),
    );

    TransformLayer turnLayer(WidgetTester tester) => tester.layers.whereType<TransformLayer>().singleWhere(
      (TransformLayer layer) => (layer.transform?.entry(0, 1).abs() ?? 0) > 0.9,
    );

    testWidgets('a turned child reuses its transform layer when a mixing frame repaints', (tester) async {
      await tester.runAsync(DesignShaders.load);
      await tester.pumpWidget(frame(turned: true, mixed: true));
      final TransformLayer layer = turnLayer(tester);
      tester.allRenderObjects.whereType<RenderDesignFrame>().single.markNeedsPaint();
      await tester.pump();
      expect(turnLayer(tester), same(layer));
    });

    testWidgets('removing a turned child releases its transform layer', (tester) async {
      await tester.pumpWidget(frame(turned: true, mixed: false));
      final TransformLayer layer = turnLayer(tester);
      await tester.pumpWidget(frame(turned: false, mixed: false));
      expect(layer.debugDisposed, isTrue);
    });

    testWidgets('a SizedBox around a hugging frame stretches like a plain box', (tester) async {
      const Key wrapped = Key('wrapped');
      await tester.pumpWidget(
        const Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 180,
            height: 80,
            autoLayout: AutoLayout(direction: .vertical, horizontalResizing: .fixed),
            children: <Widget>[
              FrameChild(
                horizontalResizing: .fillContainer,
                child: SizedBox(
                  key: wrapped,
                  width: 80,
                  child: DesignFrame(
                    width: 80,
                    height: 10,
                    autoLayout: AutoLayout(direction: .horizontal),
                    children: <Widget>[FrameChild(child: SizedBox(width: 20, height: 10))],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byKey(wrapped)).width, 180);
    });
  });

  group('frame hit testing', () {
    const Stroke stroke = Stroke.color(HexColor(0x000000), weight: 4, position: .inside);

    testWidgets('a stroked frame delivers taps to its layers', (WidgetTester tester) async {
      int taps = 0;
      await tester.pumpWidget(
        Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 100,
            height: 100,
            stroke: stroke,
            children: <Widget>[
              FrameChild(
                x: 10,
                y: 10,
                child: GestureDetector(
                  behavior: .opaque,
                  onTap: () => taps++,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      expect(taps, 1);
    });

    testWidgets('a visible stroke or fill hits the frame itself', (WidgetTester tester) async {
      Future<List<HitTestTarget>> hit(DesignFrame frame, Offset position) async {
        await tester.pumpWidget(Align(alignment: .topLeft, child: frame));
        return tester.hitTestOnBinding(position).path.map((HitTestEntry entry) => entry.target).toList();
      }

      final List<HitTestTarget> strokeHits = await hit(
        const DesignFrame(width: 100, height: 100, stroke: stroke),
        const Offset(2, 30),
      );
      expect(strokeHits.first, isA<RenderDesignFrame>());
      final List<HitTestTarget> fillHits = await hit(
        const DesignFrame(width: 100, height: 100, fill: <Fill>[Fill.solid(HexColor(0xFFFFFF))]),
        const Offset(30, 30),
      );
      expect(fillHits.first, isA<RenderDesignFrame>());
    });

    testWidgets('an empty frame and the empty center of a stroked frame let taps through', (WidgetTester tester) async {
      int taps = 0;
      Future<void> tap(DesignFrame frame) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: .ltr,
            child: Stack(
              children: <Widget>[
                GestureDetector(behavior: .opaque, onTap: () => taps++, child: const SizedBox.expand()),
                frame,
              ],
            ),
          ),
        );
        await tester.tapAt(const Offset(30, 30));
      }

      await tap(const DesignFrame(width: 100, height: 100));
      expect(taps, 1);
      await tap(const DesignFrame(width: 100, height: 100, stroke: stroke));
      expect(taps, 2);
    });
  });

  testWidgets('a layer turned by its rotation turns about its top-left corner, counterclockwise, and is hit there', (
    WidgetTester tester,
  ) async {
    int hits = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            width: 100,
            height: 100,
            children: <Widget>[
              FrameChild(
                x: 50,
                y: 50,
                rotation: 90,
                child: GestureDetector(behavior: .opaque, onTap: () => hits++, child: box),
              ),
            ],
          ),
        ),
      ),
    );
    final RenderBox turned = tester.renderObject<RenderBox>(find.byWidget(box));
    expect(turned.localToGlobal(Offset.zero), const Offset(50, 50));
    expect(turned.localToGlobal(const Offset(20, 0)), const Offset(50, 30), reason: 'its width now points up');
    expect(turned.localToGlobal(const Offset(0, 10)), const Offset(60, 50), reason: 'its height now points right');
    await tester.tapAt(const Offset(55, 40));
    expect(hits, 1, reason: 'inside it, turned');
    await tester.tapAt(const Offset(60, 55));
    expect(hits, 1, reason: 'where it was before it turned');
  });

  testWidgets('a group places its layers from its corner and scales them when drawn at another size', (
    WidgetTester tester,
  ) async {
    const DesignRectangle a = DesignRectangle(width: 20, height: 10);
    Future<Rect> at(Size? size) async {
      const DesignGroup group = DesignGroup(
        width: 40,
        height: 40,
        children: <Widget>[FrameChild(x: 20, y: 30, child: a)],
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: size == null ? group : SizedBox.fromSize(size: size, child: group),
          ),
        ),
      );
      return tester.getRect(find.byWidget(a)).shift(-tester.getTopLeft(find.byType(DesignGroup)));
    }

    expect(await at(null), const Rect.fromLTWH(20, 30, 20, 10));
    expect(await at(const Size(80, 40)), const Rect.fromLTWH(40, 30, 40, 10), reason: 'twice as wide: all of it');
  });

  testWidgets('a group fades its layers as one: where they overlap, the one on top hides the other', (
    WidgetTester tester,
  ) async {
    final Pixels pixels = await captureWidget(
      tester,
      const DesignGroup(
        width: 30,
        height: 10,
        appearance: GroupAppearance(opacity: 50),
        children: <Widget>[
          FrameChild(child: DesignRectangle(width: 20, height: 10, fill: <Fill>[Fill.solid(HexColor(0xFF0000))])),
          FrameChild(
            x: 10,
            child: DesignRectangle(width: 20, height: 10, fill: <Fill>[Fill.solid(HexColor(0x0000FF))]),
          ),
        ],
      ),
      premultiplied: true,
    );
    final Uint8List pixel = pixels.pixelAt(15, 5);
    final (int, int, int) overlap = (pixel[0], pixel[2], pixel[3]);
    expect(overlap.$1, 0, reason: 'no red shows through the blue');
    expect((overlap.$2, overlap.$3), (128, 128), reason: 'blue faded by half once, premultiplied');
  });

  testWidgets('an auto layout places a turned layer by the box it covers turned', (WidgetTester tester) async {
    const DesignRectangle turned = DesignRectangle(width: 40, height: 20);
    const DesignRectangle beside = DesignRectangle(width: 20, height: 20);
    Future<(Size, Offset, Size, Offset)> laid(
      FrameChild first, {
      AutoLayout? layout,
      Size size = const Size(10, 10),
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: DesignFrame(
              width: size.width,
              height: size.height,
              autoLayout: layout ?? const AutoLayout(direction: .horizontal, gap: 10),
              children: <Widget>[
                first,
                const FrameChild(child: beside),
              ],
            ),
          ),
        ),
      );
      final Offset origin = tester.getTopLeft(find.byType(DesignFrame));
      final RenderBox box = tester.renderObject<RenderBox>(find.byWidget(turned));
      return (
        tester.getSize(find.byType(DesignFrame)),
        box.localToGlobal(Offset.zero) - origin,
        box.size,
        tester.getTopLeft(find.byWidget(beside)) - origin,
      );
    }

    void near((Size, Offset, Size, Offset) got, (Size, Offset, Size, Offset) want) {
      for (final (double a, double b) in <(double, double)>[
        (got.$1.width, want.$1.width),
        (got.$1.height, want.$1.height),
        (got.$2.dx, want.$2.dx),
        (got.$2.dy, want.$2.dy),
        (got.$3.width, want.$3.width),
        (got.$3.height, want.$3.height),
        (got.$4.dx, want.$4.dx),
        (got.$4.dy, want.$4.dy),
      ]) {
        expect(a, closeTo(b, 1e-3), reason: '$got, not $want');
      }
    }

    near(await laid(const FrameChild(rotation: 30, child: turned)), (
      const Size(74.641, 37.321),
      const Offset(0, 20),
      const Size(40, 20),
      const Offset(54.641, 0),
    ));
    // Filling along, its own width takes the room and its turned box sits in the middle of it.
    near(
      await laid(
        const FrameChild(rotation: 30, horizontalResizing: .fillContainer, child: turned),
        layout: const AutoLayout(direction: .horizontal, gap: 10, horizontalResizing: .fixed),
        size: const Size(200, 10),
      ),
      (const Size(200, 102.321), const Offset(6.388, 85), const Size(170, 20), const Offset(180, 0)),
    );
    // Turned past 45°, its own height takes it.
    near(
      await laid(
        const FrameChild(rotation: 90, horizontalResizing: .fillContainer, child: turned),
        layout: const AutoLayout(direction: .horizontal, gap: 10, horizontalResizing: .fixed),
        size: const Size(200, 10),
      ),
      (const Size(200, 40), const Offset(0, 40), const Size(40, 170), const Offset(180, 0)),
    );
  });
}
