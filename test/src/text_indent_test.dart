import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints, Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// Paragraph indent, hanging punctuation and hanging lists.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');
  const String paragraphs = 'The quick brown fox jumps over the lazy dog\nSecond paragraph here';

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  T laidOut<T>(DesignText text, T Function(RenderDesignText render, Size box) use) {
    final RenderDesignText render = text.toRenderObject();
    try {
      return use(render, (render..layout(const BoxConstraints(), parentUsesSize: true)).size);
    } finally {
      render.dispose();
    }
  }

  List<DrawnTextLine> linesOf(DesignText text) =>
      laidOut(text, (RenderDesignText render, Size box) => render.drawn.linesIn(box));

  test('a paragraph indent sets each paragraph\'s first line in, and gives it less room', () {
    final List<DrawnTextLine> plain = linesOf(
      const DesignText(
        paragraphs,
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        resizing: .autoHeight(width: 200),
      ),
    );
    final List<DrawnTextLine> indented = linesOf(
      const DesignText(
        paragraphs,
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(paragraphIndent: 30),
        resizing: .autoHeight(width: 200),
      ),
    );
    expect(indented.first.x, plain.first.x + 30);
    expect(indented.first.end, lessThanOrEqualTo(plain.first.end));
    final int second = paragraphs.indexOf('Second');
    expect(indented.firstWhere((l) => l.start == second).x, 30);
    expect(indented.where((l) => l.start != 0 && l.start != second).every((l) => l.x == 0), isTrue);
    final List<DrawnTextLine> wide = linesOf(
      const DesignText(
        paragraphs,
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(paragraphIndent: 250),
        resizing: .autoHeight(width: 200),
      ),
    );
    expect(
      wide.first.baseline,
      plain.first.baseline + (plain[1].baseline - plain[0].baseline),
      reason: 'an indent wider than the box leaves its line empty',
    );
  });

  test('an empty text is as wide as its indent, spaced letters or not', () {
    for (final double spacing in <double>[0, 5]) {
      final Size box = laidOut(
        DesignText(
          '',
          typography: DesignTypography(
            fontName: roboto,
            fontSize: 30,
            lineHeight: const LineHeight.pixels(40),
            letterSpacing: LetterSpacing.percent(spacing),
          ),
          paragraph: const DesignParagraph(paragraphIndent: 8),
        ),
        (RenderDesignText render, Size box) => box,
      );
      expect(box, const Size(8, 40), reason: '$spacing% spacing');
    }
  });

  test('a quote starting a paragraph hangs before the box, the next letter on its edge', () {
    laidOut(
      const DesignText(
        '“Hello”',
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        hangingPunctuation: true,
        resizing: .autoHeight(width: 200),
      ),
      (RenderDesignText render, Size box) {
        final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
        expect(glyphs[1].at.dx, moreOrLessEquals(0, epsilon: 0.01));
        expect(glyphs.first.at.dx, lessThan(-5));
      },
    );
    laidOut(
      const DesignText(
        '“Hello”',
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        hangingPunctuation: true,
        alignment: TextAlignment(horizontal: .right),
        resizing: .autoHeight(width: 200),
      ),
      (RenderDesignText render, Size box) {
        expect(
          render.drawn.glyphsIn(box).last.at.dx,
          moreOrLessEquals(200, epsilon: 0.05),
          reason: 'the end one past it',
        );
      },
    );
  });

  test('a hanging list keeps its markers before the box, its lines not set in', () {
    laidOut(
      const DesignText(
        'Brown fox\nLazy dog',
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(listStyle: .bulleted),
        hangingLists: true,
        resizing: .autoHeight(width: 200),
      ),
      (RenderDesignText render, Size box) {
        expect(render.drawn.linesIn(box).first.x, 0);
        expect(render.drawn.markersIn(box).first.at.dx, lessThan(0));
      },
    );
  });
}
