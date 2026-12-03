import 'dart:ui' show TextRange;

/// The code unit that ends a line within a paragraph.
const int textLineSeparator = 0x2028;
const int _carriageReturn = 0x0D;
const int _lineFeed = 0x0A;

/// The code units that end a paragraph.
const Set<int> paragraphBreakUnits = <int>{_lineFeed, _carriageReturn};

/// The characters that end a line, including the line separator within a paragraph.
const Set<int> textLineBreaks = <int>{...paragraphBreakUnits, textLineSeparator};

/// The range of each paragraph ending. A carriage return followed by a line feed ends one paragraph.
Iterable<TextRange> textParagraphBreaks(String text) sync* {
  for (int i = 0; i < text.length; i++) {
    final int unit = text.codeUnitAt(i);
    if (!paragraphBreakUnits.contains(unit)) continue;
    final bool pair = isPairedCarriageReturn(text, i);
    yield TextRange(start: i, end: i + (pair ? 2 : 1));
    if (pair) i++;
  }
}

/// Whether the character at [index] is the carriage return of a CR LF pair.
bool isPairedCarriageReturn(String text, int index) =>
    index >= 0 &&
    index + 1 < text.length &&
    text.codeUnitAt(index) == _carriageReturn &&
    text.codeUnitAt(index + 1) == _lineFeed;

/// The end of a line before its ending, kept within the range starting at [start].
int withoutTextLineBreaks(String text, int start, int end) {
  while (end > start && textLineBreaks.contains(text.codeUnitAt(end - 1))) {
    end--;
  }
  return end;
}
