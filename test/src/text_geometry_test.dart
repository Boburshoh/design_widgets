import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/text_paragraphs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:design_widgets/src/text_typeset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TextTypeset typesetFor(
    FontRegistry fonts,
    FontName font,
    String text, {
    double fontSize = 24,
    HorizontalTextAlign align = .left,
    List<TextParagraphStyle> paragraphs = const <TextParagraphStyle>[TextParagraphStyle.plain],
  }) {
    final TextTypeset typeset = TextTypeset(
      fonts: fonts,
      text: TypesetText.cased(text, const <StyledTextSegment>[], .asTyped),
      style: TypesetStyle.of(DesignTypography(fontName: font, fontSize: fontSize)),
      layout: TypesetLayout(
        paragraphs: paragraphs,
        align: align,
        hangingPunctuation: false,
        hangingLists: false,
        wrapStyle: .auto,
      ),
      measuredWith: KeyedPaint(key: #measure, paint: ui.Paint()),
    );
    addTearDown(typeset.dispose);
    return typeset;
  }

  void Function() paintOf(TextTypeset typeset) {
    final LaidOutText layout = typeset.layoutAt(null);
    final ui.Size box = ui.Size(layout.width, layout.boxHeight(.standard));
    final ui.Offset at = layout.origin(box, .standard, .top);
    final TextPaintPlan plan = TextPaintPlan(
      box: box,
      at: at,
      ink: layout.ink(at),
      fill: const <Fill>[Fill.solid(HexColor(0x000000))],
      stroke: null,
      effects: const <TextEffect>[],
    );
    return () {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      plan.paint(ui.Canvas(recorder), layout.drawingAt(at.dy), ui.Offset.zero);
      recorder.endRecording().dispose();
    };
  }

  for (final (String fixture, String word) in <(String, String)>[
    ('NotoSansThai-VF.ttf', 'ที่'),
    ('NotoSansArabic-VF.ttf', 'مُحَمَّد'),
  ]) {
    test('a second paint of $word reuses the shaped run and its layout', () async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      final FontName font = await addTestFont(fixture, registry: fonts);
      final TextTypeset typeset = typesetFor(fonts, font, word);
      final void Function() paint = paintOf(typeset);
      paint();
      final counts = typeset.workCounts;
      final int paragraphs = counts.paragraphs, lookups = counts.lookups, paths = counts.paths;
      expect(counts.shapes, 1);
      expect(lookups, greaterThan(0));
      expect(paths, greaterThan(0));
      paint();
      expect((counts.shapes, counts.paragraphs, counts.lookups, counts.paths), (1, paragraphs, lookups, paths));
    });
  }

  test('2000 Arabic letters use at most twice the lookup work of 2000 Latin letters', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontName latin = await addTestFont('Roboto-Regular.ttf', registry: fonts);
    final FontName arabic = await addTestFont('NotoSansArabic-VF.ttf', registry: fonts);
    final TextTypeset left = typesetFor(fonts, latin, 'officeAVTA' * 200);
    final TextTypeset right = typesetFor(fonts, arabic, 'كتبلا' * 400);
    paintOf(left)();
    paintOf(right)();
    expect((left.workCounts.shapes, right.workCounts.shapes), (1, 1));
    expect(left.workCounts.lookups, greaterThan(0));
    expect(right.workCounts.lookups, inInclusiveRange(1, 2 * left.workCounts.lookups));
  });

  test('justified right-to-left paragraphs share one measurement per layout', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontName arabic = await addTestFont('NotoSansArabic-VF.ttf', registry: fonts);
    const TextParagraphStyle rtl = TextParagraphStyle(list: .none, level: 0, spacing: 0, indent: 0, direction: .rtl);

    int roundings(int count) {
      final TextTypeset typeset = typesetFor(
        fonts,
        arabic,
        List<String>.filled(count, 'كتب الولد').join('\n'),
        fontSize: 16,
        align: .justified,
        paragraphs: List<TextParagraphStyle>.filled(count, rtl),
      );
      expect(typeset.layoutAt(120).startsOfLines(), hasLength(count));
      return typeset.workCounts.roundings;
    }

    final int small = roundings(20);
    expect(small, greaterThan(0));
    expect(roundings(200), small);
  });

  group('Hebrew paragraphs keep their line breaks in long texts', () {
    late FontRegistry fonts;
    late FontName arimo;

    setUpAll(() async {
      fonts = FontRegistry();
      arimo = await addTestFont('Arimo-VF.ttf', registry: fonts);
    });
    tearDownAll(() => fonts.dispose());

    (List<int>, int) layoutOf(String paragraph, int count) {
      final String text = '$paragraph\n' * count;
      final TextTypeset typeset = typesetFor(
        fonts,
        arimo,
        text,
        fontSize: 16,
        paragraphs: paragraphStylesOf(text, const <StyledTextSegment>[], const DesignParagraph()),
      );
      final LaidOutText layout = typeset.layoutAt(120);
      return (layout.startsOfLines(), typeset.workCounts.roundings);
    }

    void expectLines(String paragraph, int count, List<int> offsets) {
      final int paragraphLength = paragraph.length + 1;
      final (List<int> starts, _) = layoutOf(paragraph, count);
      final List<int> expected = <int>[
        for (int i = 0; i < count; i++)
          for (final int start in offsets) i * paragraphLength + start,
      ];
      expect(starts.take(offsets.length).toList(), offsets, reason: 'first of $count paragraphs');
      expect(starts, expected, reason: '$count paragraphs');
    }

    const String long = 'שלום עולם וברוכים הבאים אל הבית';
    const List<int> longStarts = <int>[0, 10, 24];
    test('the first paragraph wraps at the same words in 760 and 1000 repeats', () {
      expectLines(long, 1, longStarts);
      expectLines(long, 760, longStarts);
      expectLines(long, 1000, longStarts);
    });

    test('760 paragraphs need the same rounding work as 700', () {
      expect(layoutOf(long, 700).$2, 1);
      expect(layoutOf(long, 760).$2, 1);
    });

    test('1500 repeats of a shorter paragraph each wrap to two lines', () {
      const String short = 'שלום עולם וברוכים';
      const List<int> shortStarts = <int>[0, 10];
      expectLines(short, 1, shortStarts);
      expectLines(short, 1500, shortStarts);
      expect(layoutOf(short, 1500).$2, 1);
    });
  });

  test('fills, a stroke and both shadows reuse the paths of a three-line layout', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontName name = await addTestFont('Roboto-Regular.ttf', registry: fonts);
    final TextTypeset typeset = TextTypeset(
      fonts: fonts,
      text: TypesetText.cased('ABC\nDEF\nGHI', const <StyledTextSegment>[], .asTyped),
      style: TypesetStyle.of(DesignTypography(fontName: name, fontSize: 24, lineHeight: const .pixels(32))),
      layout: const TypesetLayout(
        paragraphs: <TextParagraphStyle>[TextParagraphStyle.plain],
        align: .left,
        hangingPunctuation: false,
        hangingLists: false,
        wrapStyle: .auto,
      ),
      measuredWith: KeyedPaint(key: #measure, paint: ui.Paint()),
    );
    addTearDown(typeset.dispose);
    final LaidOutText layout = typeset.layoutAt(240);
    expect(layout.startsOfLines(), <int>[0, 4, 8]);

    const ui.Size box = ui.Size(240, 96);
    final ui.Offset at = layout.origin(box, .standard, .top);
    final TextPaintPlan plan = TextPaintPlan(
      box: box,
      at: at,
      ink: layout.ink(at),
      fill: const <Fill>[Fill.solid(HexColor(0xBBFF00)), Fill.solid(HexColor(0x004488))],
      stroke: const Stroke.color(HexColor(0x990000), weight: 2, position: .center),
      effects: const <TextEffect>[TextDropShadow(), TextInnerShadow()],
    );
    void paint() {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      plan.paint(ui.Canvas(recorder), layout.drawingAt(at.dy), ui.Offset.zero);
      recorder.endRecording().dispose();
    }

    paint();
    final int paragraphs = typeset.workCounts.paragraphs;
    expect(paragraphs, 1);
    expect(typeset.workCounts.shapes, 1);
    expect(typeset.workCounts.paths, 1);

    paint();
    expect(typeset.workCounts.paragraphs, paragraphs);
    expect(typeset.workCounts.shapes, 1);
    expect(typeset.workCounts.paths, 1);
  });

  test('laying out a text at two widths shapes each run once', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final FontName name = await addTestFont('Roboto-Regular.ttf', registry: fonts);
    final TextTypeset typeset = TextTypeset(
      fonts: fonts,
      text: TypesetText.cased('ABC DEF GHI JKL', const <StyledTextSegment>[
        StyledTextSegment('ABC DEF '),
        StyledTextSegment('GHI JKL', typography: DesignTypography(fontSize: 20)),
      ], .asTyped),
      style: TypesetStyle.of(DesignTypography(fontName: name, fontSize: 24)),
      layout: const TypesetLayout(
        paragraphs: <TextParagraphStyle>[TextParagraphStyle.plain],
        align: .left,
        hangingPunctuation: false,
        hangingLists: false,
        wrapStyle: .auto,
      ),
      measuredWith: KeyedPaint(key: #measure, paint: ui.Paint()),
    );
    addTearDown(typeset.dispose);
    expect(typeset.layoutAt(240).placesFrom(ui.Offset.zero), hasLength(15));
    expect(typeset.workCounts.shapes, 2);
    final LaidOutText narrow = typeset.layoutAt(140);
    expect(narrow.startsOfLines(), hasLength(2));
    expect(narrow.placesFrom(ui.Offset.zero), hasLength(15));
    expect(typeset.workCounts.shapes, 2);
  });
}
