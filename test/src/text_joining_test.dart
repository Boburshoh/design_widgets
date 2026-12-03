import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/font_registry.dart' show FontRegistryUse;
import 'package:design_widgets/src/text_tolerances.dart' show ellipsisFitTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

void main() {
  late FontName arabic;
  late FontName hebrew;
  late FontName roboto;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    arabic = await addTestFont('NotoSansArabic-VF.ttf');
    hebrew = await addTestFont('Arimo-VF.ttf');
    roboto = await addTestFont('Roboto-Regular.ttf');
  });

  test('Arabic joining substitutes the contextual forms and limits required ligatures to their letters', () {
    final FontShaper shaper = DesignFonts.of(arabic)!.shaper!;
    const Map<String, List<int>> glyphs = <String, List<int>>{
      'كتب': <int>[559, 1280, 101],
      'دار': <int>[214, 46, 984],
      'ورد': <int>[1480, 984, 214],
      'لا': <int>[704],
      'سلام': <int>[1083, 705, 770],
      'گچپژ': <int>[364, 1266, 923, 555],
      'ٹڈ': <int>[1383, 252],
      '١٢٣': <int>[911, 1392, 1366],
      'كـتـب': <int>[559, 607, 1280, 607, 101],
      'ك\u200Dب': <int>[559, 101],
      'ك\u200Cب': <int>[557, 100],
    };
    for (final MapEntry<String, List<int>> word in glyphs.entries) {
      expect(shaper.shape(word.key).map((g) => g.glyph), word.value, reason: word.key);
    }
  });

  test('Arabic join controls keep their shapes and positions through font fallback', () {
    for (final (String text, List<int> glyphs) in <(String, List<int>)>[
      ('ك\u200Dب', <int>[559, 101]),
      ('ك\u200Cب', <int>[557, 100]),
    ]) {
      List<(int, int, Offset)> placements(FontName font) {
        final RenderDesignText render = DesignText(
          text,
          typography: DesignTypography(fontName: font, fontSize: 40),
        ).toRenderObject();
        try {
          render.layout(const BoxConstraints(), parentUsesSize: true);
          final double baseline = render.drawn.linesIn(render.size).first.baseline;
          return render.drawn
              .glyphsIn(render.size)
              .map((g) => (g.character, g.glyph, g.at.translate(0, -baseline)))
              .toList();
        } finally {
          render.dispose();
        }
      }

      final List<(int, int, Offset)> expected = placements(arabic);
      expect(expected.map((g) => g.$2), glyphs);
      expect(placements(roboto), expected, reason: text);
    }
  });

  for (final int isolate in <int>[0x2066, 0x2067, 0x2068, 0x2069]) {
    test('directional isolate U+${isolate.toRadixString(16)} stops Arabic joining', () {
      final FontShaper shaper = DesignFonts.of(arabic)!.shaper!;
      final String text = 'ك${String.fromCharCode(isolate)}ب';
      expect(shaper.shape(text).map((glyph) => glyph.glyph), <int>[557, 100]);
    });
  }

  test('vowel marks retain their positions on joined and ligated Arabic letters', () {
    final FontShaper shaper = DesignFonts.of(arabic)!.shaper!;
    expect(
      shaper.shape('كَتَبَ').where((g) => g.xAdvance == 0).map((g) => (g.glyph, g.xOffset, g.yOffset)),
      <(int, double, double)>[(292, 40, 152), (292, 29, 27), (292, 325, -160)],
    );
    expect(shaper.shape('مُحَمَّد').map((g) => g.glyph), <int>[772, 236, 420, 292, 774, 1163, 292, 215]);
    expect(shaper.shape('لَا').map((g) => (g.glyph, g.xOffset, g.yOffset)), <(int, double, double)>[
      (704, 0, 0),
      (292, 249, 256),
    ]);
  });

  test('the last visible right-to-left line can break inside a word', () {
    const String sentence = 'كتب الولد رسالة وقرأها ثم عاد';
    final DesignTypography typography = DesignTypography(fontName: arabic, fontSize: 32);
    final RenderDesignText wrapped = DesignText(
      sentence,
      typography: typography,
      resizing: const .autoHeight(width: 155),
    ).toRenderObject();
    final RenderDesignText truncated = DesignText(
      sentence,
      typography: typography,
      resizing: const .autoHeight(width: 155),
      truncateText: true,
      maxLines: 1,
    ).toRenderObject();
    for (final RenderDesignText render in <RenderDesignText>[wrapped, truncated]) {
      addTearDown(render.dispose);
      render.layout(const BoxConstraints(), parentUsesSize: true);
    }
    expect(wrapped.drawn.linesIn(wrapped.size).first.end, 10);
    expect(truncated.drawn.linesIn(truncated.size).first.end, 11);
  });

  test('a right-aligned joined kaf ends at the edge of a 90 px box', () {
    final RenderDesignText render = DesignText(
      'كتب الولد رسالة وقرأها ثم عاد',
      typography: DesignTypography(fontName: arabic, fontSize: 32),
      alignment: const TextAlignment(horizontal: .right),
      resizing: const .autoHeight(width: 90),
      truncateText: true,
      maxLines: 1,
    ).toRenderObject();
    addTearDown(render.dispose);
    render.layout(const BoxConstraints(), parentUsesSize: true);
    final FontOutlines outlines = DesignFonts.of(arabic)!.outlines!;
    const int kaf = 559;
    final double advance = outlines.advance(kaf) * 32 / outlines.unitsPerEm;
    final DrawnTextGlyph first = render.drawn.glyphsIn(render.size).first;
    expect(first.glyph, kaf);
    expect(first.at.dx, closeTo(90 - advance, 0.05));
  });

  test('a wider truncated Arabic line keeps at least as many letters', () {
    const String sentence = 'كتب الولد رسالة وقرأها ثم عاد';
    final DesignTypography typography = DesignTypography(fontName: arabic, fontSize: 32);
    final Map<int, int> ends = <int, int>{};
    int? glyphAt170;
    for (int width = 60; width <= 260; width += 10) {
      final RenderDesignText render = DesignText(
        sentence,
        typography: typography,
        resizing: .autoHeight(width: width.toDouble()),
        truncateText: true,
        maxLines: 1,
      ).toRenderObject();
      try {
        render.layout(const BoxConstraints(), parentUsesSize: true);
        final int end = render.drawn.linesIn(render.size).first.end;
        ends[width] = end;
        if (width == 170) {
          glyphAt170 = render.drawn.glyphsIn(render.size, cutOff: true).where((g) => g.character < end).last.glyph;
        }
      } finally {
        render.dispose();
      }
    }
    expect(ends.values, ends.values.toList()..sort(), reason: 'line ends by width: $ends');
    expect(ends[170], 12);
    expect(glyphAt170, 1083);
  });

  for (final (String sample, String sentence) in <(String, String)>[
    ('named Arabic', 'كتب الولد رسالة وقرأها ثم عاد'),
    ('fallback Arabic', 'كتب الولد رسالة وقرأها ثم عاد'),
    ('Hebrew', 'שלום עולם וברוכים הבאים'),
  ]) {
    for (final HorizontalTextAlign alignment in <HorizontalTextAlign>[.left, .center, .right]) {
      test('$sample truncation fits the letters and ellipsis at ${alignment.name} alignment', () {
        final FontName font = switch (sample) {
          'named Arabic' => arabic,
          'fallback Arabic' => roboto,
          _ => hebrew,
        };
        final LoadedFont base = DesignFonts.of(font)!;
        const int ellipsisCodePoint = 0x2026;
        // The layout grid can move a font advance by a fraction of a pixel.
        const double advanceTolerance = 0.05;
        int previous = 0;
        for (int width = 60; width <= 260; width += 10) {
          final RenderDesignText render = DesignText(
            sentence,
            typography: DesignTypography(fontName: font, fontSize: 32),
            alignment: TextAlignment(horizontal: alignment),
            resizing: .autoHeight(width: width.toDouble()),
            truncateText: true,
            maxLines: 1,
          ).toRenderObject();
          try {
            render.layout(const BoxConstraints(), parentUsesSize: true);
            final DrawnText drawn = render.drawn;
            final DrawnTextGlyph ellipsis = drawn.ellipsisIn(render.size)!;
            final LoadedFont runFont = drawn.letterStyleAt(ellipsis.character).font!;
            final FontOutlines ellipsisOutlines = runFont.outlines!.glyphOf(ellipsisCodePoint) != 0
                ? runFont.outlines!
                : DesignFonts.registry.fallbacks.drawing(ellipsisCodePoint, base).outlines!;
            expect(ellipsis.glyph, ellipsisOutlines.glyphOf(ellipsisCodePoint));
            final Rect ellipsisInk = _glyphInk(ellipsisOutlines, 32, ellipsis);
            expect(ellipsisInk.isEmpty, isFalse);
            expect(ellipsisInk.left, greaterThanOrEqualTo(-ellipsisFitTolerance), reason: 'ellipsis at $width px');
            expect(ellipsisInk.right, lessThanOrEqualTo(width + ellipsisFitTolerance), reason: 'ellipsis at $width px');
            expect(ellipsisInk.top, greaterThanOrEqualTo(-ellipsisFitTolerance), reason: 'ellipsis at $width px');
            expect(
              ellipsisInk.bottom,
              lessThanOrEqualTo(render.size.height + ellipsisFitTolerance),
              reason: 'ellipsis at $width px',
            );
            final List<DrawnTextGlyph> visible = drawn.glyphsIn(render.size);
            int shown = 0;
            for (final DrawnTextGlyph glyph in visible) {
              final String reason = 'character ${glyph.character} at $width px';
              final DrawnLetterStyle style = drawn.letterStyleAt(glyph.character);
              final FontOutlines outlines = style.outlines!;
              final double advance = outlines.advance(glyph.glyph) * style.fontSize / outlines.unitsPerEm;
              expect(glyph.at.dx, greaterThanOrEqualTo(-advanceTolerance), reason: reason);
              expect(glyph.at.dx + advance, lessThanOrEqualTo(width + advanceTolerance), reason: reason);
              if (alignment == .right && glyph.character == 0) {
                expect(glyph.at.dx + advance, closeTo(width, advanceTolerance), reason: reason);
              }
              final Rect ink = _glyphInk(outlines, style.fontSize, glyph);
              if (ink.isEmpty) continue;
              shown++;
              expect(ink.overlaps(ellipsisInk.deflate(ellipsisFitTolerance)), isFalse, reason: reason);
            }
            expect(shown, greaterThanOrEqualTo(previous), reason: 'letters at $width px');
            previous = shown;
          } finally {
            render.dispose();
          }
        }
      });
    }
  }

  test('tracking uses the joined advances and puts space between the outline glyphs', () {
    final RenderDesignText render = DesignText(
      'كتب لا',
      typography: DesignTypography(fontName: arabic, fontSize: 40, letterSpacing: const .pixels(4)),
    ).toRenderObject();
    addTearDown(render.dispose);
    render.layout(const BoxConstraints(), parentUsesSize: true);
    expect(render.size.width, 125);
    final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
    expect(glyphs.map((g) => g.glyph), <int>[559, 1280, 101, 3, 704]);
    const List<double> origins = <double>[108.3046875, 89.3828125, 41.671875, 27.28125, 0];
    for (final (int index, double x) in origins.indexed) {
      expect(glyphs[index].at.dx, closeTo(x, 0.02), reason: 'glyph ${glyphs[index].glyph}');
    }
  });

  test('tracked right-to-left text keeps its origins across fills and unstretched justification', () {
    const List<double> arabicOrigins = <double>[108.3046875, 89.3828125, 41.671875, 27.28125, 0];
    const List<double> hebrewOrigins = <double>[136.4609375, 111.25, 96.859375, 65.7109375, 50.578125, 24.5859375, 0];
    const Map<HorizontalTextAlign, (double, double)> shifts = <HorizontalTextAlign, (double, double)>{
      .left: (0, 0),
      .center: (87.60546875, 67.16015625),
      .right: (175.2109375, 134.3203125),
      .justified: (175.2109375, 134.3203125),
    };
    // The engine uses single precision for centered and right-aligned boxes.
    const double positionTolerance = 0.00001;
    final DesignTypography arabicStyle = DesignTypography(
      fontName: arabic,
      fontSize: 40,
      letterSpacing: const .percent(10),
    );
    final DesignTypography hebrewStyle = DesignTypography(
      fontName: hebrew,
      fontSize: 40,
      letterSpacing: const .percent(10),
    );
    const List<StyledTextSegment> segments = <StyledTextSegment>[
      StyledTextSegment('كت'),
      StyledTextSegment('ب لا', fill: <Fill>[Fill.solid(HexColor(0xFF0000))]),
    ];
    for (final (String name, HorizontalTextAlign align, TextResizing resizing)
        in <(String, HorizontalTextAlign, TextResizing)>[
          ('auto', .left, .autoWidth),
          for (final HorizontalTextAlign align in HorizontalTextAlign.values)
            (align.name, align, const .autoHeight(width: 300)),
        ]) {
      final TextAlignment alignment = TextAlignment(horizontal: align);
      final List<double> arabicPlain = _trackingPlaces(
        DesignText('كتب لا', typography: arabicStyle, alignment: alignment, resizing: resizing),
      );
      final List<double> arabicMixed = _trackingPlaces(
        DesignText.segments(segments, typography: arabicStyle, alignment: alignment, resizing: resizing),
      );
      final List<double> hebrewPlaces = _trackingPlaces(
        DesignText('שלום לך', typography: hebrewStyle, alignment: alignment, resizing: resizing),
      );
      final (double arabicShift, double hebrewShift) = shifts[align]!;
      expect(arabicPlain, <Matcher>[
        for (final double x in arabicOrigins) closeTo(x + arabicShift, positionTolerance),
      ], reason: 'Arabic $name');
      expect(arabicMixed, arabicPlain, reason: 'Arabic with two fills $name');
      expect(hebrewPlaces, <Matcher>[
        for (final double x in hebrewOrigins) closeTo(x + hebrewShift, positionTolerance),
      ], reason: 'Hebrew $name');
    }
  });

  test('tracked right-to-left text fills a justified wrapped line between its advances', () {
    for (final (FontName font, String text, List<double> origins) in <(FontName, String, List<double>)>[
      (arabic, 'كتب لا', <double>[203.515625, 184.59375, 136.8828125, 27.28125, 0, -14.390625]),
      (
        hebrew,
        'שלום לך',
        <double>[190.78125, 165.5703125, 151.1796875, 120.03125, 50.578125, 24.5859375, 0, -15.1328125],
      ),
    ]) {
      final List<double> places = _trackingPlaces(
        DesignText(
          '$text $text',
          typography: DesignTypography(fontName: font, fontSize: 40, letterSpacing: const .percent(10)),
          alignment: const TextAlignment(horizontal: .justified),
          resizing: const .autoHeight(width: 220),
        ),
      );
      expect(places.take(origins.length), origins, reason: text);
    }
  });

  test('an Arabic ligature and its mark use the full cluster pen', () {
    final RenderDesignText render = DesignText(
      'لَا',
      typography: DesignTypography(fontName: arabic, fontSize: 40),
    ).toRenderObject();
    addTearDown(render.dispose);
    render.layout(const BoxConstraints(), parentUsesSize: true);
    final DrawnText drawn = render.drawn;
    final List<DrawnTextGlyph> glyphs = drawn.glyphsIn(render.size);
    expect(glyphs.map((g) => g.glyph), <int>[704, 292]);
    expect(glyphs[0].at.dx, closeTo(0, 0.02));
    expect(glyphs[1].at.dx, closeTo(9.96, 0.02));

    const List<double> carets = <double>[23.25, 15.55, 7.75, 0];
    for (final (int offset, double x) in carets.indexed) {
      expect(drawn.caretIn(render.size, offset).left, closeTo(x, 0.06));
    }
  });

  test('a dual-joining Arabic word uses its joined glyph outlines', () {
    final RenderDesignText render = DesignText(
      'كتب',
      typography: DesignTypography(fontName: arabic, fontSize: 40),
    ).toRenderObject();
    addTearDown(render.dispose);
    render.layout(const BoxConstraints(), parentUsesSize: true);
    final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size).toList()
      ..sort((DrawnTextGlyph a, DrawnTextGlyph b) => a.character.compareTo(b.character));
    expect(glyphs.map((DrawnTextGlyph glyph) => (glyph.character, glyph.glyph)), <(int, int)>[
      (0, 559),
      (1, 1280),
      (2, 101),
    ]);
    expect(glyphs[0].at.dx, greaterThan(glyphs[1].at.dx));
    expect(glyphs[1].at.dx, greaterThan(glyphs[2].at.dx));
  });

  testWidgets('Arabic glyphs keep their joins, places and fills across a fill change', (WidgetTester tester) async {
    final DesignTypography typography = DesignTypography(fontName: arabic, fontSize: 40);
    final RenderDesignText plain = DesignText('كتب لا', typography: typography).toRenderObject();
    addTearDown(plain.dispose);
    plain.layout(const BoxConstraints(), parentUsesSize: true);
    const Fill blue = .solid(HexColor(0x0000FF));
    const Fill red = .solid(HexColor(0xFF0000));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            child: DesignText.segments(const <StyledTextSegment>[
              StyledTextSegment('كت', fill: <Fill>[blue]),
              StyledTextSegment('ب لا', fill: <Fill>[red]),
            ], typography: typography),
          ),
        ),
      ),
    );
    final RenderDesignText mixed = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    final List<DrawnTextGlyph> expected = plain.drawn.glyphsIn(plain.size);
    final List<DrawnTextGlyph> actual = mixed.drawn.glyphsIn(mixed.size);
    expect(expected.map((g) => g.glyph), <int>[559, 1280, 101, 3, 704]);
    expect(actual.map((g) => (g.character, g.glyph)), expected.map((g) => (g.character, g.glyph)));
    expect(mixed.size, plain.size);
    for (final (int index, DrawnTextGlyph glyph) in actual.indexed) {
      expect(glyph.at.dx, closeTo(expected[index].at.dx, 0.02));
      expect(glyph.at.dy, expected[index].at.dy);
    }

    final FontOutlines outlines = DesignFonts.of(arabic)!.outlines!;
    final double unitsPerPixel = outlines.unitsPerEm / typography.fontSize!;
    final Pixels image = await capturePixels(
      tester,
      find.ancestor(of: find.byType(DesignText), matching: find.byType(RepaintBoundary)).first,
    );
    for (final DrawnTextGlyph glyph in actual) {
      final ui.Path outline = outlines.outline(glyph.glyph);
      if (outline.getBounds().isEmpty) continue;
      final bool isBlue = glyph.character < 2;
      int matchingPixels = 0;
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          if (!outline.contains(
            Offset((x + 0.5 - glyph.at.dx) * unitsPerPixel, (glyph.at.dy - y - 0.5) * unitsPerPixel),
          )) {
            continue;
          }
          final Uint8List pixel = image.pixelAt(x, y);
          if (pixel[3] > 128 && pixel[isBlue ? 2 : 0] > 200) matchingPixels++;
        }
      }
      expect(matchingPixels, greaterThan(5), reason: 'character ${glyph.character}, glyph ${glyph.glyph}');
    }
  });
}

List<double> _trackingPlaces(DesignText text) {
  final RenderDesignText render = text.toRenderObject();
  try {
    render.layout(const BoxConstraints(), parentUsesSize: true);
    return render.drawn.glyphsIn(render.size).map((g) => g.at.dx).toList();
  } finally {
    render.dispose();
  }
}

Rect _glyphInk(FontOutlines outlines, double size, DrawnTextGlyph glyph) {
  final Rect ink = outlines.outline(glyph.glyph).getBounds();
  final double scale = size / outlines.unitsPerEm;
  return Rect.fromLTRB(
    glyph.at.dx + ink.left * scale,
    glyph.at.dy - ink.bottom * scale,
    glyph.at.dx + ink.right * scale,
    glyph.at.dy - ink.top * scale,
  );
}
