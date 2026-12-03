import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

/// A text of mixed styles.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');
  const FontName bold = FontName('Roboto', 'Bold');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
    await addTestFont('Roboto-Bold.ttf');
  });

  T laidOut<T>(DesignText text, T Function(RenderDesignText render, Size box) use) {
    final RenderDesignText render = text.toRenderObject();
    try {
      return use(render, (render..layout(const BoxConstraints(), parentUsesSize: true)).size);
    } finally {
      render.dispose();
    }
  }

  List<int> markerGlyphs(String text) => laidOut(
    DesignText(
      text,
      typography: const DesignTypography(fontName: roboto, fontSize: 24),
      paragraph: const DesignParagraph(listStyle: .numbered),
    ),
    (RenderDesignText render, Size box) => render.drawn.markersIn(box).map((marker) => marker.glyph).toList(),
  );

  test('a CR LF pair advances the numbered list by one item', () {
    expect(markerGlyphs('a\r\nb'), markerGlyphs('a\nb'));
  });

  test('a paired carriage return keeps its blank advance in the measured line', () {
    double width(String text) => laidOut(
      DesignText(text, typography: const DesignTypography(fontName: roboto, fontSize: 24)),
      (_, Size box) => box.width,
    );
    expect(width('aa\r\nb') - width('aa\nb'), 6);
  });

  test('a line separator continues the current numbered item', () {
    expect(markerGlyphs('a\u2028b\nc'), markerGlyphs('a\nc'));
  });

  test('a line separator repeats the indent without adding paragraph spacing', () {
    const DesignText text = DesignText(
      'a\u2028b\nc',
      typography: DesignTypography(fontName: roboto, fontSize: 24),
      paragraph: DesignParagraph(paragraphSpacing: 16, paragraphIndent: 20),
    );
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      expect(lines.map((line) => line.x), <double>[20, 20, 20]);
      final double first = lines[1].baseline - lines[0].baseline;
      final double second = lines[2].baseline - lines[1].baseline;
      expect(second - first, closeTo(16, 0.01));
    });
  });

  test('auto direction recognizes a supplementary right-to-left letter', () {
    const DesignText text = DesignText('\u{1E900} abc', typography: DesignTypography(fontName: roboto, fontSize: 24));
    laidOut(text, (RenderDesignText render, Size box) => expect(render.rightToLeftAt(0), isTrue));
  });

  DesignText mixedInk(double opacity, {Stroke? stroke}) => DesignText.segments(
    const <StyledTextSegment>[
      StyledTextSegment('ab '),
      StyledTextSegment('Ég', typography: DesignTypography(fontSize: 120)),
    ],
    typography: const DesignTypography(fontName: roboto, fontSize: 12),
    appearance: TextAppearance(opacity: opacity),
    fill: const <Fill>[.solid(HexColor(0x000000))],
    stroke: stroke,
  );

  testWidgets('fading mixed-size text preserves the full ink of the large run', (WidgetTester tester) async {
    final int opaque = await _paintedPixels(tester, mixedInk(100), (_, _, _, int alpha) => alpha >= 128);
    final int half = await _paintedPixels(tester, mixedInk(50), (_, _, _, int alpha) => alpha >= 64);
    expect(opaque, greaterThan(4000));
    expect(half, closeTo(opaque, opaque * 0.01));
  });

  testWidgets('an outside stroke keeps the large run’s full outline at half opacity', (WidgetTester tester) async {
    const Stroke stroke = Stroke.color(HexColor(0xFF0000), weight: 2, position: .outside);
    final int opaque = await _paintedPixels(
      tester,
      mixedInk(100, stroke: stroke),
      (_, int red, _, int alpha) => red > 200 && alpha >= 128,
    );
    final int half = await _paintedPixels(
      tester,
      mixedInk(50, stroke: stroke),
      (_, int red, _, int alpha) => red > 200 && alpha >= 64,
    );
    expect(opaque, greaterThan(350));
    expect(half, closeTo(opaque, opaque * 0.01));
  });

  testWidgets('a hanging list keeps its markers at half opacity', (WidgetTester tester) async {
    DesignText list(double opacity) => DesignText(
      'One\nTwo',
      typography: const DesignTypography(fontName: roboto, fontSize: 40),
      paragraph: const DesignParagraph(listStyle: .numbered),
      hangingLists: true,
      appearance: TextAppearance(opacity: opacity),
      fill: const <Fill>[.solid(HexColor(0x000000))],
    );
    final int opaque = await _paintedPixels(tester, list(100), (int x, _, _, int alpha) => x < 80 && alpha >= 128);
    final int half = await _paintedPixels(tester, list(50), (int x, _, _, int alpha) => x < 80 && alpha >= 64);
    expect(opaque, greaterThan(200));
    expect(half, closeTo(opaque, opaque * 0.01));
    laidOut(list(50), (RenderDesignText render, Size box) {
      final FontOutlines outlines = DesignFonts.of(roboto)!.outlines!;
      for (final MarkerGlyph marker in render.drawn.markersIn(box)) {
        final double left = marker.at.dx + outlines.outline(marker.glyph).getBounds().left * 40 / outlines.unitsPerEm;
        expect(render.paintBounds.left, lessThanOrEqualTo(left));
      }
    });
  });

  test('each segment is drawn in its own font and size, the rest in the text\'s', () {
    const DesignText plain = DesignText('Hello world', typography: DesignTypography(fontName: roboto, fontSize: 24));
    const DesignText styled = DesignText.segments(<StyledTextSegment>[
      StyledTextSegment('Hello '),
      StyledTextSegment('world', typography: DesignTypography(fontName: bold)),
    ], typography: DesignTypography(fontName: roboto, fontSize: 24));
    expect(styled.text, 'Hello world');
    final double wide = laidOut(styled, (RenderDesignText r, Size box) => box.width);
    expect(wide, greaterThan(laidOut(plain, (RenderDesignText r, Size box) => box.width)), reason: 'bold is wider');
    laidOut(styled, (RenderDesignText render, Size box) {
      expect(render.drawn.letterStyleAt(0).font?.file.style, 'Regular');
      expect(render.drawn.letterStyleAt(6).font?.file.style, 'Bold');
      final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
      expect(glyphs.map((g) => g.character), <int>[for (int i = 0; i < 11; i++) i]);
    });
  });

  test('a line takes its tallest run\'s line height, the next baseline that far below', () {
    final List<double> baselines = laidOut(
      const DesignText.segments(<StyledTextSegment>[
        StyledTextSegment('small '),
        StyledTextSegment('BIG', typography: DesignTypography(fontSize: 48)),
        StyledTextSegment('\nsmall'),
      ], typography: DesignTypography(fontName: roboto, fontSize: 24)),
      (RenderDesignText render, Size box) => <double>[
        for (final DrawnTextLine l in render.drawn.linesIn(box)) l.baseline,
      ],
    );
    final double small = laidOut(
      const DesignText('small', typography: DesignTypography(fontName: roboto, fontSize: 24)),
      (RenderDesignText render, Size box) => box.height,
    );
    expect(baselines, hasLength(2));
    expect(baselines.last - baselines.first, closeTo(small, 0.01), reason: 'the second line\'s own height below');
    expect(baselines.first, greaterThan(30), reason: 'the first line as tall as the 48 px run makes it');
  });

  test('a segment\'s own number style and fractions draw its characters alone so', () {
    final FontShaper shaper = DesignFonts.of(roboto)!.shaper!;
    final List<int> glyphs = laidOut(
      const DesignText.segments(<StyledTextSegment>[
        StyledTextSegment('x'),
        StyledTextSegment('2'),
        StyledTextSegment(' 1/2 '),
        StyledTextSegment('1/2', typography: DesignTypography(details: TypeDetails(fractions: true))),
        StyledTextSegment(
          ' 10',
          typography: DesignTypography(details: TypeDetails(numberStyle: .proportionalOldstyle)),
        ),
      ], typography: DesignTypography(fontName: roboto, fontSize: 24)),
      (RenderDesignText render, Size box) => <int>[for (final DrawnTextGlyph g in render.drawn.glyphsIn(box)) g.glyph],
    );
    int one(String text) => shaper.shape(text).single.glyph;
    expect(glyphs[0], one('x'), reason: 'the rest as typed');
    expect(glyphs[2 + 1], one('1'), reason: 'a fraction typed, not stacked');
    expect(glyphs.sublist(7, 10), <int>[
      for (final ShapedGlyph g in shaper.shape('1/2', features: const <String, bool>{'frac': true})) g.glyph,
    ]);
    expect(glyphs.sublist(7, 10), isNot(glyphs.sublist(3, 6)), reason: 'stacked, unlike the typed one');
    expect(glyphs.sublist(11), <int>[
      for (final ShapedGlyph g in shaper.shape('10', features: const <String, bool>{'onum': true, 'pnum': true}))
        g.glyph,
    ]);
  });

  test('each paragraph has its own list, depth, spacing and indent, as its segment sets them', () {
    const DesignText text = DesignText.segments(<StyledTextSegment>[
      StyledTextSegment('Intro\n', paragraph: DesignParagraph(paragraphSpacing: 20)),
      StyledTextSegment('One\n', paragraph: DesignParagraph(listStyle: .numbered)),
      StyledTextSegment('Sub\n', paragraph: DesignParagraph(listStyle: .numbered, indentation: 2)),
      StyledTextSegment('Two\n', paragraph: DesignParagraph(listStyle: .numbered)),
      StyledTextSegment('Outro'),
    ], typography: DesignTypography(fontName: roboto, fontSize: 24));
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      expect(<double>[for (final l in lines) l.x], <double>[0, 36, 72, 36, 0], reason: 'a level 1.5 em in');
      final double line = lines[2].baseline - lines[1].baseline;
      expect(lines[1].baseline - lines[0].baseline, closeTo(line + 20, 0.01), reason: 'the space after the intro');
      expect(render.drawn.markersIn(box), hasLength(6), reason: '"1." "a." "2.", two glyphs each');
      expect(box.width, greaterThanOrEqualTo(72), reason: 'as wide as the deepest item and its indent');
    });
  });

  test('a list item set in further than the rest wraps in the room it has', () {
    const String words = 'aaa bbb ccc ddd eee fff';
    List<DrawnTextLine> lines(TextListStyle? list) {
      final DesignText text = DesignText.segments(
        <StyledTextSegment>[
          const StyledTextSegment('$words\n'),
          StyledTextSegment(words, paragraph: DesignParagraph(listStyle: list)),
        ],
        typography: const DesignTypography(fontName: roboto, fontSize: 24),
        resizing: const TextResizing.autoHeight(width: 150),
      );
      return laidOut(text, (RenderDesignText render, Size box) => render.drawn.linesIn(box));
    }

    final plain = lines(null), listed = lines(.bulleted);
    expect(listed.length, greaterThan(plain.length), reason: '36 narrower, the item breaks sooner');
    expect(listed.where((l) => l.x == 0).length, plain.length ~/ 2, reason: 'the plain paragraph as it was');
  });
}

Future<int> _paintedPixels(
  WidgetTester tester,
  DesignText text,
  bool Function(int x, int red, int green, int alpha) counts,
) async {
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    Align(
      alignment: .topLeft,
      child: RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 360,
          height: 240,
          child: Padding(
            padding: const EdgeInsets.only(left: 80, top: 40),
            child: Align(alignment: .topLeft, child: text),
          ),
        ),
      ),
    ),
  );
  final Pixels image = await capturePixels(tester, find.byKey(key));
  final Uint8List rgba = image.rgba;
  int count = 0;
  for (int i = 0; i < rgba.length; i += 4) {
    if (counts((i ~/ 4) % image.width, rgba[i], rgba[i + 1], rgba[i + 3])) count++;
  }
  return count;
}
