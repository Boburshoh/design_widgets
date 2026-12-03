import 'package:design_widgets/src/font_indic_data.dart';
import 'package:design_widgets/src/font_indic_syllables.dart';
import 'package:design_widgets/src/font_shaping_glyph.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // HarfBuzz 14.3.1, cluster level 0. An unsafe-to-break flag keeps an internal cluster in its syllable.
  const Map<String, List<String>> samples = <String, List<String>>{
    'Devanagari': <String>['न|म|स्ते', 'स्त्र', 'र्कि', 'अँ', 'ि', 'क्', 'क्\u200Dष', 'क्\u200C|ष', '१ि'],
    'Bengali': <String>['বাং|লা', 'স্ত্র', 'র্কি', 'অঁ', 'ে', 'ক্', 'ক্\u200Dষ', 'ক্\u200C|ষ', '১ি', 'অ্ক'],
    'Gujarati': <String>['ગુ|જ|રા|તી', 'સ્ત્ર', 'ર્કિ', 'અં', 'િ', 'ક્', 'ક્\u200Dષ', 'ક્\u200C|ષ', '૧િ'],
    'Tamil': <String>['த|மி|ழ்', 'ஸ்த்ர', 'ர்கெ', 'அஂ', 'ெ', 'க்', 'க்\u200Dஷ', 'க்\u200C|ஷ', '௧ெ'],
    'Telugu': <String>['తె|లు|గు', 'స్త్ర', 'ర్కి', 'అం', 'ి', 'క్', 'క్\u200Dష', 'క్\u200C|ష', '౧ి'],
    'Kannada': <String>['ಕ|ನ್ನ|ಡ', 'ಸ್ತ್ರ', 'ರ್ಕಿ', 'ಅಂ', 'ಿ', 'ಕ್', 'ಕ್\u200Dಷ', 'ಕ್\u200C|ಷ', '೧ಿ'],
    'Malayalam': <String>['മ|ല|യാ|ളം', 'സ്ത്ര', 'ൎകെ', 'അം', 'െ', 'ക്', 'ക്\u200Dഷ', 'ക്\u200C|ഷ', '൧െ'],
  };
  for (final MapEntry<String, List<String>> script in samples.entries) {
    group(script.key, () {
      for (final String sample in script.value) {
        test('syllable cuts in $sample', () {
          final String text = sample.replaceAll('|', '');
          final Iterable<(int, int, IndicSyllableKind)> syllables = indicSyllables(_glyphs(text));
          expect(
            syllables.map(((int, int, IndicSyllableKind) syllable) => text.substring(syllable.$1, syllable.$2)),
            sample.split('|'),
          );
        });
      }
    });
  }

  test('syllable grammar distinguishes bases, placeholders, symbols and broken marks', () {
    expect(
      indicSyllables(_glyphs('कि अँ —ि ऽ ि A')).map(((int, int, IndicSyllableKind) syllable) => syllable.$3),
      const <IndicSyllableKind>[
        .consonant,
        .other,
        .vowel,
        .other,
        .standalone,
        .other,
        .symbol,
        .other,
        .broken,
        .other,
        .other,
      ],
    );
  });

  test('a broken syllable receives the font’s dotted circle in the mark’s cluster', () {
    final List<ShapingGlyph> glyphs = _glyphs('िक');
    assignIndicSyllables(glyphs, 2);
    insertIndicDottedCircles(glyphs, 789);
    expect(glyphs.map((ShapingGlyph glyph) => (glyph.glyph, glyph.cluster, glyph.syllable)), <(int, int, int?)>[
      (789, 0, 1),
      (0x093F, 0, 1),
      (0x0915, 1, 2),
    ]);
  });

  test('a font without a dotted circle keeps its broken marks alone', () {
    final List<ShapingGlyph> glyphs = _glyphs('िक');
    assignIndicSyllables(glyphs, 2);
    insertIndicDottedCircles(glyphs, 0);
    expect(glyphs.map((ShapingGlyph glyph) => (glyph.glyph, glyph.cluster, glyph.syllable)), <(int, int, int?)>[
      (0x093F, 0, 1),
      (0x0915, 1, 2),
    ]);
  });

  test('assigning a syllable keeps the input grapheme clusters until a glyph moves', () {
    final List<ShapingGlyph> glyphs = _glyphs('स्ते');
    glyphs[1].cluster = 0;
    glyphs[3].cluster = 2;
    assignIndicSyllables(glyphs, 4);
    expect(glyphs.map((ShapingGlyph glyph) => (glyph.cluster, glyph.syllable)), <(int, int?)>[
      (0, 1),
      (0, 1),
      (2, 1),
      (2, 1),
    ]);
    expect(glyphs.map((ShapingGlyph glyph) => glyph.syllableSource), everyElement((0, 4)));
  });
}

List<ShapingGlyph> _glyphs(String input) {
  return <ShapingGlyph>[
    for (final (int at, int code) in input.codeUnits.indexed)
      ShapingGlyph(code, at, code: code, category: indicProperties(code).$1, position: indicProperties(code).$2),
  ];
}
