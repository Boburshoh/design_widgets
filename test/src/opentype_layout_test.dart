import 'dart:typed_data';

import 'package:design_widgets/src/font_bytes.dart';
import 'package:design_widgets/src/opentype_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('format 1 coverage indexes its glyphs in order', () {
    final Coverage coverage = Coverage(_words(<int>[1, 2, 5, 9]));
    expect(coverage.glyphs, <int>[5, 9]);
    expect(
      <int>[
        for (final int glyph in <int>[4, 5, 7, 9, 10]) coverage.indexOf(glyph),
      ],
      <int>[-1, 0, -1, 1, -1],
    );
  });

  test('format 2 coverage indexes glyphs across ranges', () {
    final Coverage coverage = Coverage(_words(<int>[2, 2, 10, 12, 0, 14, 15, 3]));
    expect(coverage.glyphs, <int>[10, 11, 12, 14, 15]);
    expect(
      <int>[
        for (final int glyph in <int>[9, 10, 12, 13, 14, 15, 16]) coverage.indexOf(glyph),
      ],
      <int>[-1, 0, 2, -1, 3, 4, -1],
    );
  });

  test('format 1 class definitions index from the first glyph', () {
    final ClassDef classes = ClassDef(_words(<int>[1, 5, 3, 1, 0, 2]));
    expect(
      <int>[
        for (final int glyph in <int>[4, 5, 6, 7, 8]) classes.classOf(glyph),
      ],
      <int>[0, 1, 0, 2, 0],
    );
  });

  test('format 2 class definitions assign a class to each range', () {
    final ClassDef classes = ClassDef(_words(<int>[2, 2, 5, 7, 1, 10, 11, 2]));
    expect(
      <int>[
        for (final int glyph in <int>[4, 5, 7, 8, 10, 11, 12]) classes.classOf(glyph),
      ],
      <int>[0, 1, 1, 0, 2, 2, 0],
    );
  });

  test('selects the requested language system of a script', () {
    final LayoutTable layout = LayoutTable(
      _words(<int>[
        1, 0, 10, 0, 0, // Layout header.
        1, 0x6C61, 0x746E, 8, // Latin script.
        10, 1, 0x454E, 0x4720, 16, // Default and ENG language systems.
        0, 0xFFFF, 0, // Default with no required feature.
        0, 3, 0, // ENG has required feature 3.
      ]),
    );
    const List<String> latin = <String>['latn'];
    expect(layout.requiredFeature(layout.languageSystem(latin, 'ENG ')!), 3);
    expect(layout.requiredFeature(layout.languageSystem(latin, null)!), isNull);
    expect(layout.requiredFeature(layout.languageSystem(latin, 'FRA ')!), isNull);
    expect(layout.languageSystem(const <String>['grek'], 'ENG '), isNull);
  });
}

FontBytes _words(List<int> words) {
  final ByteData data = ByteData(words.length * 2);
  for (final (int index, int word) in words.indexed) {
    data.setUint16(2 * index, word);
  }
  return FontBytes(data, 'GSUB');
}
