import 'dart:math' as math;

import 'font_bytes.dart';

/// The Unicode character map of a font face, searched by segment or group.
final class CharacterMap {
  CharacterMap._(this._data, this._count, this._glyphCount, this._wide) {
    if (_wide) {
      int previous = -1;
      for (int i = 0; i < _count; i++) {
        final (int first, int last, _) = _group(i);
        if (first <= previous || last < first) throw const FormatException('unordered cmap format 12 groups');
        previous = last;
      }
    } else {
      for (int i = 0; i < _count; i++) {
        final (int first, int last, _, int range) = _segment(i);
        if (range != 0 && first <= last) {
          _data.u16(_ranges + 2 * i + range + 2 * (last - first));
        }
      }
    }
  }

  /// Reads the best Unicode map in [cmap], preferring format 12, or null when neither format is present.
  static CharacterMap? read(FontBytes cmap, int glyphCount) {
    final int count = cmap.u16(2);
    int? best;
    int bestRank = 99;
    for (int i = 0; i < count; i++) {
      final int platform = cmap.u16(4 + 8 * i), encoding = cmap.u16(6 + 8 * i);
      final int offset = cmap.u32(8 + 8 * i);
      final int format = cmap.u16(offset);
      final int rank = switch ((platform, encoding, format)) {
        (3, 10, 12) || (0, 4, 12) || (0, 6, 12) => 0,
        (3, 1, 4) || (0, 3, 4) || (0, _, 4) => 1,
        _ => 99,
      };
      if (rank < bestRank) (best, bestRank) = (offset, rank);
    }
    if (best == null) return null;
    final FontBytes data = cmap.sub(best);
    final bool wide = data.u16(0) == 12;
    return CharacterMap._(data, wide ? data.u32(12) : data.u16(6) ~/ 2, glyphCount, wide);
  }

  final FontBytes _data;
  final int _count;
  final int _glyphCount;
  final bool _wide;

  static const int _ends = 14;
  int get _starts => _ends + 2 * _count + 2;
  int get _deltas => _starts + 2 * _count;
  int get _ranges => _deltas + 2 * _count;

  (int, int, int, int) _segment(int i) {
    final int at = 2 * i;
    return (
      _data.u16(_starts + at),
      math.min(_data.u16(_ends + at), 0xFFFE),
      _data.i16(_deltas + at),
      _data.u16(_ranges + at),
    );
  }

  (int, int, int) _group(int i) {
    final int at = 16 + 12 * i;
    return (_data.u32(at), _data.u32(at + 4), _data.u32(at + 8));
  }

  int _groupEnd(int first, int last, int glyph) => math.min(math.min(last, 0x10FFFF), first + _glyphCount - 1 - glyph);

  int? _segmentGlyph(int index, int codePoint, int first, int delta, int range) {
    if (range == 0) return (codePoint + delta) & 0xFFFF;
    final int glyph = _data.u16(_ranges + 2 * index + range + 2 * (codePoint - first));
    return glyph == 0 ? null : (glyph + delta) & 0xFFFF;
  }

  /// The glyph that draws [codePoint], or 0 when the map has none.
  int glyphOf(int codePoint) {
    int low = 0, high = _count - 1;
    while (low <= high) {
      final int mid = (low + high) >> 1;
      if (_wide) {
        final (int first, int last, int glyph) = _group(mid);
        if (codePoint < first) {
          high = mid - 1;
        } else if (codePoint > last) {
          low = mid + 1;
        } else {
          return codePoint <= _groupEnd(first, last, glyph) ? glyph + codePoint - first : 0;
        }
      } else {
        final (int first, int last, int delta, int range) = _segment(mid);
        if (codePoint < first) {
          high = mid - 1;
        } else if (codePoint > last) {
          low = mid + 1;
        } else {
          return _segmentGlyph(mid, codePoint, first, delta, range) ?? 0;
        }
      }
    }
    return 0;
  }

  /// The characters drawn by [glyphs], in the map's order for each glyph.
  Map<int, List<String>> lettersOf(Set<int> glyphs) {
    final Map<int, List<String>> letters = <int, List<String>>{};
    void add(int glyph, int character) => (letters[glyph] ??= <String>[]).add(String.fromCharCode(character));

    if (_wide) {
      for (int i = 0; i < _count; i++) {
        final (int first, int last, int glyph) = _group(i);
        final int end = _groupEnd(first, last, glyph);
        for (final int g in glyphs) {
          final int character = first + g - glyph;
          if (g >= glyph && character <= end) add(g, character);
        }
      }
    } else {
      for (int i = 0; i < _count; i++) {
        final (int first, int last, int delta, int range) = _segment(i);
        for (int c = first; c <= last; c++) {
          final int? g = _segmentGlyph(i, c, first, delta, range);
          if (g != null && glyphs.contains(g)) add(g, c);
        }
      }
    }
    return letters;
  }
}
