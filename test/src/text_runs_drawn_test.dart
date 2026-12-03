import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/placed_glyph.dart' show PlacedGlyph;
import 'package:design_widgets/src/text_runs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:design_widgets/src/text_typeset.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

/// A text's runs where truncation, justification and dashes meet them, each in its run's own style.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');
  const FontName thai = FontName('Noto Sans Thai', 'Regular');
  const Fill red = .solid(HexColor(0xFF0000));
  const Fill blue = .solid(HexColor(0x0000FF));
  const Fill green = .solid(HexColor(0x00FF00));
  late FontName arabic;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
    await addTestFont('NotoSansThai-VF.ttf');
    arabic = await addTestFont('NotoSansArabic-VF.ttf');
  });

  testWidgets('a missing glyph advances a blank gap between dashed letter outlines', (WidgetTester tester) async {
    final FontOutlines font = DesignFonts.of(roboto)!.outlines!;
    expect(font.glyphOf(0x0A2A), 0);
    expect(font.outline(0).getBounds().isEmpty, isFalse);
    final _Pixels pixels = await _drawn(
      tester,
      const DesignText(
        'AਪB',
        typography: DesignTypography(fontName: roboto, fontSize: 48),
        fill: <Fill>[blue],
        stroke: Stroke(
          fill: <Fill>[green],
          weight: 2,
          position: .outside,
          settings: .basic(style: .custom([6, 4])),
        ),
      ),
    );
    final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    final DrawnText drawn = render.drawn;
    final Size size = render.size;
    final List<DrawnTextGlyph> places = drawn.glyphsIn(size);
    expect(places.map((g) => g.glyph), <int>[font.glyphOf(0x41), 0, font.glyphOf(0x42)]);
    final double from = drawn.gapIn(size, 1).left, to = drawn.gapIn(size, 2).left;
    expect(to - from, closeTo((font.advance(0) + font.gridAdvanceDelta(0)) * 48 / font.unitsPerEm, 0.0001));
    expect(places.last.at.dx, closeTo(to, 0.0001));
    bool ink(int r, int g, int b, int a) => a != 0;
    final double bottom = pixels.height.toDouble();
    expect(pixels.count(Rect.fromLTRB(from + 3, 0, to - 3, bottom), ink), 0);
    for (final Rect letter in <Rect>[Rect.fromLTRB(0, 0, from, bottom), Rect.fromLTRB(to, 0, size.width, bottom)]) {
      expect(pixels.count(letter, (r, g, b, a) => a > 64 && g > 200 && b < 40), greaterThan(0));
    }
  });

  test('positioned Arabic marks paint on their own whole pixel rows', () {
    const String text = 'بَّ';
    final TextTypeset typeset = TextTypeset(
      fonts: DesignFonts.registry,
      text: TypesetText.cased(text, const <StyledTextSegment>[], .asTyped),
      style: TypesetStyle.of(DesignTypography(fontName: arabic, fontSize: 40)),
      layout: const TypesetLayout(
        paragraphs: <TextParagraphStyle>[TextParagraphStyle.plain],
        align: .left,
        hangingPunctuation: false,
        hangingLists: false,
        wrapStyle: .auto,
      ),
      measuredWith: KeyedPaint(key: #measure, paint: ui.Paint()),
    );
    addTearDown(typeset.dispose);
    final LaidOutText layout = typeset.layoutAt(null);
    final Offset origin = layout.origin(const Size(90, 60), .standard, .top);
    final FontOutlines outlines = DesignFonts.of(arabic)!.outlines!;
    final double expected = layout
        .placesFrom(origin)
        .map((PlacedGlyph place) {
          return place.at.dy.roundToDouble() -
              outlines.outline(place.glyph).getBounds().bottom * 40 / outlines.unitsPerEm;
        })
        .reduce(math.min);
    final Rect ink = layout.drawingAt(origin.dy).boundsOf(parts: TextParts.letterOutlines).shift(origin);
    expect(ink.top, closeTo(expected, 1e-4));
  });

  group('runs with their own fills', () {
    DesignText thaiRuns({Stroke? stroke, List<TextEffect> effects = const <TextEffect>[], String last = ' x'}) =>
        DesignText.segments(
          <StyledTextSegment>[
            const StyledTextSegment('กั', fill: <Fill>[red]),
            StyledTextSegment(last, typography: const DesignTypography(fontName: roboto)),
          ],
          typography: const DesignTypography(fontName: thai, fontSize: 40),
          fill: const <Fill>[blue],
          resizing: const .fixedSize(width: 200, height: 90),
          stroke: stroke,
          effects: effects,
        );

    void expectRunColors(_Pixels pixels) {
      expect(pixels.count(pixels.whole, (r, g, b, a) => a > 64 && r > 200 && g < 40 && b < 40), greaterThan(40));
      expect(pixels.count(pixels.whole, (r, g, b, a) => a > 64 && b > 200 && g < 40 && r < 40), greaterThan(40));
    }

    int greenPixels(_Pixels pixels) =>
        pixels.count(pixels.whole, (r, g, b, a) => a > 64 && g > 200 && r < 40 && b < 40);

    testWidgets('a Thai mark and Latin letter retain their red and blue fills', (WidgetTester tester) async {
      expectRunColors(await _drawn(tester, thaiRuns()));
      final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
      expect(render.drawn.glyphsIn(render.size).take(2).map((DrawnTextGlyph glyph) => glyph.character), <int>[0, 1]);
    });

    testWidgets('a stroke surrounds both outline fills', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        thaiRuns(
          stroke: const Stroke(fill: <Fill>[green], weight: 2, position: .outside),
        ),
      );
      expect(greenPixels(pixels), greaterThan(40));
      expectRunColors(pixels);
    });

    testWidgets('both outline runs cast a drop shadow and retain their fills', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        thaiRuns(effects: const <TextEffect>[TextDropShadow(y: 44, blur: 0, color: HexColor(0x00FF00))]),
      );
      expect(greenPixels(pixels), greaterThan(80));
      expectRunColors(pixels);
    });

    testWidgets('an emoji survives beside outline runs of different fills', (WidgetTester tester) async {
      final DesignText text = thaiRuns(last: ' x 😀');
      expectRunColors(await _drawn(tester, text));

      final ui.Paint paint = ui.Paint();
      final TextTypeset typeset = TextTypeset(
        fonts: DesignFonts.registry,
        text: TypesetText.cased(text.text, text.segments, .asTyped),
        style: TypesetStyle.of(text.typography),
        layout: const TypesetLayout(
          paragraphs: <TextParagraphStyle>[TextParagraphStyle.plain],
          align: .left,
          hangingPunctuation: false,
          hangingLists: false,
          wrapStyle: .auto,
        ),
        measuredWith: KeyedPaint(key: #measure, paint: paint),
      );
      addTearDown(typeset.dispose);
      final LaidOutText layout = typeset.layoutAt(200);
      final Offset at = layout.origin(const Size(200, 90), .standard, .top);
      // The coverage box uses the same position as the artwork, without requiring a platform emoji font.
      final Pixels image = (await tester.runAsync(
        () => drawingPixels(
          200,
          90,
          (ui.Canvas canvas) => layout
              .drawingAt(at.dy)
              .imageGlyphs!
              .draw(canvas, TextGlyphDraw(key: #emojiCoverage, paint: paint, at: at, images: .boxes)),
        ),
      ))!;
      final _Pixels coverage = _Pixels(image.width, image.height, image.rgba);
      final Rect emoji = coverage.bounds((r, g, b, a) => a > 128);
      expect(emoji.size, const Size(40, 40));
      expect(emoji.left, greaterThan(45), reason: 'the emoji follows both runs');
    });

    testWidgets('an unloaded font reports an error and preserves both run fills', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        const DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment(
              'A',
              typography: DesignTypography(fontName: FontName('Ahem', 'Regular')),
              fill: <Fill>[red],
            ),
            StyledTextSegment(' B'),
          ],
          typography: DesignTypography(fontName: roboto, fontSize: 40),
          fill: <Fill>[blue],
        ),
      );
      expect(tester.takeException().toString(), contains('No font file is named “Ahem Regular”'));
      expectRunColors(pixels);
    });

    testWidgets('a run without outlines keeps both lines engine drawn and keeps their fills', (
      WidgetTester tester,
    ) async {
      final _Pixels pixels = await _drawn(
        tester,
        const DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment(
              'A\n',
              typography: DesignTypography(fontName: FontName('Ahem', 'Regular')),
              fill: <Fill>[red],
            ),
            StyledTextSegment('BB'),
          ],
          typography: DesignTypography(fontName: roboto, fontSize: 40),
          fill: <Fill>[blue],
        ),
      );
      expect(tester.takeException().toString(), contains('No font file is named “Ahem Regular”'));
      expectRunColors(pixels);
      final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
      expect(render.drawn.linesIn(render.size), hasLength(2));
      expect(render.drawn.glyphsIn(render.size), isEmpty);
    });

    testWidgets('Arabic and Latin outline runs keep their own fills', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment(
              'كتب\n',
              typography: DesignTypography(fontName: arabic),
              fill: const <Fill>[red],
            ),
            const StyledTextSegment('BB'),
          ],
          typography: const DesignTypography(fontName: roboto, fontSize: 40),
          fill: const <Fill>[blue],
        ),
      );
      expectRunColors(pixels);
      final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
      expect(render.drawn.linesIn(render.size), hasLength(2));
      expect(render.drawn.glyphsIn(render.size).map((DrawnTextGlyph glyph) => glyph.character), <int>[0, 1, 2, 4, 5]);
    });

    DesignText arabicWord({Stroke? stroke, List<TextEffect> effects = const <TextEffect>[]}) => DesignText(
      'كتب',
      typography: DesignTypography(fontName: arabic, fontSize: 40),
      fill: const <Fill>[red],
      resizing: const .fixedSize(width: 200, height: 150),
      stroke: stroke,
      effects: effects,
    );

    testWidgets('a solid stroke surrounds Arabic outlines', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        arabicWord(
          stroke: const Stroke(fill: <Fill>[green], weight: 3, position: .outside),
        ),
      );
      expect(greenPixels(pixels), greaterThan(120));
    });

    testWidgets('a dashed stroke leaves gaps along Arabic outlines', (WidgetTester tester) async {
      const Stroke solid = Stroke(fill: <Fill>[green], weight: 3, position: .center);
      const Stroke dashed = Stroke(
        fill: <Fill>[green],
        weight: 3,
        position: .center,
        settings: .basic(style: .custom(<double>[5, 8])),
      );
      final int full = greenPixels(await _drawn(tester, arabicWord(stroke: solid)));
      final int gaps = greenPixels(await _drawn(tester, arabicWord(stroke: dashed)));
      expect(gaps, inExclusiveRange(full * 0.15, full * 0.75));
    });

    testWidgets('Arabic outline fills cast a drop shadow', (WidgetTester tester) async {
      final _Pixels pixels = await _drawn(
        tester,
        arabicWord(effects: const <TextEffect>[TextDropShadow(y: 45, blur: 0, color: HexColor(0x00FF00))]),
      );
      expect(greenPixels(pixels), greaterThan(120));
    });
  });

  T laidOut<T>(DesignText text, T Function(RenderDesignText render, Size box) use) {
    final RenderDesignText render = text.toRenderObject();
    try {
      return use(render, (render..layout(const BoxConstraints(), parentUsesSize: true)).size);
    } finally {
      render.dispose();
    }
  }

  test('Arabic letters join from outlines and Latin letters keep their outlines', () {
    const String word = 'كتب';
    final FontOutlines outlines = DesignFonts.of(arabic)!.outlines!;
    expect(word.runes.map(outlines.glyphOf), everyElement(isNot(0)));
    final DesignText joining = DesignText(word, typography: DesignTypography(fontName: arabic, fontSize: 40));
    final DesignText latin = const DesignText('text', typography: DesignTypography(fontName: roboto, fontSize: 40));
    expect(laidOut(joining, (RenderDesignText render, Size box) => render.drawn.glyphsIn(box)), hasLength(3));
    expect(laidOut(latin, (RenderDesignText render, Size box) => render.drawn.glyphsIn(box)), hasLength(4));
  });

  test('a combining mark outside the basic mark block takes a font that has it', () {
    const int mark = 0x0E31;
    expect(DesignFonts.of(roboto)!.outlines!.glyphOf(mark), 0);
    expect(DesignFonts.of(thai)!.outlines!.glyphOf(mark), isNot(0));
    laidOut(const DesignText('a\u0E31', typography: DesignTypography(fontName: roboto, fontSize: 40)), (
      RenderDesignText render,
      Size box,
    ) {
      final DrawnLetterStyle style = render.drawn.letterStyleAt(1);
      expect(style.font?.file.family, thai.family);
      expect(render.drawn.glyphsIn(box).last.glyph, style.outlines!.glyphOf(mark));
      expect(render.drawn.glyphsIn(box).last.at.dx, closeTo(21.7578125, 0.001));
    });
    laidOut(
      const DesignText('ก\u0E31', typography: DesignTypography(fontName: thai, fontSize: 40)),
      (RenderDesignText render, Size box) =>
          expect(render.drawn.letterStyleAt(1).font, same(render.drawn.letterStyleAt(0).font)),
    );
  });

  List<ui.TextRange> joinedIn(DesignTypography base, List<StyledTextSegment> segments) => TextRuns.resolve(
    fonts: DesignFonts.registry,
    text: segments.map((StyledTextSegment segment) => segment.characters).join(),
    segments: segments,
    style: TypesetStyle.of(base),
  ).joined;

  test('a spaced segment maintains ligatures inside unspaced text', () {
    expect(
      joinedIn(const DesignTypography(fontName: roboto), const <StyledTextSegment>[
        StyledTextSegment('x '),
        StyledTextSegment('fi', typography: DesignTypography(letterSpacing: .percent(10))),
      ]),
      const <ui.TextRange>[ui.TextRange(start: 2, end: 4)],
    );
  });

  test('an unspaced segment needs no ligature spacing inside spaced text', () {
    expect(
      joinedIn(const DesignTypography(fontName: roboto, letterSpacing: .percent(10)), const <StyledTextSegment>[
        StyledTextSegment('fi '),
        StyledTextSegment('fi', typography: DesignTypography(letterSpacing: LetterSpacing.none)),
      ]),
      const <ui.TextRange>[ui.TextRange(start: 0, end: 2)],
    );
  });

  test('a run in another font uses the ligatures of its own font', () {
    expect(
      joinedIn(const DesignTypography(fontName: roboto, letterSpacing: .percent(10)), const <StyledTextSegment>[
        StyledTextSegment('fi '),
        StyledTextSegment('fi', typography: DesignTypography(fontName: thai)),
      ]),
      const <ui.TextRange>[ui.TextRange(start: 0, end: 2)],
    );
  });

  double inkRight(RenderDesignText render, DrawnTextGlyph glyph) {
    final DrawnLetterStyle style = render.drawn.letterStyleAt(glyph.character);
    final FontOutlines outlines = style.outlines!;
    return glyph.at.dx + outlines.outline(glyph.glyph).getBounds().right * style.fontSize / outlines.unitsPerEm;
  }

  group('the ellipsis takes the style of the run where it stands', () {
    const DesignText oneLine = DesignText.segments(
      <StyledTextSegment>[
        StyledTextSegment('The '),
        StyledTextSegment(
          'quick brown fox jumps over the',
          typography: DesignTypography(fontSize: 30),
          fill: <Fill>[red],
        ),
        StyledTextSegment(' lazy dog'),
      ],
      typography: DesignTypography(fontName: roboto, fontSize: 24),
      resizing: .autoHeight(width: 220),
      truncateText: true,
      maxLines: 1,
    );

    test('one line: the ellipsis in the red run at 30, its ink inside the box', () {
      laidOut(oneLine, (RenderDesignText render, Size box) {
        final DrawnTextGlyph ellipsis = render.drawn.ellipsisIn(box)!;
        expect(ellipsis.character, inInclusiveRange(4, 33), reason: 'in the run of 30');
        expect(render.drawn.letterStyleAt(ellipsis.character).fontSize, 30);
        expect(ellipsis.glyph, DesignFonts.of(roboto)!.outlines!.glyphOf(0x2026));
        expect(inkRight(render, ellipsis), lessThanOrEqualTo(220));
        final List<DrawnTextGlyph> shown = render.drawn.glyphsIn(box);
        expect(shown.last.character, ellipsis.character - 1, reason: 'in the place of the first letter cut off');
        expect(oneLine.text[shown.last.character], isNot(' '));
      });
    });

    test('two lines: the ellipsis at the size of its run, 18', () {
      laidOut(
        const DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment('The quick brown '),
            StyledTextSegment('fox jumps over the lazy dog again', typography: DesignTypography(fontSize: 18)),
          ],
          typography: DesignTypography(fontName: roboto, fontSize: 24),
          resizing: .autoHeight(width: 220),
          truncateText: true,
          maxLines: 2,
        ),
        (RenderDesignText render, Size box) {
          final DrawnTextGlyph ellipsis = render.drawn.ellipsisIn(box)!;
          expect(render.drawn.letterStyleAt(ellipsis.character).fontSize, 18);
          expect(inkRight(render, ellipsis), lessThanOrEqualTo(220));
          expect(render.drawn.linesIn(box)[1].baseline, moreOrLessEquals(ellipsis.at.dy, epsilon: 0.5));
        },
      );
    });

    testWidgets('drawn in its run\'s fill', (WidgetTester tester) async {
      final DrawnTextGlyph ellipsis = laidOut(
        oneLine,
        (RenderDesignText render, Size box) => render.drawn.ellipsisIn(box)!,
      );
      final _Pixels pixels = await _drawn(tester, oneLine);
      final int red = pixels.count(
        Rect.fromLTWH(ellipsis.at.dx, ellipsis.at.dy - 6, 220 - ellipsis.at.dx, 6),
        (int r, int g, int b, int a) => a > 128 && r > 200 && g < 80,
      );
      expect(red, greaterThan(10), reason: 'the ellipsis\'s dots, red');
    });
  });

  test('justified lines widen their spaces to the box whatever their runs\' sizes and spacings', () {
    const DesignText text = DesignText.segments(
      <StyledTextSegment>[
        StyledTextSegment('A '),
        StyledTextSegment('BIG', typography: DesignTypography(fontSize: 36), fill: <Fill>[red]),
        StyledTextSegment(' brown fox is '),
        StyledTextSegment('spaced', typography: DesignTypography(letterSpacing: .pixels(5))),
        StyledTextSegment(' over the lazy dog and runs on and on until it ends'),
      ],
      typography: DesignTypography(fontName: roboto, fontSize: 24),
      alignment: TextAlignment(horizontal: .justified),
      resizing: .autoHeight(width: 230),
    );
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      expect(lines.length, greaterThan(2));
      final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
      for (final DrawnTextLine line in lines.take(lines.length - 1)) {
        final DrawnTextGlyph last = glyphs.lastWhere(
          (g) => g.character >= line.start && g.character < line.end && text.text[g.character].trim().isNotEmpty,
        );
        final DrawnLetterStyle style = render.drawn.letterStyleAt(last.character);
        final FontOutlines outlines = style.outlines!;
        final double end =
            last.at.dx +
            (outlines.advance(last.glyph) + outlines.gridAdvanceDelta(last.glyph)) *
                style.fontSize /
                outlines.unitsPerEm;
        expect(end, moreOrLessEquals(230, epsilon: 0.01), reason: 'the line ending “${text.text[last.character]}”');
      }
    });
  });

  group('a dashed stroke follows each letter\'s outline at its run\'s size', () {
    DesignText dash({required List<double> dashes, List<Fill>? asFill}) => DesignText.segments(
      <StyledTextSegment>[
        const StyledTextSegment('D'),
        StyledTextSegment('as', typography: const DesignTypography(fontSize: 110), fill: asFill),
        const StyledTextSegment('h'),
      ],
      typography: const DesignTypography(fontName: roboto, fontSize: 72),
      stroke: Stroke(
        fill: const <Fill>[.solid(HexColor(0x000000))],
        weight: 2,
        position: .center,
        settings: .basic(style: .custom(dashes)),
      ),
    );

    bool inked(int r, int g, int b, int a) => a > 64;

    testWidgets('dashed where the solid stroke is, its 110 letters as large', (WidgetTester tester) async {
      final _Pixels solid = await _drawn(tester, dash(dashes: const <double>[]));
      final _Pixels dashed = await _drawn(tester, dash(dashes: const <double>[8, 8]));
      final Rect solidInk = solid.bounds(inked), dashedInk = dashed.bounds(inked);
      expect(dashedInk.top, moreOrLessEquals(solidInk.top, epsilon: 3));
      expect(dashedInk.bottom, moreOrLessEquals(solidInk.bottom, epsilon: 3));
      expect(dashedInk.right, moreOrLessEquals(solidInk.right, epsilon: 3));
      expect(dashed.count(dashed.whole, inked), lessThan(solid.count(solid.whole, inked) * 0.8), reason: 'gaps');
    });

    testWidgets('dashed in a run of its own fill too', (WidgetTester tester) async {
      final ({double from, double to}) as = laidOut(dash(dashes: const <double>[]), (
        RenderDesignText render,
        Size box,
      ) {
        final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
        return (from: glyphs[1].at.dx, to: glyphs[3].at.dx);
      });
      final _Pixels solid = await _drawn(tester, dash(dashes: const <double>[], asFill: const <Fill>[]));
      final _Pixels dashed = await _drawn(tester, dash(dashes: const <double>[8, 8], asFill: const <Fill>[]));
      final Rect letters = Rect.fromLTRB(as.from + 4, 0, as.to - 4, solid.height.toDouble());
      expect(dashed.count(letters, inked), lessThan(solid.count(letters, inked) * 0.8), reason: 'the "as" dashed');
      expect(dashed.count(letters, inked), greaterThan(solid.count(letters, inked) * 0.2));
    });
  });
}

/// [text] drawn alone at 1x.
Future<_Pixels> _drawn(WidgetTester tester, DesignText text) async {
  final GlobalKey boundary = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(key: boundary, child: text),
      ),
    ),
  );
  final Pixels pixels = await capturePixels(tester, find.byKey(boundary));
  return _Pixels(pixels.width, pixels.height, pixels.rgba);
}

final class _Pixels {
  _Pixels(this.width, this.height, this._rgba);

  final int width, height;
  final Uint8List _rgba;

  Rect get whole => Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

  Iterable<(int, int)> _within(Rect area, bool Function(int r, int g, int b, int a) where) sync* {
    for (int y = area.top.floor().clamp(0, height); y < area.bottom.ceil().clamp(0, height); y++) {
      for (int x = area.left.floor().clamp(0, width); x < area.right.ceil().clamp(0, width); x++) {
        final int i = (y * width + x) * 4;
        if (where(_rgba[i], _rgba[i + 1], _rgba[i + 2], _rgba[i + 3])) yield (x, y);
      }
    }
  }

  int count(Rect area, bool Function(int r, int g, int b, int a) where) => _within(area, where).length;

  Rect bounds(bool Function(int r, int g, int b, int a) where) {
    double left = double.infinity, top = double.infinity, right = 0, bottom = 0;
    for (final (int x, int y) in _within(whole, where)) {
      if (x < left) left = x.toDouble();
      if (y < top) top = y.toDouble();
      if (x + 1 > right) right = x + 1.0;
      if (y + 1 > bottom) bottom = y + 1.0;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}
