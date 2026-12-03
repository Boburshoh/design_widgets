import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

typedef _Glyph = (int glyph, int cluster, num advance, num x, num y);
typedef _Sample = ({String hex, String text, List<_Glyph> expected});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final List<File> files =
      Directory('test/reference')
          .listSync()
          .whereType<File>()
          .where((File file) => file.path.endsWith('.txt.gz') && file.uri.pathSegments.last != 'marks.txt.gz')
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  for (final File file in files) {
    final String script = file.uri.pathSegments.last.split('.').first;
    final List<String> lines = const LineSplitter().convert(utf8.decode(gzip.decode(file.readAsBytesSync())));
    final String font = RegExp(r'\bfont=([^ ]+)').firstMatch(lines.first)!.group(1)!;
    group(script, () {
      late FontRegistry fonts;
      late FontShaper shaper;
      setUpAll(() async {
        fonts = FontRegistry();
        final FontName name = await addTestFont(font, registry: fonts);
        shaper = fonts.of(name)!.shaper!;
      });
      tearDownAll(() => fonts.dispose());

      for (final MapEntry<String, List<_Sample>>(key: String family, value: List<_Sample> samples) in _families(
        lines.skip(1),
      ).entries) {
        test(family, () => _expectFamily(shaper, script, family, samples));
      }
    });
  }
}

Map<String, List<_Sample>> _families(Iterable<String> lines) {
  final Map<String, List<_Sample>> families = <String, List<_Sample>>{};
  late List<_Sample> samples;
  for (final String line in lines) {
    if (line.startsWith('## ')) {
      samples = families[line.substring(3)] = <_Sample>[];
      continue;
    }
    final int tab = line.indexOf('\t');
    final String hex = line.substring(0, tab);
    final String text = String.fromCharCodes(hex.split(' ').map((String value) => int.parse(value, radix: 16)));
    final String glyphs = line.substring(tab + 1);
    samples.add((hex: hex, text: text, expected: glyphs.isEmpty ? <_Glyph>[] : glyphs.split(' ').map(_glyph).toList()));
  }
  return families;
}

_Glyph _glyph(String entry) {
  final List<int> fields = entry.split(',').map(int.parse).toList();
  return (fields[0], fields[1], fields[2], fields[3], fields[4]);
}

void _expectFamily(FontShaper shaper, String script, String family, List<_Sample> samples) {
  int differences = 0;
  final StringBuffer examples = StringBuffer();
  for (final _Sample sample in samples) {
    final List<_Glyph> actual = <_Glyph>[
      for (final ShapedGlyph g in shaper.shape(sample.text)) (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset),
    ];
    if (listEquals(sample.expected, actual)) continue;
    if (differences++ < 10) {
      examples
        ..writeln('${sample.hex} · ${sample.text}')
        ..writeln('  HarfBuzz ${sample.expected}')
        ..writeln('  package  $actual');
    }
  }
  final String summary = '$script $family · $differences of ${samples.length} differ';
  stdout.writeln(summary);
  expect(differences, 0, reason: '$summary\n$examples');
}
