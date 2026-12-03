import 'dart:ui' show Paint;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/text_hanging.dart';
import 'package:design_widgets/src/text_line_breaking.dart';
import 'package:design_widgets/src/text_line_layout.dart';
import 'package:design_widgets/src/text_paragraph_pool.dart';
import 'package:design_widgets/src/text_paragraphs.dart';
import 'package:design_widgets/src/text_pieces.dart';
import 'package:design_widgets/src/text_runs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the line breaker returns equal values for the same width', () {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    const String text = 'one two three four';
    final TextRuns runs = TextRuns.resolve(
      fonts: fonts,
      text: text,
      segments: const <StyledTextSegment>[],
      style: TypesetStyle.of(const DesignTypography(fontName: FontName('Ahem', 'Regular'), fontSize: 16)),
    );
    const TypesetLayout style = TypesetLayout(
      paragraphs: <TextParagraphStyle>[TextParagraphStyle.plain],
      align: .left,
      hangingPunctuation: false,
      hangingLists: false,
      wrapStyle: .auto,
    );
    final TextParagraphs paragraphs = TextParagraphs(
      text: text,
      styles: style.paragraphs,
      font: runs.base.font,
      fontSize: runs.base.fontSize,
      hangingList: style.hangingLists,
    );
    final TextHanging hanging = TextHanging(
      fonts: fonts,
      paragraphs: paragraphs,
      font: runs.base.font,
      fontSize: runs.base.fontSize,
      letterSpacing: runs.base.letterSpacing,
      alignment: style.alignmentShare,
      hanging: style.hangingPunctuation,
    );
    final TextLineBreaker breaker = TextLineBreaker(
      runs: runs,
      paragraphs: paragraphs,
      hanging: hanging,
      pieces: TextPieces(paragraphs: paragraphs, hanging: hanging, joined: runs.joined),
      layout: style,
      measuredWith: KeyedPaint(key: #measure, paint: Paint()),
      measureWidths: (TextPieces _, TextParagraphPool _, double? _, {required bool unbounded}) =>
          const TextLineWidths(),
    );

    final TextLineLayout wide = breaker.layoutAt(500);
    final TextLineLayout narrow = breaker.layoutAt(60);
    final TextLineLayout wideAgain = breaker.layoutAt(500);
    expect(wideAgain, wide);
    expect(wideAgain.hashCode, wide.hashCode);
    expect(wide.lines, hasLength(1));
    expect(wide.lines.single.end, text.length);
    expect(narrow, isNot(wide));
    expect(narrow.lines.length, greaterThan(wide.lines.length));
  });
}
