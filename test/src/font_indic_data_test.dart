import 'package:design_widgets/src/font_indic_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The shaping slots come from HarfBuzz 14.3.1's Indic classification table.
  test('Devanagari syllabic categories and positions include Vedic and extended marks', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0900, .syllableModifier, .finalMark),
      (0x0903, .syllableModifier, .finalMark),
      (0x0904, .vowelIndependent, .base),
      (0x0915, .consonant, .base),
      (0x0930, .ra, .base),
      (0x093A, .vowelDependent, .afterBelow),
      (0x093B, .vowelDependent, .afterBelow),
      (0x093C, .nukta, .end),
      (0x093D, .symbol, .finalMark),
      (0x093F, .vowelDependent, .preMatra),
      (0x0941, .vowelDependent, .afterBelow),
      (0x094D, .virama, .below),
      (0x0950, .other, .end),
      (0x0951, .cantillationMark, .finalMark),
      (0x0952, .cantillationMark, .finalMark),
      (0x0953, .syllableModifier, .finalMark),
      (0x0954, .syllableModifier, .finalMark),
      (0x0966, .consonantPlaceholder, .base),
      (0x1CD0, .cantillationMark, .finalMark),
      (0x1CD3, .other, .end),
      (0x1CD4, .cantillationMark, .finalMark),
      (0x1CD5, .cantillationMark, .finalMark),
      (0x1CE1, .cantillationMark, .finalMark),
      (0x1CE2, .cantillationMark, .finalMark),
      (0x1CED, .cantillationMark, .finalMark),
      (0x1CF2, .consonant, .base),
      (0x1CF5, .consonantWithStacker, .base),
      (0x1CF8, .cantillationMark, .finalMark),
      (0x1CFA, .consonantPlaceholder, .base),
      (0xA8E0, .cantillationMark, .finalMark),
      (0xA8F2, .symbol, .finalMark),
      (0xA8F4, .symbol, .finalMark),
      (0xA8FE, .vowelIndependent, .base),
      (0xA8FF, .vowelDependent, .afterBelow),
    ]);
    expect(indicVowelParts(0x093F), isNull);
  });

  test('Bengali syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0980, .consonantPlaceholder, .base),
      (0x0981, .syllableModifier, .finalMark),
      (0x0982, .syllableModifier, .finalMark),
      (0x0983, .syllableModifier, .finalMark),
      (0x0985, .vowelIndependent, .base),
      (0x0995, .consonant, .base),
      (0x09BC, .nukta, .end),
      (0x09BD, .symbol, .finalMark),
      (0x09BE, .vowelDependent, .afterPost),
      (0x09BF, .vowelDependent, .preMatra),
      (0x09C1, .vowelDependent, .afterBelow),
      (0x09CB, .vowelDependent, .afterPost),
      (0x09CD, .virama, .below),
      (0x09CE, .consonant, .base),
      (0x09E6, .consonantPlaceholder, .base),
      (0x09F2, .other, .end),
      (0x09FC, .consonantPlaceholder, .base),
      (0x09FE, .syllableModifier, .finalMark),
    ]);
    expect(indicVowelParts(0x09CB), <int>[0x09C7, 0x09BE]);
    expect(indicVowelParts(0x09CC), <int>[0x09C7, 0x09D7]);
  });

  test('Gujarati syllabic categories and positions', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0A81, .syllableModifier, .finalMark),
      (0x0A83, .syllableModifier, .finalMark),
      (0x0A85, .vowelIndependent, .base),
      (0x0A95, .consonant, .base),
      (0x0ABC, .nukta, .end),
      (0x0ABD, .symbol, .finalMark),
      (0x0ABE, .vowelDependent, .afterPost),
      (0x0ABF, .vowelDependent, .preMatra),
      (0x0AC1, .vowelDependent, .afterPost),
      (0x0AC5, .vowelDependent, .afterBelow),
      (0x0AC9, .vowelDependent, .afterPost),
      (0x0ACD, .virama, .below),
      (0x0AD0, .other, .end),
      (0x0AE6, .consonantPlaceholder, .base),
      (0x0AFA, .cantillationMark, .finalMark),
      (0x0AFD, .nukta, .end),
    ]);
    expect(indicVowelParts(0x0AC9), isNull);
  });

  test('Tamil syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0B82, .syllableModifier, .finalMark),
      (0x0B83, .other, .end),
      (0x0B85, .vowelIndependent, .base),
      (0x0B95, .consonant, .base),
      (0x0BBE, .vowelDependent, .afterPost),
      (0x0BC0, .vowelDependent, .afterBelow),
      (0x0BC6, .vowelDependent, .preMatra),
      (0x0BCA, .vowelDependent, .afterPost),
      (0x0BCD, .virama, .above),
      (0x0BD0, .other, .end),
      (0x0BE6, .consonantPlaceholder, .base),
    ]);
    expect(indicVowelParts(0x0B94), isNull);
    expect(indicVowelParts(0x0BCA), <int>[0x0BC6, 0x0BBE]);
    expect(indicVowelParts(0x0BCB), <int>[0x0BC7, 0x0BBE]);
    expect(indicVowelParts(0x0BCC), <int>[0x0BC6, 0x0BD7]);
  });

  test('Telugu syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0C00, .syllableModifier, .finalMark),
      (0x0C01, .syllableModifier, .finalMark),
      (0x0C03, .syllableModifier, .finalMark),
      (0x0C05, .vowelIndependent, .base),
      (0x0C15, .consonant, .base),
      (0x0C3D, .symbol, .finalMark),
      (0x0C3E, .vowelDependent, .beforeBelow),
      (0x0C41, .vowelDependent, .beforeBelow),
      (0x0C48, .vowelDependent, .beforeBelow),
      (0x0C4D, .virama, .above),
      (0x0C56, .vowelDependent, .beforeBelow),
      (0x0C66, .consonantPlaceholder, .base),
      (0x0C77, .other, .end),
    ]);
    expect(indicVowelParts(0x0C48), <int>[0x0C46, 0x0C56]);
  });

  test('Kannada syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0C80, .consonantPlaceholder, .base),
      (0x0C81, .syllableModifier, .finalMark),
      (0x0C82, .syllableModifier, .finalMark),
      (0x0C83, .syllableModifier, .finalMark),
      (0x0C84, .other, .end),
      (0x0C85, .vowelIndependent, .base),
      (0x0C95, .consonant, .base),
      (0x0CBC, .nukta, .end),
      (0x0CBD, .symbol, .finalMark),
      (0x0CBE, .vowelDependent, .beforeBelow),
      (0x0CBF, .vowelDependent, .beforeBelow),
      (0x0CC0, .vowelDependent, .beforeBelow),
      (0x0CCD, .virama, .above),
      (0x0CE2, .vowelDependent, .beforeBelow),
      (0x0CE6, .consonantPlaceholder, .base),
      (0x0CF1, .consonantWithStacker, .base),
    ]);
    expect(indicVowelParts(0x0CC0), <int>[0x0CBF, 0x0CD5]);
    expect(indicVowelParts(0x0CC7), <int>[0x0CC6, 0x0CD5]);
    expect(indicVowelParts(0x0CC8), <int>[0x0CC6, 0x0CD6]);
    expect(indicVowelParts(0x0CCA), <int>[0x0CC6, 0x0CC2]);
    expect(indicVowelParts(0x0CCB), <int>[0x0CC6, 0x0CC2, 0x0CD5]);
  });

  test('Malayalam syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x0D00, .syllableModifier, .finalMark),
      (0x0D02, .syllableModifier, .finalMark),
      (0x0D03, .syllableModifier, .finalMark),
      (0x0D04, .consonantPlaceholder, .base),
      (0x0D05, .vowelIndependent, .base),
      (0x0D15, .consonant, .base),
      (0x0D3B, .vowelDependent, .afterBelow),
      (0x0D3D, .symbol, .finalMark),
      (0x0D3E, .vowelDependent, .afterPost),
      (0x0D43, .vowelDependent, .afterPost),
      (0x0D46, .vowelDependent, .preMatra),
      (0x0D4A, .vowelDependent, .afterPost),
      (0x0D4D, .virama, .above),
      (0x0D4E, .consonantPrecedingRepha, .end),
      (0x0D4F, .other, .end),
      (0x0D54, .consonant, .base),
      (0x0D66, .consonantPlaceholder, .base),
    ]);
    expect(indicVowelParts(0x0D4A), <int>[0x0D46, 0x0D3E]);
    expect(indicVowelParts(0x0D4B), <int>[0x0D47, 0x0D3E]);
    expect(indicVowelParts(0x0D4C), <int>[0x0D46, 0x0D57]);
  });

  test('Khmer syllabic categories, positions and split vowels', () {
    _check(const <(int, IndicCategory, IndicPosition)>[
      (0x1780, .consonant, .base),
      (0x179A, .ra, .base),
      (0x17A3, .vowelIndependent, .base),
      (0x17B4, .other, .end),
      (0x17B6, .vowelDependent, .postConsonant),
      (0x17B7, .vowelDependent, .above),
      (0x17BB, .vowelDependent, .below),
      (0x17BE, .vowelDependent, .above),
      (0x17BF, .vowelDependent, .postConsonant),
      (0x17C0, .vowelDependent, .postConsonant),
      (0x17C1, .vowelDependent, .preConsonant),
      (0x17C6, .khmerVowelSign, .end),
      (0x17C7, .khmerTailSign, .end),
      (0x17C9, .robatic, .end),
      (0x17CB, .khmerVowelSign, .end),
      (0x17CC, .robatic, .end),
      (0x17CD, .khmerVowelSign, .end),
      (0x17D1, .khmerVowelSign, .end),
      (0x17D2, .virama, .end),
      (0x17DC, .symbol, .finalMark),
      (0x17DD, .khmerTailSign, .end),
      (0x17E0, .consonantPlaceholder, .base),
      (0x19E0, .other, .end),
      (0x19FF, .other, .end),
    ]);
    expect(indicVowelParts(0x17BE), <int>[0x17C1, 0x17BE]);
    expect(indicVowelParts(0x17BF), <int>[0x17C1, 0x17BF]);
    expect(indicVowelParts(0x17C0), <int>[0x17C1, 0x17C0]);
    expect(indicVowelParts(0x17C4), <int>[0x17C1, 0x17C4]);
    expect(indicVowelParts(0x17C5), <int>[0x17C1, 0x17C5]);
  });

  test('shared join controls and placeholders have their shaping categories', () {
    _check(<(int, IndicCategory, IndicPosition)>[
      (0x00A0, .consonantPlaceholder, .base),
      (0x200C, .nonJoiner, .end),
      (0x200D, .joiner, .end),
      for (int code = 0x2010; code <= 0x2014; code++) (code, .consonantPlaceholder, .base),
      (0x25CC, .dottedCircle, .base),
      (0x0914, .vowelIndependent, .base),
      (0x0984, .other, .end),
      (0x10400, .other, .end),
    ]);
  });
}

void _check(List<(int, IndicCategory, IndicPosition)> examples) {
  for (final (int code, IndicCategory category, IndicPosition position) in examples) {
    expect(indicProperties(code), (category, position), reason: 'U+${code.toRadixString(16)}');
  }
}
