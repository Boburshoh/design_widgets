import 'dart:ui' show TextRange;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show DrawnTextGlyph, DrawnTextLine, RenderDesignText;
import 'package:design_widgets/src/text_wrap_rules.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// The wrap styles' line choice and the long-word breaking rule, apart from the engine's boxes. The README: "Pretty
/// and Balance break each paragraph on its own: Pretty only when its last line would be a single word narrower than a
/// third of the box, Balance up to six lines", and "A word too long for its line breaks at a letter, as many on each
/// line as fit, but at least three left for the next line when the word has them". The expected values were read from
/// the line breaking before these rules moved out of it (2026-11-13).
void main() {
  /// [text]'s paragraph rewrapped from the engine's [starts], each letter 10 wide and each space 4.
  List<int> rewrapped(String text, TextWrapStyle style, List<int> starts, double width, double fits) {
    final List<TextRange> words = wrapWords(text, starts.first, style);
    double across(int from, int to) =>
        <double>[for (int i = from; i < to; i++) text.codeUnitAt(i) == 0x20 ? 4 : 10]
            .fold<double>(0, (double a, double b) => a + b);
    return rewrappedBreaks(
      words: words,
      widths: <double>[for (final TextRange word in words) across(word.start, word.end)],
      gaps: <double>[for (int w = 0; w + 1 < words.length; w++) across(words[w].end, words[w + 1].start)],
      starts: starts,
      width: width,
      fits: fits,
      style: style,
    );
  }

  test('tabs wrap and set the following letters like spaces in each wrap style', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final FontName font = await addTestFont('Roboto-Regular.ttf');
    const String tabs = 'an\tant has many\ttiny feet';
    for (final (TextWrapStyle style, List<int> starts, double second) in <(TextWrapStyle, List<int>, double)>[
      (.auto, <int>[0, 11, 21], 64.6640625),
      (.pretty, <int>[0, 7, 16], 0),
      (.balance, <int>[0, 7, 16], 0),
    ]) {
      for (final String text in <String>[tabs, tabs.replaceAll('\t', ' ')]) {
        final RenderDesignText render = DesignText(
          text,
          typography: DesignTypography(fontName: font, fontSize: 24),
          resizing: const .autoHeight(width: 132),
          wrapStyle: style,
        ).toRenderObject();
        try {
          render.layout(const BoxConstraints());
          expect(render.drawn.linesIn(render.size).map((DrawnTextLine line) => line.start), starts, reason: '$style');
          final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
          // The bundled Roboto's advances on the layout grid are one unit narrower for these letter pairs.
          expect(glyphs.firstWhere((g) => g.character == 3).at.dx, closeTo(32.25, 0.001), reason: '$style');
          expect(glyphs.firstWhere((g) => g.character == 16).at.dx, closeTo(second, 0.001), reason: '$style');
        } finally {
          render.dispose();
        }
      }
    }
  });

  test('the evenest lines: the least sum of each line\'s room left, squared, none wider than fits', () {
    const List<double> gaps = <double>[5, 5, 5, 5, 5];
    expect(evenestLines(<double>[50, 40, 30, 60, 20, 45], gaps, 0, 3, 120, 130, lastCounts: true), <int>[0, 2, 4]);
    expect(evenestLines(<double>[50, 40, 30, 60, 20, 10], gaps, 2, 2, 120, 130, lastCounts: false), <int>[2, 4]);
    expect(evenestLines(<double>[150, 40], <double>[5], 0, 2, 120, 130, lastCounts: true), isNull, reason: 'too wide');
    expect(evenestLines(<double>[30, 30, 30, 30], <double>[4, 4, 4], 0, 2, 100, 100, lastCounts: true), <int>[0, 2]);
  });

  test('Balance evens out up to six lines, and keeps the engine\'s lines past them', () {
    const String text = 'one two three four five six seven eight';
    expect(rewrapped(text, .balance, <int>[0, 14, 29], 160, 161), <int>[14, 28]);
    expect(rewrapped(text, .balance, <int>[0, 4, 8, 14, 19, 24, 28, 34], 50, 51), isEmpty, reason: 'eight lines');
  });

  test('Pretty breaks the last four lines again only for a last word narrower than a third of the box', () {
    const String text = 'aaaa bbbb cccc dddd eeee ff';
    expect(rewrapped(text, .pretty, <int>[0, 10, 20, 25], 100, 101), <int>[5, 10, 20]);
    expect(rewrapped(text, .pretty, <int>[0, 10, 20], 100, 101), isEmpty, reason: 'its last line holds two words');
    expect(rewrapped(text, .pretty, <int>[0, 12, 25], 100, 101), isEmpty, reason: 'the engine broke inside a word');
    expect(rewrapped('self-made well-known x', .pretty, <int>[0, 10, 21], 110, 111), <int>[
      5,
      15,
    ], reason: 'a word ends after a hyphen');
  });

  test('a word too long for its line leaves three letters or more for the next', () {
    expect(longWordBreaks('Supercalifragilistic', <int>[0, 18], <int>[]), [(before: 18, after: 17)]);
    expect(longWordBreaks('Supercalifragilistic', <int>[0, 19], <int>[]), [(before: 19, after: 17)]);
    expect(longWordBreaks('Supercalifragilistic', <int>[0, 17], <int>[]), isEmpty, reason: 'three already');
    expect(longWordBreaks('abcd', <int>[0, 3], <int>[]), isEmpty, reason: 'too few to leave three on each line');
    expect(longWordBreaks('abcdef', <int>[0, 5], <int>[3]), isEmpty, reason: 'already broken there');
    expect(longWordBreaks('Wonderful', <int>[0, 7], <int>[5]), [(before: 7, after: 6)]);
    expect(longWordBreaks('one twothree', <int>[0, 4, 11], <int>[]), [(before: 11, after: 9)]);
    expect(longWordBreaks('word, more', <int>[0, 6], <int>[]), isEmpty, reason: 'broken at a space');
    expect(longWordBreaks('ab\u{1F600}cd\u{1F600}e', <int>[0, 8], <int>[]), [
      (before: 8, after: 5),
    ], reason: 'an emoji counts as one character');
  });

  test('what a too-long word leaves counts every character up to the next space, a hyphen and what follows too', () {
    expect(longWordBreaks('xxxxxxxxxx-x', <int>[0, 5, 10], <int>[]), [(before: 10, after: 9)]);
    expect(longWordBreaks('xxxx.xxxxxx', <int>[0, 5, 10], <int>[]), [(before: 10, after: 8)]);
    expect(longWordBreaks('xxxxxxxx-xx', <int>[0, 9], <int>[]), isEmpty, reason: 'the line ends after a hyphen');
    expect(longWordBreaks('xxxxxxxx/xx', <int>[0, 9], <int>[]), isEmpty, reason: 'the line ends after a slash');
    expect(longWordBreaks('xxxxxxxx\u2014xx', <int>[0, 9], <int>[]), isEmpty, reason: 'and after a dash');
    expect(longWordBreaks('xxxxxxxx?xx', <int>[0, 9], <int>[]), isEmpty, reason: 'and after a question mark');
    expect(longWordBreaks('xxxxxxxx-12', <int>[0, 9], <int>[]), [(before: 9, after: 8)], reason: 'not before a digit');
    expect(longWordBreaks('xxxxxxxx)xx', <int>[0, 9], <int>[]), [(before: 9, after: 8)], reason: 'nor after a bracket');
  });

  test('a word too long for a line starts a line of its own, and stays there', () {
    expect(longWordStarts('ab cdefghij', <int>[0, 6], <int>[]), <int>[3], reason: 'begun after another word');
    expect(longWordStarts('ab cdefghij', <int>[0, 3, 8], <int>[]), <int>[3], reason: 'held where it wrapped');
    expect(longWordStarts('ab cdefghij', <int>[0, 3, 8], <int>[3]), isEmpty, reason: 'held already');
    expect(longWordStarts('ab-cdefghij', <int>[0, 6], <int>[]), <int>[3], reason: 'its part after a hyphen');
    expect(longWordStarts('ab.cdefghij', <int>[0, 6], <int>[]), isEmpty, reason: 'a full stop starts no word');
    expect(longWordStarts('ab--\u2014>cd', <int>[0, 5], <int>[]), isEmpty, reason: 'a line may end after a dash');
    expect(longWordStarts('cdefghij', <int>[0, 5], <int>[]), isEmpty, reason: 'the text starts with it');
    expect(longWordStarts('ab\ncdefghij', <int>[0, 3, 8], <int>[]), isEmpty, reason: 'a line break starts it');
    expect(longWordStarts('ab cdefghijklm', <int>[0, 3, 8, 11], <int>[]), <int>[
      3,
    ], reason: 'once, however often broken');
    expect(longWordStarts('ab cd efgh', <int>[0, 6], <int>[]), isEmpty, reason: 'wrapped at a space');
  });
}
