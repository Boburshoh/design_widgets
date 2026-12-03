// Follows HarfBuzz's font-aware Unicode normalization; see NOTICE.

part of 'font_shaping.dart';

final RegExp _markCategory = RegExp(r'\p{M}', unicode: true);

bool _isMark(int code) => code >= 0x0300 && _markCategory.hasMatch(String.fromCharCode(code));

bool _isVariationSelector(int code) => code >= 0xFE00 && code <= 0xFE0F || code >= 0xE0100 && code <= 0xE01EF;

bool _joinerBlocks(List<_ShapingCharacter> characters, int index) {
  if (index == 0 || index == characters.length - 1) return true;
  final int after = _modifiedCombiningClass(characters[index + 1].code);
  return after != 0 && _modifiedCombiningClass(characters[index - 1].code) > after;
}

List<_ShapingCharacter> _normalizeMarks(List<_ShapingCharacter> raw, FontOutlines font) {
  if (raw.every((character) => character.code < 0x00C0)) return raw;
  final List<_ShapingCharacter> decomposed = <_ShapingCharacter>[];
  for (int start = 0; start < raw.length;) {
    int end = start + 1;
    while (end < raw.length && _isMark(raw[end].code)) {
      end++;
    }
    final bool simple = end - start == 1;
    final Iterable<_ShapingCharacter> cluster = raw.getRange(start, end);
    final bool hasSelector = !simple && cluster.any((character) => _isVariationSelector(character.code));
    for (final _ShapingCharacter character in cluster) {
      if (hasSelector || !_decomposeMark(character, font, decomposed, shortest: simple)) decomposed.add(character);
    }
    start = end;
  }
  _orderMarks(decomposed);
  _orderArabicMarks(decomposed);
  return _composeMarks(decomposed, font);
}

// The existing composition pairs also supply decompositions added after the local generator's version.
final Map<int, (int, int)> _recentDecompositions = <int, (int, int)>{
  for (final MapEntry<int, (String, String)> row in _canonicalCompositions.entries)
    for (final (int index, int value) in row.value.$2.runes.indexed)
      if (!_unicodeDecompositions.containsKey(value)) value: (row.value.$1.runes.elementAt(index), row.key),
};

bool _decomposeMark(
  _ShapingCharacter character,
  FontOutlines font,
  List<_ShapingCharacter> out, {
  required bool shortest,
}) {
  final int code = character.code, cluster = character.cluster;
  final (int, int)? pair = _unicodeDecompositions[code] ?? _recentDecompositions[code];
  if (pair == null || shortest && font.glyphOf(code) != 0) return false;
  final (int first, int second) = pair;
  if (second != 0 && font.glyphOf(second) == 0) return false;
  final _ShapingCharacter base = (code: first, cluster: cluster);
  final bool hasBase = font.glyphOf(first) != 0;
  if (shortest && hasBase) {
    out.add(base);
  } else if (!_decomposeMark(base, font, out, shortest: shortest)) {
    if (!hasBase) return false;
    out.add(base);
  }
  if (second != 0) out.add((code: second, cluster: cluster));
  return true;
}

int _combiningClass(int code) {
  int low = 0, high = _combiningClassRanges.length;
  while (low < high) {
    final int middle = (low + high) >> 1;
    final (int first, int last, int value) = _combiningClassRanges[middle];
    if (code < first) {
      high = middle;
    } else if (code > last) {
      low = middle + 1;
    } else {
      return value;
    }
  }
  return 0;
}

const List<int> _hebrewCombiningOrder = <int>[22, 15, 16, 17, 23, 18, 19, 20, 21, 14, 24, 12, 25, 13, 10, 11, 26];

int _modifiedCombiningClass(int code) => switch (code) {
  < 0x0300 => 0,
  0x1A60 || 0x0FC6 => 254,
  0x0F39 => 127,
  _ => switch (_combiningClass(code)) {
    final int value when value >= 10 && value <= 26 => _hebrewCombiningOrder[value - 10],
    final int value when value >= 27 && value <= 32 => value + 1,
    33 => 27,
    84 => 4,
    91 => 5,
    103 => 3,
    130 => 132,
    132 => 131,
    final int value => value,
  },
};

void _orderMarks(List<_ShapingCharacter> source) {
  for (int start = 0; start < source.length;) {
    if (_modifiedCombiningClass(source[start].code) == 0) {
      start++;
      continue;
    }
    int end = start + 1;
    while (end < source.length && _modifiedCombiningClass(source[end].code) != 0) {
      end++;
    }
    if (end - start <= 32) {
      _sortMarks(source, start, end);
      _placeVowelAccent(source, start, end);
    }
    start = end;
  }
}

// A below accent between two vowels attaches next to the first vowel. The two reordered marks share a cluster.
void _placeVowelAccent(List<_ShapingCharacter> source, int start, int end) {
  for (int i = start + 2; i < end; i++) {
    final int vowel = _modifiedCombiningClass(source[i - 2].code);
    final int following = _modifiedCombiningClass(source[i - 1].code);
    final int accent = _modifiedCombiningClass(source[i].code);
    if ((vowel == 20 || vowel == 21) && (following == 22 || following == 23) && (accent == 25 || accent == 220)) {
      _mergeMarkClusters(source, i - 1, i + 1);
      final _ShapingCharacter mark = source[i];
      source[i] = source[i - 1];
      source[i - 1] = mark;
      break;
    }
  }
}

void _sortMarks(List<_ShapingCharacter> source, int first, int end) {
  for (int i = first + 1; i < end; i++) {
    final int order = _modifiedCombiningClass(source[i].code);
    int destination = i;
    while (destination > first && _modifiedCombiningClass(source[destination - 1].code) > order) {
      destination--;
    }
    if (destination == i) continue;
    _mergeMarkClusters(source, destination, i + 1);
    final _ShapingCharacter moved = source[i];
    source.setRange(destination + 1, i + 1, source, destination);
    source[destination] = moved;
  }
}

int _mergeMarkClusters(List<_ShapingCharacter> source, int first, int end) {
  int cluster = source[first].cluster;
  for (int i = first + 1; i < end; i++) {
    if (source[i].cluster < cluster) cluster = source[i].cluster;
  }
  final int before = source[first].cluster, after = source[end - 1].cluster;
  while (first > 0 && source[first - 1].cluster == before) {
    first--;
  }
  while (end < source.length && source[end].cluster == after) {
    end++;
  }
  for (int i = first; i < end; i++) {
    source[i] = (code: source[i].code, cluster: cluster);
  }
  return cluster;
}

List<_ShapingCharacter> _composeMarks(List<_ShapingCharacter> source, FontOutlines font) {
  final List<_ShapingCharacter> out = <_ShapingCharacter>[];
  int starter = 0;
  for (int i = 0; i < source.length; i++) {
    final _ShapingCharacter current = source[i];
    final int order = _modifiedCombiningClass(current.code);
    int? composed;
    if (out.isNotEmpty) {
      final bool unblocked = starter == out.length - 1 || _modifiedCombiningClass(out.last.code) < order;
      if (_isMark(current.code) && unblocked) {
        composed = _canonicalPair(out[starter].code, current.code);
      } else if (starter == out.length - 1) {
        composed = _hangulPair(out[starter].code, current.code);
      }
    }
    out.add(current);
    if (composed != null && font.glyphOf(composed) != 0) {
      final int cluster = _mergeMarkClusters(out, starter, out.length);
      out.removeLast();
      out[starter] = (code: composed, cluster: cluster);
      for (int next = i + 1; next < source.length && source[next].cluster == current.cluster; next++) {
        source[next] = (code: source[next].code, cluster: cluster);
      }
    } else if (order == 0) {
      starter = out.length - 1;
    }
  }
  return out;
}
