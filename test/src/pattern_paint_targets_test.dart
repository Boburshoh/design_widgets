import 'dart:io';
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const Color _red = Color(0xFFFF0000);
const Color _blue = Color(0xFF0000FF);
const List<int> _redPixel = <int>[255, 0, 0, 255];
const List<int> _bluePixel = <int>[0, 0, 255, 255];
const List<int> _greenPixel = <int>[0, 255, 0, 255];
const List<int> _black = <int>[0, 0, 0, 255];
const List<int> _clear = <int>[0, 0, 0, 0];
const Fill _blackFill = Fill.solid(HexColor(0x000000));
const Fill _greenFill = Fill.solid(HexColor(0x00FF00));
const DesignTypography _type = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 40);
const TextResizing _textBox = TextResizing.fixedSize(width: 64, height: 54);

const Widget _tile = SizedBox(
  width: 10,
  height: 10,
  child: Row(
    children: <Widget>[
      SizedBox(width: 5, height: 10, child: ColoredBox(color: _red)),
      SizedBox(width: 5, height: 10, child: ColoredBox(color: _blue)),
    ],
  ),
);

Fill _pattern({Offset spacing = const Offset(50, 0), Alignment alignment = Alignment.center}) =>
    Fill.pattern(source: _tile, alignment: alignment, spacing: spacing);

Widget _stroke(StrokePosition position, Fill fill, {BasicStrokeSettings settings = const BasicStrokeSettings()}) =>
    Padding(
      padding: const EdgeInsets.all(4),
      child: DesignRectangle(
        width: 40,
        height: 30,
        stroke: Stroke(fill: <Fill>[fill], position: position, weight: 4, settings: settings),
      ),
    );

List<int> _atInPattern(int x, int origin) => switch ((x - origin) % 15) {
  < 5 => _redPixel,
  < 10 => _bluePixel,
  _ => _clear,
};

int _expectMaskedPattern(
  Pixels actual,
  Pixels reference, {
  required int origin,
  bool otherRun = false,
  bool inkEdge = false,
}) {
  int painted = 0;
  int preserved = 0;
  for (int y = 0; y < reference.height; y++) {
    for (int x = 0; x < reference.width; x++) {
      final List<int> source = reference.pixelAt(x, y);
      if (listEquals(source, _black)) {
        // The first opaque column locates a fractional outline to within a pixel. Sample away from tile edges.
        if (inkEdge && <int>[0, 4, 5, 9, 10, 14].contains((x - origin) % 15)) continue;
        expect(actual.pixelAt(x, y), _atInPattern(x, origin), reason: 'pattern at ($x, $y)');
        painted++;
      } else if (otherRun && listEquals(source, _greenPixel)) {
        expect(actual.pixelAt(x, y), _greenPixel, reason: 'ordinary run at ($x, $y)');
        preserved++;
      }
    }
  }
  if (otherRun) expect(preserved, greaterThan(10));
  return painted;
}

int _firstOpaqueColumn(Pixels image) {
  for (int x = 0; x < image.width; x++) {
    for (int y = 0; y < image.height; y++) {
      if (listEquals(image.pixelAt(x, y), _black)) return x;
    }
  }
  throw StateError('The text mask is empty');
}

void main() {
  late final String face;
  setUpAll(() async {
    await addTestFont('Roboto-Regular.ttf');
    await DesignShaders.load();
    if (Platform.isMacOS) {
      final ByteData emoji = ByteData.sublistView(
        await File('/System/Library/Fonts/Apple Color Emoji.ttc').readAsBytes(),
      );
      await (FontLoader(DesignFonts.emojiFamily)..addFont(Future<ByteData>.value(emoji))).load();
      face = '🙂';
    } else {
      final FontName emoji = await addTestFont('Arimo-VF.ttf');
      DesignFonts.emojiFamily = emoji.family;
      face = '☺️';
    }
  });

  for (final (StrokePosition position, int layerY, int origin) in <(StrokePosition, int, int)>[
    (.inside, 1, 0),
    (.center, -1, 2),
    (.outside, -2, 0),
  ]) {
    testWidgets('a $position stroke starts at the uncut band and keeps the center', (WidgetTester tester) async {
      final Pixels image = await captureWidget(tester, _stroke(position, _pattern()));
      expect(image.pixelAt(20, layerY + 4), _redPixel);
      expect(image.pixelAt(26, layerY + 4), _bluePixel);
      expect(image.pixelAt(31, layerY + 4), _clear);
      final Pixels mask = await captureWidget(tester, _stroke(position, _blackFill));
      final Pixels start = await captureWidget(tester, _stroke(position, _pattern(alignment: Alignment.topLeft)));
      expect(_expectMaskedPattern(start, mask, origin: origin), greaterThan(30));
    });
  }

  testWidgets('individual side weights expand the stroke placement on each axis', (WidgetTester tester) async {
    Widget stroked(Fill fill) => Padding(
      padding: const EdgeInsets.all(10),
      child: DesignRectangle(
        width: 40,
        height: 30,
        stroke: Stroke(
          fill: <Fill>[fill],
          position: .outside,
          sides: const StrokeSides(top: 2, right: 4, bottom: 6, left: 8),
        ),
      ),
    );
    final Pixels mask = await captureWidget(tester, stroked(_blackFill));
    final Pixels actual = await captureWidget(tester, stroked(_pattern(alignment: Alignment.topLeft)));
    expect(_expectMaskedPattern(actual, mask, origin: 2), greaterThan(30));
  });

  testWidgets('a dashed stroke cuts the same tile grid', (WidgetTester tester) async {
    const BasicStrokeSettings dashed = BasicStrokeSettings(style: .dashed(dash: 5, gap: 3));
    final Pixels mask = await captureWidget(tester, _stroke(.center, _blackFill, settings: dashed));
    final Pixels image = await captureWidget(tester, _stroke(.center, _pattern(), settings: dashed));
    expect(_expectMaskedPattern(image, mask, origin: 19), greaterThan(30));
    expect(image.pixelAt(24, 13), _clear);
  });

  testWidgets('one fractional pattern keeps the fill and stroke placements', (WidgetTester tester) async {
    final Fill paint = _pattern(alignment: Alignment.topLeft, spacing: const Offset(55, 0));
    final Pixels image = await captureWidget(
      tester,
      Padding(
        padding: const EdgeInsets.all(4),
        child: DesignRectangle(
          width: 40,
          height: 30,
          fill: <Fill>[paint],
          stroke: Stroke(fill: <Fill>[paint], position: .outside, weight: 4),
        ),
      ),
    );
    expect(image.pixelAt(2, 2), _redPixel);
    expect(image.pixelAt(7, 2), _bluePixel);
    expect(image.pixelAt(12, 2), _clear);
    expect(image.pixelAt(6, 7), _redPixel);
    expect(image.pixelAt(11, 7), _bluePixel);
    expect(image.pixelAt(16, 7), _clear);
  });

  testWidgets('a frame repeats its own fill under its layers', (WidgetTester tester) async {
    final Pixels image = await captureWidget(
      tester,
      DesignFrame(
        width: 40,
        height: 30,
        fill: <Fill>[_pattern()],
        children: const <Widget>[
          FrameChild(x: 16, child: DesignRectangle(width: 2, height: 2, fill: [_greenFill])),
        ],
      ),
    );
    expect(image.pixelAt(16, 1), _greenPixel);
    expect(image.pixelAt(16, 3), _redPixel);
    expect(image.pixelAt(22, 3), _bluePixel);
    expect(image.pixelAt(27, 3), _clear);
  });

  testWidgets('a text pattern starts at the visible letter outlines', (WidgetTester tester) async {
    Widget text(Fill fill) => DesignText('Ho  ', typography: _type, resizing: _textBox, fill: <Fill>[fill]);
    final Pixels mask = await captureWidget(tester, text(_blackFill));
    final Pixels image = await captureWidget(tester, text(_pattern(alignment: Alignment.topLeft)));
    expect(_expectMaskedPattern(image, mask, origin: _firstOpaqueColumn(mask), inkEdge: true), greaterThan(20));
  });

  testWidgets('an image-only line leaves the preceding outlines on the same tile rows', (WidgetTester tester) async {
    final Fill paint = Fill.pattern(
      source: const RotatedBox(quarterTurns: 1, child: _tile),
      alignment: Alignment.bottomRight,
    );
    Widget text(String value) => DesignText(value, typography: _type, fill: <Fill>[paint]);

    final Pixels oneLine = await captureWidget(tester, text('HH'));
    final Pixels twoLines = await captureWidget(tester, text('HH\n$face'));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    int ink = 0;
    for (int y = 0; y < oneLine.height; y++) {
      for (int x = 0; x < oneLine.width; x++) {
        final List<int> pixel = oneLine.pixelAt(x, y);
        if (pixel[3] == 0) continue;
        expect(twoLines.pixelAt(x, y), pixel, reason: 'outline pixel ($x, $y)');
        ink++;
      }
    }
    expect(ink, greaterThan(200));
  });

  testWidgets('image glyph artwork is independent of the tile', (WidgetTester tester) async {
    Widget text(Fill fill) => DesignText(face, typography: _type, fill: <Fill>[fill]);
    final Fill alternate = Fill.pattern(
      source: const SizedBox(width: 12, height: 14, child: ColoredBox(color: Color(0xFF00FF00))),
      alignment: Alignment.bottomRight,
    );
    final Pixels other = await captureWidget(tester, text(alternate));
    final Pixels pattern = await captureWidget(tester, text(_pattern()));
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    int painted = 0;
    int different = 0;
    for (int y = 0; y < other.height; y++) {
      for (int x = 0; x < other.width; x++) {
        final List<int> pixel = other.pixelAt(x, y);
        if (pixel[3] != 0) painted++;
        if (!listEquals(pattern.pixelAt(x, y), pixel)) different++;
      }
    }
    expect(painted, greaterThan(100));
    expect(different, 0);
  });

  testWidgets('a range starts at its own ink and preserves the other run', (WidgetTester tester) async {
    Widget text(Fill fill) => DesignText.segments(
      <StyledTextSegment>[
        const StyledTextSegment('i', fill: <Fill>[_greenFill]),
        StyledTextSegment('o', fill: <Fill>[fill]),
      ],
      typography: _type,
      resizing: _textBox,
    );
    final Pixels mask = await captureWidget(tester, text(_blackFill));
    final Pixels image = await captureWidget(tester, text(_pattern(alignment: Alignment.topLeft)));
    expect(
      _expectMaskedPattern(image, mask, origin: _firstOpaqueColumn(mask), otherRun: true, inkEdge: true),
      greaterThan(20),
    );
  });

  testWidgets('a text stroke starts at the expanded letter outlines', (WidgetTester tester) async {
    Widget text({Fill? fill, Fill? stroke}) => Padding(
      padding: const EdgeInsets.all(10),
      child: DesignText(
        'Ho',
        typography: _type,
        resizing: _textBox,
        fill: <Fill>[?fill],
        stroke: stroke == null ? null : Stroke(fill: <Fill>[stroke], weight: 8, position: .outside),
      ),
    );
    final Pixels filled = await captureWidget(tester, text(fill: _blackFill));
    final Pixels mask = await captureWidget(tester, text(stroke: _blackFill));
    final Pixels image = await captureWidget(tester, text(stroke: _pattern(alignment: Alignment.topLeft)));
    expect(_expectMaskedPattern(image, mask, origin: _firstOpaqueColumn(filled) - 8, inkEdge: true), greaterThan(20));
  });

  testWidgets('runs with equal settings keep each mounted pattern source', (WidgetTester tester) async {
    Fill paint(Color color) => Fill.pattern(
      source: SizedBox(width: 10, height: 10, child: ColoredBox(color: color)),
    );
    final Fill red = paint(_red);
    final Fill green = paint(const Color(0xFF00FF00));
    expect(red, green);
    final Pixels image = await captureWidget(
      tester,
      DesignText.segments(
        <StyledTextSegment>[
          StyledTextSegment('H', fill: <Fill>[red]),
          StyledTextSegment('o', fill: <Fill>[green]),
        ],
        typography: _type,
        resizing: _textBox,
      ),
    );
    int reds = 0;
    int greens = 0;
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final List<int> pixel = image.pixelAt(x, y);
        if (listEquals(pixel, _redPixel)) reds++;
        if (listEquals(pixel, _greenPixel)) greens++;
      }
    }
    expect(reds, greaterThan(20));
    expect(greens, greaterThan(20));
  });

  testWidgets('drop shadows follow tile coverage through the gaps', (WidgetTester tester) async {
    final Pixels image = await captureWidget(
      tester,
      DesignRectangle(
        width: 40,
        height: 20,
        fill: <Fill>[_pattern(spacing: const Offset(100, 0), alignment: Alignment.topLeft)],
        effects: const <ShapeEffect>[DropShadow(x: 3, y: 0, blur: 0, color: HexColor(0))],
      ),
    );
    expect(image.pixelAt(12, 4), _black);
    expect(image.pixelAt(16, 4), _clear);
    expect(image.pixelAt(21, 4), _redPixel);
  });

  testWidgets('a frame pattern clips background blur to the tile coverage', (WidgetTester tester) async {
    final Fill pattern = Fill.pattern(
      opacity: 50,
      source: const SizedBox(
        width: 80,
        height: 40,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 80, height: 20, child: ColoredBox(color: _red)),
        ),
      ),
    );
    Widget scene(List<ShapeEffect> effects) => DesignFrame(
      width: 80,
      height: 40,
      children: <Widget>[
        const DesignRectangle(width: 80, height: 40, fill: <Fill>[Fill.solid(HexColor(0x0000FF))]),
        const FrameChild(
          x: 40,
          child: DesignRectangle(width: 40, height: 40, fill: <Fill>[Fill.solid(HexColor(0xFF0000))]),
        ),
        DesignFrame(width: 80, height: 40, fill: <Fill>[pattern], effects: effects),
      ],
    );
    final Pixels reference = await captureWidget(tester, scene(const <ShapeEffect>[]));
    final Pixels blurred = await captureWidget(tester, scene(const <ShapeEffect>[BackgroundBlur(UniformBlur(12))]));
    expect(blurred.pixelAt(39, 7), isNot(reference.pixelAt(39, 7)));
    expect(blurred.pixelAt(39, 30), _bluePixel);
    expect(blurred.pixelAt(40, 30), _redPixel);
  });
}
