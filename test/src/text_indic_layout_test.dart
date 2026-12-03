import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/text_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const double _size = 40;
const Fill _red = .solid(HexColor(0xFF0000));
const Fill _blue = .solid(HexColor(0x0000FF));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final FontRegistry fonts = FontRegistry();
  late FontName devanagari, bengali, tamil, hebrew;
  setUpAll(() async {
    devanagari = await addTestFont('NotoSansDevanagari-Regular.ttf', registry: fonts);
    bengali = await addTestFont('NotoSansBengali-VF.ttf', registry: fonts);
    tamil = await addTestFont('NotoSansTamil-VF.ttf', registry: fonts);
    hebrew = await addTestFont('Arimo-VF.ttf', registry: fonts);
  });
  tearDownAll(fonts.dispose);

  RenderDesignText layout(DesignText text) {
    final RenderDesignText render = text.toRenderObject(fonts: fonts);
    addTearDown(render.dispose);
    render.layout(const BoxConstraints(), parentUsesSize: true);
    return render;
  }

  DesignTypography type(FontName font, {LetterSpacing? spacing, TextDecorationLine? decoration}) =>
      DesignTypography(fontName: font, fontSize: _size, letterSpacing: spacing, decoration: decoration);

  testWidgets('a fill change splits a Devanagari conjunct and paints both parts', (tester) async {
    final Pixels pixels = await captureWidget(
      tester,
      DesignFontScope(
        fonts: fonts,
        child: DesignText.segments(
          const <StyledTextSegment>[
            StyledTextSegment('क्'),
            StyledTextSegment('ष', fill: <Fill>[_blue]),
          ],
          typography: type(devanagari),
          fill: const <Fill>[_red],
        ),
      ),
      size: const Size(120, 70),
    );
    final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    final double width = render.getDryLayout(const BoxConstraints()).width;
    final List<(int, int)> glyphs = _keys(render);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(width, 54);
    expect(glyphs, <(int, int)>[(56, 0), (103, 1), (86, 2)]);
    final Iterable<int> pixelsAt = Iterable<int>.generate(pixels.rgba.length ~/ 4, (int i) => i * 4);
    expect(pixelsAt.any((int i) => pixels.rgba[i] == 255 && pixels.rgba[i + 3] == 255), isTrue);
    expect(pixelsAt.any((int i) => pixels.rgba[i + 2] == 255 && pixels.rgba[i + 3] == 255), isTrue);
  });

  test('a Bengali conjunct breaks when its font weight or size changes', () {
    for (final DesignTypography changed in <DesignTypography>[
      const DesignTypography(variableFontAxes: VariableFontAxes(weight: 700)),
      const DesignTypography(fontSize: 32),
    ]) {
      final RenderDesignText render = layout(
        DesignText.segments(<StyledTextSegment>[
          const StyledTextSegment('ক্'),
          StyledTextSegment('ষি', typography: changed),
        ], typography: type(bengali)),
      );
      expect(_keys(render), <(int, int)>[(20, 0), (65, 1), (55, 2), (49, 2)]);
      expect(render.drawn.letterStyleAt(2).fontSize, changed.fontSize ?? _size);
    }
  });

  test('Devanagari tracking adds one space between each pair of glyphs', () {
    const String text = 'नमस्ते';
    final RenderDesignText plain = layout(DesignText(text, typography: type(devanagari)));
    final RenderDesignText spaced = layout(DesignText(text, typography: type(devanagari, spacing: const .percent(10))));
    const List<(int, int)> glyphs = <(int, int)>[(75, 0), (80, 1), (256, 2), (71, 4), (40, 5)];
    expect(_keys(plain), glyphs);
    expect(_keys(spaced), glyphs);
    final List<double> unspaced = _xs(plain), tracked = _xs(spaced);
    for (final (int i, double extra) in <double>[0, 4, 8, 12, 16].indexed) {
      expect(tracked[i] - unspaced[i], closeTo(extra, 0.001), reason: 'glyph $i');
    }
    expect(spaced.size.width - plain.size.width, 16);
    expect(spaced.drawn.gapIn(spaced.size, text.length).left, 100.453125);
    final RenderDesignText fitted = layout(
      DesignText(
        text,
        typography: type(devanagari, spacing: const .percent(10)),
        resizing: TextResizing.autoHeight(width: spaced.size.width),
      ),
    );
    expect(fitted.drawn.linesIn(fitted.size), hasLength(1));
    expect(_xs(fitted), tracked);
  });

  test('a long Tamil word wraps between its conjuncts and keeps each oversized syllable whole', () {
    final RenderDesignText render = layout(
      DesignText('க்ஷக்ஷ', typography: type(tamil), resizing: const .autoHeight(width: 45)),
    );
    expect(_keys(render), <(int, int)>[(76, 0), (76, 3)]);
    expect(render.drawn.linesIn(render.size).map((DrawnTextLine line) => (line.start, line.end)), <(int, int)>[
      (0, 3),
      (3, 6),
    ]);
  });

  test('wrapping keeps the two shaped clusters in स्ते together on a narrow line', () {
    final RenderDesignText render = layout(
      DesignText('स्तेस्ते', typography: type(devanagari), resizing: const .autoHeight(width: 20)),
    );
    expect(_keys(render), <(int, int)>[(256, 0), (71, 2), (40, 3), (256, 4), (71, 6), (40, 7)]);
    expect(render.drawn.linesIn(render.size).map((DrawnTextLine line) => (line.start, line.end)), <(int, int)>[
      (0, 4),
      (4, 8),
    ]);
  });

  test('a truncated line can take a whole Devanagari cluster from the next word', () {
    final RenderDesignText render = layout(
      DesignText(
        'क किकि',
        typography: type(devanagari),
        resizing: const .autoHeight(width: 114),
        truncateText: true,
        maxLines: 1,
      ),
    );
    expect(render.drawn.linesIn(render.size).first.end, 4);
    expect(_keys(render).where((key) => key.$2 >= 2), <(int, int)>[(545, 2), (56, 2)]);
    expect(render.drawn.ellipsisIn(render.size)?.character, 4);
  });

  test('an ellipsis replacing a Devanagari cluster starts at its first glyph', () {
    final RenderDesignText render = layout(
      DesignText(
        'किकिकिकि',
        typography: type(devanagari),
        resizing: const .autoHeight(width: 90),
        truncateText: true,
        maxLines: 1,
      ),
    );
    expect(_keys(render), <(int, int)>[(545, 0), (56, 0)]);
    final DrawnTextGlyph ellipsis = render.drawn.ellipsisIn(render.size)!;
    expect((ellipsis.glyph, ellipsis.character), (838, 2));
    expect(ellipsis.at.dx, closeTo(_grid(259) + _grid(768), 0.001));
  });

  for (final TextDecorationLine decoration in <TextDecorationLine>[.underline, .strikethrough]) {
    test('${decoration.name} spans both advancing glyphs of कि', () {
      final RenderDesignText render = layout(DesignText('कि ', typography: type(devanagari, decoration: decoration)));
      final Rect band = render.drawn.decorationsIn(render.size).single;
      expect(band.left, 0);
      expect(band.right, closeTo(_grid(259) + _grid(768), 0.001));
      final double baseline = render.drawn.linesIn(render.size).single.baseline;
      expect(band.center.dy, decoration == .underline ? greaterThan(baseline) : lessThan(baseline));
    });
  }

  test('the pre-base vowel of कि lies inside its own selection and caret stops', () {
    final RenderDesignText render = layout(DesignText('ककि', typography: type(devanagari)));
    final DrawnText drawn = render.drawn;
    final Size box = render.size;
    final DrawnTextGlyph vowel = drawn.glyphsIn(box)[1];
    expect((vowel.glyph, vowel.character), (545, 1));
    final FontOutlines outlines = fonts.of(devanagari)!.outlines!;
    final double hit = vowel.at.dx + outlines.outline(vowel.glyph).getBounds().center.dx * _size / outlines.unitsPerEm;
    final Rect selected = drawn.selectionIn(box, 1, 3).single;
    expect(selected.left, closeTo(_grid(768), 0.001));
    expect(selected.right, closeTo(_grid(768) * 2 + _grid(259), 0.001));
    expect(hit, inInclusiveRange(selected.left, selected.right));
    expect(drawn.selectionIn(box, 0, 1).single.right, selected.left);
    final List<double> stops = <double>[for (int i = 0; i <= 3; i++) drawn.caretIn(box, i).left];
    expect(stops[2], closeTo(selected.center.dx, 0.001));
    final List<int> nearest = <int>[0, 1, 2, 3]
      ..sort((int a, int b) => (stops[a] - hit).abs().compareTo((stops[b] - hit).abs()));
    expect(nearest.first, inInclusiveRange(1, 3));
  });

  test('Devanagari glyphs run left to right between Hebrew words', () {
    final RenderDesignText render = layout(
      DesignText(
        'אב किकि גד',
        typography: type(hebrew),
        paragraph: const DesignParagraph(textDirection: .rightToLeft),
      ),
    );
    final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
    double at(int i) => glyphs.firstWhere((g) => g.character == i).at.dx;
    final List<DrawnTextGlyph> indic = glyphs.where((g) => g.character >= 3 && g.character < 7).toList();
    expect(indic.map((g) => (g.glyph, g.character)), <(int, int)>[(545, 3), (56, 3), (545, 5), (56, 5)]);
    expect(at(9), lessThan(at(8)));
    expect(at(8), lessThan(at(3)));
    expect(at(5), closeTo(at(3) + _grid(259) + _grid(768), 0.001));
    expect(at(5), lessThan(at(1)));
    expect(at(1), lessThan(at(0)));
  });

  test('the shape cache keeps Bengali font faces and ZWNJ forms distinct', () {
    final RenderDesignText render = layout(
      DesignText.segments(const <StyledTextSegment>[
        StyledTextSegment('ক্র'),
        StyledTextSegment(' ক্র', typography: DesignTypography(variableFontAxes: VariableFontAxes(weight: 700))),
        StyledTextSegment(' ক্‌র'),
      ], typography: type(bengali)),
    );
    final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
    List<int> glyphsFor(int start, int end) =>
        glyphs.where((g) => g.character >= start && g.character < end).map((g) => g.glyph).toList();
    expect(glyphsFor(0, 3), <int>[203]);
    expect(glyphsFor(4, 7), <int>[203]);
    expect(glyphsFor(8, 12), <int>[20, 65, 46]);
    expect(render.drawn.letterStyleAt(4).font, isNot(same(render.drawn.letterStyleAt(0).font)));
    final double width = render.drawn.selectionIn(render.size, 0, 3).single.width;
    expect(render.drawn.selectionIn(render.size, 4, 7).single.width, greaterThan(width));
    final TextWorkCounts counts = render.debugWorkCounts!;
    expect(counts.shapes, 3);
    expect(_keys(render), glyphs.map((g) => (g.glyph, g.character)));
    expect(counts.shapes, 3);
  });
}

List<(int, int)> _keys(RenderDesignText render) =>
    render.drawn.glyphsIn(render.size).map((g) => (g.glyph, g.character)).toList();

List<double> _xs(RenderDesignText render) => render.drawn.glyphsIn(render.size).map((g) => g.at.dx).toList();

double _grid(int units) => (units * 1024 / 1000 + 0.5).floorToDouble() * _size / 1024;
