import 'dart:math' as math;
import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// Justified text and paragraph spacing.
void main() {
  for (final (String field, DesignParagraph Function() build) in <(String, DesignParagraph Function())>[
    ('listSpacing', () => DesignParagraph(listSpacing: -1)),
    ('paragraphSpacing', () => DesignParagraph(paragraphSpacing: -1)),
    ('paragraphIndent', () => DesignParagraph(paragraphIndent: -1)),
  ]) {
    test('DesignParagraph rejects a negative $field', () {
      expect(
        build,
        throwsA(isA<AssertionError>().having((AssertionError e) => e.message, 'message', '$field must be >= 0')),
      );
    });
  }

  test('DesignParagraph rejects indentation outside 1 to 5', () {
    final Matcher invalid = throwsA(
      isA<AssertionError>().having((AssertionError e) => e.message, 'message', 'indentation must be 1 to 5'),
    );
    expect(() => DesignParagraph(indentation: 0), invalid);
    expect(() => DesignParagraph(indentation: 6), invalid);
  });

  test('DesignParagraph.copyWith sets a property, or leaves it to the default', () {
    const DesignParagraph paragraph = DesignParagraph(listStyle: .bulleted, paragraphSpacing: 8, indentation: 2);
    expect(paragraph.copyWith(), paragraph);
    expect(
      paragraph.copyWith(paragraphSpacing: 12, clear: {.indentation}),
      const DesignParagraph(listStyle: .bulleted, paragraphSpacing: 12),
    );
    expect(paragraph.copyWith(clear: {.listStyle, .paragraphSpacing, .indentation}), const DesignParagraph());
  });

  const FontName roboto = FontName('Roboto', 'Regular');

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

  test('justified: each line but a paragraph\'s last ends its last letter at the box\'s right edge', () {
    const double size = 20;
    final DesignText text = const DesignText(
      'One two three four five six seven eight nine ten.\nLast one.',
      typography: DesignTypography(fontName: roboto, fontSize: size),
      alignment: TextAlignment(horizontal: .justified),
      resizing: .autoHeight(width: 160),
    );
    final FontOutlines outlines = DesignFonts.of(roboto)!.outlines!;
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      double endOf(int line) {
        final g = glyphs.lastWhere(
          (DrawnTextGlyph g) =>
              g.character >= lines[line].start &&
              g.character < lines[line].end &&
              text.text[g.character].trim().isNotEmpty,
        );
        return g.at.dx + (outlines.advance(g.glyph) + outlines.gridAdvanceDelta(g.glyph)) * size / outlines.unitsPerEm;
      }

      expect(lines.length, greaterThan(2));
      expect(endOf(0), closeTo(160, 0.01));
      expect(endOf(1), closeTo(160, 0.01));
      // The first paragraph's last line and the second's stay left-aligned.
      final int lastOfFirst = lines.indexWhere((l) => text.text.substring(l.start, l.end).contains('\n'));
      expect(endOf(lastOfFirst), lessThan(150));
      expect(endOf(lines.length - 1), lessThan(150));
    });
  });

  test('paragraph spacing lowers each line after a line break, and the box grows by it once a break', () {
    DesignText text(double spacing) => DesignText(
      'One\nTwo\nThree',
      typography: const DesignTypography(fontName: roboto, fontSize: 20),
      paragraph: DesignParagraph(paragraphSpacing: spacing),
      resizing: const .autoHeight(width: 200),
    );
    final (double plain, List<double> plainLines) = laidOut(
      text(0),
      (RenderDesignText r, Size box) => (box.height, <double>[for (final l in r.drawn.linesIn(box)) l.baseline]),
    );
    final (double spaced, List<double> spacedLines) = laidOut(
      text(16),
      (RenderDesignText r, Size box) => (box.height, <double>[for (final l in r.drawn.linesIn(box)) l.baseline]),
    );
    expect(spaced, plain + 32);
    expect(spacedLines[1] - spacedLines[0], plainLines[1] - plainLines[0] + 16);
    expect(spacedLines[2] - spacedLines[1], plainLines[2] - plainLines[1] + 16);
  });

  test('a list sets its lines in 1.5 em, its bullet centred there, its numbers ending ⅓ em before the letters', () {
    const double size = 24;
    DesignText list(TextListStyle style, {double spacing = 0}) => DesignText(
      'One\nTwo\nThree',
      typography: const DesignTypography(fontName: roboto, fontSize: size),
      paragraph: DesignParagraph(listStyle: style, listSpacing: spacing),
    );
    final FontOutlines outlines = DesignFonts.of(roboto)!.outlines!;
    double advance(int glyph) => outlines.advance(glyph) * size / outlines.unitsPerEm;
    laidOut(list(.bulleted), (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      final List<MarkerGlyph> markers = render.drawn.markersIn(box);
      expect(lines.first.x, closeTo(1.5 * size, 0.01));
      expect(markers, hasLength(3));
      expect(markers.first.glyph, outlines.glyphOf(0x2022));
      expect(markers.first.at.dx + advance(markers.first.glyph) / 2, closeTo(0.75 * size, 0.01));
      expect(markers.first.at.dy, lines.first.baseline);
    });
    laidOut(list(.numbered), (RenderDesignText render, Size box) {
      final List<MarkerGlyph> markers = render.drawn.markersIn(box);
      // "1." "2." "3.": two glyphs each, the full stop ending a third of an em before the letters.
      expect(markers, hasLength(6));
      expect(markers[1].at.dx + advance(markers[1].glyph), closeTo(1.5 * size - size / 3, 0.01));
    });
    final double plain = laidOut(list(.bulleted), (RenderDesignText r, Size box) => box.height);
    final double spaced = laidOut(list(.bulleted, spacing: 10), (RenderDesignText r, Size box) => box.height);
    expect(spaced, plain + 20, reason: 'list spacing between the three items');
  });

  test('a list\'s lines wrap in the box less their indent', () {
    final DesignText text = const DesignText(
      'A bulleted line that wraps over two lines.',
      typography: DesignTypography(fontName: roboto, fontSize: 20),
      paragraph: DesignParagraph(listStyle: .bulleted),
      resizing: .autoHeight(width: 180),
    );
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      expect(lines.length, greaterThan(1));
      expect(lines.every((l) => (l.x - 30).abs() < 0.01), isTrue, reason: 'every line set in, not just the first');
      expect(render.drawn.markersIn(box), hasLength(1), reason: 'one item, one bullet');
    });
  });

  test('right to left, "Hello world!" starts with its "!" at the left, still left-aligned; a list\'s bullet follows '
      'the letters, centred in the indent after them (Inter 24)', () {
    const double size = 24;
    const String hello = 'Hello world!';
    DesignText text(ParagraphDirection direction, {TextListStyle list = .none}) => DesignText(
      hello,
      typography: const DesignTypography(fontName: roboto, fontSize: size),
      paragraph: DesignParagraph(textDirection: direction, listStyle: list),
      resizing: const .autoHeight(width: 200),
    );
    final FontOutlines outlines = DesignFonts.of(roboto)!.outlines!;
    double advance(int glyph) => outlines.advance(glyph) * size / outlines.unitsPerEm;
    Map<String, double> xs(RenderDesignText render, Size box) => <String, double>{
      for (final g in render.drawn.glyphsIn(box)) hello[g.character]: g.at.dx,
    };
    final double h = laidOut(text(.leftToRight), (RenderDesignText r, Size box) => xs(r, box)['H']!);
    laidOut(text(.rightToLeft), (RenderDesignText render, Size box) {
      final Map<String, double> at = xs(render, box);
      expect(at['!'], closeTo(h, 0.5), reason: 'the "!" where the H stands left to right');
      expect(at['H'], greaterThan(at['!']!));
    });
    laidOut(text(.auto), (RenderDesignText render, Size box) {
      expect(xs(render, box)['H'], h, reason: 'latin letters run left to right on their own');
    });
    laidOut(text(.rightToLeft, list: .bulleted), (RenderDesignText render, Size box) {
      final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(box);
      final double end = glyphs.map((g) => g.at.dx + advance(g.glyph)).reduce((double a, double b) => a > b ? a : b);
      final MarkerGlyph bullet = render.drawn.markersIn(box).single;
      expect(glyphs.map((g) => g.at.dx).reduce((double a, double b) => a < b ? a : b), closeTo(h, 0.5));
      expect(bullet.at.dx + advance(bullet.glyph) / 2, closeTo(end + 0.75 * size, 0.01));
    });
  });

  for (final (String script, String text, bool rtl) in <(String, String, bool)>[
    ('Hebrew', 'ש!', true),
    ('Arabic', 'ع!', true),
    ('Syriac', 'ܐ!', true),
    ('Thaana', 'ހ!', true),
    ("N'Ko", 'ߊ!', true),
    ('Samaritan', 'ࠀ!', true),
    ('Mandaic', 'ࡀ!', true),
    ('Adlam', '𞤀!', true),
    ('digits before Hebrew', '123 ש!', true),
    ('RLM before Latin', '\u200FA!', true),
    ('LRM before Hebrew', '\u200Eש!', false),
    ('opening quote before Latin', '“A!', false),
    ('emoji before Hebrew', '😀ש!', true),
  ]) {
    test('Auto direction for $script', () {
      laidOut(
        DesignText(text, typography: const DesignTypography(fontName: roboto, fontSize: 24)),
        (RenderDesignText render, Size box) => expect(render.rightToLeftAt(0), rtl),
      );
    });
  }

  test('right to left, a caret stands where the letter after it starts in its own direction, at the end at the left; '
      'a selection is a box for each stretch drawn side by side', () {
    laidOut(
      const DesignText(
        'Hello world!',
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(textDirection: .rightToLeft),
      ),
      (RenderDesignText render, Size box) {
        final double h = render.drawn.glyphsIn(box).first.at.dx;
        expect(render.drawn.caretIn(box, 0).left, closeTo(h, 0.01), reason: 'left of the H');
        expect(render.drawn.caretIn(box, 11).left, closeTo(h, 0.01), reason: 'right of the "!", before it');
        expect(render.drawn.caretIn(box, 12).left, 0, reason: 'the end, at the line\'s left');
        expect(
          render.drawn.selectionIn(box, 10, 12),
          hasLength(2),
          reason: '"d!": the "!" at the left, the d at the right',
        );
        expect(render.drawn.selectionIn(box, 0, 5), hasLength(1));
        expect(render.rightToLeftAt(4), isTrue);
      },
    );
    laidOut(const DesignText('One\nTwo', typography: DesignTypography(fontName: roboto, fontSize: 24)), (
      RenderDesignText render,
      Size box,
    ) {
      expect(render.rightToLeftAt(5), isFalse);
    });
  });

  test('each paragraph runs its own way: a line breaking one right to left takes no room at its left, and one of '
      'each way in a text keeps its letters, list marker and caret to its own direction', () {
    Map<int, double> xs(RenderDesignText render, Size box) => <int, double>{
      for (final g in render.drawn.glyphsIn(box)) g.character: g.at.dx,
    };
    laidOut(
      const DesignText(
        'One!\nTwo!',
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(textDirection: .rightToLeft),
      ),
      (RenderDesignText render, Size box) {
        final Map<int, double> at = xs(render, box);
        expect(at[3], closeTo(at[8]!, 0.05), reason: 'each "!" at the left, the first line\'s too');
      },
    );
    laidOut(
      const DesignText.segments(
        <StyledTextSegment>[
          StyledTextSegment('One!\n'),
          StyledTextSegment('Two!', paragraph: DesignParagraph(textDirection: .rightToLeft)),
        ],
        typography: DesignTypography(fontName: roboto, fontSize: 24),
        paragraph: DesignParagraph(listStyle: .bulleted),
      ),
      (RenderDesignText render, Size box) {
        final Map<int, double> at = xs(render, box);
        expect(at[0], closeTo(36, 0.05), reason: '"One!" set in on its left');
        expect(at[3]!, greaterThan(at[2]!));
        expect(at[8]!, lessThan(at[5]!), reason: '"Two!" drawn "!Two"');
        expect(at[8]!, closeTo(0, 0.5), reason: 'from the left, its indent on its right');
        final List<MarkerGlyph> markers = render.drawn.markersIn(box);
        expect(markers.first.at.dx, lessThan(at[0]!), reason: '"One!"\'s bullet before it');
        expect(markers.last.at.dx, greaterThan(at[7]!), reason: '"Two!"\'s after it');
        expect(render.drawn.caretIn(box, 9).left, closeTo(0, 0.5), reason: 'its end at its left');
        expect(render.drawn.caretIn(box, 4).left, greaterThan(at[3]!), reason: '"One!"\'s end at its right');
      },
    );
  });

  test(
    'a paragraph running right to left sets its first line in on its right, in a text running left to right too',
    () {
      double firstOf(List<StyledTextSegment> segments) {
        final RenderDesignText render = DesignText.segments(
          segments,
          typography: const DesignTypography(fontName: roboto, fontSize: 24),
          resizing: const .fixedSize(width: 200, height: 80),
        ).toRenderObject();
        try {
          final Size box = (render..layout(const BoxConstraints(), parentUsesSize: true)).size;
          return render.drawn.glyphsIn(box).where((g) => g.character >= 4).map((g) => g.at.dx).reduce(math.min);
        } finally {
          render.dispose();
        }
      }

      const StyledTextSegment one = StyledTextSegment('One\n');
      expect(
        firstOf(<StyledTextSegment>[
          one,
          const StyledTextSegment('Two!', paragraph: DesignParagraph(textDirection: .rightToLeft, paragraphIndent: 30)),
        ]),
        closeTo(
          firstOf(<StyledTextSegment>[
            one,
            const StyledTextSegment('Two!', paragraph: DesignParagraph(textDirection: .rightToLeft)),
          ]),
          0.01,
        ),
      );
    },
  );

  test('a paragraph starting with Hebrew or Arabic runs right to left on its own', () {
    final RenderDesignText render = const DesignText(
      '\u05e9 Hello!',
      typography: DesignTypography(fontName: roboto, fontSize: 24),
    ).toRenderObject();
    try {
      final Size box = (render..layout(const BoxConstraints(), parentUsesSize: true)).size;
      expect(render.drawn.linesIn(box).single.x, greaterThan(box.width / 2), reason: 'the shin, first, at the right');
    } finally {
      render.dispose();
    }
  });

  test('the shaper applies a number style asked for: tabular figures', () {
    final LoadedFont font = DesignFonts.of(roboto)!;
    final FontOutlines outlines = font.outlines!;
    const Map<String, bool> lining = <String, bool>{'lnum': true, 'tnum': true};
    final List<double> plain = <double>[for (final g in font.shaper!.shape('1')) outlines.advance(g.glyph)];
    final List<double> tabular = <double>[
      for (final g in font.shaper!.shape('1', features: lining)) outlines.advance(g.glyph),
    ];
    final double zero = outlines.advance(font.shaper!.shape('0', features: lining).single.glyph);
    expect(tabular.single, zero, reason: 'a tabular one is as wide as a tabular zero');
    expect(plain, hasLength(1));
  });
}
