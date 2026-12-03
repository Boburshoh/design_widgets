import 'dart:math' as math;
import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/text_wrap_rules.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// Truncation and wrap styles.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');
  const String fox = 'The quick brown fox jumps over the lazy dog again and again';
  const String design = 'Design is not just what it looks like and feels like. Design is how it works.';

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

  List<String> linesOf(DesignText text) => laidOut(text, (RenderDesignText render, Size box) {
    return <String>[
      for (final DrawnTextLine l in render.drawn.linesIn(box)) text.text.substring(l.start, l.end).trim(),
    ];
  });

  double inkRight(DrawnTextGlyph glyph, double size) {
    final FontOutlines outlines = DesignFonts.of(roboto)!.outlines!;
    return glyph.at.dx + outlines.outline(glyph.glyph).getBounds().right * size / outlines.unitsPerEm;
  }

  DesignText mixedLines(double baseSize, double firstSize, double lastSize, {double? height}) => DesignText.segments(
    <StyledTextSegment>[
      StyledTextSegment('ab\n', typography: DesignTypography(fontSize: firstSize)),
      StyledTextSegment('Ég', typography: DesignTypography(fontSize: lastSize)),
    ],
    typography: DesignTypography(fontName: roboto, fontSize: baseSize),
    resizing: height == null ? const .autoHeight(width: 300) : .fixedSize(width: 300, height: height),
    truncateText: height != null,
  );

  test('fixed-height truncation keeps a tall last run if its line fits', () {
    final double height = laidOut(mixedLines(100, 20, 40), (_, Size box) => box.height);
    laidOut(mixedLines(100, 20, 40, height: height), (RenderDesignText render, Size box) {
      expect(render.drawn.ellipsisIn(box), isNull);
      expect(render.drawn.glyphsIn(box).last.character, 4);
    });
  });

  test('fixed-height truncation cuts a short last run if its line does not fit', () {
    final double height = laidOut(mixedLines(10, 40, 20), (_, Size box) => box.height) - 6;
    laidOut(mixedLines(10, 40, 20, height: height), (RenderDesignText render, Size box) {
      expect(render.drawn.ellipsisIn(box), isNotNull);
      expect(render.drawn.glyphsIn(box).every((g) => g.character < 3), isTrue);
    });
  });

  test('mixed fixed-height text fits at the measured whole-pixel height', () {
    for (final (double first, double last, double spacing, VerticalTrim trim, double fits)
        in <(double, double, double, VerticalTrim, double)>[
          (24, 48, 0, .standard, 88),
          (48, 24, 0, .standard, 77),
          (24, 48, 12, .standard, 88),
          (24, 48, 0, .capHeightToBaseline, 83),
        ]) {
      for (final double height in <double>[fits - 1, fits]) {
        final DesignText text = DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment('Ab\n', typography: DesignTypography(fontSize: first)),
            StyledTextSegment('Eg', typography: DesignTypography(fontSize: last)),
          ],
          typography: const DesignTypography(fontName: roboto, fontSize: 24),
          paragraph: DesignParagraph(paragraphSpacing: spacing),
          resizing: .fixedSize(width: 200, height: height),
          verticalTrim: trim,
          truncateText: true,
        );
        laidOut(text, (RenderDesignText render, Size box) {
          expect(
            render.drawn.ellipsisIn(box) != null,
            height < fits,
            reason: '$first/$last, $spacing, $trim at $height',
          );
        });
      }
    }
  });

  test('truncated: max lines shown, the last ended by the font\'s ellipsis, its ink inside the box', () {
    const double size = 24;
    final DesignText text = const DesignText(
      fox,
      typography: DesignTypography(fontName: roboto, fontSize: size),
      resizing: .autoHeight(width: 200),
      truncateText: true,
      maxLines: 2,
    );
    laidOut(text, (RenderDesignText render, Size box) {
      final List<DrawnTextLine> lines = render.drawn.linesIn(box);
      expect(box.height, 2 * (lines[1].baseline - lines[0].baseline));
      final DrawnTextGlyph ellipsis = render.drawn.ellipsisIn(box)!;
      expect(ellipsis.glyph, DesignFonts.of(roboto)!.outlines!.glyphOf(0x2026));
      expect(inkRight(ellipsis, size), lessThanOrEqualTo(200));
      final List<DrawnTextGlyph> shown = render.drawn.glyphsIn(box);
      expect(shown.last.at.dx, lessThan(ellipsis.at.dx));
      expect(fox[shown.last.character], isNot(' '), reason: 'no space before the ellipsis');
      expect(shown.every((g) => g.at.dy <= ellipsis.at.dy), isTrue, reason: 'nothing past the second line');
      expect(render.drawn.glyphsIn(box, cutOff: true).length, greaterThan(shown.length));
      expect(render.drawn.linesIn(box).length, greaterThan(2), reason: 'the lines cut off are still laid out');
    });
    final DesignText all = const DesignText(
      fox,
      typography: DesignTypography(fontName: roboto, fontSize: size),
      resizing: .autoHeight(width: 200),
    );
    laidOut(all, (RenderDesignText render, Size box) => expect(render.drawn.ellipsisIn(box), isNull));
  });

  test('a fixed size shows as many lines as its height and a pixel more hold, at least one', () {
    int shown(double height) {
      final DesignText text = DesignText(
        fox,
        typography: const DesignTypography(fontName: roboto, fontSize: 24),
        resizing: .fixedSize(width: 200, height: height),
        truncateText: true,
        maxLines: 5,
      );
      return laidOut(text, (RenderDesignText render, Size box) {
        final List<DrawnTextLine> lines = render.drawn.linesIn(box);
        final double line = lines[1].baseline - lines[0].baseline;
        final DrawnTextGlyph ellipsis = render.drawn.ellipsisIn(box)!;
        return lines.indexWhere((l) => (l.baseline - ellipsis.at.dy).abs() < line / 2) + 1;
      });
    }

    expect(shown(70), 2, reason: 'a fixed size cuts at its height, whatever max lines says');
    expect(shown(55), 2);
    expect(shown(54), 1);
    expect(shown(10), 1);
  });

  test('the last line shown breaks at any letter, where the engine would wrap the word', () {
    final List<double> widths = <double>[for (double w = 150; w <= 260; w += 4) w];
    final bool anyLetter = widths.any((double width) {
      final String wrapped = linesOf(
        DesignText(
          fox,
          typography: const DesignTypography(fontName: roboto, fontSize: 24),
          resizing: .autoHeight(width: width),
        ),
      ).first;
      final String cut = linesOf(
        DesignText(
          fox,
          typography: const DesignTypography(fontName: roboto, fontSize: 24),
          resizing: .autoHeight(width: width),
          truncateText: true,
          maxLines: 1,
        ),
      ).first;
      expect(cut.startsWith(wrapped), isTrue, reason: 'at $width');
      return cut.length > wrapped.length && !cut.endsWith(' ');
    });
    expect(anyLetter, isTrue);
  });

  test('pretty and balance wrap treat tabs as gaps between words', () {
    for (final TextWrapStyle style in <TextWrapStyle>[.pretty, .balance]) {
      expect(wrapWords('a\tb aa', 0, style), const <TextRange>[
        TextRange(start: 0, end: 1),
        TextRange(start: 2, end: 3),
        TextRange(start: 4, end: 6),
      ], reason: '$style');
    }
  });

  test('balance evens out a paragraph\'s lines, as many as it wraps to; past six lines it wraps as auto', () {
    for (final double width in <double>[180, 240, 300, 380]) {
      final List<String> auto = linesOf(
        DesignText(
          design,
          typography: const DesignTypography(fontName: roboto, fontSize: 20),
          resizing: .autoHeight(width: width),
        ),
      );
      final List<String> balanced = linesOf(
        DesignText(
          design,
          typography: const DesignTypography(fontName: roboto, fontSize: 20),
          resizing: .autoHeight(width: width),
          wrapStyle: .balance,
        ),
      );
      expect(balanced.length, auto.length, reason: 'at $width');
      int longest(List<String> lines) => lines.map((String l) => l.length).reduce(math.max);
      int shortest(List<String> lines) => lines.map((String l) => l.length).reduce(math.min);
      expect(
        longest(balanced) - shortest(balanced),
        lessThanOrEqualTo(longest(auto) - shortest(auto)),
        reason: 'at $width: $balanced',
      );
    }
    final String long = List<String>.filled(6, design).join(' ');
    final DesignText narrow = DesignText(
      long,
      typography: const DesignTypography(fontName: roboto, fontSize: 20),
      resizing: const .autoHeight(width: 200),
    );
    expect(
      linesOf(
        DesignText(
          long,
          typography: const DesignTypography(fontName: roboto, fontSize: 20),
          resizing: const .autoHeight(width: 200),
          wrapStyle: .balance,
        ),
      ),
      linesOf(narrow),
    );
  });

  test('pretty leaves no last line a single word shorter than a third of the box', () {
    int changed = 0;
    for (double width = 140; width <= 420; width += 10) {
      final List<String> auto = linesOf(
        DesignText(
          design,
          typography: const DesignTypography(fontName: roboto, fontSize: 20),
          resizing: .autoHeight(width: width),
        ),
      );
      final List<String> pretty = linesOf(
        DesignText(
          design,
          typography: const DesignTypography(fontName: roboto, fontSize: 20),
          resizing: .autoHeight(width: width),
          wrapStyle: .pretty,
        ),
      );
      expect(pretty.length, auto.length, reason: 'at $width');
      if (auto.last.contains(' ')) {
        expect(pretty, auto, reason: 'at $width: a last line of two words or more stays');
      } else if (!_same(pretty, auto)) {
        changed++;
        expect(pretty.last.contains(' '), isTrue, reason: 'at $width: $pretty');
        expect(
          pretty.take(pretty.length - math.min(4, pretty.length)),
          auto.take(auto.length - math.min(4, auto.length)),
          reason: 'at $width: only the last four lines break again',
        );
      }
    }
    expect(changed, greaterThan(0));
  });
}

bool _same(List<String> a, List<String> b) =>
    a.length == b.length && a.indexed.every(((int, String) e) => b[e.$1] == e.$2);
