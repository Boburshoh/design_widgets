import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show FontOutlines, LoadedFontReading;
import 'package:design_widgets/src/font_outlines.dart' show FontOutlinesUse;
import 'package:design_widgets/src/loaded_font.dart' show heavierFont;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A variable font keeps a bounded number of its places on its axes, so animating an axis doesn't grow without end.
void main() {
  late LoadedFont font;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    font = DesignFonts.of(await addTestFont('SourceSans3VF-Upright.otf'))!;
  });

  VariableFontAxes weight(double w) => VariableFontAxes(weight: w);

  test('outline variants of the same face use an identical character map', () {
    final FontOutlines light = font.varied(weight(300)).outlines!;
    final FontOutlines heavy = font.varied(weight(700)).outlines!;
    expect(identical(light.characterMap, heavy.characterMap), isTrue);
  });

  test('the outline cache keeps at most 2048 paths and evicts the least recently used', () {
    final FontOutlines outlines = font.varied(weight(350)).outlines!;
    final Path first = outlines.outline(0), second = outlines.outline(1);
    for (int glyph = 2; glyph < 2048; glyph++) {
      outlines.outline(glyph);
      expect(outlines.cachedPathCount, lessThanOrEqualTo(2048));
    }
    expect(outlines.cachedPathCount, 2048);
    expect(outlines.outline(0), same(first));
    outlines.outline(2048);
    expect(outlines.cachedPathCount, 2048);
    expect(outlines.outline(0), same(first));
    expect(outlines.outline(1), isNot(same(second)));
    expect(outlines.cachedPathCount, 2048);
  });

  test('a place asked for again is the same font while it\'s kept', () {
    expect(font.varied(weight(300)), same(font.varied(weight(300))));
    expect(font.varied(weight(300)).variations, weight(300));
  });

  test('past the bound, the place asked for longest ago goes first; the most recent ones stay', () {
    final LoadedFont first = font.varied(weight(201));
    final LoadedFont touched = font.varied(weight(202));
    final List<LoadedFont> others = <LoadedFont>[
      for (int i = 0; i < LoadedFontReading.keptVariants - 2; i++) font.varied(weight(400 + i.toDouble())),
    ];
    // Asked for again, it's the most recent.
    expect(font.varied(weight(202)), same(touched));
    font.varied(weight(800));
    expect(font.varied(weight(202)), same(touched), reason: 'asked for recently');
    for (final (int i, LoadedFont other) in others.indexed.skip(1)) {
      expect(font.varied(weight(400 + i.toDouble())), same(other), reason: 'one of the most recent');
    }
    expect(font.varied(weight(201)), isNot(same(first)), reason: 'asked for longest ago, dropped');
  });

  test('a dropped place is read again as it was: the same outlines, advances and glyphs', () {
    final LoadedFont dropped = font.varied(weight(650));
    final FontOutlines outlines = dropped.outlines!;
    final int a = outlines.glyphOf(0x61), w = outlines.glyphOf(0x57);
    final (double, double, Rect, Rect) measured = (
      outlines.advance(a),
      outlines.advance(w),
      outlines.outline(a).getBounds(),
      outlines.outline(w).getBounds(),
    );
    for (int i = 0; i < LoadedFontReading.keptVariants; i++) {
      font.varied(weight(210 + i.toDouble()));
    }
    final LoadedFont again = font.varied(weight(650));
    expect(again, isNot(same(dropped)));
    expect(again.variations, dropped.variations);
    final FontOutlines read = again.outlines!;
    expect((read.advance(a), read.advance(w), read.outline(a).getBounds(), read.outline(w).getBounds()), measured);
    expect(measured.$1, isNot(font.outlines!.advance(a)), reason: 'heavier than the default');
    expect(again.shaper, isNotNull);
  });

  test('a place varied from another place is kept by the font\'s file too, and bounded with the rest', () {
    final LoadedFont from = font.varied(weight(500));
    final LoadedFont heavier = heavierFont(from, 100);
    expect(heavier.variations, weight(600));
    expect(heavierFont(from, 100), same(heavier));
    for (int i = 0; i < LoadedFontReading.keptVariants; i++) {
      font.varied(weight(220 + i.toDouble()));
    }
    expect(heavierFont(from, 100), isNot(same(heavier)), reason: 'dropped with the file\'s others');
  });
}
