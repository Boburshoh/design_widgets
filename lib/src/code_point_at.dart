/// Reads the Unicode code point starting at the UTF-16 [index] in [text].
///
/// An unpaired surrogate is returned as one code unit.
int codePointAt(String text, int index) {
  final int first = text.codeUnitAt(index);
  if (first < 0xD800 || first >= 0xDC00 || index + 1 == text.length) return first;
  final int second = text.codeUnitAt(index + 1);
  if (second < 0xDC00 || second >= 0xE000) return first;
  return 0x10000 + ((first - 0xD800) << 10) + (second - 0xDC00);
}
