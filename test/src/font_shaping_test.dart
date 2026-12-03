import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/font_shaping.dart' show ShapingPlan, applyGlyphLookup;
import 'package:design_widgets/src/font_shaping_glyph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import 'font_broken_test.dart' show replaceTable, words;

void main() {
  final Uint8List roboto = testFontBytes('Roboto-Regular.ttf');
  final FontOutlines nominal = FontOutlines.read(FontFace.read(roboto))!;
  final int a = nominal.glyphOf(0x41), b = nominal.glyphOf(0x42);
  final int c = nominal.glyphOf(0x43), d = nominal.glyphOf(0x44);

  FontShaper withLookups(
    List<List<int>> lookups, {
    Uint8List? bytes,
    String script = 'latn',
    Map<String, List<int>> features = const <String, List<int>>{
      'liga': <int>[0],
    },
  }) {
    final FontFace face = FontFace.read(
      replaceTable(bytes ?? roboto, 'GSUB', _gsub(lookups, script: script, features: features)),
    );
    return FontShaper.read(face, FontOutlines.read(face)!);
  }

  test('type 1 replaces a single glyph and can be turned off by tag', () {
    final FontShaper shaper = withLookups(<List<int>>[_lookup(1, _single(a, b))]);
    expect(_glyphs(shaper.shape('A')), <int>[b]);
    expect(_glyphs(shaper.shape('A', features: const <String, bool>{'liga': false})), <int>[a]);
  });

  test('type 2 replaces one glyph with several', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(2, <int>[1, 14, 1, 8, 2, b, c, 1, 1, a]),
    ]);
    final List<ShapedGlyph> shaped = shaper.shape('A');
    expect(_glyphs(shaped), <int>[b, c]);
    expect(shaped.map((ShapedGlyph glyph) => glyph.cluster), <int>[0, 0]);
  });

  test('type 3 uses the first alternate when the text enables its feature', () {
    final FontShaper shaper = withLookups(
      <List<int>>[
        _lookup(3, <int>[1, 14, 1, 8, 2, b, c, 1, 1, a]),
      ],
      features: const <String, List<int>>{
        'salt': <int>[0],
      },
    );
    expect(_glyphs(shaper.shape('AD')), <int>[a, d]);
    expect(_glyphs(shaper.shape('AD', features: const <String, bool>{'salt': false})), <int>[a, d]);
    expect(_glyphs(shaper.shape('AD', features: const <String, bool>{'salt': true})), <int>[b, d]);
  });

  test('type 4 replaces a sequence with one ligature', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(4, <int>[1, 18, 1, 8, 1, 4, c, 2, b, 1, 1, a]),
    ]);
    final ShapedGlyph shaped = shaper.shape('AB').single;
    expect((shaped.glyph, shaped.cluster), (c, 0));
  });

  test('a glyph mask selects a lookup even when adjacent glyphs share a cluster', () {
    final FontShaper shaper = withLookups(<List<int>>[_lookup(1, _single(a, b))]);
    final List<ShapingGlyph> glyphs = <ShapingGlyph>[ShapingGlyph(a, 0)..mask = 1, ShapingGlyph(a, 0)..mask = 2];
    applyGlyphLookup(shaper, 0, glyphs, mask: 1);
    expect(glyphs.map((ShapingGlyph glyph) => glyph.glyph), <int>[b, a]);
  });

  test('ligatures cannot match over a syllable boundary', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(4, _ligature(a, <int>[b], c)),
    ]);
    final List<ShapingGlyph> glyphs = <ShapingGlyph>[
      ShapingGlyph(a, 0)..syllable = 1,
      ShapingGlyph(b, 1)..syllable = 2,
      ShapingGlyph(a, 2)..syllable = 2,
      ShapingGlyph(b, 3)..syllable = 2,
    ];
    applyGlyphLookup(shaper, 0, glyphs);
    expect(glyphs.map((ShapingGlyph glyph) => glyph.glyph), <int>[a, b, c]);
  });

  test('Indic ZWNJ blocks a conjunct and leaves no glyph or advance', () {
    final Uint8List devanagari = testFontBytes('NotoSansDevanagari-Regular.ttf');
    final FontOutlines outlines = FontOutlines.read(FontFace.read(devanagari))!;
    final int ka = outlines.glyphOf(0x0915), virama = outlines.glyphOf(0x094D), sha = outlines.glyphOf(0x0937);
    final int conjunct = outlines.glyphOf(0x092A);
    final FontShaper shaper = withLookups(
      <List<int>>[
        _lookup(4, _ligature(ka, <int>[virama, sha], conjunct)),
      ],
      bytes: devanagari,
      script: 'dev2',
      features: const <String, List<int>>{
        'cjct': <int>[0],
      },
    );
    expect(_glyphs(shaper.shape('क्ष')), <int>[conjunct]);
    final List<ShapedGlyph> blocked = shaper.shape('क्\u200Cष');
    expect(_glyphs(blocked), <int>[ka, virama, sha]);
    expect(blocked.map((ShapedGlyph glyph) => glyph.xAdvance), <double>[
      outlines.advance(ka),
      outlines.advance(virama),
      outlines.advance(sha),
    ]);
  });

  test('an Indic split vowel has two parts in the vowel cluster', () {
    final Uint8List bengali = testFontBytes('NotoSansBengali-VF.ttf');
    final FontOutlines outlines = FontOutlines.read(FontFace.read(bengali))!;
    final int dottedCircle = outlines.glyphOf(0x25CC);
    final FontShaper shaper = withLookups(
      <List<int>>[_lookup(1, _single(0xFFFF, 0xFFFF))],
      bytes: bengali,
      script: 'bng2',
    );
    final Iterable<ShapedGlyph> parts = shaper.shape('ো').where((ShapedGlyph glyph) => glyph.glyph != dottedCircle);
    expect(parts.map((ShapedGlyph glyph) => (glyph.glyph, glyph.cluster)), <(int, int)>[
      (outlines.glyphOf(0x09C7), 0),
      (outlines.glyphOf(0x09BE), 0),
    ]);
  });

  final Uint8List devanagari = testFontBytes('NotoSansDevanagari-Regular.ttf');
  final FontOutlines indic = FontOutlines.read(FontFace.read(devanagari))!;
  final int ka = indic.glyphOf(0x0915), ta = indic.glyphOf(0x0924), virama = indic.glyphOf(0x094D);
  final int matra = indic.glyphOf(0x093F), halfKa = indic.glyphOf(0x0916);

  test('Indic stages run locl, nukt, akhn and pres in order despite their lookup indices', () {
    final FontShaper shaper = withLookups(
      <List<int>>[
        _lookup(1, _single(300, 301)),
        _lookup(1, _single(halfKa, 300)),
        _lookup(1, _single(ta, halfKa)),
        _lookup(1, _single(ka, ta)),
      ],
      bytes: devanagari,
      script: 'dev2',
      features: const <String, List<int>>{
        'pres': <int>[0],
        'akhn': <int>[1],
        'nukt': <int>[2],
        'locl': <int>[3],
      },
    );
    expect(_glyphs(shaper.shape('क')), <int>[301]);
  });

  test('the half feature changes the preceding consonant and leaves the same glyph at the base alone', () {
    final FontShaper shaper = withLookups(
      <List<int>>[_lookup(1, _single(ka, halfKa))],
      bytes: devanagari,
      script: 'dev2',
      features: const <String, List<int>>{
        'half': <int>[0],
      },
    );
    expect(_glyphs(shaper.shape('क्क')), <int>[halfKa, virama, ka]);
  });

  test('the final left matra precedes the half form when the lookup absorbs the virama', () {
    final FontShaper shaper = withLookups(
      <List<int>>[
        _lookup(4, _ligature(ka, <int>[virama], halfKa)),
      ],
      bytes: devanagari,
      script: 'dev2',
      features: const <String, List<int>>{
        'half': <int>[0],
      },
    );
    expect(_glyphs(shaper.shape('क्ति')), <int>[matra, halfKa, ta]);
  });

  test('abvm moves a mark and leaves its nominal advance', () {
    final int sign = indic.glyphOf(0x0947);
    final FontFace face = FontFace.read(
      replaceTable(
        devanagari,
        'GPOS',
        _gsub(
          <List<int>>[
            _lookup(1, <int>[1, 8, 2, 35, 1, 1, sign]),
          ],
          script: 'dev2',
          features: const <String, List<int>>{
            'abvm': <int>[0],
          },
        ),
      ),
    );
    final ShapedGlyph mark = FontShaper.read(face, FontOutlines.read(face)!).shape('के').last;
    expect((mark.glyph, mark.xAdvance, mark.yOffset), (sign, indic.advance(sign), 35));
  });

  test('a font with only the old Indic tag uses engine drawing', () {
    final FontShaper shaper = withLookups(<List<int>>[_lookup(1, _single(ka, ka))], bytes: devanagari, script: 'deva');
    expect(ShapingPlan.forText('क').requiresEngine(shaper, 'क'), isTrue);
  });

  test('a dev2 script record enables outline drawing without a default language system', () {
    final ByteData gsub = _gsub(<List<int>>[_lookup(1, _single(ka, ka))], script: 'dev2');
    gsub.setUint16(gsub.getUint16(4) + 8, 0); // Clear the script's default LangSys offset.
    final FontFace face = FontFace.read(replaceTable(devanagari, 'GSUB', gsub));
    final FontShaper shaper = FontShaper.read(face, indic);
    expect(ShapingPlan.forText('कि').requiresEngine(shaper, 'कि'), isFalse);
  });

  for (final (String script, String text, String tag) in <(String, String, String)>[
    ('Gurmukhi', 'ਕ', 'gur2'),
    ('Odia', 'କ', 'ory2'),
    ('Sinhala', 'ක', 'sinh'),
  ]) {
    test('$script uses the engine even when the font declares $tag', () {
      final FontShaper shaper = withLookups(<List<int>>[_lookup(1, _single(a, a))], script: tag);
      expect(ShapingPlan.forText(text).requiresEngine(shaper, text), isTrue);
    });
  }

  test('type 5 applies the lookup named in its contextual rule', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(5, <int>[3, 1, 1, 12, 0, 1, 1, 1, a]),
      _lookup(1, _single(a, d)),
    ]);
    expect(_glyphs(shaper.shape('A')), <int>[d]);
  });

  test('type 6 applies a chained contextual substitution', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(6, <int>[3, 1, 20, 1, 26, 1, 32, 1, 0, 1, 1, 1, a, 1, 1, b, 1, 1, c]),
      _lookup(1, _single(b, d)),
    ]);
    expect(_glyphs(shaper.shape('ABC')), <int>[a, d, c]);
    expect(_glyphs(shaper.shape('BC')), <int>[b, c]);
  });

  test('type 7 follows a distant extension offset', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(7, <int>[1, 1, 0, 12, 0, 0, ..._single(a, b)]),
    ]);
    expect(_glyphs(shaper.shape('A')), <int>[b]);
  });

  test('type 8 walks a reverse chained lookup', () {
    final FontShaper shaper = withLookups(<List<int>>[
      _lookup(8, <int>[1, 16, 1, 22, 1, 28, 1, d, 1, 1, b, 1, 1, a, 1, 1, c]),
    ]);
    expect(_glyphs(shaper.shape('ABC')), <int>[a, d, c]);
    expect(_glyphs(shaper.shape('BC')), <int>[b, c]);
  });

  test('an axis condition replaces the feature lookup at its selected weight', () {
    final Uint8List variable = testFontBytes('SourceSans3VF-Upright.otf');
    final FontFace original = FontFace.read(variable);
    final FontOutlines outlines = FontOutlines.read(original)!;
    final int a = outlines.glyphOf(0x41), b = outlines.glyphOf(0x42), c = outlines.glyphOf(0x43);
    final FontFace face = FontFace.read(
      replaceTable(
        variable,
        'GSUB',
        _gsub(<List<int>>[_lookup(1, _single(a, b)), _lookup(1, _single(a, c))], varies: true),
      ),
    );
    final FontAxis weight = FontFile.read(face).axes.singleWhere((FontAxis axis) => axis.tag == FontAxisTag.weight);
    expect(_glyphs(FontShaper.read(face, outlines).shape('A')), <int>[b]);
    expect(
      _glyphs(FontShaper.read(face, outlines, coordinates: VariableFontAxes(weight: weight.max)).shape('A')),
      <int>[c],
    );
  });
}

List<int> _glyphs(List<ShapedGlyph> glyphs) => <int>[for (final ShapedGlyph glyph in glyphs) glyph.glyph];

List<int> _lookup(int type, List<int> subtable) => <int>[type, 0, 1, 8, ...subtable];

List<int> _single(int from, int to) => <int>[2, 8, 1, to, 1, 1, from];

List<int> _ligature(int first, List<int> following, int result) => <int>[
  1,
  16 + 2 * following.length,
  1,
  8,
  1,
  4,
  result,
  1 + following.length,
  ...following,
  1,
  1,
  first,
];

ByteData _gsub(
  List<List<int>> lookups, {
  bool varies = false,
  String script = 'latn',
  Map<String, List<int>> features = const <String, List<int>>{
    'liga': <int>[0],
  },
}) {
  final List<int> offsets = <int>[];
  int next = 2 + 2 * lookups.length;
  for (final List<int> lookup in lookups) {
    offsets.add(next);
    next += 2 * lookup.length;
  }
  final int header = varies ? 14 : 10;
  final List<int> scripts = <int>[
    1,
    ..._tag(script),
    8,
    4,
    0,
    0,
    0xFFFF,
    features.length,
    for (int i = 0; i < features.length; i++) i,
  ];
  final List<int> featureList = <int>[features.length], featureTables = <int>[];
  for (final MapEntry<String, List<int>> feature in features.entries) {
    featureList.addAll(<int>[..._tag(feature.key), 2 + 6 * features.length + 2 * featureTables.length]);
    featureTables.addAll(<int>[0, feature.value.length, ...feature.value]);
  }
  featureList.addAll(featureTables);
  final int featuresAt = header + 2 * scripts.length;
  final int lookupsAt = featuresAt + 2 * featureList.length;
  return words(<int>[
    1,
    varies ? 1 : 0,
    header,
    featuresAt,
    lookupsAt,
    if (varies) ...<int>[0, lookupsAt + next],
    ...scripts,
    ...featureList,
    lookups.length,
    ...offsets,
    for (final List<int> lookup in lookups) ...lookup,
    if (varies) ...<int>[
      1, 0, 0, 1, 0, 16, 0, 30, // One feature variation.
      1, 0, 6, 1, 0, 0x2000, 0x4000, // Axis zero, from 0.5 to 1.0.
      1, 0, 1, 0, 0, 12, 0, 1, 1, // Alternate feature activates lookup one.
    ],
  ]);
}

List<int> _tag(String tag) => <int>[
  tag.codeUnitAt(0) << 8 | tag.codeUnitAt(1),
  tag.codeUnitAt(2) << 8 | tag.codeUnitAt(3),
];
