part of 'font_shaping.dart';

typedef _ShapingCharacter = ({int code, int cluster});

/// The source characters with the compositions and reordering used before font lookups.
List<_ShapingCharacter> _shapingCharacters(
  String text,
  FontOutlines font, {
  required bool Function(int code) splitIndic,
  required bool mergeGraphemes,
}) {
  final List<_ShapingCharacter> raw = _sourceCharacters(text);
  final List<_ShapingCharacter> normalized = raw.any((source) => splitIndic(source.code))
      ? _composeSyllabicRuns(_normalizeIndic(raw, font, splitIndic, mergeGraphemes: mergeGraphemes), font, splitIndic)
      : _normalizeMarks(raw, font);
  if (!normalized.any((source) => _saraAmParts.containsKey(source.code))) return normalized;
  final List<_ShapingCharacter> characters = <_ShapingCharacter>[];
  for (final _ShapingCharacter source in normalized) {
    if (_saraAmParts.containsKey(source.code)) {
      _splitSaraAm(characters, source.code, source.cluster, font);
    } else {
      characters.add(source);
    }
  }
  return characters;
}

List<_ShapingCharacter> _composeSyllabicRuns(
  List<_ShapingCharacter> source,
  FontOutlines font,
  bool Function(int code) splitIndic,
) {
  final List<_ShapingCharacter> characters = <_ShapingCharacter>[];
  for (int start = 0; start < source.length;) {
    final bool syllabic = splitIndic(source[start].code);
    int end = start + 1;
    while (end < source.length && (splitIndic(source[end].code) == syllabic || syllabic && _isMark(source[end].code))) {
      end++;
    }
    if (syllabic) {
      _recomposeSyllabicRun(source.getRange(start, end), font, characters, splitIndic);
    } else {
      characters.addAll(_normalizeMarks(source.sublist(start, end), font));
    }
    start = end;
  }
  return characters;
}

void _recomposeSyllabicRun(
  Iterable<_ShapingCharacter> source,
  FontOutlines font,
  List<_ShapingCharacter> out,
  bool Function(int code) splitIndic,
) {
  for (final (:int code, :int cluster) in source) {
    final _ShapingCharacter? previous = out.lastOrNull;
    final int? composed = previous == null
        ? null
        : splitIndic(code) && previous.code == 0x09AF && code == 0x09BC
        ? 0x09DF
        : _canonicalPair(previous.code, code);
    if (composed != null &&
        !(indicVowelParts(composed) != null && splitIndic(composed)) &&
        font.glyphOf(composed) != 0) {
      out.last = (code: composed, cluster: previous!.cluster);
    } else {
      out.add((code: code, cluster: cluster));
    }
  }
}

List<_ShapingCharacter> _sourceCharacters(String text) {
  final List<_ShapingCharacter> source = <_ShapingCharacter>[];
  int cluster = 0;
  for (final int code in text.runes) {
    source.add((code: code, cluster: cluster));
    cluster += code > 0xFFFF ? 2 : 1;
  }
  return source;
}

/// The Thai vowel that splits into a combining mark and a spacing vowel.
const int _thaiSaraAm = 0x0E33;

/// The Lao vowel that splits the same way.
const int _laoSaraAm = 0x0EB3;

/// The Nikhahit and Sara Aa of each compound vowel.
const Map<int, (int, int)> _saraAmParts = <int, (int, int)>{
  _thaiSaraAm: (0x0E4D, 0x0E32),
  _laoSaraAm: (0x0ECD, 0x0EB2),
};

/// Above-base marks that follow the Nikhahit after a compound vowel is split.
bool _aboveSaraAm(int point, int vowel) => vowel == _thaiSaraAm
    ? point == 0x0E31 || point >= 0x0E34 && point <= 0x0E37 || point >= 0x0E47 && point <= 0x0E4E
    : point == 0x0EB1 || point >= 0x0EB4 && point <= 0x0EB7 || point == 0x0EBB || point >= 0x0EC8 && point <= 0x0ECD;

void _splitSaraAm(List<_ShapingCharacter> characters, int code, int cluster, FontOutlines font) {
  final (int above, int spacing) = _saraAmParts[code]!;
  if (font.glyphOf(above) == 0 || font.glyphOf(spacing) == 0) {
    characters.add((code: code, cluster: cluster));
    return;
  }
  int from = characters.length;
  while (from > 0 && _aboveSaraAm(characters[from - 1].code, code)) {
    from--;
  }
  final int first = from == characters.length ? cluster : characters[from].cluster;
  for (int i = from; i < characters.length; i++) {
    characters[i] = (code: characters[i].code, cluster: first);
  }
  characters
    ..insert(from, (code: above, cluster: first))
    ..add((code: spacing, cluster: first));
}
