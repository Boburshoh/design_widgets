import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

typedef _Glyph = (int glyph, int cluster, num advance, num x, num y);
typedef _Sample = ({String hex, String text, List<_Glyph> glyphs});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Regenerate with dart tool/marks_reference.dart and the recorded version of HarfBuzz.
  // Read the Unicode data part with perl tool/marks_unicode.pl <HarfBuzz 14.3.1 source>/src.
  final List<String> lines = const LineSplitter().convert(
    utf8.decode(gzip.decode(File('test/reference/marks.txt.gz').readAsBytesSync())),
  );
  final Map<(String, String), List<_Sample>> samples = _samples(lines);
  test('Unicode 17 orders the combining left arrowhead below before the grave', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontShaper shaper = fonts.of(await addTestFont('Roboto-Bold.ttf', registry: fonts))!.shaper!;
    expect(
      shaper.shape('A\u0300\u1DFA', script: 'latn').map((g) => (g.glyph, g.cluster, g.xAdvance)),
      <(int, int, num)>[(639, 0, 1378), (0, 0, 908)],
    );
  });

  test('a positioned mark has no advance when it resolves its attachment', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontShaper shaper = fonts.of(await addTestFont('Arimo-VF.ttf', registry: fonts))!.shaper!;
    expect(
      shaper
          .shape('\u05D0\u0323\u05B9\u059A', script: 'hebr')
          .map((g) => (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset)),
      <_Glyph>[(2493, 0, 1286, 0, 0), (2478, 1, 0, 85, 0), (732, 1, 0, 0, 0), (2447, 3, 0, 1060, -40)],
    );
  });

  test('both fonts cover all combining diacritics and Hebrew points', () {
    expect(samples, hasLength(8));
    for (final MapEntry<(String, String), List<_Sample>>(key: (font, script), value: rows) in samples.entries) {
      final Set<int> singleMarks = <int>{
        for (final _Sample sample in rows)
          if (sample.text.runes.length == 2) sample.text.runes.last,
      };
      expect(singleMarks, containsAll(<int>[for (int c = 0x0300; c <= 0x036F; c++) c]), reason: '$font $script');
      if (script == 'hebr') {
        expect(singleMarks, containsAll(<int>[for (int c = 0x0591; c <= 0x05C7; c++) c]), reason: font);
      }
    }
  });
  for (final MapEntry<(String, String), List<_Sample>>(key: (font, script), value: rows) in samples.entries) {
    test('$font $script agrees with HarfBuzz on every mark sequence', () async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      final FontShaper shaper = fonts.of(await addTestFont(font, registry: fonts))!.shaper!;
      var differences = 0;
      final StringBuffer examples = StringBuffer();
      for (final _Sample sample in rows) {
        final List<_Glyph> actual = <_Glyph>[
          for (final ShapedGlyph g in shaper.shape(sample.text, script: script))
            (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset),
        ];
        if (listEquals(actual, sample.glyphs)) continue;
        if (differences++ < 8) {
          examples.writeln('${sample.hex} · HarfBuzz ${sample.glyphs} · package $actual');
        }
      }
      final String summary = '$font $script · $differences of ${rows.length} differ';
      stdout.writeln(summary);
      expect(differences, 0, reason: '$summary\n$examples');
    });
  }
}

Map<(String, String), List<_Sample>> _samples(List<String> lines) {
  final Map<(String, String), List<_Sample>> groups = {};
  late List<_Sample> current;
  for (final String line in lines.skip(1)) {
    if (line.startsWith('## ')) {
      final List<String> words = line.split(' ');
      current = groups[(words[1], words[2])] = <_Sample>[];
      continue;
    }
    final List<String> fields = line.split('\t');
    final String hex = fields[0];
    final String text = String.fromCharCodes(hex.split(' ').map((part) => int.parse(part, radix: 16)));
    current.add((
      hex: hex,
      text: text,
      glyphs: fields[1].isEmpty ? <_Glyph>[] : fields[1].split(' ').map(_glyph).toList(),
    ));
  }
  return groups;
}

_Glyph _glyph(String encoded) {
  final List<int> values = encoded.split(',').map(int.parse).toList();
  return (values[0], values[1], values[2], values[3], values[4]);
}
