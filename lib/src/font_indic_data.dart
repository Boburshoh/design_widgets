// Follows HarfBuzz's Indic classification table; see NOTICE.

/// The OpenType substitution scripts with a native syllable shaper.
const Set<String> nativeSyllableTags = <String>{'dev2', 'bng2', 'gjr2', 'tml2', 'tel2', 'knd2', 'mlm2', 'khmr'};

/// The role of a code point in an Indic or Khmer syllable.
enum IndicCategory {
  /// A character outside the syllabic categories.
  other,

  /// A mark for Vedic accent or recitation.
  cantillationMark,

  /// A consonant with an inherent vowel.
  consonant,

  /// A medial consonant sign.
  consonantMedial,

  /// A character that can stand in for a consonant.
  consonantPlaceholder,

  /// A repha encoded before the consonant it belongs to.
  consonantPrecedingRepha,

  /// A consonant that includes a stacker.
  consonantWithStacker,

  /// A dotted circle used as an explicit placeholder.
  dottedCircle,

  /// The zero width joiner.
  joiner,

  /// A Khmer sign that can appear among the vowels.
  khmerVowelSign,

  /// A Khmer sign that ends the syllable.
  khmerTailSign,

  /// The zero width non-joiner.
  nonJoiner,

  /// A diacritic that modifies a consonant or vowel.
  nukta,

  /// A syllable modifier that also stands alone.
  postModifier,

  /// A vowel sign that can absorb a preceding syllable modifier.
  postVowel,

  /// A consonant that can begin a repha sequence.
  ra,

  /// A register shifter in the Indic consonant modifiers.
  registerShifter,

  /// Khmer Robat or one of its register shifters.
  robatic,

  /// A modifier that follows the syllable's main letters and vowels.
  syllableModifier,

  /// A symbol that may take its own marks.
  symbol,

  /// A sign that suppresses the inherent vowel and can link two consonants.
  virama,

  /// A vowel sign that attaches to a base.
  vowelDependent,

  /// A vowel letter that can stand as a base.
  vowelIndependent,
}

/// Visual order in an Indic shaping syllable, from the first glyph to the last.
enum IndicPosition {
  /// Before a position has been assigned.
  start,

  /// A potential repha kept at the start until after basic substitution.
  repha,

  /// A vowel sign to the left of the base.
  preMatra,

  /// A consonant before the base.
  preConsonant,

  /// The main consonant or vowel.
  base,

  /// Immediately after the main consonant.
  afterMain,

  /// An above-base form.
  above,

  /// Before the below-base forms.
  beforeBelow,

  /// A below-base form.
  below,

  /// After the below-base forms.
  afterBelow,

  /// Before the post-base forms.
  beforePost,

  /// A post-base consonant.
  postConsonant,

  /// After the post-base forms.
  afterPost,

  /// A final syllable modifier or Vedic sign.
  finalMark,

  /// An unpositioned character at the end.
  end,
}

typedef _IndicRange = (int first, int last, IndicCategory category, IndicPosition position);

/// The syllabic and positional categories for the supported Indic scripts and Khmer.
(IndicCategory, IndicPosition) indicProperties(int code) {
  int lo = 0, hi = _ranges.length;
  while (lo < hi) {
    final int mid = (lo + hi) >> 1;
    final (int first, int last, IndicCategory category, IndicPosition position) = _ranges[mid];
    if (code < first) {
      hi = mid;
    } else if (code > last) {
      lo = mid + 1;
    } else {
      return (category, position);
    }
  }
  return (IndicCategory.other, IndicPosition.end);
}

/// The parts of a split vowel in logical order. Every part keeps the source vowel's cluster.
List<int>? indicVowelParts(int code) => switch (code) {
  0x09CB => const <int>[0x09C7, 0x09BE],
  0x09CC => const <int>[0x09C7, 0x09D7],
  // HarfBuzz keeps Tamil's independent AU (U+0B94) whole.
  0x0BCA => const <int>[0x0BC6, 0x0BBE],
  0x0BCB => const <int>[0x0BC7, 0x0BBE],
  0x0BCC => const <int>[0x0BC6, 0x0BD7],
  0x0C48 => const <int>[0x0C46, 0x0C56],
  0x0CC0 => const <int>[0x0CBF, 0x0CD5],
  0x0CC7 => const <int>[0x0CC6, 0x0CD5],
  0x0CC8 => const <int>[0x0CC6, 0x0CD6],
  0x0CCA => const <int>[0x0CC6, 0x0CC2],
  0x0CCB => const <int>[0x0CC6, 0x0CC2, 0x0CD5],
  0x0D4A => const <int>[0x0D46, 0x0D3E],
  0x0D4B => const <int>[0x0D47, 0x0D3E],
  0x0D4C => const <int>[0x0D46, 0x0D57],
  // HarfBuzz supplies an E before each of these Khmer vowels and keeps the original as its trailing part.
  0x17BE => const <int>[0x17C1, 0x17BE],
  0x17BF => const <int>[0x17C1, 0x17BF],
  0x17C0 => const <int>[0x17C1, 0x17C0],
  0x17C4 => const <int>[0x17C1, 0x17C4],
  0x17C5 => const <int>[0x17C1, 0x17C5],
  _ => null,
};

// HarfBuzz 14.3.1 maps Unicode categories to these shaping categories and visual slots.
const List<_IndicRange> _ranges = <_IndicRange>[
  // Common placeholders.
  (0x002D, 0x002D, .consonantPlaceholder, .base),
  (0x0030, 0x0039, .consonantPlaceholder, .base),
  (0x00A0, 0x00A0, .consonantPlaceholder, .base),
  // Devanagari.
  (0x0900, 0x0903, .syllableModifier, .finalMark),
  (0x0904, 0x0914, .vowelIndependent, .base),
  (0x0915, 0x092F, .consonant, .base),
  (0x0930, 0x0930, .ra, .base),
  (0x0931, 0x0939, .consonant, .base),
  (0x093A, 0x093B, .vowelDependent, .afterBelow),
  (0x093C, 0x093C, .nukta, .end),
  (0x093D, 0x093D, .symbol, .finalMark),
  (0x093E, 0x093E, .vowelDependent, .afterBelow),
  (0x093F, 0x093F, .vowelDependent, .preMatra),
  (0x0940, 0x094C, .vowelDependent, .afterBelow),
  (0x094D, 0x094D, .virama, .below),
  (0x094E, 0x094E, .vowelDependent, .preMatra),
  (0x094F, 0x094F, .vowelDependent, .afterBelow),
  (0x0951, 0x0952, .cantillationMark, .finalMark),
  (0x0953, 0x0954, .syllableModifier, .finalMark),
  (0x0955, 0x0957, .vowelDependent, .afterBelow),
  (0x0958, 0x095F, .consonant, .base),
  (0x0960, 0x0961, .vowelIndependent, .base),
  (0x0962, 0x0963, .vowelDependent, .afterBelow),
  (0x0966, 0x096F, .consonantPlaceholder, .base),
  (0x0972, 0x0977, .vowelIndependent, .base),
  (0x0978, 0x097F, .consonant, .base),
  // Bengali.
  (0x0980, 0x0980, .consonantPlaceholder, .base),
  (0x0981, 0x0983, .syllableModifier, .finalMark),
  (0x0985, 0x098C, .vowelIndependent, .base),
  (0x098F, 0x0990, .vowelIndependent, .base),
  (0x0993, 0x0994, .vowelIndependent, .base),
  (0x0995, 0x09A8, .consonant, .base),
  (0x09AA, 0x09AF, .consonant, .base),
  (0x09B0, 0x09B0, .ra, .base),
  (0x09B2, 0x09B2, .consonant, .base),
  (0x09B6, 0x09B9, .consonant, .base),
  (0x09BC, 0x09BC, .nukta, .end),
  (0x09BD, 0x09BD, .symbol, .finalMark),
  (0x09BE, 0x09BE, .vowelDependent, .afterPost),
  (0x09BF, 0x09BF, .vowelDependent, .preMatra),
  (0x09C0, 0x09C0, .vowelDependent, .afterPost),
  (0x09C1, 0x09C4, .vowelDependent, .afterBelow),
  (0x09C7, 0x09C8, .vowelDependent, .preMatra),
  (0x09CB, 0x09CC, .vowelDependent, .afterPost),
  (0x09CD, 0x09CD, .virama, .below),
  (0x09CE, 0x09CE, .consonant, .base),
  (0x09D7, 0x09D7, .vowelDependent, .afterPost),
  (0x09DC, 0x09DD, .consonant, .base),
  (0x09DF, 0x09DF, .consonant, .base),
  (0x09E0, 0x09E1, .vowelIndependent, .base),
  (0x09E2, 0x09E3, .vowelDependent, .afterBelow),
  (0x09E6, 0x09EF, .consonantPlaceholder, .base),
  (0x09F0, 0x09F0, .ra, .base),
  (0x09F1, 0x09F1, .consonant, .base),
  (0x09FC, 0x09FC, .consonantPlaceholder, .base),
  (0x09FE, 0x09FE, .syllableModifier, .finalMark),
  // Gujarati.
  (0x0A81, 0x0A83, .syllableModifier, .finalMark),
  (0x0A85, 0x0A8D, .vowelIndependent, .base),
  (0x0A8F, 0x0A91, .vowelIndependent, .base),
  (0x0A93, 0x0A94, .vowelIndependent, .base),
  (0x0A95, 0x0AA8, .consonant, .base),
  (0x0AAA, 0x0AAF, .consonant, .base),
  (0x0AB0, 0x0AB0, .ra, .base),
  (0x0AB2, 0x0AB3, .consonant, .base),
  (0x0AB5, 0x0AB9, .consonant, .base),
  (0x0ABC, 0x0ABC, .nukta, .end),
  (0x0ABD, 0x0ABD, .symbol, .finalMark),
  (0x0ABE, 0x0ABE, .vowelDependent, .afterPost),
  (0x0ABF, 0x0ABF, .vowelDependent, .preMatra),
  (0x0AC0, 0x0AC4, .vowelDependent, .afterPost),
  (0x0AC5, 0x0AC5, .vowelDependent, .afterBelow),
  (0x0AC7, 0x0AC8, .vowelDependent, .afterBelow),
  (0x0AC9, 0x0AC9, .vowelDependent, .afterPost),
  (0x0ACB, 0x0ACC, .vowelDependent, .afterPost),
  (0x0ACD, 0x0ACD, .virama, .below),
  (0x0AE0, 0x0AE1, .vowelIndependent, .base),
  (0x0AE2, 0x0AE3, .vowelDependent, .afterPost),
  (0x0AE6, 0x0AEF, .consonantPlaceholder, .base),
  (0x0AF9, 0x0AF9, .consonant, .base),
  (0x0AFA, 0x0AFA, .cantillationMark, .finalMark),
  (0x0AFB, 0x0AFB, .nukta, .end),
  (0x0AFC, 0x0AFC, .cantillationMark, .finalMark),
  (0x0AFD, 0x0AFF, .nukta, .end),
  // Tamil.
  (0x0B82, 0x0B82, .syllableModifier, .finalMark),
  (0x0B85, 0x0B8A, .vowelIndependent, .base),
  (0x0B8E, 0x0B90, .vowelIndependent, .base),
  (0x0B92, 0x0B94, .vowelIndependent, .base),
  (0x0B95, 0x0B95, .consonant, .base),
  (0x0B99, 0x0B9A, .consonant, .base),
  (0x0B9C, 0x0B9C, .consonant, .base),
  (0x0B9E, 0x0B9F, .consonant, .base),
  (0x0BA3, 0x0BA4, .consonant, .base),
  (0x0BA8, 0x0BAA, .consonant, .base),
  (0x0BAE, 0x0BAF, .consonant, .base),
  (0x0BB0, 0x0BB0, .ra, .base),
  (0x0BB1, 0x0BB9, .consonant, .base),
  (0x0BBE, 0x0BBF, .vowelDependent, .afterPost),
  (0x0BC0, 0x0BC0, .vowelDependent, .afterBelow),
  (0x0BC1, 0x0BC2, .vowelDependent, .afterPost),
  (0x0BC6, 0x0BC8, .vowelDependent, .preMatra),
  (0x0BCA, 0x0BCC, .vowelDependent, .afterPost),
  (0x0BCD, 0x0BCD, .virama, .above),
  (0x0BD7, 0x0BD7, .vowelDependent, .afterPost),
  (0x0BE6, 0x0BEF, .consonantPlaceholder, .base),
  // Telugu.
  (0x0C00, 0x0C04, .syllableModifier, .finalMark),
  (0x0C05, 0x0C0C, .vowelIndependent, .base),
  (0x0C0E, 0x0C10, .vowelIndependent, .base),
  (0x0C12, 0x0C14, .vowelIndependent, .base),
  (0x0C15, 0x0C28, .consonant, .base),
  (0x0C2A, 0x0C2F, .consonant, .base),
  (0x0C30, 0x0C30, .ra, .base),
  (0x0C31, 0x0C39, .consonant, .base),
  (0x0C3C, 0x0C3C, .nukta, .end),
  (0x0C3D, 0x0C3D, .symbol, .finalMark),
  (0x0C3E, 0x0C42, .vowelDependent, .beforeBelow),
  (0x0C43, 0x0C44, .vowelDependent, .afterBelow),
  (0x0C46, 0x0C48, .vowelDependent, .beforeBelow),
  (0x0C4A, 0x0C4C, .vowelDependent, .beforeBelow),
  (0x0C4D, 0x0C4D, .virama, .above),
  (0x0C55, 0x0C56, .vowelDependent, .beforeBelow),
  (0x0C58, 0x0C5A, .consonant, .base),
  (0x0C5D, 0x0C5D, .consonant, .base),
  (0x0C60, 0x0C61, .vowelIndependent, .base),
  (0x0C62, 0x0C63, .vowelDependent, .beforeBelow),
  (0x0C66, 0x0C6F, .consonantPlaceholder, .base),
  // Kannada.
  (0x0C80, 0x0C80, .consonantPlaceholder, .base),
  (0x0C81, 0x0C83, .syllableModifier, .finalMark),
  (0x0C85, 0x0C8C, .vowelIndependent, .base),
  (0x0C8E, 0x0C90, .vowelIndependent, .base),
  (0x0C92, 0x0C94, .vowelIndependent, .base),
  (0x0C95, 0x0CA8, .consonant, .base),
  (0x0CAA, 0x0CAF, .consonant, .base),
  (0x0CB0, 0x0CB0, .ra, .base),
  (0x0CB1, 0x0CB3, .consonant, .base),
  (0x0CB5, 0x0CB9, .consonant, .base),
  (0x0CBC, 0x0CBC, .nukta, .end),
  (0x0CBD, 0x0CBD, .symbol, .finalMark),
  (0x0CBE, 0x0CC2, .vowelDependent, .beforeBelow),
  (0x0CC3, 0x0CC4, .vowelDependent, .afterBelow),
  (0x0CC6, 0x0CC6, .vowelDependent, .beforeBelow),
  (0x0CC7, 0x0CC8, .vowelDependent, .afterBelow),
  (0x0CCA, 0x0CCB, .vowelDependent, .afterBelow),
  (0x0CCC, 0x0CCC, .vowelDependent, .beforeBelow),
  (0x0CCD, 0x0CCD, .virama, .above),
  (0x0CD5, 0x0CD6, .vowelDependent, .afterBelow),
  (0x0CDD, 0x0CDE, .consonant, .base),
  (0x0CE0, 0x0CE1, .vowelIndependent, .base),
  (0x0CE2, 0x0CE3, .vowelDependent, .beforeBelow),
  (0x0CE6, 0x0CEF, .consonantPlaceholder, .base),
  (0x0CF1, 0x0CF2, .consonantWithStacker, .base),
  (0x0CF3, 0x0CF3, .syllableModifier, .finalMark),
  // Malayalam.
  (0x0D00, 0x0D03, .syllableModifier, .finalMark),
  (0x0D04, 0x0D04, .consonantPlaceholder, .base),
  (0x0D05, 0x0D0C, .vowelIndependent, .base),
  (0x0D0E, 0x0D10, .vowelIndependent, .base),
  (0x0D12, 0x0D14, .vowelIndependent, .base),
  (0x0D15, 0x0D2F, .consonant, .base),
  (0x0D30, 0x0D30, .ra, .base),
  (0x0D31, 0x0D3A, .consonant, .base),
  (0x0D3B, 0x0D3C, .vowelDependent, .afterBelow),
  (0x0D3D, 0x0D3D, .symbol, .finalMark),
  (0x0D3E, 0x0D44, .vowelDependent, .afterPost),
  (0x0D46, 0x0D48, .vowelDependent, .preMatra),
  (0x0D4A, 0x0D4C, .vowelDependent, .afterPost),
  (0x0D4D, 0x0D4D, .virama, .above),
  (0x0D4E, 0x0D4E, .consonantPrecedingRepha, .end),
  (0x0D54, 0x0D56, .consonant, .base),
  (0x0D57, 0x0D57, .vowelDependent, .afterPost),
  (0x0D5F, 0x0D61, .vowelIndependent, .base),
  (0x0D62, 0x0D63, .vowelDependent, .afterPost),
  (0x0D66, 0x0D6F, .consonantPlaceholder, .base),
  (0x0D7A, 0x0D7F, .consonant, .base),
  // Khmer.
  (0x1780, 0x1799, .consonant, .base),
  (0x179A, 0x179A, .ra, .base),
  (0x179B, 0x17A2, .consonant, .base),
  (0x17A3, 0x17B3, .vowelIndependent, .base),
  (0x17B6, 0x17B6, .vowelDependent, .postConsonant),
  (0x17B7, 0x17BA, .vowelDependent, .above),
  (0x17BB, 0x17BD, .vowelDependent, .below),
  (0x17BE, 0x17BE, .vowelDependent, .above),
  (0x17BF, 0x17C0, .vowelDependent, .postConsonant),
  (0x17C1, 0x17C3, .vowelDependent, .preConsonant),
  (0x17C4, 0x17C5, .vowelDependent, .postConsonant),
  (0x17C6, 0x17C6, .khmerVowelSign, .end),
  (0x17C7, 0x17C8, .khmerTailSign, .end),
  (0x17C9, 0x17CA, .robatic, .end),
  (0x17CB, 0x17CB, .khmerVowelSign, .end),
  (0x17CC, 0x17CC, .robatic, .end),
  (0x17CD, 0x17D1, .khmerVowelSign, .end),
  (0x17D2, 0x17D2, .virama, .end),
  (0x17D3, 0x17D3, .khmerTailSign, .end),
  (0x17D9, 0x17D9, .consonantPlaceholder, .base),
  (0x17DC, 0x17DC, .symbol, .finalMark),
  (0x17DD, 0x17DD, .khmerTailSign, .end),
  (0x17E0, 0x17E9, .consonantPlaceholder, .base),
  // Vedic extensions.
  (0x1CD0, 0x1CD2, .cantillationMark, .finalMark),
  (0x1CD4, 0x1CE8, .cantillationMark, .finalMark),
  (0x1CE9, 0x1CEC, .symbol, .finalMark),
  (0x1CED, 0x1CED, .cantillationMark, .finalMark),
  (0x1CEE, 0x1CF1, .symbol, .finalMark),
  (0x1CF2, 0x1CF3, .consonant, .base),
  (0x1CF4, 0x1CF4, .cantillationMark, .finalMark),
  (0x1CF5, 0x1CF6, .consonantWithStacker, .base),
  (0x1CF7, 0x1CF9, .cantillationMark, .finalMark),
  (0x1CFA, 0x1CFA, .consonantPlaceholder, .base),
  // Join controls and dashes.
  (0x200C, 0x200C, .nonJoiner, .end),
  (0x200D, 0x200D, .joiner, .end),
  (0x2010, 0x2014, .consonantPlaceholder, .base),
  (0x25CC, 0x25CC, .dottedCircle, .base),
  // Devanagari extended.
  (0xA8E0, 0xA8F1, .cantillationMark, .finalMark),
  (0xA8F2, 0xA8F7, .symbol, .finalMark),
  (0xA8FE, 0xA8FE, .vowelIndependent, .base),
  (0xA8FF, 0xA8FF, .vowelDependent, .afterBelow),
];
