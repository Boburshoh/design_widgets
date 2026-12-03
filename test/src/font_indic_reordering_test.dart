import 'package:design_widgets/src/font_indic_data.dart';
import 'package:design_widgets/src/font_indic_reordering.dart';
import 'package:design_widgets/src/font_indic_syllables.dart';
import 'package:design_widgets/src/font_shaping_glyph.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Devanagari repha precedes the first matra during initial reordering', () {
    _reorder(.devanagari, 'र्कि', 'र्िक', [_repha | _pre, _repha | _pre, _pre, 0], forms: {(.rphf, 'र्')});
    _reorder(.devanagari, 'क्ति', 'िक्त', [_pre, _pre, _pre, 0]);
    _reorder(.devanagari, 'स्त्र', 'स्त्र', [_pre, _pre, _pre, _pre, 0]);
  });

  test('Bengali puts repha before the initial matra and masks both glyphs of the repha', () {
    _reorder(.bengali, 'র্কি', 'র্িক', [_repha | _pre, _repha | _pre, _pre, 0], forms: {(.rphf, 'র্')});
    _reorder(.bengali, 'স্ত্র', 'স্ত্র', [_pre, _pre, _pre, _pre, 0]);
    _reorder(.bengali, 'ক্রি', 'িক্র', [_pre, 0, _post, _post], forms: {(.blwf, '্র')});
    _reorder(.bengali, 'কে কে', 'েক েক', [_pre, 0, 0, _pre, 0], initialMatras: <int>[0, 3]);
  });

  test('Gujarati puts repha first and masks each pre-base consonant of a conjunct', () {
    _reorder(.gujarati, 'ર્કિ', 'ર્િક', [_repha | _pre, _repha | _pre, _pre, 0], forms: {(.rphf, 'ર્')});
    _reorder(.gujarati, 'સ્ત્ર', 'સ્ત્ર', [_pre, _pre, _pre, _pre, 0]);
  });

  test('Tamil takes a left matra past both consonants before the base', () {
    _reorder(.tamil, 'ஸ்த்ரெ', 'ெஸ்த்ர', [_pre, _pre, _pre, _pre, _pre, 0]);
    _reorder(.tamil, 'ர்கெ', 'ெர்க', [_pre, _pre, _pre, 0]);
  });

  test('Telugu finds a below-base form and requires ZWJ for repha', () {
    _reorder(.telugu, 'ర్కి', 'రి్క', [0, _post, _post, _post], forms: {(.rphf, 'ర్'), (.blwf, '్క')});
    _reorder(
      .telugu,
      'ర్\u200Dకి',
      'ర్\u200Dకి',
      [_repha | _half, _repha | _half, _repha | _half, 0, _post],
      forms: {(.rphf, 'ర్\u200D'), (.blwf, '్క')},
    );
    _reorder(.telugu, 'స్త్ర', 'స్త్ర', [0, _post, _post, _post, _post], forms: {(.blwf, '్త'), (.blwf, '్ర')});
  });

  test('Kannada accepts an implicit repha and keeps Ra when ZWJ follows its virama', () {
    _reorder(
      .kannada,
      'ರ್ಕಿ',
      'ರ್ಕಿ',
      [_repha | _half, _repha | _half, 0, _post],
      forms: {(.rphf, 'ರ್'), (.blwf, '್ಕ')},
    );
    _reorder(
      .kannada,
      'ರ್\u200Dಕಿ',
      'ರಿ\u200D್ಕ',
      [0, _post, _post, _post, _post],
      forms: {(.rphf, 'ರ್'), (.blwf, '್ಕ')},
    );
    _reorder(.kannada, 'ಸ್ತ್ರ', 'ಸ್ತ್ರ', [0, _post, _post, _post, _post], forms: {(.blwf, '್ತ'), (.blwf, '್ರ')});
  });

  test('Malayalam keeps dot reph first and gives pref to a pair after the base', () {
    _reorder(.malayalam, 'ൎകെ', 'ൎെക', [_repha | _pre, _pre, 0]);
    _reorder(
      .malayalam,
      'ക്രെ',
      'െക്ര',
      [_pre, 0, _post | IndicFeature.pref.mask, _post | IndicFeature.pref.mask],
      forms: {(.pref, '്ര')},
    );
    _reorder(
      .malayalam,
      'സ്ത്ര',
      'സ്ത്ര',
      [0, _post, _post, _post | IndicFeature.pref.mask, _post | IndicFeature.pref.mask],
      forms: {(.blwf, '്ത'), (.pref, '്ര')},
    );
  });

  test('each script leaves half enabled before ZWJ and restricts it at ZWNJ', () {
    for (final (IndicScript script, String letters) in <(IndicScript, String)>[
      (.devanagari, 'क्ष'),
      (.bengali, 'ক্ষ'),
      (.gujarati, 'ક્ષ'),
      (.tamil, 'க்ஷ'),
      (.telugu, 'క్ష'),
      (.kannada, 'ಕ್ಷ'),
      (.malayalam, 'ക്ഷ'),
    ]) {
      final String prefix = letters.substring(0, 2), next = letters.substring(2);
      final int pre = script.belowBeforeBase ? _pre : _half;
      _reorder(script, '$prefix\u200D$next', '$prefix\u200D$next', [pre, pre, pre, 0]);
      _reorder(script, '$prefix\u200C$next', '$prefix\u200C$next', [0, _post, _post, 0]);
    }
  });
}

final int _repha = IndicFeature.rphf.mask;
final int _half = IndicFeature.half.mask;
final int _pre = _half | IndicFeature.blwf.mask;
final int _post = IndicFeature.blwf.mask | IndicFeature.abvf.mask | IndicFeature.pstf.mask;

void _reorder(
  IndicScript script,
  String input,
  String order,
  List<int> extraMasks, {
  Set<(IndicFeature, String)> forms = const <(IndicFeature, String)>{},
  List<int>? initialMatras,
}) {
  final List<ShapingGlyph> glyphs = <ShapingGlyph>[
    for (final (int at, int code) in input.codeUnits.indexed)
      ShapingGlyph(code, at, code: code, category: indicProperties(code).$1, position: indicProperties(code).$2),
  ];
  assignIndicSyllables(glyphs, input.length);
  insertIndicDottedCircles(glyphs, 0x25CC);
  reorderIndicInitially(
    glyphs,
    script,
    script.virama,
    (IndicFeature feature, List<int> glyphs) => forms.contains((feature, String.fromCharCodes(glyphs))),
  );
  expect(String.fromCharCodes(glyphs.map((ShapingGlyph glyph) => glyph.code)), order, reason: input);
  expect(glyphs.map((ShapingGlyph glyph) => glyph.mask), extraMasks, reason: input);
  if (initialMatras != null) {
    reorderIndicFinally(glyphs, script, script.virama);
    expect(
      <int>[
        for (final (int index, ShapingGlyph glyph) in glyphs.indexed)
          if (glyph.mask & IndicFeature.init.mask != 0) index,
      ],
      initialMatras,
      reason: input,
    );
  }
}
