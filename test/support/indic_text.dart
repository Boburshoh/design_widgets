import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'pixels.dart';

typedef ReferenceGlyph = (int glyph, int cluster, int advance, int x, int y);

final Map<String, Object?> _gridFixture =
    jsonDecode(File('test/reference/indic_text_grid.json').readAsStringSync()) as Map<String, Object?>;

Map<String, List<ReferenceGlyph>> gridReferenceFor(String file, [int? weight]) {
  final Map<String, Object?> fonts = _gridFixture['fonts']! as Map<String, Object?>;
  final Map<String, Object?> weights = fonts[file]! as Map<String, Object?>;
  final Map<String, Object?> words = weights[weight?.toString() ?? 'default']! as Map<String, Object?>;
  return <String, List<ReferenceGlyph>>{
    for (final MapEntry<String, Object?>(:key, :value) in words.entries)
      key: (value! as List<Object?>).map(_gridGlyph).toList(),
  };
}

ReferenceGlyph _gridGlyph(Object? row) {
  final List<int> values = (row! as List<Object?>).cast<int>();
  return (values[0], values[1], values[2], values[3], values[4]);
}

void checkIndicText(String file, Map<int?, Map<String, List<ReferenceGlyph>>> samples, List<String> caretWords) {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FontRegistry registry;
  late FontName name, latin;
  setUpAll(() async {
    registry = FontRegistry();
    name = await addTestFont(file, registry: registry);
    latin = await addTestFont('Roboto-Regular.ttf', registry: registry);
  });
  tearDownAll(() => registry.dispose());

  RenderDesignText layout(String text, {required FontName font, VariableFontAxes? axes}) {
    final RenderDesignText render = DesignText(
      text,
      typography: DesignTypography(fontName: font, fontSize: _size, variableFontAxes: axes),
    ).toRenderObject(fonts: registry);
    addTearDown(render.dispose);
    return render..layout(const BoxConstraints(), parentUsesSize: true);
  }

  for (final MapEntry<int?, Map<String, List<ReferenceGlyph>>>(
        key: int? weight,
        value: Map<String, List<ReferenceGlyph>> words,
      )
      in samples.entries) {
    final VariableFontAxes? axes = weight == null ? null : VariableFontAxes(weight: weight.toDouble());
    final Map<String, List<ReferenceGlyph>> grid = gridReferenceFor(file, weight);
    group(weight == null ? 'default face' : 'weight $weight', () {
      for (final MapEntry<String, List<ReferenceGlyph>>(key: String word, value: List<ReferenceGlyph> reference)
          in words.entries) {
        test('$word glyphs and clusters match the reference in font units', () {
          final LoadedFont font = registry.of(name)!;
          final FontShaper shaper = (axes == null ? font : font.varied(axes)).shaper!;
          expect(
            shaper.shape(word).map((ShapedGlyph g) => (g.glyph, g.cluster, g.xAdvance, g.xOffset, g.yOffset)),
            reference,
          );
        });
        test('$word outline origins match the reference on the text grid', () {
          expectGridOrigins(layout(word, font: name, axes: axes), grid[word]!);
        });
      }
      for (final String word in caretWords) {
        test('$word divides each cluster advance evenly at the caret stops', () {
          expectGridCarets(layout(word, font: name, axes: axes), word, grid[word]!);
        });
      }
    });
  }

  final int? firstWeight = samples.keys.first;
  final String first = samples[firstWeight]!.keys.first;
  test('Latin and $first keep their font and outline placement in a mixed line', () {
    expectGridOrigins(layout('Hi $first', font: latin), <ReferenceGlyph>[
      ...latinPrefixGrid,
      for (final (int id, int cluster, int advance, int x, int y) in gridReferenceFor(file, firstWeight)[first]!)
        (id, cluster + 3, advance, x, y),
    ]);
  });

  testWidgets('dashed stroke leaves gaps in the outlines of $first', (WidgetTester tester) async {
    Future<Set<int>> strokePixels({required bool dashed}) async {
      final Pixels pixels = await captureWidget(
        tester,
        DesignFontScope(
          fonts: registry,
          child: DesignText(
            first,
            typography: DesignTypography(fontName: name, fontSize: _size),
            resizing: const .fixedSize(width: 240, height: 80),
            stroke: Stroke(
              fill: const <Fill>[SolidFill(HexColor(0x00FF00))],
              weight: 3,
              position: .center,
              settings: dashed ? const .basic(style: .custom(<double>[5, 8])) : const .basic(),
            ),
          ),
        ),
        size: const Size(240, 80),
      );
      return <int>{
        for (int at = 0; at < pixels.rgba.length; at += 4)
          if (pixels.rgba[at] < 32 &&
              pixels.rgba[at + 1] > 200 &&
              pixels.rgba[at + 2] < 32 &&
              pixels.rgba[at + 3] > 200)
            at,
      };
    }

    final Set<int> solid = await strokePixels(dashed: false);
    final Set<int> dashed = await strokePixels(dashed: true);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(solid.intersection(dashed), isNotEmpty);
    expect(solid.difference(dashed), isNotEmpty);
    expect(dashed.length, lessThan(solid.length));
  });
}

const double _size = 40;
const double _gridPixel = _size / 1024;

// Roboto Regular, HarfBuzz 14.3.1, with the same grid options as indic_text_grid.json.
const List<ReferenceGlyph> latinPrefixGrid = <ReferenceGlyph>[
  (44, 0, 730, 0, 0),
  (77, 1, 249, 0, 0),
  (4, 2, 254, 0, 0),
];

void expectGridOrigins(RenderDesignText render, List<ReferenceGlyph> reference) {
  final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
  expect(glyphs.map((DrawnTextGlyph g) => (g.glyph, g.character)), reference.map((g) => (g.$1, g.$2)));
  final double baseline = render.drawn.linesIn(render.size).single.baseline;
  int pen = 0;
  for (final (int index, (_, _, int advance, int x, int y)) in reference.indexed) {
    expect(glyphs[index].at.dx, closeTo((pen + x) * _gridPixel, 0.001), reason: 'glyph $index x');
    expect(glyphs[index].at.dy, closeTo(baseline - y * _gridPixel, 0.001), reason: 'glyph $index y');
    pen += advance;
  }
}

void expectGridCarets(RenderDesignText render, String word, List<ReferenceGlyph> reference) {
  final Map<int, int> advances = <int, int>{};
  for (final (_, int cluster, int advance, _, _) in reference) {
    advances.update(cluster, (int known) => known + advance, ifAbsent: () => advance);
  }
  final List<int> starts = <int>[...advances.keys, word.length];
  int pen = 0;
  for (final (int i, MapEntry<int, int>(key: int start, value: int advance)) in advances.entries.indexed) {
    final int end = starts[i + 1];
    for (int at = start; at < end; at++) {
      final double x = (pen + advance * (at - start) / (end - start)) * _gridPixel;
      expect(render.drawn.caretIn(render.size, at).left, closeTo(x, 0.001), reason: '$word caret $at');
    }
    pen += advance;
  }
  expect(render.drawn.caretIn(render.size, word.length).left, closeTo(pen * _gridPixel, 0.001));
}
