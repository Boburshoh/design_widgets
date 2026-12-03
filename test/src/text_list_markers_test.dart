import 'dart:ui' show TextDirection;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show DrawnText, DrawnTextLine, FontOutlines, RenderDesignText;
import 'package:design_widgets/src/list_markers.dart';
import 'package:design_widgets/src/text_paragraphs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A list's numbering, as `TextListStyle.numbered` says: "1, 2, 3 at the first depth, a, b, c at the second, i, ii,
/// iii at the third, then again". The expected values were read from the text's drawing before its numbering moved
/// out of it (2026-11-13).
void main() {
  const FontName flex = FontName('Roboto Flex', 'Regular');
  const double width = 200, size = 24;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('RobotoFlex-VF.ttf');
  });

  void withLayout(DesignText text, void Function(RenderDesignText) check) {
    final RenderDesignText render = text.toRenderObject();
    try {
      render.layout(const BoxConstraints());
      check(render);
    } finally {
      render.dispose();
    }
  }

  DesignText rtlList(String text, HorizontalTextAlign align, {bool hanging = true}) => DesignText(
    text,
    typography: const DesignTypography(fontName: flex, fontSize: size),
    alignment: TextAlignment(horizontal: align),
    paragraph: const DesignParagraph(listStyle: .numbered, textDirection: .rightToLeft),
    hangingLists: hanging,
    resizing: const TextResizing.autoHeight(width: width),
  );

  for (final (HorizontalTextAlign align, double letters, double marker) in <(HorizontalTextAlign, double, double)>[
    (.left, 0, 100.00007629394531),
    (.right, 108.546875, 208.5469512939453),
    (.center, 54.2734375, 154.2735137939453),
  ]) {
    test('a hanging number follows the letters of a ${align.name}-aligned right-to-left item', () {
      withLayout(rtlList('One item', align), (RenderDesignText render) {
        final DrawnText drawn = render.drawn;
        expect(drawn.linesIn(render.size).single.x, closeTo(letters, 0.001));
        expect(drawn.markersIn(render.size).first.at.dx, closeTo(marker, 0.001));
      });
    });
  }

  test('hanging right-to-left numbers keep the step at ten items and the digits in order', () {
    withLayout(rtlList(List<String>.filled(10, 'One item').join('\n'), .right), (RenderDesignText render) {
      final DrawnText drawn = render.drawn;
      final List<MarkerGlyph> markers = drawn.markersIn(render.size);
      final FontOutlines outlines = drawn.letterStyleAt().outlines!;
      expect(markers.first.at.dx, closeTo(208.5469512939453, 0.001));
      expect(markers.skip(18).map((MarkerGlyph m) => m.glyph), '.10'.runes.map(outlines.glyphOf));
      for (final MarkerGlyph marker in markers) {
        final double inkRight =
            marker.at.dx + outlines.outline(marker.glyph).getBounds().right * size / outlines.unitsPerEm;
        expect(render.paintBounds.right, greaterThan(inkRight));
      }
    });
  });

  test('right-to-left numbers keep their digits in order with hanging lists off', () {
    withLayout(rtlList(List<String>.filled(10, 'One item').join('\n'), .right, hanging: false), (
      RenderDesignText render,
    ) {
      final DrawnText drawn = render.drawn;
      final List<MarkerGlyph> markers = drawn.markersIn(render.size);
      final FontOutlines outlines = drawn.letterStyleAt().outlines!;
      double advance(int glyph) => outlines.advance(glyph) * size / outlines.unitsPerEm;
      // The extra indent uses the advance of the glyph at the code point of zero.
      final int digitStepGlyph = '0'.codeUnitAt(0);
      final double markerEnd = width - size / 3 - advance(digitStepGlyph);
      final List<DrawnTextLine> lines = drawn.linesIn(render.size);
      for (final (DrawnTextLine line, String label) in [(lines.first, '.1'), (lines.last, '.10')]) {
        final List<MarkerGlyph> placed = markers.where((MarkerGlyph marker) => marker.at.dy == line.baseline).toList()
          ..sort((MarkerGlyph a, MarkerGlyph b) => a.at.dx.compareTo(b.at.dx));
        expect(placed.map((MarkerGlyph marker) => marker.glyph), label.runes.map(outlines.glyphOf));
        final int last = placed.last.glyph;
        final double digitWidth = advance(last) + outlines.gridAdvanceDelta(last) * size / outlines.unitsPerEm;
        expect(placed.last.at.dx + digitWidth, closeTo(markerEnd, 0.01));
      }
    });
  });

  test('selecting the first letter of a wrapped hanging item highlights only its own line', () {
    withLayout(rtlList('One item One item One item', .right), (RenderDesignText render) {
      final DrawnText drawn = render.drawn;
      final int start = drawn.linesIn(render.size)[1].start;
      expect(drawn.selectionIn(render.size, start, start + 1), hasLength(1));
    });
  });

  test('mixed hanging lists keep both markers on the side of the first paragraph', () {
    const DesignText text = DesignText.segments(
      <StyledTextSegment>[
        StyledTextSegment('One item\n', paragraph: DesignParagraph(textDirection: .leftToRight)),
        StyledTextSegment('One item', paragraph: DesignParagraph(textDirection: .rightToLeft)),
      ],
      typography: DesignTypography(fontName: flex, fontSize: size),
      paragraph: DesignParagraph(listStyle: .numbered),
      hangingLists: true,
      resizing: TextResizing.autoHeight(width: width),
    );
    withLayout(text, (RenderDesignText render) {
      final DrawnText drawn = render.drawn;
      expect(render.rightToLeftAt(0), isFalse);
      expect(render.rightToLeftAt(9), isTrue);
      expect(drawn.markersIn(render.size).where((MarkerGlyph m) => m.at.dx >= 0), isEmpty);
    });
  });

  test('a numbered list counts 1, a, i by depth, then again from the fourth', () {
    const List<int> counts = <int>[1, 2, 3, 4, 9, 10, 14, 26, 27, 40, 52, 53, 90, 702, 703, 1994, 3999];
    const List<String> numbers = <String>[
      '1', '2', '3', '4', '9', '10', '14', '26', '27', '40', '52', '53', '90', '702', '703', '1994', '3999', //
    ];
    const List<String> letters = <String>[
      'a', 'b', 'c', 'd', 'i', 'j', 'n', 'z', 'aa', 'an', 'az', 'ba', 'cl', 'zz', 'aaa', 'bxr', 'ewu', //
    ];
    const List<String> numerals = <String>[
      'i', 'ii', 'iii', 'iv', 'ix', 'x', 'xiv', 'xxvi', 'xxvii', 'xl', 'lii', 'liii', 'xc', 'dccii', 'dcciii', //
      'mcmxciv', 'mmmcmxcix',
    ];
    expect(<String>[for (final int c in counts) listCount(c, 1)], numbers);
    expect(<String>[for (final int c in counts) listCount(c, 2)], letters);
    expect(<String>[for (final int c in counts) listCount(c, 3)], numerals);
    expect(<String>[for (final int c in counts) listCount(c, 4)], numbers);
    expect(<String>[for (final int c in counts) listCount(c, 5)], letters);
  });

  test('an item counts on from the last at its depth, unless a shallower one, a plain paragraph or the other list '
      'came between', () {
    TextParagraphStyle item(TextListStyle list, int level) =>
        TextParagraphStyle(list: list, level: level, spacing: 0, indent: 0, direction: TextDirection.ltr);
    expect(
      listMarkers(<TextParagraphStyle>[
        item(.numbered, 1),
        item(.numbered, 1),
        item(.numbered, 2),
        item(.numbered, 2),
        item(.numbered, 3),
        item(.numbered, 1),
        item(.numbered, 2),
        item(.bulleted, 2),
        item(.numbered, 2),
        TextParagraphStyle.plain,
        item(.numbered, 1),
        item(.numbered, 4),
        item(.numbered, 5),
        item(.numbered, 5),
        item(.numbered, 3),
        item(.numbered, 4),
      ]).map((ListMarker? marker) => marker?.text),
      <String?>['1.', '2.', 'a.', 'b.', 'i.', '3.', 'a.', '•', 'a.', null, '1.', '1.', 'a.', 'b.', 'i.', '1.'],
    );
  });

  test("each paragraph takes its segment's list and depth, an item's list spacing parting it from the next item", () {
    final List<TextParagraphStyle> styles = paragraphStylesOf('One\nTwo\nThree\nPlain', const <StyledTextSegment>[
      StyledTextSegment('One\n'),
      StyledTextSegment('Two\n', paragraph: DesignParagraph(indentation: 3)),
      StyledTextSegment('Three\n', paragraph: DesignParagraph(indentation: 1)),
      StyledTextSegment('Plain', paragraph: DesignParagraph(listStyle: .none, paragraphIndent: 12)),
    ], const DesignParagraph(listStyle: .numbered, listSpacing: 4, paragraphSpacing: 9));
    expect(<int>[for (final TextParagraphStyle s in styles) s.level], <int>[1, 3, 1, 0]);
    expect(<double>[for (final TextParagraphStyle s in styles) s.spacing], <double>[4, 4, 9, 9]);
    expect(<double>[for (final TextParagraphStyle s in styles) s.indent], <double>[0, 0, 0, 12]);
  });
}
