// Follows HarfBuzz's Indic syllable machine; see NOTICE.

import 'font_indic_data.dart';
import 'font_shaping_glyph.dart';

/// The kind of base and tail found by the Indic syllable grammar.
enum IndicSyllableKind {
  /// One or more linked consonants with an optional tail.
  consonant,

  /// An independent vowel with an optional conjunct and tail.
  vowel,

  /// A placeholder that can carry marks.
  standalone,

  /// A symbol with an optional suffix.
  symbol,

  /// Syllabic marks that lack a base.
  broken,

  /// A glyph outside the grammar.
  other,
}

/// Finds syllables in logical order, using half-open glyph indices.
Iterable<(int, int, IndicSyllableKind)> indicSyllables(List<ShapingGlyph> glyphs) sync* {
  final String categories = glyphs.map((ShapingGlyph glyph) => _token(glyph.category)).join();
  for (int start = 0; start < categories.length;) {
    int end = start + 1;
    IndicSyllableKind kind = categories[start] == 's' ? .other : .broken;
    for (final (IndicSyllableKind candidate, RegExp grammar) in _patterns) {
      final int? match = grammar.matchAsPrefix(categories, start)?.end;
      if (match == null || match < end || match == end && kind != .broken) continue;
      end = match;
      kind = candidate;
    }
    if (kind == .broken && _broken.matchAsPrefix(categories, start)?.end != end) kind = .other;
    yield (start, end, kind);
    start = end;
  }
}

String _token(IndicCategory category) => switch (category) {
  .consonant => 'C',
  .ra => 'R',
  .vowelIndependent => 'V',
  .nukta => 'N',
  .virama => 'H',
  .nonJoiner => 'j',
  .joiner => 'J',
  .vowelDependent => 'M',
  .syllableModifier => 'S',
  .postModifier => 's',
  .cantillationMark => 'A',
  .consonantPlaceholder => 'P',
  .dottedCircle => 'D',
  .registerShifter => 'Q',
  .postVowel => 'm',
  .consonantPrecedingRepha => 'r',
  .consonantMedial => 'c',
  .symbol => 'Y',
  .consonantWithStacker => 'T',
  _ => 'X',
};

const String _consonantModifiers = '(?:j?Q)?N{0,2}';
const String _consonant = '[CR]J?$_consonantModifiers';
const String _repha = '(?:RH|r)';
const String _halant = '[Jj]?H(?:JN?)?';
const String _matra = '[Jj]*(?:M|[Ss]?m)N?H?';
const String _signs = '(?:[Jj]?[Ss]{1,2}j?)?A*';
const String _tail = '(?:$_halant$_consonant)*c?(?:Hj|$_halant|(?:$_matra)*)$_signs';
final RegExp _broken = RegExp('$_repha?$_consonantModifiers$_tail');
final List<(IndicSyllableKind, RegExp)> _patterns = <(IndicSyllableKind, RegExp)>[
  (.consonant, RegExp('[rT]?$_consonant$_tail')),
  (.vowel, RegExp('$_repha?V$_consonantModifiers$_tail')),
  (.vowel, RegExp('$_repha?V${_consonantModifiers}J')),
  (.standalone, RegExp('(?:[rT]?P|$_repha?D)$_consonantModifiers$_tail')),
  (.symbol, RegExp('YN?$_signs')),
  (.broken, _broken),
];

/// Marks the syllables before the localized and composition substitutions.
void assignIndicSyllables(List<ShapingGlyph> glyphs, int sourceEnd) =>
    assignGlyphSyllables(glyphs, indicSyllables(glyphs), sourceEnd);

/// Attaches the ranges from a syllable grammar to the glyphs it read.
void assignGlyphSyllables(List<ShapingGlyph> glyphs, Iterable<(int, int, IndicSyllableKind)> ranges, int sourceEnd) {
  int syllable = 0;
  for (final (int start, int end, IndicSyllableKind kind) in ranges) {
    syllable++;
    final bool reorders = kind != .symbol && kind != .other;
    final (int, int)? source = reorders
        ? (glyphs[start].cluster, end < glyphs.length ? glyphs[end].cluster : sourceEnd)
        : null;
    for (int i = start; i < end; i++) {
      glyphs[i]
        ..syllable = syllable
        ..syllableSource = source
        ..brokenSyllable = kind == .broken
        ..reorders = reorders;
    }
  }
}

/// Inserts the font's dotted circle after any encoded repha in a broken syllable.
void insertIndicDottedCircles(List<ShapingGlyph> glyphs, int dottedCircle) {
  if (dottedCircle == 0 || !glyphs.any((ShapingGlyph glyph) => glyph.brokenSyllable)) return;
  final List<ShapingGlyph> result = <ShapingGlyph>[];
  for (final (int start, int end) in indicSyllableRanges(glyphs)) {
    final ShapingGlyph first = glyphs[start];
    int at = start;
    if (first.brokenSyllable) {
      while (at < end && glyphs[at].category == .consonantPrecedingRepha) {
        result.add(glyphs[at++]);
      }
      result.add(
        ShapingGlyph(dottedCircle, first.cluster, code: 0x25CC, category: .dottedCircle)
          ..syllable = first.syllable
          ..syllableSource = first.syllableSource
          ..reorders = true,
      );
    }
    result.addAll(glyphs.getRange(at, end));
  }
  glyphs
    ..clear()
    ..addAll(result);
}

/// The half-open ranges of a glyph buffer's assigned syllables.
Iterable<(int, int)> indicSyllableRanges(List<ShapingGlyph> glyphs) sync* {
  int start = 0;
  while (start < glyphs.length) {
    final int? syllable = glyphs[start].syllable;
    int end = start + 1;
    while (end < glyphs.length && glyphs[end].syllable == syllable) {
      end++;
    }
    yield (start, end);
    start = end;
  }
}
