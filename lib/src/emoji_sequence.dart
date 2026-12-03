import 'code_point_at.dart';
import 'font_outlines.dart';

/// The share of an image glyph's em above its baseline.
const double emojiAscent = 0.93;

/// The share of an image glyph's em below its baseline.
const double emojiDescent = 0.07;

/// An image glyph replacing the characters from [start] to [end], normalized to its presentation sequence.
final class TextEmoji {
  /// An image spanning UTF-16 offsets [start] to [end], with its presentation [points].
  const TextEmoji(this.start, this.end, this.points);

  /// Its first UTF-16 offset.
  final int start;

  /// The first UTF-16 offset after it.
  final int end;

  /// Its normalized Unicode code points.
  final List<int> points;

  // Emoji image bases, including reserved pictographic points. Explicit ranges also work in engines without
  // emoji property escapes.
  static final RegExp _picture = RegExp(
    r'[\u00A9\u00AE\u203C\u2049\u2122\u2139\u2194-\u2199\u21A9-\u21AA\u231A-\u231B\u2328\u2388\u23CF'
    r'\u23E9-\u23F3\u23F8-\u23FA\u24C2\u25AA-\u25AB\u25B6\u25C0\u25FB-\u25FE\u2600-\u2605\u2607-\u2612'
    r'\u2614-\u2685\u2690-\u2705\u2708-\u2712\u2714\u2716\u271D\u2721\u2728\u2733-\u2734\u2744\u2747'
    r'\u274C\u274E\u2753-\u2755\u2757\u2763-\u2767\u2795-\u2797\u27A1\u27B0\u27BF\u2934-\u2935'
    r'\u2B05-\u2B07\u2B1B-\u2B1C\u2B50\u2B55\u3030\u303D\u3297\u3299\u{1F000}-\u{1F0FF}'
    r'\u{1F10D}-\u{1F10F}\u{1F12F}\u{1F16C}-\u{1F171}\u{1F17E}-\u{1F17F}\u{1F18E}\u{1F191}-\u{1F19A}'
    r'\u{1F1AD}-\u{1F1FF}\u{1F201}-\u{1F20F}\u{1F21A}\u{1F22F}\u{1F232}-\u{1F23A}\u{1F23C}-\u{1F23F}'
    r'\u{1F249}-\u{1F53D}\u{1F546}-\u{1F64F}\u{1F680}-\u{1F6FF}\u{1F774}-\u{1F77F}\u{1F7D5}-\u{1F7FF}'
    r'\u{1F80C}-\u{1F80F}\u{1F848}-\u{1F84F}\u{1F85A}-\u{1F85F}\u{1F888}-\u{1F88F}\u{1F8AE}-\u{1F8FF}'
    r'\u{1F90C}-\u{1F93A}\u{1F93C}-\u{1F945}\u{1F947}-\u{1FAFF}\u{1FC00}-\u{1FFFD}]',
    unicode: true,
  );

  static bool _regional(int c) => c >= 0x1F1E6 && c <= 0x1F1FF;
  static bool _modifier(int c) => c >= 0x1F3FB && c <= 0x1F3FF;
  static int _length(int c) => c > 0xFFFF ? 2 : 1;

  /// A picture only when the text's own font lacks the first character. Its own letters win over selectors.
  static TextEmoji? at(String text, int start, int end, FontOutlines outlines) {
    if (start >= end) return null;
    final int first = codePointAt(text, start);
    if (outlines.glyphOf(first) != 0 || !_picture.hasMatch(String.fromCharCode(first))) return null;
    final List<int> points = <int>[first];
    int to = start + _length(first);
    if (_regional(first)) {
      if (to < end && _regional(codePointAt(text, to))) {
        points.add(codePointAt(text, to));
        to += 2;
      }
    } else {
      void presentation() {
        if (to < end && codePointAt(text, to) == 0xFE0F) {
          points.add(0xFE0F);
          to++;
        } else if (points.last < 0x10000) {
          points.add(0xFE0F);
        }
        if (to < end && _modifier(codePointAt(text, to))) {
          points.add(codePointAt(text, to));
          to += 2;
        }
      }

      presentation();
      while (to < end &&
          codePointAt(text, to) == 0x200D &&
          to + 1 < end &&
          _picture.hasMatch(String.fromCharCode(codePointAt(text, to + 1)))) {
        points.add(0x200D);
        to++;
        final int next = codePointAt(text, to);
        points.add(next);
        to += _length(next);
        presentation();
      }
      while (to < end && codePointAt(text, to) >= 0xE0020 && codePointAt(text, to) <= 0xE007F) {
        points.add(codePointAt(text, to));
        to += 2;
      }
    }
    return TextEmoji(start, to, List<int>.unmodifiable(points));
  }

  /// Whether [text] contains an image glyph the given [outlines] do not draw.
  static bool hasAny(String text, FontOutlines? outlines) {
    if (outlines == null) return false;
    int i = 0;
    while (i < text.length) {
      if (at(text, i, text.length, outlines) != null) return true;
      i += _length(codePointAt(text, i));
    }
    return false;
  }
}
