import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart' show VariableFontAxes;
import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import 'font_broken_test.dart' show replaceTable, tableEntry, words;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Uint8List roboto = testFontBytes('Roboto-Regular.ttf');
  final Uint8List thai = testFontBytes('NotoSansThai-VF.ttf');
  final Uint8List arabic = testFontBytes('NotoSansArabic-VF.ttf');
  final Uint8List sourceSans = testFontBytes('SourceSans3VF-Upright.otf');

  test('single adjustment moves a glyph and adds to its advance', () {
    expect(
      _positions(_shaper(roboto).shape('A', features: const <String, bool>{'cpsp': true})),
      <(int, int, double, double, double)>[(37, 0, 1408, 36, 0)],
    );
  });

  test('pair adjustment finds an explicit Thai digit pair', () {
    expect(_positions(_shaper(thai).shape('๕๘')), <(int, int, double, double, double)>[
      (14, 0, 530, 0, 0),
      (13, 1, 565, 0, 0),
    ]);
  });

  test('extension finds a Source Sans class pair and its variation delta', () {
    const String text = 'AV';
    expect(_positions(_shaper(sourceSans).shape(text)), <(int, int, double, double, double)>[
      (2, 0, 510, 0, 0),
      (23, 1, 482, 0, 0),
    ]);
    final FontShaper black = _shaper(sourceSans, axes: const VariableFontAxes(weight: 900));
    final List<ShapedGlyph> shaped = black.shape(text);
    expect(_positions(shaped), <(int, int, double, double, double)>[(2, 0, 564, 0, 0), (23, 1, 572, 0, 0)]);
    expect(black.shape(text, features: const <String, bool>{'kern': false}).first.xAdvance, 584);
  });

  test('Latin kerning agrees with the engine glyph boxes', () async {
    const String family = 'Roboto positioning test';
    const double size = 64;
    await ui.loadFontFromList(roboto, fontFamily: family);
    final ui.Paragraph paragraph =
        (ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: .ltr))
              ..pushStyle(ui.TextStyle(fontFamily: family, fontSize: size))
              ..addText('AV'))
            .build()
          ..layout(const ui.ParagraphConstraints(width: 240));
    addTearDown(paragraph.dispose);
    final double space = paragraph.getBoxesForRange(1, 2).single.left - paragraph.getBoxesForRange(0, 1).single.left;
    final FontFace face = FontFace.read(roboto);
    final FontOutlines outlines = FontOutlines.read(face)!;
    final FontShaper shaper = FontShaper.read(face, outlines);
    final ShapedGlyph first = shaper.shape('AV').first;
    final ShapedGlyph unkerned = shaper.shape('AV', features: const <String, bool>{'kern': false}).first;
    expect(first.xAdvance - unkerned.xAdvance, -87);
    expect(space, closeTo(first.xAdvance * size / outlines.unitsPerEm, 0.001));
  });

  test('cursive attachment aligns the exit and entry anchors', () {
    final FontShaper shaper = _shaper(replaceTable(roboto, 'GPOS', _cursive()));
    expect(
      _positions(shaper.shape('AB', features: const <String, bool>{'curs': true})),
      <(int, int, double, double, double)>[(37, 0, 1200, 0, 0), (38, 1, 1175, -100, 60)],
    );
  });

  test('mark-to-base uses the Thai anchor and varies it with weight', () {
    expect(_positions(_shaper(thai).shape('วั')), <(int, int, double, double, double)>[
      (134, 0, 492, 0, 0),
      (45, 1, 0, 10, 0),
    ]);
    expect(
      _positions(_shaper(thai, axes: const VariableFontAxes(weight: 900)).shape('วั')),
      <(int, int, double, double, double)>[(134, 0, 526, 0, 0), (45, 1, 0, 30, 0)],
    );
  });

  test('mark-to-ligature uses an anchor on lam-alef', () {
    expect(_positions(_shaper(arabic).shape('ﻻَ')), <(int, int, double, double, double)>[
      (704, 0, 582, 0, 0),
      (292, 1, 0, -64, 94),
    ]);
  });

  test('mark-to-mark stacks a Thai tone mark on a vowel sign', () {
    expect(
      _positions(_shaper(thai).shape('ที่', features: const <String, bool>{'ccmp': false})),
      <(int, int, double, double, double)>[(117, 0, 609, 0, 0), (94, 1, 0, -3, 0), (42, 2, 0, -3, 236)],
    );
  });

  test('contextual positioning invokes a lookup on the matching second glyph', () {
    final FontShaper shaper = _shaper(replaceTable(roboto, 'GPOS', _context()));
    expect(_positions(shaper.shape('AB')), <(int, int, double, double, double)>[
      (37, 0, 1336, 0, 0),
      (38, 1, 1275, 50, 0),
    ]);
    expect(shaper.shape('CB').last.xOffset, 0);
  });

  test('chained positioning uses the preceding Arabic glyph as context', () {
    final FontShaper shaper = _shaper(arabic);
    expect(_positions(shaper.shape('را')), <(int, int, double, double, double)>[
      (984, 0, 367, 0, 0),
      (46, 1, 213, 0, 0),
    ]);
    expect(shaper.shape('ا').single.xAdvance, 238);
  });

  for (final (String name, ByteData table) in <(String, ByteData)>[
    ('cursive', _cursive()),
    ('contextual', _context()),
  ]) {
    test('a $name table cut to each byte length leaves the nominal positions', () {
      for (int length = 0; length < table.lengthInBytes; length++) {
        final Uint8List bytes = replaceTable(roboto, 'GPOS', ByteData.sublistView(table, 0, length));
        final List<ShapedGlyph> glyphs = _shaper(bytes).shape('AB', features: const <String, bool>{'curs': true});
        expect(_positions(glyphs), <(int, int, double, double, double)>[
          (37, 0, 1336, 0, 0),
          (38, 1, 1275, 0, 0),
        ], reason: 'cut to $length bytes of ${table.lengthInBytes}');
      }
    });
  }

  test('each cut of a Thai positioning or definition table can still be shaped', () {
    final ByteData font = ByteData.sublistView(thai);
    for (final String tag in <String>['GPOS', 'GDEF']) {
      final int entry = tableEntry(thai, tag);
      final int start = font.getUint32(entry + 8);
      final int count = font.getUint32(entry + 12);
      for (int length = 0; length < count; length++) {
        final Uint8List cut = replaceTable(thai, tag, ByteData.sublistView(font, start, start + length));
        expect(_shaper(cut).shape('ที่ น้ำ วั'), isNotEmpty, reason: '$tag at $length bytes');
      }
    }
  });
}

FontShaper _shaper(Uint8List bytes, {VariableFontAxes axes = VariableFontAxes.none}) {
  final FontFace face = FontFace.read(bytes);
  return FontShaper.read(face, FontOutlines.read(face, coordinates: axes)!, coordinates: axes);
}

List<(int, int, double, double, double)> _positions(List<ShapedGlyph> glyphs) => <(int, int, double, double, double)>[
  for (final ShapedGlyph g in glyphs) (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset),
];

const int _a = 37, _b = 38;

const List<int> _latin = <int>[
  1, 0, 10, 30, 44, // Layout header with the script, feature and lookup lists.
  1, 0x6C61, 0x746E, 8, // Latin script.
  4, 0, 0, 0xFFFF, 1, 0, // Default language enables feature zero.
];

ByteData _cursive() => words(<int>[
  ..._latin,
  1, 0x6375, 0x7273, 8, 0, 1, 0, // curs enables lookup zero.
  1, 4, 3, 0, 1, 8, // One cursive attachment lookup.
  1, 28, 2, 0, 14, 20, 0, // A has an exit anchor, B an entry anchor.
  1, 1200, 80, // Exit anchor on A.
  2, 100, 20, 0, // Entry anchor on B with a contour point index.
  1, 2, _a, _b, // Coverage in entry and exit record order.
]);

ByteData _context() => words(<int>[
  ..._latin,
  1, 0x6B65, 0x726E, 8, 0, 1, 0, // kern enables lookup zero.
  2, 6, 40, 7, 0, 1, 8, // The first lookup is contextual.
  3, 2, 1, 14, 20, 1, 1, // Two input coverages, with nested lookup one on the second glyph.
  1, 1, _a, 1, 1, _b, // The input sequence is A, B.
  1, 0, 1, 8, // The second lookup is a single adjustment.
  1, 8, 1, 50, 1, 1, _b, // Move B by 50 font units.
]);
