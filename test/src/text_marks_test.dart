import 'dart:ui' show Rect;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FontName thai, arimo, roboto, sourceSans, arabic;

  setUpAll(() async {
    Future<FontName> add(String file) => addTestFont(file);

    thai = await add('NotoSansThai-VF.ttf');
    arimo = await add('Arimo-VF.ttf');
    roboto = await add('Roboto-Regular.ttf');
    sourceSans = await add('SourceSans3VF-Upright.otf');
    arabic = await add('NotoSansArabic-VF.ttf');
  });

  RenderDesignText laidOut(String text, FontName font, {double size = 40}) {
    final RenderDesignText render = DesignText(
      text,
      typography: DesignTypography(fontName: font, fontSize: size),
    ).toRenderObject();
    addTearDown(render.dispose);
    return render..layout(const BoxConstraints(), parentUsesSize: true);
  }

  void expectGlyphs(RenderDesignText render, List<int> ids, List<double> positions) {
    final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
    expect(glyphs.map((DrawnTextGlyph glyph) => glyph.glyph), ids);
    final double baseline = render.drawn.linesIn(render.size).single.baseline;
    for (final (int index, DrawnTextGlyph glyph) in glyphs.indexed) {
      expect(glyph.at.dx, closeTo(positions[index], 0.001), reason: 'glyph $index x');
      expect(glyph.at.dy, closeTo(baseline, 0.001), reason: 'glyph $index y');
    }
  }

  test('Thai combining marks have their own outline glyphs and places', () {
    expectGlyphs(
      laidOut('สวัสดี', thai),
      <int>[110, 134, 45, 110, 12, 94],
      <double>[0, 22.890625, 42.96875, 42.578125, 65.46875, 90.1171875],
    );
  });

  test('Thai tone and vowel offsets share their grapheme', () {
    expectGlyphs(laidOut('ที่', thai), <int>[117, 94, 44], <double>[0, 24.2578125, 24.2578125]);
    final RenderDesignText render = laidOut('น้ำ', thai);
    expectGlyphs(render, <int>[71, 59, 49, 86], <double>[0, 24.53125, 23.359375, 24.53125]);
    expect(render.drawn.glyphsIn(render.size).map((DrawnTextGlyph g) => g.character), <int>[0, 1, 1, 1]);
  });

  test('Hebrew points attach to their composed letters', () {
    final RenderDesignText render = laidOut('שָׁלוֹם', arimo);
    expectGlyphs(render, <int>[2539, 2477, 2505, 2567, 2506], <double>[58.75, 72.8125, 37.5390625, 27.1484375, 0]);
    expect(render.drawn.glyphsIn(render.size).map((DrawnTextGlyph g) => g.character), <int>[0, 0, 3, 4, 6]);
  });

  test('Latin marks use separate outlines when there is no composed letter', () {
    expectGlyphs(laidOut('x\u0302', sourceSans), <int>[51, 2306], <double>[0, 7.8125]);
    expectGlyphs(laidOut('a\u0308\u0301', sourceSans), <int>[28, 2427], <double>[0, 10.4296875]);
  });

  test('Latin kerning and Hebrew placement are each applied once', () {
    expectGlyphs(laidOut('AV', roboto), <int>[37, 58], <double>[0, 24.4140625]);
    expectGlyphs(laidOut('לם', arimo, size: 24), <int>[2505, 2506], <double>[15.8203125, 0]);
  });

  test('a line only draws the ligatures formed by its own letters', () {
    const String word = 'office';
    final FontShaper shaper = DesignFonts.of(roboto)!.shaper!;
    for (final double width in <double>[60, 40, 10]) {
      final RenderDesignText render = DesignText(
        word,
        typography: DesignTypography(fontName: roboto, fontSize: 40),
        resizing: TextResizing.autoHeight(width: width),
      ).toRenderObject();
      addTearDown(render.dispose);
      render.layout(const BoxConstraints(), parentUsesSize: true);
      final DrawnText drawn = render.drawn;
      final List<DrawnTextGlyph> glyphs = drawn.glyphsIn(render.size);
      final List<DrawnTextLine> lines = drawn.linesIn(render.size);
      if (width == 60) expect(lines.map((line) => word.substring(line.start, line.end)), <String>['off', 'ice']);
      for (final DrawnTextLine line in lines) {
        expect(
          glyphs.where((g) => g.at.dy == line.baseline).map((g) => (g.character, g.glyph)),
          shaper.shape(word.substring(line.start, line.end)).map((g) => (line.start + g.cluster, g.glyph)),
          reason: 'width $width, letters ${word.substring(line.start, line.end)}',
        );
      }
    }
  });

  test('canonical pairs compose when their font has the glyph', () {
    expect(DesignFonts.of(roboto)!.shaper!.shape('и\u0306 е\u0308').map((g) => g.glyph), <int>[965, 4, 971]);
    expect(DesignFonts.of(roboto)!.shaper!.shape('α\u0301 ι\u0308').map((g) => g.glyph), <int>[926, 4, 936]);
    expect(DesignFonts.of(arimo)!.shaper!.shape('и\u0306 е\u0308 α\u0301').map((g) => g.glyph), <int>[
      609,
      3,
      632,
      3,
      526,
    ]);
    expect(DesignFonts.of(sourceSans)!.shaper!.shape('и\u0306 е\u0308 α\u0301').map((g) => g.glyph), <int>[
      1214,
      1,
      1238,
      1,
      863,
    ]);
    final ShapedGlyph alef = DesignFonts.of(arabic)!.shaper!.shape('ا\u0653').single;
    expect((alef.glyph, alef.xAdvance), (58, 235));
  });

  test('Hebrew points are ordered before substitution and positioning', () {
    final FontShaper shaper = DesignFonts.of(arimo)!.shaper!;
    expect(shaper.shape('שַׁבָּת').reversed.map((g) => (g.glyph, g.xOffset)), <(int, double)>[
      (2519, 0),
      (2477, 560),
      (2546, 0),
      (2476, 720),
      (2539, 0),
    ]);
    expect(shaper.shape('בְּרֵאשִׁית').reversed.map((g) => (g.glyph, g.xOffset, g.yOffset)), <(int, double, double)>[
      (2519, 0, 0),
      (2502, -41, 0),
      (2473, 720, 0),
      (2539, 0, 0),
      (2493, -41, 0),
      (2474, 820, 0),
      (2517, 0, 0),
      (2469, 560, -20),
      (2546, 0, 0),
    ]);
  });

  test('a Latin circumflex keeps its anchor in a Hebrew paragraph', () {
    final FontShaper shaper = DesignFonts.of(arimo)!.shaper!;
    for (final String text in <String>['x\u0302', 'x\u0302 שלום', 'שלום x\u0302']) {
      final Map<int, ShapedGlyph> shapes = <int, ShapedGlyph>{
        for (final ShapedGlyph glyph in shaper.shape(text)) glyph.cluster: glyph,
      };
      final int x = text.indexOf('x');
      expect(shapes[x]!.xAdvance + shapes[x + 1]!.xOffset, 500, reason: text);
    }
    final List<int> hebrew = shaper.shape('שַׁבָּת').map((g) => g.glyph).toList();
    expect(shaper.shape('x\u0302 שַׁבָּת').where((g) => g.cluster >= 3).map((g) => g.glyph), hebrew);
    expect(shaper.shape('שַׁבָּת x\u0302').where((g) => g.cluster < 7).map((g) => g.glyph), hebrew);
  });

  test('a caret follows the visual edges inside a right-to-left stretch of a left-to-right line', () {
    const Map<String, List<double>> placements = <String, List<double>>{
      'x שלום': <double>[0, 20, 119.10, 89.85, 68.65, 58.25, 119.10],
      'ab שלום cd': <double>[0, 22.284, 44.568, 143.629, 114.404, 93.155, 82.804, 143.629, 154.771, 174.742, 197.026],
    };
    for (final MapEntry<String, List<double>> sample in placements.entries) {
      final RenderDesignText render = laidOut(sample.key, arimo);
      for (final (int offset, double x) in sample.value.indexed) {
        expect(render.drawn.caretIn(render.size, offset).left, closeTo(x, 0.2), reason: '${sample.key} offset $offset');
      }
    }
    final RenderDesignText render = laidOut('x שלום', arimo);
    final Rect selected = render.drawn.selectionIn(render.size, 3, 4).single;
    expect(selected.left, closeTo(68.65, 0.2));
    expect(selected.right, closeTo(89.85, 0.2));
  });

  test('caret and selection can divide a composed outline', () {
    final RenderDesignText render = laidOut('a\u0308\u0301Z', sourceSans);
    final DrawnText drawn = render.drawn;
    final List<double> xs = <double>[for (int at = 0; at <= 4; at++) drawn.caretIn(render.size, at).left];
    expect(xs[1], closeTo((xs[0] + xs[2]) / 2, 0.001));
    expect(xs[1], greaterThan(xs[0]));
    expect(xs[3], xs[2]);
    final Rect selected = drawn.selectionIn(render.size, 1, 2).single;
    expect((selected.left, selected.right), (xs[1], xs[2]));
  });

  test('an unconsumed selector leaves the caret at the end of its base', () {
    final RenderDesignText render = laidOut('A©\uFE0FB', roboto);
    final DrawnText drawn = render.drawn;
    final double afterBase = drawn.caretIn(render.size, 2).left;
    expect(afterBase, drawn.caretIn(render.size, 3).left);
    expect(afterBase, drawn.glyphsIn(render.size).last.at.dx);
  });
}
