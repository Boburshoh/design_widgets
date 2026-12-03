import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/font_registry.dart' show FontRegistryUse;
import 'package:design_widgets/src/loaded_font.dart' show flutterFontAsset, flutterFontWeight;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

/// Roboto's measures, from its file: 2048 units per em.
const double _em = 2048;
const double _ascender = 1900;
const double _descender = 500;
const double _capHeight = 1456;

const FontName _roboto = FontName('Roboto', 'Regular');
const HexColor _white = HexColor(0xFFFFFF);
const HexColor _red = HexColor(0xFF0000);
const HexColor _blue = HexColor(0x0000FF);

enum _AppFont implements FontName {
  robotoBold('Roboto', 'Bold');

  const _AppFont(this.family, this.style);

  @override
  final String family;

  @override
  final String style;
}

Future<(Size, Uint8List)> _capture(WidgetTester tester, Widget widget) async {
  final Pixels pixels = await captureWidget(tester, widget, alignment: Alignment.center, premultiplied: true);
  return (tester.getSize(find.byKey(captureKey)), pixels.rgba);
}

List<int> _pixel(Uint8List rgba, int width, int x, int y) {
  final int i = (y * width + x) * 4;
  return rgba.sublist(i, i + 4);
}

Size _sizeOf(WidgetTester tester) => tester.getSize(find.byType(DesignText));

RenderDesignText _render(WidgetTester tester) => tester.renderObject<RenderDesignText>(find.byType(DesignText));

final class _SizeDependentScaler extends TextScaler {
  const _SizeDependentScaler();

  @override
  double scale(double fontSize) => fontSize * (fontSize < 20 ? 2 : 1.5);

  @override
  double get textScaleFactor => 2;
}

void main() {
  group('copyWith', () {
    test('DesignTypography sets a property, or leaves it to the default', () {
      const DesignTypography typography = DesignTypography(
        fontName: FontName('Inter', 'Bold'),
        fontSize: 24,
        letterCase: .uppercase,
      );
      expect(typography.copyWith(), typography);
      expect(
        typography.copyWith(fontSize: 32, clear: {.letterCase}),
        const DesignTypography(fontName: FontName('Inter', 'Bold'), fontSize: 32),
      );
      expect(typography.copyWith(decoration: .underline).decoration, TextDecorationLine.underline);
    });

    test('TextAlignment changes only the side given', () {
      expect(const TextAlignment().copyWith(vertical: .bottom), const TextAlignment(vertical: .bottom));
    });
  });

  setUpAll(() async {
    await addTestFont('Roboto-Regular.ttf');
    await addTestFont('Roboto-Bold.ttf');
  });

  group('opt-in text scaling', () {
    DesignText lettering(double factor, {TextScaler? scaler}) => DesignText(
      'Underlined words\nMore lettering',
      typography: DesignTypography(
        fontName: _roboto,
        fontSize: 12 * factor,
        lineHeight: .pixels(18 * factor),
        letterSpacing: .pixels(0.5 * factor),
        decoration: .underline,
        underlineDetails: UnderlineDetails(
          thickness: .pixels(1.5 * factor),
          offset: .pixels(3 * factor),
          skipInk: false,
        ),
      ),
      paragraph: DesignParagraph(paragraphSpacing: 3 * factor, paragraphIndent: 5 * factor),
      resizing: const .fixedSize(width: 240, height: 130),
      textScaler: scaler,
      fill: const <Fill>[SolidFill(_blue)],
    );

    testWidgets('draws the same pixels as doubling the font and lengths in the same fixed box', (tester) async {
      final (Size scaledSize, Uint8List scaled) = await _capture(
        tester,
        lettering(1, scaler: const TextScaler.linear(2)),
      );
      final (Size writtenSize, Uint8List written) = await _capture(tester, lettering(2));
      expect(scaledSize, const Size(240, 130));
      expect(writtenSize, scaledSize);
      expect(scaled, written);
    });

    testWidgets('ignores the inherited scaler until one is passed', (tester) async {
      final (_, Uint8List original) = await _capture(tester, lettering(1));
      final (_, Uint8List inherited) = await _capture(
        tester,
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: lettering(1),
        ),
      );
      expect(inherited, original);
    });

    testWidgets('scales inherited run lengths and list spacing by each run’s own size', (tester) async {
      final (Size scaledSize, Uint8List scaled) = await _capture(
        tester,
        const DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment('One\nOne more\n'),
            StyledTextSegment('Two\nTwo more', typography: DesignTypography(fontSize: 20)),
          ],
          typography: DesignTypography(
            fontName: _roboto,
            fontSize: 12,
            lineHeight: .pixels(24),
            letterSpacing: .pixels(2),
          ),
          paragraph: DesignParagraph(listStyle: .bulleted, listSpacing: 6),
          fill: <Fill>[SolidFill(_blue)],
          textScaler: _SizeDependentScaler(),
        ),
      );
      final (Size manualSize, Uint8List manual) = await _capture(
        tester,
        const DesignText.segments(
          <StyledTextSegment>[
            StyledTextSegment('One\nOne more\n'),
            StyledTextSegment(
              'Two\nTwo more',
              typography: DesignTypography(fontSize: 30, lineHeight: .pixels(36), letterSpacing: .pixels(3)),
              paragraph: DesignParagraph(listSpacing: 9),
            ),
          ],
          typography: DesignTypography(
            fontName: _roboto,
            fontSize: 24,
            lineHeight: .pixels(48),
            letterSpacing: .pixels(4),
          ),
          paragraph: DesignParagraph(listStyle: .bulleted, listSpacing: 12),
          fill: <Fill>[SolidFill(_blue)],
        ),
      );
      expect(scaledSize, manualSize);
      expect(scaled, manual);
    });
  });

  group('opt-in text semantics', () {
    Future<void> show(WidgetTester tester, DesignText text) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(child: text),
      ),
    );

    testWidgets('reads the override in place of the characters and reverts when it is cleared', (tester) async {
      const DesignTypography typography = DesignTypography(fontName: _roboto);
      await show(tester, const DesignText('v2', semanticsLabel: 'Version two', typography: typography));
      expect(tester.getSemantics(find.byType(DesignText)).label, 'Version two');
      await show(tester, const DesignText('v2', typography: typography));
      expect(tester.getSemantics(find.byType(DesignText)).label, 'v2');
    });

    testWidgets('one link node and tap target spans the link’s wrapped lines', (tester) async {
      const String url = 'https://example.com/start';
      const List<StyledTextSegment> segments = <StyledTextSegment>[
        StyledTextSegment('Go '),
        StyledTextSegment('here and more', hyperlink: url),
        StyledTextSegment(' now'),
      ];
      final List<String> opened = <String>[];
      DesignText text({ValueChanged<String>? onLinkTap}) => DesignText.segments(
        segments,
        typography: const DesignTypography(fontName: _roboto, fontSize: 20),
        resizing: const .autoHeight(width: 104),
        onLinkTap: onLinkTap,
      );

      await show(tester, text());
      SemanticsNode root = tester.getSemantics(find.byType(DesignText));
      expect(root.label, 'Go here and more now');
      expect(root.childrenCountInTraversalOrder, 0);

      await show(tester, text(onLinkTap: opened.add));
      root = tester.getSemantics(find.byType(DesignText));
      final List<SemanticsNode> children = root.debugListChildrenInOrder(.traversalOrder);
      expect(children.map((SemanticsNode child) => child.label), <String>['Go ', 'here and more', ' now']);
      final SemanticsNode link = children[1];
      expect(link.getSemanticsData().flagsCollection.isLink, isTrue);
      expect(link.getSemanticsData().linkUrl, Uri.parse(url));
      expect(link.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
      link.owner!.performAction(link.id, ui.SemanticsAction.tap);
      expect(opened, <String>[url]);
      opened.clear();

      final RenderDesignText render = _render(tester);
      final List<DrawnTextLine> lines = render.drawn.linesIn(render.size);
      final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(render.size);
      Offset onLetterAt(int character) {
        final Offset baseline = glyphs.firstWhere((glyph) => glyph.character == character).at;
        return render.localToGlobal(baseline + const Offset(2, -6));
      }

      expect(lines[1].start, inInclusiveRange(4, 15));
      expect(link.rect.top, lessThan(lines.first.baseline));
      expect(link.rect.bottom, greaterThan(lines[1].baseline - 6));
      await tester.tapAt(onLetterAt(3));
      await tester.tapAt(onLetterAt(lines[1].start));
      expect(opened, <String>[url, url]);
      final TestGesture drag = await tester.startGesture(onLetterAt(3));
      await drag.moveBy(const Offset(70, 0));
      await drag.up();
      await tester.tapAt(onLetterAt(0));
      await tester.tapAt(onLetterAt(17));
      expect(opened, <String>[url, url]);

      await show(tester, text());
      await tester.tapAt(onLetterAt(3));
      expect(opened, <String>[url, url]);
      expect(tester.getSemantics(find.byType(DesignText)).label, 'Go here and more now');
    });
  });

  group('FontFile', () {
    test('reads the names and measures inside a font file', () {
      final FontFile file = FontFile.read(FontFace.read(testFontBytes('Roboto-Bold.ttf')));
      expect(file.family, 'Roboto');
      expect(file.style, 'Bold');
      expect(file.weight, 700);
      expect(file.italic, isFalse);
      expect(file.unitsPerEm, 2048);
      expect(<int>[file.ascender, file.descender, file.lineGap], <int>[1900, 500, 0]);
      expect(file.capHeight, 1456);
    });

    test('refuses what isn\'t a font', () {
      final Uint8List bytes = Uint8List.fromList(utf8.encode('not a font at all'));
      expect(
        () => FontFile.readFrom((int offset, int length) => ByteData.sublistView(bytes, offset, offset + length)),
        throwsFormatException,
      );
    });
  });

  group('FontLigatures', () {
    test('finds the letters a font joins by default, the longest first', () {
      final FontLigatures ligatures = FontLigatures.read(FontFace.read(testFontBytes('Roboto-Regular.ttf')));
      expect(ligatures.rangesIn('office flu affluent'), const <TextRange>[
        TextRange(start: 1, end: 4),
        TextRange(start: 7, end: 9),
        TextRange(start: 12, end: 15),
      ]);
    });

    test('a face with unreadable ligatures joins nothing', () {
      final Uint8List bytes = Uint8List(28);
      ByteData.sublistView(bytes)
        ..setUint32(0, 0x00010000)
        ..setUint16(4, 1)
        ..setUint32(12, 0x47535542) // GSUB.
        ..setUint32(20, 28)
        ..setUint32(24, 4);
      expect(FontLigatures.read(FontFace.read(bytes)).isEmpty, isTrue);
    });
  });

  group('FontRegistry', () {
    test('finds a pubspec font by the names inside its file, whatever family and weight it is declared with', () async {
      final _Bundle bundle = _Bundle(<String, Object?>{
        'FontManifest.json': <Object?>[
          <String, Object?>{
            'family': 'MaterialIcons',
            'fonts': <Object?>[
              <String, Object?>{'asset': 'fonts/MaterialIcons-Regular.otf'},
            ],
          },
          <String, Object?>{
            'family': 'RobotoHeavy',
            'fonts': <Object?>[
              <String, Object?>{'asset': 'fonts/Roboto-Bold.ttf'},
            ],
          },
        ],
        'fonts/Roboto-Bold.ttf': testFontBytes('Roboto-Bold.ttf'),
      });
      final FontRegistry fonts = FontRegistryUse.defaultRegistry();
      addTearDown(fonts.dispose);
      await fonts.load(bundle: bundle);
      final LoadedFont bold = fonts.of(const FontName('Roboto', 'Bold'))!;
      expect(bold.flutterFamily, 'RobotoHeavy');
      expect(flutterFontWeight(bold), FontWeight.w400);
      expect(flutterFontAsset(bold), 'fonts/Roboto-Bold.ttf');
      expect(fonts.problemWith(const FontName('Roboto', 'Bold')), isNull);
      expect(fonts.problemWith(_roboto), contains('No font file is named “Roboto Regular”'));
    });

    test('names the files Flutter can\'t tell apart', () async {
      final _Bundle bundle = _Bundle(<String, Object?>{
        'FontManifest.json': <Object?>[
          <String, Object?>{
            'family': 'Roboto',
            'fonts': <Object?>[
              <String, Object?>{'asset': 'fonts/Roboto-Regular.ttf'},
              <String, Object?>{'asset': 'fonts/Roboto-Bold.ttf'},
            ],
          },
        ],
        'fonts/Roboto-Regular.ttf': testFontBytes('Roboto-Regular.ttf'),
        'fonts/Roboto-Bold.ttf': testFontBytes('Roboto-Bold.ttf'),
      });
      final FontRegistry fonts = FontRegistryUse.defaultRegistry();
      addTearDown(fonts.dispose);
      await fonts.load(bundle: bundle);
      expect(
        fonts.problemWith(const FontName('Roboto', 'Bold')),
        contains('fonts/Roboto-Regular.ttf, fonts/Roboto-Bold.ttf alike in the family “Roboto”, all weight 400'),
      );
    });

    test('leaves out a pubspec file that isn\'t a font, and names it when a text asks for a font', () async {
      final _Bundle bundle = _Bundle(<String, Object?>{
        'FontManifest.json': <Object?>[
          <String, Object?>{
            'family': 'Roboto',
            'fonts': <Object?>[
              <String, Object?>{'asset': 'fonts/Roboto-Regular.ttf'},
              <String, Object?>{'asset': 'fonts/Broken.ttf', 'weight': 700},
            ],
          },
        ],
        'fonts/Roboto-Regular.ttf': testFontBytes('Roboto-Regular.ttf'),
        'fonts/Broken.ttf': Uint8List.fromList(List<int>.filled(64, 7)),
      });
      final FontRegistry fonts = FontRegistryUse.defaultRegistry();
      addTearDown(fonts.dispose);
      await fonts.load(bundle: bundle);
      expect(fonts.problemWith(_roboto), isNull);
      expect(fonts.problemWith(const FontName('Roboto', 'Bold')), contains('fonts/Broken.ttf'));
    });

    test('says when load hasn\'t run', () {
      final FontRegistry fonts = FontRegistryUse.defaultRegistry();
      addTearDown(fonts.dispose);
      expect(fonts.problemWith(_roboto), contains('DesignFonts.load() hasn\'t run'));
    });
  });

  test('each horizontal alignment is Flutter\'s own', () {
    expect(
      <TextAlign>[for (final HorizontalTextAlign a in HorizontalTextAlign.values) a.textAlign],
      <TextAlign>[TextAlign.left, TextAlign.center, TextAlign.right, TextAlign.justify],
    );
  });

  test('a render object made from the widget holds its every value', () {
    const DesignText widget = DesignText(
      'Hi',
      typography: DesignTypography(
        fontName: FontName('Roboto', 'Bold'),
        fontSize: 20,
        lineHeight: .pixels(24),
        letterSpacing: .percent(5),
      ),
      alignment: TextAlignment(horizontal: .center),
      resizing: .fixedSize(width: 50, height: 30),
      verticalTrim: .capHeightToBaseline,
      appearance: TextAppearance(opacity: 50),
      fill: [.solid(HexColor(0xFF0000))],
      stroke: Stroke.color(HexColor(0x0000FF), weight: 2, position: .outside),
      effects: [.dropShadow(y: 0, blur: 0, color: HexColor(0x000000))],
    );
    final RenderDesignText render = widget.toRenderObject();
    addTearDown(render.dispose);
    expect((render.text, render.typography, render.paragraph), (widget.text, widget.typography, widget.paragraph));
    expect(
      (render.alignment, render.resizing, render.verticalTrim, render.appearance),
      (widget.alignment, widget.resizing, widget.verticalTrim, widget.appearance),
    );
    expect(
      (render.typography.fontName, render.typography.fontSize, render.typography.lineHeight),
      (const FontName('Roboto', 'Bold'), 20, const LineHeight.pixels(24)),
    );
    expect(
      (render.typography.letterSpacing, render.alignment.horizontal),
      (const LetterSpacing.percent(5), HorizontalTextAlign.center),
    );
    expect((render.fill, render.stroke, render.effects), (widget.fill, widget.stroke, widget.effects));
  });

  group('DesignText layout', () {
    testWidgets('auto width: the widest line rounded up, lines of the line height', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Hello', typography: DesignTypography(fontName: _roboto, fontSize: 20)),
        ),
      );
      final double auto = ((_ascender + _descender) / _em * 20).roundToDouble();
      final Size size = _sizeOf(tester);
      expect(size.height, auto);
      expect(size.width, size.width.roundToDouble());
      final RenderDesignText render = _render(tester);
      expect(render.getMaxIntrinsicWidth(double.infinity), size.width);
    });

    testWidgets('cap-height trim: from the capitals\' top to the last baseline', (tester) async {
      const double lineHeight = 30;
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hello World\nAgain',
            typography: DesignTypography(fontName: _roboto, fontSize: 20, lineHeight: .pixels(lineHeight)),
            verticalTrim: .capHeightToBaseline,
          ),
        ),
      );
      const double cap = _capHeight / _em * 20;
      expect(_sizeOf(tester).height, (2 * lineHeight + cap).roundToDouble());
      // The first baseline sits a cap height below the top.
      final RenderDesignText render = _render(tester);
      expect(render.drawn.linesIn(render.size).first.baseline, moreOrLessEquals(cap, epsilon: 1e-9));
    });

    testWidgets('lines keep a fractional line height, which the text engine would round', (tester) async {
      const double lineHeight = 60.5;
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I\nI\nI',
          typography: DesignTypography(
            fontName: FontName('Roboto', 'Bold'),
            fontSize: 50,
            lineHeight: .pixels(lineHeight),
          ),
          fill: <Fill>[.solid(_blue)],
        ),
      );
      expect(size.height, (3 * lineHeight).roundToDouble());
      // The ink's centre of each line, from its alpha down the image.
      final int w = size.width.toInt();
      final List<double> centres = <double>[];
      for (int line = 0; line < 3; line++) {
        double sum = 0;
        double weighted = 0;
        for (int y = (line * lineHeight).floor(); y < ((line + 1) * lineHeight).floor(); y++) {
          for (int x = 0; x < w; x++) {
            final int alpha = _pixel(rgba, w, x, y)[3];
            sum += alpha;
            weighted += alpha * (y + 0.5);
          }
        }
        centres.add(weighted / sum);
      }
      // Baselines snap to whole pixels, so two lines apart, 121, is where the half pixel shows.
      expect(centres[2] - centres[0], moreOrLessEquals(2 * lineHeight, epsilon: 0.02));
    });

    testWidgets('the letters sit on the laid-out baseline rounded to a whole pixel', (tester) async {
      for (double size = 20; size <= 40; size += 1.5) {
        final (Size box, Uint8List rgba) = await _capture(
          tester,
          DesignText(
            'H',
            typography: DesignTypography(fontName: _roboto, fontSize: size, lineHeight: const .pixels(32)),
            fill: const <Fill>[.solid(_blue)],
          ),
        );
        final RenderDesignText render = _render(tester);
        final double baseline = render.drawn.linesIn(render.size).first.baseline;
        // The stem ends on the whole pixel nearest the baseline, its last row full and the next one empty.
        final int w = box.width.toInt(), h = rgba.length ~/ 4 ~/ w, row = baseline.round();
        // A column wholly inside the H's first stem.
        final int x = List<int>.generate(w, (int i) => i).firstWhere((int i) => _pixel(rgba, w, i, row - 2)[3] == 255);
        expect(_pixel(rgba, w, x, row - 1)[3], 255, reason: 'at $size, laid out at $baseline, above its whole pixel');
        if (row < h) expect(_pixel(rgba, w, x, row)[3], 0, reason: 'at $size, laid out at $baseline, below it');
      }
    });

    testWidgets('a percent line height is of the font size', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hi\nHi',
            typography: DesignTypography(fontName: _roboto, fontSize: 20, lineHeight: .percent(150)),
          ),
        ),
      );
      expect(_sizeOf(tester).height, 60);
    });

    testWidgets('centred text shares the rounding slack on both sides', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hello',
            typography: DesignTypography(fontName: _roboto, fontSize: 21),
            alignment: TextAlignment(horizontal: .center),
          ),
        ),
      );
      final RenderDesignText render = _render(tester);
      final FontOutlines outlines = DesignFonts.of(_roboto)!.outlines!;
      final DrawnTextGlyph last = render.drawn.glyphsIn(render.size).last;
      // The last letter ends after its advance on the layout grid.
      final double end =
          last.at.dx +
          (outlines.advance(last.glyph) + outlines.gridAdvanceDelta(last.glyph)) * 21 / outlines.unitsPerEm;
      expect(render.drawn.linesIn(render.size).first.x, moreOrLessEquals(_sizeOf(tester).width - end, epsilon: 1e-6));
    });

    testWidgets('letter spacing follows every letter but the last, and each line aligns by its letters', (
      tester,
    ) async {
      // Where each letter's ink starts across the middle row.
      Future<List<int>> starts(HorizontalTextAlign align, LetterSpacing spacing, TextResizing resizing) async {
        final (Size size, Uint8List rgba) = await _capture(
          tester,
          DesignText(
            'II',
            typography: DesignTypography(fontName: _roboto, fontSize: 40, letterSpacing: spacing),
            alignment: TextAlignment(horizontal: align),
            resizing: resizing,
            fill: const <Fill>[.solid(_blue)],
          ),
        );
        final int w = size.width.toInt();
        final int y = size.height ~/ 2;
        return <int>[
          for (int x = 0; x < w; x++)
            if (_pixel(rgba, w, x, y)[3] > 128 && (x == 0 || _pixel(rgba, w, x - 1, y)[3] <= 128)) x,
        ];
      }

      const LetterSpacing spacing = LetterSpacing.percent(50);
      final double lineWidth = _lineWidth('II', 40);
      final List<int> plain = await starts(.left, LetterSpacing.none, TextResizing.autoWidth);
      final List<int> spaced = await starts(.left, spacing, TextResizing.autoWidth);
      expect(spaced.first, plain.first, reason: 'the first letter stays put');
      expect(spaced.last - spaced.first, plain.last - plain.first + 20);
      expect(_sizeOf(tester).width, (lineWidth + 20 - 1e-4).ceilToDouble(), reason: 'the last letter\'s isn\'t');
      for (final HorizontalTextAlign align in HorizontalTextAlign.values) {
        for (final TextResizing layout in <TextResizing>[
          TextResizing.autoWidth,
          const .fixedSize(width: 200, height: 60),
        ]) {
          final List<int> at = await starts(align, spacing, layout);
          final double box = _sizeOf(tester).width;
          final double left = switch (align) {
            // A single line is a paragraph's last, so a justified one stays left-aligned.
            .left || .justified => 0,
            .center => (box - lineWidth - 20) / 2,
            .right => box - lineWidth - 20,
          };
          expect(at.first - plain.first, closeTo(left, 1), reason: '$align in $layout');
        }
      }
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'II',
            typography: DesignTypography(fontName: _roboto, fontSize: 40, letterSpacing: .pixels(20)),
          ),
        ),
      );
      expect(_sizeOf(tester).width, (lineWidth + 20 - 1e-4).ceilToDouble(), reason: 'pixels are as a percent');
    });

    testWidgets('spaced letters keep the font\'s ligatures, each one glyph with one spacing', (tester) async {
      expect(_lineWidth('fi', 40), lessThan(_lineWidth('f', 40) + _lineWidth('i', 40)), reason: 'Roboto joins fi');
      for (final HorizontalTextAlign align in HorizontalTextAlign.values) {
        await tester.pumpWidget(
          Center(
            child: DesignText(
              'fi fi',
              typography: const DesignTypography(fontName: _roboto, fontSize: 40, letterSpacing: .pixels(20)),
              alignment: TextAlignment(horizontal: align),
            ),
          ),
        );
        expect(_sizeOf(tester).width, (_lineWidth('fi fi', 40) + 2 * 20 - 1e-4).ceilToDouble(), reason: '$align');
      }
      // Wrapped, each line starts with a ligature; left-aligned, both start at the box's left.
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'fi fi',
            typography: DesignTypography(fontName: _roboto, fontSize: 40, letterSpacing: .pixels(20)),
            resizing: .autoHeight(width: 60),
          ),
        ),
      );
      final RenderDesignText render = _render(tester);
      expect(
        <double>[for (final line in render.drawn.linesIn(render.size)) line.x],
        <Matcher>[closeTo(0, 0.01), closeTo(0, 0.01)],
      );
    });

    testWidgets(
      'a caret stands at each gap between letters, a line tall; a selection covers its letters line by line',
      (tester) async {
        for (final (String text, LetterSpacing spacing, HorizontalTextAlign align)
            in <(String, LetterSpacing, HorizontalTextAlign)>[
              ('Hi there\nfine office', LetterSpacing.none, .left),
              ('Hi there\nfine office', const .pixels(10), .left),
              ('Hi there\nfine', LetterSpacing.none, .center),
              ('Hi\n', LetterSpacing.none, .left),
            ]) {
          await tester.pumpWidget(
            Center(
              child: DesignText(
                text,
                typography: DesignTypography(fontName: _roboto, fontSize: 20, letterSpacing: spacing),
                alignment: TextAlignment(horizontal: align),
              ),
            ),
          );
          final RenderDesignText render = _render(tester);
          final Size box = render.size;
          double? lastTop;
          double? lastX;
          for (int i = 0; i <= text.length; i++) {
            final Rect caret = render.drawn.caretIn(box, i);
            expect(caret.height, render.drawn.gapIn(box, i).height, reason: '“$text” caret $i a line tall');
            if (lastTop == caret.top) {
              expect(caret.left, greaterThan(lastX!), reason: '“$text” caret $i after the one before');
            }
            lastTop = caret.top;
            lastX = caret.left;
          }
          final int lineBreak = text.indexOf('\n');
          expect(render.drawn.selectionIn(box, 0, lineBreak).length, 1, reason: '“$text” its first line');
          if (lineBreak + 1 < text.length) expect(render.drawn.selectionIn(box, 0, text.length).length, 2);
        }
      },
    );

    testWidgets('where a line wraps, an upstream caret ends the line above, after its space; a downstream one starts '
        'the next', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hello brave new world',
            typography: DesignTypography(fontName: _roboto, fontSize: 20),
            resizing: TextResizing.autoHeight(width: 120),
          ),
        ),
      );
      final RenderDesignText render = _render(tester);
      final Size box = render.size;
      final int wrap = render.drawn.linesIn(box)[1].start;
      expect('Hello brave new world'.substring(0, wrap), endsWith(' '), reason: 'it wraps after a space');
      final Rect downstream = render.drawn.caretIn(box, wrap);
      final Rect upstream = render.drawn.caretIn(box, wrap, affinity: .upstream);
      final Rect beforeSpace = render.drawn.caretIn(box, wrap - 1);
      expect(downstream.top, greaterThan(upstream.top), reason: 'on the next line');
      expect(upstream.top, beforeSpace.top, reason: 'on the line above');
      expect(upstream.left, greaterThan(beforeSpace.left), reason: 'after the space');
      expect(render.drawn.caretIn(box, 0, affinity: .upstream), render.drawn.caretIn(box, 0), reason: 'no line above');
    });

    testWidgets('a spaced line that just fits a fixed width stays on one line, aligned by its letters', (tester) async {
      // A box fitted to its letters: the spacing after the last one isn't in its width.
      final FontOutlines outlines = DesignFonts.of(_roboto)!.outlines!;
      final double rounding = '9.99'.runes.fold<double>(
        0,
        (double sum, int c) => sum + outlines.gridAdvanceDelta(outlines.glyphOf(c)) * 40 / outlines.unitsPerEm,
      );
      final double letters = _lineWidth('9.99', 40) + rounding + 3 * 4;
      // Where the first letter starts, drawn in the box.
      double? start;
      for (final HorizontalTextAlign align in HorizontalTextAlign.values) {
        for (final TextResizing layout in <TextResizing>[
          TextResizing.autoWidth,
          TextResizing.autoHeight(width: letters),
          TextResizing.fixedSize(width: letters, height: 60),
        ]) {
          await tester.pumpWidget(
            Center(
              child: DesignText(
                '9.99',
                typography: const DesignTypography(fontName: _roboto, fontSize: 40, letterSpacing: .percent(10)),
                alignment: TextAlignment(horizontal: align),
                resizing: layout,
              ),
            ),
          );
          await tester.pump();
          final RenderDesignText render = _render(tester);
          expect(render.drawn.linesIn(render.size).length, 1, reason: '$align in $layout');
          final double at = render.drawn.linesIn(render.size).first.x;
          // The auto width box is rounded up to whole pixels; its slack goes after the letters, around them or before.
          final double share = switch (align) {
            .left || .justified => 0,
            .center => 0.5,
            .right => 1,
          };
          final double slack = layout is TextAutoWidth ? (_sizeOf(tester).width - letters) * share : 0;
          start ??= at;
          // Drawn, an aligned line also moves by its share of the grid rounding: 1/1024 of the em at most.
          expect(at - slack, closeTo(start, 40 / 1024 + 1e-3), reason: '$align in $layout');
        }
      }
    });

    testWidgets('a percent line height rounds to whole pixels', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hi\nHi',
            typography: DesignTypography(fontName: _roboto, fontSize: 24, lineHeight: .percent(80)),
          ),
        ),
      );
      final RenderDesignText render = _render(tester);
      final List<DrawnTextLine> lines = render.drawn.linesIn(render.size);
      expect(lines[1].baseline - lines[0].baseline, 19);
      expect(_sizeOf(tester).height, 38);
    });

    testWidgets('auto height wraps at the fixed width', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'one two three four five six',
            typography: DesignTypography(fontName: _roboto, fontSize: 20, lineHeight: .pixels(24)),
            resizing: .autoHeight(width: 80),
          ),
        ),
      );
      final Size size = _sizeOf(tester);
      expect(size.width, 80);
      expect(size.height % 24, 0);
      expect(size.height, greaterThan(24));
    });

    testWidgets('fixed size centres the lines vertically', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'Hi',
            typography: DesignTypography(fontName: _roboto, fontSize: 20, lineHeight: .pixels(20)),
            alignment: TextAlignment(vertical: .middle),
            resizing: .fixedSize(width: 100, height: 50),
            verticalTrim: .capHeightToBaseline,
          ),
        ),
      );
      expect(_sizeOf(tester), const Size(100, 50));
      const double cap = _capHeight / _em * 20;
      final RenderDesignText render = _render(tester);
      expect(render.drawn.linesIn(render.size).first.baseline, moreOrLessEquals((50 - cap) / 2 + cap, epsilon: 1e-9));
    });

    testWidgets('switches layout in place: auto width, auto height, fixed size', (tester) async {
      Widget text(TextResizing layout) => Center(
        child: DesignText(
          'one two three',
          typography: const DesignTypography(fontName: _roboto, fontSize: 20, lineHeight: .pixels(24)),
          resizing: layout,
        ),
      );
      await tester.pumpWidget(text(TextResizing.autoWidth));
      final Size auto = _sizeOf(tester);
      expect(auto.height, 24);
      await tester.pumpWidget(text(const .autoHeight(width: 60)));
      expect(_sizeOf(tester).width, 60);
      expect(_sizeOf(tester).height, greaterThan(24));
      await tester.pumpWidget(text(const .fixedSize(width: 200, height: 40)));
      expect(_sizeOf(tester), const Size(200, 40));
      await tester.pumpWidget(text(TextResizing.autoWidth));
      expect(_sizeOf(tester), auto);
    });

    testWidgets('an app enum names a font as FontName does', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Bold', typography: DesignTypography(fontName: _AppFont.robotoBold, fontSize: 20)),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        const Center(
          child: DesignText('Bold', typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 20)),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing font is an error in debug, drawn with a fallback', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Hi', typography: DesignTypography(fontName: FontName('Nowhere', 'Regular'), fontSize: 20)),
        ),
      );
      expect(tester.takeException().toString(), contains('No font file is named “Nowhere Regular”'));
      expect(_sizeOf(tester).height, greaterThan(0));
    });

    testWidgets('a text laid out before its font is added lays out again once it is, unrebuilt', (tester) async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      await tester.runAsync(() => addTestFont('Roboto-Regular.ttf', registry: fonts));
      const FontName bold = FontName('Roboto', 'Bold');
      await tester.pumpWidget(
        DesignFontScope(
          fonts: fonts,
          child: const Center(
            child: DesignText('Bold text', typography: DesignTypography(fontName: bold, fontSize: 20)),
          ),
        ),
      );
      expect(tester.takeException().toString(), contains('No font file is named “Roboto Bold”'));
      final RenderDesignText render = _render(tester);
      final double missing = render.size.width;
      await tester.runAsync(() => addTestFont('Roboto-Bold.ttf', registry: fonts));
      expect(render.debugNeedsLayout, isTrue);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(identical(_render(tester), render), isTrue);
      final RenderDesignText fresh = RenderDesignText(
        text: 'Bold text',
        fonts: fonts,
        typography: const DesignTypography(fontName: bold, fontSize: 20),
      );
      addTearDown(fresh.dispose);
      expect(render.size.width, fresh.getMaxIntrinsicWidth(double.infinity));
      expect(render.size.width, isNot(missing));
    });

    testWidgets('is labelled with its text', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const Directionality(
          textDirection: .ltr,
          child: Center(
            child: DesignText('Get started', typography: DesignTypography(fontName: _roboto, fontSize: 20)),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Get started'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reads in its own direction, its first paragraph\'s, whatever the app\'s', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      Future<TextDirection?> directionOf(DesignText text) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: .ltr,
            child: Center(child: text),
          ),
        );
        return tester.getSemantics(find.byType(DesignText)).textDirection;
      }

      const DesignTypography roboto = DesignTypography(fontName: _roboto, fontSize: 20);
      expect(await directionOf(const DesignText('שלום world', typography: roboto)), TextDirection.rtl);
      expect(await directionOf(const DesignText('Hello שלום', typography: roboto)), TextDirection.ltr);
      expect(
        await directionOf(
          const DesignText(
            'Hello',
            typography: roboto,
            paragraph: DesignParagraph(textDirection: .rightToLeft),
          ),
        ),
        TextDirection.rtl,
      );
      expect(
        await directionOf(
          const DesignText(
            'שלום\nHello',
            typography: roboto,
            paragraph: DesignParagraph(textDirection: .leftToRight),
          ),
        ),
        TextDirection.ltr,
      );
      handle.dispose();
    });
  });

  group('DesignText painting', () {
    testWidgets('a plain fill fills the font\'s glyph outlines where the text engine lays them out, each advance and '
        'kerning on the grid of 1/1024 of the em; not the engine\'s heavier glyph masks', (tester) async {
      const double size = 23;
      final (Size textSize, Uint8List design) = await _capture(
        tester,
        const DesignText(
          'Plain fi Text',
          typography: DesignTypography(fontName: _roboto, fontSize: size),
          fill: <Fill>[.solid(_blue)],
        ),
      );
      final RenderDesignText render = _render(tester);
      final DrawnTextLine line = render.drawn.linesIn(render.size).first;
      // The line's letters start where its first one does.
      final Offset at = Offset(line.x, 0);
      final LoadedFont font = DesignFonts.of(_roboto)!;
      final FontOutlines outlines = font.outlines!;
      final double scale = size / outlines.unitsPerEm;
      // Drawn on the whole pixel nearest the line's baseline in the box.
      final double baseline = line.baseline.roundToDouble();
      final ui.Path letters = ui.Path();
      // Where the text engine lays each letter out, as the text measures it.
      final TextPainter engine = TextPainter(
        text: TextSpan(
          text: 'Plain fi Text',
          style: TextStyle(fontFamily: font.flutterFamily, fontSize: size),
        ),
        textDirection: .ltr,
      )..layout();
      addTearDown(engine.dispose);
      // Each advance, and the kerning after it, on the grid of 1/1024 of the em, which moves the letters after it.
      double left(ShapedGlyph g) =>
          engine.getBoxesForSelection(TextSelection(baseOffset: g.cluster, extentOffset: g.cluster + 1)).first.left;
      final List<ShapedGlyph> glyphs = font.shaper!.shape('Plain fi Text');
      double moved = 0;
      for (final (int i, ShapedGlyph g) in glyphs.indexed) {
        final double x = left(g) + moved;
        moved += outlines.gridAdvanceDelta(g.glyph) * scale;
        if (i + 1 < glyphs.length) {
          final double kerning = (left(glyphs[i + 1]) - left(g)) / scale - outlines.advance(g.glyph);
          moved += outlines.gridDelta(kerning) * scale;
        }
        letters.addPath(
          outlines.outline(g.glyph),
          Offset.zero,
          matrix4: Float64List.fromList(<double>[scale, 0, 0, 0, 0, -scale, 0, 0, 0, 0, 1, 0, x, baseline, 0, 1]),
        );
      }
      final (Size outlinedSize, Uint8List outlined) = await _capture(
        tester,
        SizedBox.fromSize(
          size: textSize,
          child: CustomPaint(painter: _PathPainter(letters.shift(at), _blue.toColor())),
        ),
      );
      expect(outlinedSize, textSize);
      expect(design, outlined);
    });

    testWidgets('an outside stroke leaves the fill whole and surrounds it', (tester) async {
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I',
          typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
          fill: <Fill>[.solid(_white)],
          stroke: Stroke.color(_red, weight: 4, position: .outside),
        ),
      );
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(rgba, w, size.height.toInt(), _white);
      expect(_pixel(rgba, w, (left + right) ~/ 2, y), <int>[255, 255, 255, 255]);
      expect(_pixel(rgba, w, left - 3, y), <int>[255, 0, 0, 255]);
      expect(_pixel(rgba, w, right + 3, y), <int>[255, 0, 0, 255]);
    });

    testWidgets('an inside stroke stays within the letters', (tester) async {
      DesignText letter({Stroke? stroke}) => DesignText(
        'I',
        typography: const DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
        fill: const <Fill>[.solid(_white)],
        stroke: stroke,
      );
      // The letter's own edges, from its fill alone.
      final (Size size, Uint8List plain) = await _capture(tester, letter());
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(plain, w, size.height.toInt(), _white);
      final (_, Uint8List rgba) = await _capture(
        tester,
        letter(stroke: const Stroke.color(_red, weight: 4, position: .inside)),
      );
      expect(_pixel(rgba, w, left + 2, y), <int>[255, 0, 0, 255]);
      expect(_pixel(rgba, w, (left + right) ~/ 2, y), <int>[255, 255, 255, 255]);
      expect(_pixel(rgba, w, left - 2, y)[3], 0, reason: 'nothing past the letter\'s edge');
      expect(_pixel(rgba, w, right + 2, y)[3], 0, reason: 'nothing past the letter\'s edge');
    });

    testWidgets('a see-through fill doesn\'t show its own shadow', (tester) async {
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I',
          typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
          fill: <Fill>[.solid(HexColor(0x0000FF, opacity: 50))],
          effects: <TextEffect>[.dropShadow(x: 2, y: 0, blur: 0, color: _red)],
        ),
      );
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(rgba, w, size.height.toInt(), null);
      // Inside: the fill alone, premultiplied; past the right edge: the shadow.
      final List<int> inside = _pixel(rgba, w, (left + right) ~/ 2, y);
      expect(inside.sublist(0, 2), <int>[0, 0]);
      expect(inside[2], inInclusiveRange(127, 128));
      expect(inside[3], inInclusiveRange(127, 128));
      expect(_pixel(rgba, w, right + 2, y), <int>[255, 0, 0, 255]);
    });

    testWidgets('a drop shadow reaches past the stroke', (tester) async {
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I',
          typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
          fill: <Fill>[.solid(_white)],
          stroke: Stroke.color(_red, weight: 3, position: .outside),
          effects: <TextEffect>[.dropShadow(x: 4, y: 0, blur: 0, color: _blue)],
        ),
      );
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(rgba, w, size.height.toInt(), _white);
      expect(_pixel(rgba, w, right + 2, y), <int>[255, 0, 0, 255]);
      expect(_pixel(rgba, w, right + 5, y), <int>[0, 0, 255, 255]);
      expect(_pixel(rgba, w, left - 2, y), <int>[255, 0, 0, 255]);
    });

    testWidgets('layer opacity fades the text as one: its stroke doesn\'t show through its fill', (tester) async {
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I',
          typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
          appearance: TextAppearance(opacity: 50),
          fill: <Fill>[.solid(_white)],
          stroke: Stroke.color(_red, weight: 4, position: .outside),
        ),
      );
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(rgba, w, size.height.toInt(), null, white: true);
      // Premultiplied white at half, just inside the edge, where the stroke drawn beneath the fill lies too.
      expect(_pixel(rgba, w, left + 2, y), <int>[128, 128, 128, 128]);
      expect(_pixel(rgba, w, left - 3, y), <int>[128, 0, 0, 128]);
    });

    testWidgets('the stroke paints over inner shadows, which stay within the letters', (tester) async {
      DesignText letter({List<TextEffect> effects = const <TextEffect>[]}) => DesignText(
        'I',
        typography: const DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 100),
        fill: const <Fill>[.solid(_white)],
        stroke: const Stroke.color(_red, weight: 2, position: .center),
        effects: effects,
      );
      final (Size size, Uint8List plain) = await _capture(tester, letter());
      final int w = size.width.toInt();
      // Between the stroke's two halves: the letter's white.
      final (int left, int right, int y) = _stem(plain, w, size.height.toInt(), _white);
      final (_, Uint8List rgba) = await _capture(
        tester,
        letter(effects: const <TextEffect>[.innerShadow(x: 6, y: 0, blur: 0, color: _blue)]),
      );
      // The shadow falls in from the left edge, under the stroke; the right side keeps its fill.
      expect(_pixel(rgba, w, left - 2, y), <int>[255, 0, 0, 255]);
      expect(_pixel(rgba, w, left + 2, y), <int>[0, 0, 255, 255]);
      expect(_pixel(rgba, w, right - 1, y), <int>[255, 255, 255, 255]);
      expect(_pixel(rgba, w, left - 5, y)[3], 0, reason: 'nothing past the stroke');
      expect(_pixel(rgba, w, right + 5, y)[3], 0, reason: 'nothing past the stroke');
      expect(_pixel(rgba, w, 1, 1)[3], 0, reason: 'nothing around the letters');
    });
  });
}

double _lineWidth(String text, double size) {
  final ui.ParagraphBuilder builder = ui.ParagraphBuilder(ui.ParagraphStyle())
    ..pushStyle(ui.TextStyle(fontFamily: DesignFonts.of(_roboto)!.flutterFamily, fontSize: size))
    ..addText(text);
  final ui.Paragraph paragraph = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
  return paragraph.maxIntrinsicWidth;
}

/// The widest run of [color] across the middle row of the letter I, or of any ink when `null`; of half-faded white
/// with [white].
(int, int, int) _stem(Uint8List rgba, int width, int height, HexColor? color, {bool white = false}) {
  final int y = height ~/ 2;
  int left = -1;
  int right = -1;
  for (int x = 0; x < width; x++) {
    final List<int> p = _pixel(rgba, width, x, y);
    final bool match = white
        ? p[0] == 128 && p[1] == 128 && p[2] == 128 && p[3] == 128
        : color == null
        ? p[3] > 0 && p[0] < 10
        : p[3] == 255 &&
              p[0] == (color.hex >> 16 & 0xFF) &&
              p[1] == (color.hex >> 8 & 0xFF) &&
              p[2] == (color.hex & 0xFF);
    if (match) {
      if (left < 0) left = x;
      right = x;
    }
  }
  expect(left, greaterThanOrEqualTo(0), reason: 'the letter must show on the middle row');
  return (left, right, y);
}

final class _Bundle extends CachingAssetBundle {
  _Bundle(this._assets);

  final Map<String, Object?> _assets;

  @override
  Future<ByteData> load(String key) async {
    final Object? asset = _assets[key];
    if (asset == null) throw FlutterError('no asset $key');
    final Uint8List bytes = asset is Uint8List ? asset : Uint8List.fromList(utf8.encode(json.encode(asset)));
    return ByteData.sublistView(bytes);
  }
}

final class _PathPainter extends CustomPainter {
  _PathPainter(this.path, this.color);

  final ui.Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(path, Paint()..color = color);

  @override
  bool shouldRepaint(_PathPainter old) => old.path != path || old.color != color;
}
