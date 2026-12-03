import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/synthesized_position.dart';
import 'package:design_widgets/src/text_run.dart';
import 'package:design_widgets/src/text_runs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A text's runs: each segment's letters in their case, and a superscript or subscript the font has no forms for
/// synthesized. The expected values were read from the text's drawing before its runs moved out of it (2026-11-13).
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  group('letter case', () {
    StyledTextSegment segment(String characters, [TextCase? letterCase]) =>
        StyledTextSegment(characters, typography: letterCase == null ? null : DesignTypography(letterCase: letterCase));

    test('title case starts a word of a segment only where it starts one in the whole text (TextCase.apply)', () {
      expect(
        casedText('', <StyledTextSegment>[segment('hel'), segment('lo wor'), segment('ld')], .titleCase),
        'Hello World',
      );
      expect(casedText('', <StyledTextSegment>[segment('hello '), segment('world')], .titleCase), 'Hello World');
      expect(
        casedText('', <StyledTextSegment>[segment('well-'), segment('known fact')], .titleCase),
        'Well-Known Fact',
      );
      expect(
        casedText('', <StyledTextSegment>[segment('ab'), segment(''), segment('cd ef')], .titleCase),
        'Abcd Ef',
        reason: 'an empty segment leaves the word going on',
      );
      expect(
        casedText('hello-world', const <StyledTextSegment>[], .titleCase),
        'Hello-World',
        reason: 'a text of one style',
      );
    });

    test("a segment's own case over the text's", () {
      final List<StyledTextSegment> own = <StyledTextSegment>[
        segment('hello '),
        segment('big world', .uppercase),
        segment(' and more'),
      ];
      expect(casedText('', own, .titleCase), 'Hello BIG WORLD And More');
      expect(casedText('', own, .asTyped), 'hello BIG WORLD and more');
      expect(
        casedText('', <StyledTextSegment>[
          segment('one two', .lowercase),
          segment('three four', .titleCase),
        ], .uppercase),
        'one twothree Four',
        reason: 'title case after a word going on',
      );
    });

    test('a character whose capital is longer keeps its place; small capitals leave the text as typed', () {
      final List<StyledTextSegment> sharp = <StyledTextSegment>[segment('straße '), segment('ǆungla')];
      expect(casedText('', sharp, .uppercase), 'STRAßE ǄUNGLA');
      expect(casedText('', sharp, .titleCase), 'Straße Ǆungla');
      expect(casedText('', sharp, .smallCaps), 'straße ǆungla');
      expect(casedText('', sharp, .forcedSmallCaps), 'straße ǆungla');
    });
  });

  group('a superscript or subscript the font has no forms for', () {
    TextRuns runs(String text, double fontSize, NumberPosition position) => TextRuns.resolve(
      fonts: DesignFonts.registry,
      text: text,
      segments: const <StyledTextSegment>[],
      style: TypesetStyle.of(
        DesignTypography(
          fontName: roboto,
          fontSize: fontSize,
          details: TypeDetails(position: position),
        ),
      ),
    );

    test('is drawn 0.6 the size, 0.03 of that apart, a third of an em up (README, Details)', () {
      final TextRuns superscript = runs('abc', 24, .superscript);
      expect(superscript.base.fontSize, 14.399999999999999);
      expect(superscript.base.letterSpacing, 0.43199999999999994);
      expect(superscript.rise, 7.992000000000001);
      expect(superscript.base.featuresOn, isNot(contains('sups')), reason: 'its letters are the font\'s own');
      expect(superscript.base.lineHeight, runs('abc', 24, .normal).base.lineHeight, reason: 'its lines kept');
    });

    test('or a fifth of an em down', () {
      final TextRuns subscript = runs('abc', 13, .subscript);
      expect(subscript.base.fontSize, 7.8);
      expect(subscript.base.letterSpacing, 0.23399999999999999);
      expect(subscript.rise, -2.6);
    });

    test("a segment's own is synthesized for it alone, the rest at the text's size", () {
      final TextRuns mixed = TextRuns.resolve(
        fonts: DesignFonts.registry,
        text: 'E=mc ab',
        segments: const <StyledTextSegment>[
          StyledTextSegment('E=mc '),
          StyledTextSegment(
            'ab',
            typography: DesignTypography(details: TypeDetails(position: .superscript)),
          ),
        ],
        style: TypesetStyle.of(const DesignTypography(fontName: roboto, fontSize: 40)),
      );
      expect(<double>[for (final TextRun r in mixed.runs) r.fontSize], <double>[40, 24]);
      expect(<double>[for (final TextRun r in mixed.runs) r.rise], <double>[0, 13.32]);
      expect(mixed.runs.last.letterSpacing, 0.72);
    });

    test('and the synthesized lines are a size larger than the letters: SynthesizedPosition.scale', () {
      expect(14.399999999999999 / SynthesizedPosition.scale, 24);
      expect(SynthesizedPosition.rise('sups', 40), 13.32);
      expect(SynthesizedPosition.rise('subs', 40), -8);
    });
  });
}
