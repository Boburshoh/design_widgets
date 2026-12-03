import 'dart:ui' show TextRange;

import 'package:design_widgets/design_widgets.dart' show DesignFonts;
import 'package:design_widgets/src/text_hanging.dart';
import 'package:design_widgets/src/text_paragraphs.dart';
import 'package:design_widgets/src/text_pieces.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TextPieces piecesOf(String text) {
    final TextParagraphs paragraphs = TextParagraphs(
      text: text,
      styles: const <TextParagraphStyle>[TextParagraphStyle.plain],
      font: null,
      fontSize: 12,
      hangingList: false,
    );
    return TextPieces(
      paragraphs: paragraphs,
      hanging: TextHanging(
        fonts: DesignFonts.registry,
        paragraphs: paragraphs,
        font: null,
        fontSize: 12,
        letterSpacing: 0,
        alignment: 0,
        hanging: false,
      ),
      joined: const <TextRange>[],
    );
  }

  test('only a slash before digits adds a zero-width joiner', () {
    final TextPieces pieces = piecesOf('a/1 b/x');
    expect(pieces.engineText(0, 7), 'a/\u20601 b/x');
    expect(pieces.index(2), 3);
    expect(pieces.textIndex(3), 2);
    expect(pieces.of(0, 7).where((EngineTextPiece p) => p.text == TextPieces.joiner).single.spacing, 0);
  });

  test('an unforced substring keeps joiners and removes only forced breaks from its indexes', () {
    const String text = 'a/123456 b/789';
    final TextPieces original = piecesOf(text);
    final TextPieces pieces = original.withBreaks(<int>[4, 9]);
    expect(original.forced, isEmpty);
    final String engine = pieces.of(0, text.length, forced: false).map((EngineTextPiece p) => p.text).join();
    for (int i = 0; i < text.length; i++) {
      expect(engine[pieces.unforcedIndexFrom(0, i)], text[i]);
    }
    final String tail = pieces.of(9, text.length, forced: false).map((EngineTextPiece p) => p.text).join();
    for (int i = 9; i < text.length; i++) {
      expect(tail[pieces.unforcedIndexFrom(9, i)], text[i]);
    }
  });
}
