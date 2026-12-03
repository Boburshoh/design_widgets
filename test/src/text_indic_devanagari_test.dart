import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/indic_text.dart';
import '../support/pixels.dart';

typedef _Glyph = (int glyph, int cluster, int advance, int x, int y);

// HarfBuzz 14.3.1, tool/reference_shape.sh with --remove-default-ignorables for join controls.
const Map<String, List<_Glyph>> _reference = <String, List<_Glyph>>{
  'नमस्ते': [(75, 0, 555, 0, 0), (80, 1, 598, 0, 0), (256, 2, 389, 0, 0), (71, 4, 570, 0, 0), (40, 4, 0, 0, 0)],
  'हिन्दी': [(544, 0, 259, 0, 0), (88, 0, 531, 0, 0), (245, 2, 309, 0, 0), (73, 4, 531, 0, 0), (33, 4, 259, 0, 0)],
  'कि': [(545, 0, 259, 0, 0), (56, 0, 768, 0, 0)],
  'र्कि': [(590, 0, 259, 0, 0), (56, 0, 768, 0, 0), (785, 0, 0, 0, 0)],
  'कर्म': [(56, 0, 768, 0, 0), (80, 1, 598, 0, 0), (506, 1, 0, 0, 0)],
  'कर्मी': [(56, 0, 768, 0, 0), (80, 1, 598, 0, 0), (643, 1, 259, 0, 0)],
  'क्र': [(295, 0, 768, 0, 0)],
  'ट्र': [(66, 0, 504, 0, 0), (508, 0, 0, -34, 0)],
  'प्र': [(309, 0, 569, 0, 0)],
  'त्र': [(304, 0, 552, 0, 0)],
  'क्ष': [(90, 0, 717, 0, 0)],
  'ज्ञ': [(91, 0, 641, 0, 0)],
  'श्र': [(317, 0, 708, 0, 0)],
  'द्ध': [(448, 0, 799, 0, 0)],
  'द्य': [(453, 0, 630, 0, 0)],
  'क्त': [(232, 0, 536, 0, 0), (71, 2, 570, 0, 0)],
  'स्त्री': [(256, 0, 389, 0, 0), (304, 2, 552, 0, 0), (33, 2, 259, 0, 0)],
  'राष्ट्र': [(82, 0, 409, 0, 0), (31, 0, 259, 0, 0), (467, 2, 584, 0, 0), (508, 2, 0, -74, 0)],
  'क़': [(221, 0, 768, 0, 0)],
  'ड़': [(225, 0, 535, 0, 0)],
  'कें': [(56, 0, 768, 0, 0), (512, 0, 0, -221, 0)],
  'किं': [(560, 0, 259, 0, 0), (56, 0, 768, 0, 0), (785, 0, 0, 0, 0)],
  'काँ': [(56, 0, 768, 0, 0), (31, 0, 259, 0, 0), (101, 0, 0, 0, 0)],
  'कः': [(56, 0, 768, 0, 0), (102, 0, 202, 0, 0)],
  'कृ': [(56, 0, 768, 0, 0), (36, 0, 0, -221, 0)],
  'कू': [(56, 0, 768, 0, 0), (35, 0, 0, -221, 0)],
  'रु': [(493, 0, 598, 0, 0)],
  'रू': [(494, 0, 777, 0, 0)],
  'ह्म': [(473, 0, 801, 0, 0)],
  'क्\u200Cष': [(56, 0, 768, 0, 0), (103, 0, 0, -221, 0), (86, 3, 578, 0, 0)],
  'क्\u200Dष': [(232, 0, 550, 0, 0), (86, 3, 578, 0, 0)],
  'र्\u200Dय': [(507, 0, 309, 0, 0), (81, 3, 580, 0, 0)],
  'ि': [(32, 0, 259, 0, 0), (789, 0, 510, 0, 0)],
  'ॐ': [(126, 0, 912, 0, 0)],
  '१२३': [(114, 0, 520, 0, 0), (115, 1, 520, 0, 0), (116, 2, 520, 0, 0)],
  'क।': [(56, 0, 768, 0, 0), (128, 1, 379, 0, 0)],
  'स्ते': [(256, 0, 389, 0, 0), (71, 2, 570, 0, 0), (40, 2, 0, 0, 0)],
};
const String _font = 'NotoSansDevanagari-Regular.ttf';
const double _size = 40;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Map<String, List<ReferenceGlyph>> grid = gridReferenceFor(_font);
  late FontRegistry fonts;
  late FontName devanagari, roboto;
  setUpAll(() async {
    fonts = FontRegistry();
    devanagari = await addTestFont(_font, registry: fonts);
    roboto = await addTestFont('Roboto-Regular.ttf', registry: fonts);
  });
  tearDownAll(() => fonts.dispose());

  RenderDesignText layOut(String word, FontName font) {
    final RenderDesignText render = DesignText(
      word,
      typography: DesignTypography(fontName: font, fontSize: _size),
    ).toRenderObject(fonts: fonts);
    addTearDown(render.dispose);
    return render..layout(const BoxConstraints(), parentUsesSize: true);
  }

  group('Devanagari shaping in font units', () {
    for (final MapEntry<String, List<_Glyph>> sample in _reference.entries) {
      test(sample.key, () {
        final FontShaper shaper = fonts.of(devanagari)!.shaper!;
        expect(
          shaper.shape(sample.key).map((ShapedGlyph g) => (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset)),
          sample.value,
        );
      });
    }
  });

  group('Devanagari outline origins on the text grid', () {
    for (final String word in _reference.keys) {
      test(word, () => expectGridOrigins(layOut(word, devanagari), grid[word]!));
    }
  });

  test('Roboto and fallback Devanagari share an outlined line and keep their reference glyphs', () {
    final RenderDesignText render = layOut('Hi नमस्ते', roboto);
    expectGridOrigins(render, <ReferenceGlyph>[
      ...latinPrefixGrid,
      for (final (int glyph, int cluster, int advance, int x, int y) in grid['नमस्ते']!)
        (glyph, cluster + 3, advance, x, y),
    ]);
  });

  test('carets divide the advancing glyphs of कि and स्ते by their source characters', () {
    for (final String word in <String>['कि', 'स्ते']) {
      expectGridCarets(layOut(word, devanagari), word, grid[word]!);
    }
  });

  testWidgets('a dashed stroke leaves gaps on the Devanagari side of a mixed line', (WidgetTester tester) async {
    const List<Fill> green = <Fill>[SolidFill(HexColor(0x00FF00))];
    final GlobalKey boundary = GlobalKey();
    Future<Set<int>> strokePixels(Stroke stroke) async {
      await tester.pumpWidget(
        DesignFontScope(
          fonts: fonts,
          child: Directionality(
            textDirection: .ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: RepaintBoundary(
                key: boundary,
                child: DesignText(
                  'Hi नमस्ते',
                  typography: DesignTypography(fontName: roboto, fontSize: _size),
                  resizing: const .fixedSize(width: 180, height: 70),
                  stroke: stroke,
                ),
              ),
            ),
          ),
        ),
      );
      final Pixels pixels = await capturePixels(tester, find.byKey(boundary));
      final int from = (latinPrefixGrid.fold<int>(0, (int pen, ReferenceGlyph g) => pen + g.$3) * _size / 1024).ceil();
      return <int>{
        for (int row = 0; row < pixels.height; row++)
          for (int col = from; col < pixels.width; col++)
            if (_green(pixels, row * pixels.width + col)) row * pixels.width + col,
      };
    }

    final Set<int> solid = await strokePixels(const Stroke(fill: green, weight: 3, position: .center));
    final Set<int> dashed = await strokePixels(
      const Stroke(
        fill: green,
        weight: 3,
        position: .center,
        settings: .basic(style: .custom(<double>[5, 8])),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(solid.intersection(dashed), isNotEmpty);
    expect(solid.difference(dashed), isNotEmpty);
    expect(dashed.length, lessThan(solid.length));
  });
}

bool _green(Pixels pixels, int at) {
  final int offset = at * 4;
  return pixels.rgba[offset] < 32 &&
      pixels.rgba[offset + 1] > 200 &&
      pixels.rgba[offset + 2] < 32 &&
      pixels.rgba[offset + 3] > 200;
}
