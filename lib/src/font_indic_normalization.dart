// Follows HarfBuzz's Indic normalization and vowel constraints; see NOTICE.

part of 'font_shaping.dart';

final RegExp _indicMark = RegExp(r'\p{M}', unicode: true);

const Map<int, int> _excludedNuktaCompositions = <int, int>{
  0x0958: 0x0915,
  0x0959: 0x0916,
  0x095A: 0x0917,
  0x095B: 0x091C,
  0x095C: 0x0921,
  0x095D: 0x0922,
  0x095E: 0x092B,
  0x095F: 0x092F,
  0x09DF: 0x09AF,
};

List<_ShapingCharacter> _normalizeIndic(
  List<_ShapingCharacter> source,
  FontOutlines font,
  bool Function(int code) usesIndic, {
  required bool mergeGraphemes,
}) {
  final List<_ShapingCharacter> normalized = <_ShapingCharacter>[];
  bool previousWasConstrained = false;
  for (final (int index, (:int code, :int cluster)) in source.indexed) {
    final bool native = usesIndic(code);
    final bool attached =
        mergeGraphemes && (code == 0x200D || native && _indicMark.hasMatch(String.fromCharCode(code)));
    final int origin = attached ? normalized.lastOrNull?.cluster ?? cluster : cluster;
    final int previous = index == 0 ? 0 : source[index - 1].code;
    final bool invalidVowel =
        !previousWasConstrained &&
        native &&
        (_constrainedVowels[previous]?.contains(code) == true ||
            code == 0x0907 && previous == 0x094D && index > 1 && source[index - 2].code == 0x0930);
    if (invalidVowel) normalized.add((code: 0x25CC, cluster: origin));
    previousWasConstrained = invalidVowel;
    final List<int>? parts = native ? _indicParts(code) : null;
    if (parts != null && parts.every((int part) => font.glyphOf(part) != 0)) {
      normalized.addAll(parts.map((int part) => (code: part, cluster: origin)));
    } else {
      normalized.add((code: code, cluster: origin));
    }
  }
  _orderIndicMarks(normalized, mergeGraphemes: mergeGraphemes);
  return normalized;
}

List<int>? _indicParts(int code) {
  final int? base = _excludedNuktaCompositions[code];
  if (base != null) return <int>[base, code == 0x09DF ? 0x09BC : 0x093C];
  return indicVowelParts(code);
}

const Map<int, Set<int>> _constrainedVowels = <int, Set<int>>{
  0x0905: <int>{0x093A, 0x093B, 0x093E, 0x0945, 0x0946, 0x0949, 0x094A, 0x094B, 0x094C, 0x094F, 0x0956, 0x0957},
  0x0906: <int>{0x093A, 0x0945, 0x0946, 0x0947, 0x0948},
  0x0909: <int>{0x0941},
  0x090F: <int>{0x0945, 0x0946, 0x0947},
  0x0985: <int>{0x09BE},
  0x098B: <int>{0x09C3},
  0x098C: <int>{0x09E2},
  0x0A85: <int>{0x0ABE, 0x0AC5, 0x0AC7, 0x0AC8, 0x0AC9, 0x0ACB, 0x0ACC},
  0x0AC5: <int>{0x0ABE},
  0x0B85: <int>{0x0BC2},
  0x0C12: <int>{0x0C4C, 0x0C55},
  0x0C3F: <int>{0x0C55},
  0x0C46: <int>{0x0C55},
  0x0C4A: <int>{0x0C55},
  0x0C89: <int>{0x0CBE},
  0x0C8B: <int>{0x0CBE},
  0x0C92: <int>{0x0CCC},
  0x0D07: <int>{0x0D57},
  0x0D09: <int>{0x0D57},
  0x0D0E: <int>{0x0D46},
  0x0D12: <int>{0x0D3E, 0x0D57},
};

// Stable canonical ordering of adjacent marks. A zero class starts a new group.
void _orderIndicMarks(List<_ShapingCharacter> source, {required bool mergeGraphemes}) {
  for (int i = 1; i < source.length; i++) {
    final _ShapingCharacter current = source[i];
    final int order = _indicCombiningClass(current.code);
    if (order == 0) continue;
    int at = i;
    while (at > 0 && _indicCombiningClass(source[at - 1].code) > order) {
      source[at] = source[at - 1];
      at--;
    }
    source[at] = current;
    if (!mergeGraphemes && at < i) {
      final int cluster = source[at + 1].cluster;
      while (at > 0 && source[at - 1].cluster == cluster) {
        at--;
      }
      for (; at <= i; at++) {
        source[at] = (code: source[at].code, cluster: cluster);
      }
    }
  }
}

int _indicCombiningClass(int code) => switch (code) {
  0x1CD4 || >= 0x1CE2 && <= 0x1CE8 => 1,
  // Telugu length marks precede nukta and virama in the shaper's combining order.
  0x0C55 => 4,
  0x0C56 => 5,
  0x093C || 0x09BC || 0x0ABC || 0x0C3C || 0x0CBC => 7,
  0x094D || 0x09CD || 0x0ACD || 0x0BCD || 0x0C4D || 0x0CCD || 0x0D3B || 0x0D3C || 0x0D4D || 0x17D2 => 9,
  0x0952 || >= 0x1CD5 && <= 0x1CD9 || >= 0x1CDC && <= 0x1CDF || 0x1CED => 220,
  0x0951 ||
  0x0953 ||
  0x0954 ||
  0x09FE ||
  0x17DD ||
  >= 0x1CD0 && <= 0x1CD2 ||
  0x1CDA ||
  0x1CDB ||
  0x1CE0 ||
  0x1CF4 ||
  0x1CF8 ||
  0x1CF9 ||
  >= 0xA8E0 && <= 0xA8F1 => 230,
  _ => 0,
};
