import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show DesignFrameRendering;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const List<Fill> _gray = <Fill>[.solid(HexColor(0xD9D9D9))];
const List<Fill> _red = <Fill>[.solid(HexColor(0xE03020))];
const List<Fill> _blue = <Fill>[.solid(HexColor(0x2050C0))];
const Size _box = Size(240, 160);

Widget _rect(double width, double height, [List<Fill> fill = _red]) =>
    DesignRectangle(width: width, height: height, fill: fill);

/// A frame hugging its width, given [width] there, or none.
typedef _Framed = DesignFrame Function(double? width);

DesignFrame _row(double? width, List<Widget> children, {AutoLayout? layout, List<Fill> fill = _gray}) => DesignFrame(
  width: width,
  height: 60,
  fill: fill,
  autoLayout: layout ?? const AutoLayout(direction: .horizontal, verticalResizing: .fixed, gap: 4),
  children: children,
);

DesignFrame _column(double? width, List<Widget> children) => DesignFrame(
  width: width,
  height: 120,
  fill: _gray,
  autoLayout: const AutoLayout(
    direction: .vertical,
    horizontalResizing: .hugContents,
    verticalResizing: .fixed,
    gap: 4,
  ),
  children: children,
);

DesignFrame _grid(double? width, List<Widget> children) => DesignFrame(
  width: width,
  height: 80,
  fill: _gray,
  gridLayout: const GridLayout(
    columns: <GridTrack>[.hugContents(), .hugContents()],
    rows: <GridTrack>[.fixed(30)],
    horizontalResizing: .hugContents,
  ),
  children: children,
);

/// Frames whose width, on a side they hug, is read when given.
final Map<String, _Framed> _read = <String, _Framed>{
  'a layer outside the flow kept from the right': (double? width) => _row(width, <Widget>[
    _rect(40, 20),
    FrameChild(
      x: 100,
      y: 30,
      ignoreAutoLayout: true,
      constraints: const LayoutConstraints(horizontal: .right),
      child: _rect(20, 20, _blue),
    ),
  ]),
  'no layer in the flow': (double? width) => _row(width, const <Widget>[]),
  'a rectangle that fills along': (double? width) =>
      _row(width, <Widget>[_rect(40, 20), FrameChild(horizontalResizing: .fillContainer, child: _rect(20, 20, _blue))]),
  'a turned text that fills along': (double? width) => _row(width, const <Widget>[
    FrameChild(
      horizontalResizing: .fillContainer,
      rotation: 90,
      child: DesignText('Turned', typography: _type, fill: _red),
    ),
  ]),
  'every layer stretched across with no width of its own': (double? width) => _column(width, <Widget>[
    FrameChild(horizontalResizing: .fillContainer, child: _rect(40, 20)),
    const FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignFrame(width: 30, height: 20, fill: _blue),
    ),
    FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignFrame(
        width: 30,
        height: 20,
        fill: _blue,
        autoLayout: const AutoLayout(direction: .horizontal, horizontalResizing: .fixed, verticalResizing: .fixed),
        children: <Widget>[FrameChild(horizontalResizing: .fillContainer, child: _rect(10, 10))],
      ),
    ),
  ]),
  'a grid with a column that holds no layer': (double? width) =>
      _grid(width, <Widget>[FrameChild(gridPlacement: const GridPlacement(row: 0, column: 0), child: _rect(40, 20))]),
};

/// Frames whose width, on a side they hug, changes nothing.
final Map<String, _Framed> _unread = <String, _Framed>{
  'layers of a fixed size': (double? width) => _row(width, <Widget>[_rect(40, 20), _rect(30, 30, _blue)]),
  'a layer outside the flow kept from the left': (double? width) => _row(width, <Widget>[
    _rect(40, 20),
    FrameChild(x: 100, y: 30, ignoreAutoLayout: true, child: _rect(20, 20, _blue)),
  ]),
  'a text that fills along': (double? width) => _row(width, const <Widget>[
    FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignText('Filling', typography: _type, fill: _red),
    ),
  ]),
  'one layer stretched across and one of a fixed size': (double? width) => _column(width, <Widget>[
    FrameChild(horizontalResizing: .fillContainer, child: _rect(40, 20)),
    _rect(60, 20, _blue),
  ]),
  'a text stretched across a column': (double? width) => _column(width, const <Widget>[
    FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignText('Stretched', typography: _type, fill: _red),
    ),
  ]),
  'a row stretched across a column, hugging its own layers': (double? width) => _column(width, <Widget>[
    FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignFrame(
        fill: _blue,
        autoLayout: const AutoLayout(direction: .horizontal),
        children: <Widget>[_rect(50, 20)],
      ),
    ),
  ]),
  'a column stretched across a column, its own layers of a fixed size': (double? width) => _column(width, <Widget>[
    FrameChild(
      horizontalResizing: .fillContainer,
      child: DesignFrame(
        width: 30,
        height: 40,
        fill: _blue,
        autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed, verticalResizing: .fixed),
        children: <Widget>[_rect(50, 20)],
      ),
    ),
  ]),
  'a wrap whose lines an Auto gap spreads, across it': (double? width) => DesignFrame(
    width: width,
    height: 120,
    fill: _gray,
    autoLayout: const AutoLayout(
      direction: .vertical,
      horizontalResizing: .hugContents,
      verticalResizing: .fixed,
      wrap: true,
      autoGapBetweenRows: true,
    ),
    children: <Widget>[FrameChild(horizontalResizing: .fillContainer, child: _rect(40, 20))],
  ),
  'a grid whose columns each hold a layer': (double? width) => _grid(width, <Widget>[
    FrameChild(gridPlacement: const GridPlacement(row: 0, column: 0), child: _rect(40, 20)),
    FrameChild(gridPlacement: const GridPlacement(row: 0, column: 1), child: _rect(30, 20, _blue)),
  ]),
  // The shadow of the layer outside the flow lies past the frame's box, not within the width given.
  'no fill, and a drop shadow cast from its layers': (double? width) => DesignFrame(
    width: width,
    height: 60,
    clipContent: false,
    effects: const <ShapeEffect>[.dropShadow(y: 6, blur: 0, color: HexColor(0x000000))],
    autoLayout: const AutoLayout(direction: .horizontal, verticalResizing: .fixed, gap: 4),
    children: <Widget>[
      _rect(40, 20),
      FrameChild(x: 100, y: 10, ignoreAutoLayout: true, child: _rect(20, 20, _blue)),
    ],
  ),
  'faded as one layer': (double? width) => DesignFrame(
    width: width,
    height: 60,
    fill: _gray,
    appearance: const ShapeAppearance(opacity: 50),
    autoLayout: const AutoLayout(direction: .horizontal, verticalResizing: .fixed, gap: 4),
    children: <Widget>[_rect(40, 20), _rect(30, 30, _blue)],
  ),
};

const DesignTypography _type = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 14);

void main() {
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
  });

  Future<Pixels> drawn(WidgetTester tester, Widget frame) => captureWidget(
    tester,
    Align(alignment: .topLeft, child: frame),
    size: _box,
  );

  for (final MapEntry<String, _Framed>(key: String name, value: _Framed framed) in _read.entries) {
    testWidgets('a width on a hugging side is read with $name', (WidgetTester tester) async {
      expect(framed(150).readsSize(.horizontal), isTrue);
      expect(framed(null).readsSize(.horizontal), isFalse);
      final Pixels given = await drawn(tester, framed(150));
      final Pixels other = await drawn(tester, framed(190));
      expect(given.rgba, isNot(orderedEquals(other.rgba)));
    });
  }

  for (final MapEntry<String, _Framed>(key: String name, value: _Framed framed) in _unread.entries) {
    testWidgets('a width on a hugging side changes nothing with $name', (WidgetTester tester) async {
      expect(framed(150).readsSize(.horizontal), isFalse);
      final Pixels given = await drawn(tester, framed(150));
      final Pixels without = await drawn(tester, framed(null));
      expect(given.rgba, orderedEquals(without.rgba));
    });
  }

  testWidgets('a width of 0 on a hugging side is the frame without one', (WidgetTester tester) async {
    for (final _Framed framed in _read.values.skip(1)) {
      expect(framed(0).readsSize(.horizontal), isFalse);
      final Pixels given = await drawn(tester, framed(0));
      final Pixels without = await drawn(tester, framed(null));
      expect(given.rgba, orderedEquals(without.rgba));
    }
  });

  test('a size on a fixed side is always read, and the height by the same rule as the width', () {
    final DesignFrame fixed = DesignFrame(width: 100, height: 50, children: <Widget>[_rect(10, 10)]);
    expect((fixed.readsSize(.horizontal), fixed.readsSize(.vertical)), (true, true));
    DesignFrame column(List<Widget> children) => DesignFrame(
      width: 100,
      height: 50,
      autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed),
      children: children,
    );
    expect(column(<Widget>[_rect(10, 10)]).readsSize(.vertical), isFalse);
    expect(column(const <Widget>[]).readsSize(.vertical), isTrue);
    expect(
      column(<Widget>[FrameChild(verticalResizing: .fillContainer, child: _rect(10, 10))]).readsSize(.vertical),
      isTrue,
    );
    expect(column(<Widget>[_rect(10, 10)]).readsSize(.horizontal), isTrue);
  });
}
