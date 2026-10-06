import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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

Uint8List _font(String name) => File('test/fonts/$name').readAsBytesSync();

Future<(Size, Uint8List)> _capture(WidgetTester tester, Widget widget) async {
  const Key boundary = Key('capture');
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: Center(
        child: RepaintBoundary(key: boundary, child: widget),
      ),
    ),
  );
  final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  late Uint8List bytes;
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage();
    bytes = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
  });
  return (render.size, bytes);
}

List<int> _pixel(Uint8List rgba, int width, int x, int y) {
  final int i = (y * width + x) * 4;
  return rgba.sublist(i, i + 4);
}

Size _sizeOf(WidgetTester tester) => tester.getSize(find.byType(DesignText));

RenderDesignText _render(WidgetTester tester) => tester.renderObject<RenderDesignText>(find.byType(DesignText));

void main() {
  setUpAll(() async {
    DesignFonts.reset();
    await DesignFonts.add(_font('Roboto-Regular.ttf'));
    await DesignFonts.add(_font('Roboto-Bold.ttf'));
  });

  group('FontFile', () {
    test('reads the names and measures inside a font file', () {
      final FontFile file = FontFile.read(_font('Roboto-Bold.ttf')).single;
      expect(file.family, 'Roboto');
      expect(file.style, 'Bold');
      expect(file.weight, 700);
      expect(file.italic, isFalse);
      expect(file.unitsPerEm, 2048);
      expect(<int>[file.ascender, file.descender, file.lineGap], <int>[1900, 500, 0]);
      expect(file.capHeight, 1456);
    });

    test('a font file is its own only face', () {
      final Uint8List bytes = _font('Roboto-Bold.ttf');
      expect(identical(FontFile.extract(bytes, 0), bytes), isTrue);
    });

    test('refuses what isn\'t a font', () {
      expect(() => FontFile.read(Uint8List.fromList(utf8.encode('not a font at all'))), throwsFormatException);
    });
  });

  group('DesignFonts', () {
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
        'fonts/Roboto-Bold.ttf': _font('Roboto-Bold.ttf'),
      });
      DesignFonts.reset();
      addTearDown(() async {
        DesignFonts.reset();
        await DesignFonts.add(_font('Roboto-Regular.ttf'));
        await DesignFonts.add(_font('Roboto-Bold.ttf'));
      });
      await DesignFonts.load(bundle: bundle);
      final LoadedFont bold = DesignFonts.of(const FontName('Roboto', 'Bold'))!;
      expect(bold.flutterFamily, 'RobotoHeavy');
      expect(bold.weight, FontWeight.w400);
      expect(bold.asset, 'fonts/Roboto-Bold.ttf');
      expect(DesignFonts.problemWith(const FontName('Roboto', 'Bold')), isNull);
      expect(DesignFonts.problemWith(_roboto), contains('No font file is named “Roboto Regular”'));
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
        'fonts/Roboto-Regular.ttf': _font('Roboto-Regular.ttf'),
        'fonts/Roboto-Bold.ttf': _font('Roboto-Bold.ttf'),
      });
      DesignFonts.reset();
      addTearDown(() async {
        DesignFonts.reset();
        await DesignFonts.add(_font('Roboto-Regular.ttf'));
        await DesignFonts.add(_font('Roboto-Bold.ttf'));
      });
      await DesignFonts.load(bundle: bundle);
      expect(
        DesignFonts.problemWith(const FontName('Roboto', 'Bold')),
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
        'fonts/Roboto-Regular.ttf': _font('Roboto-Regular.ttf'),
        'fonts/Broken.ttf': Uint8List.fromList(List<int>.filled(64, 7)),
      });
      DesignFonts.reset();
      addTearDown(() async {
        DesignFonts.reset();
        await DesignFonts.add(_font('Roboto-Regular.ttf'));
        await DesignFonts.add(_font('Roboto-Bold.ttf'));
      });
      await DesignFonts.load(bundle: bundle);
      expect(DesignFonts.problemWith(_roboto), isNull);
      expect(DesignFonts.problemWith(const FontName('Roboto', 'Bold')), contains('fonts/Broken.ttf'));
    });

    test('says when load hasn\'t run', () {
      DesignFonts.reset();
      addTearDown(() async {
        await DesignFonts.add(_font('Roboto-Regular.ttf'));
        await DesignFonts.add(_font('Roboto-Bold.ttf'));
      });
      expect(DesignFonts.problemWith(_roboto), contains('DesignFonts.load() hasn\'t run'));
    });
  });

  test('each horizontal alignment is Flutter\'s own', () {
    expect(
      <TextAlign>[for (final HorizontalTextAlign a in HorizontalTextAlign.values) a.textAlign],
      <TextAlign>[TextAlign.left, TextAlign.center, TextAlign.right],
    );
  });

  test('a render object made from the widget holds its every value', () {
    const DesignText widget = DesignText(
      'Hi',
      fontName: FontName('Roboto', 'Bold'),
      fontSize: 20,
      lineHeight: .pixels(24),
      letterSpacing: .percent(5),
      textAlignHorizontal: .center,
      layout: .fixedSize(width: 50, height: 30),
      verticalTrim: .capHeightToBaseline,
      appearance: TextAppearance(opacity: 50),
      fill: [.solid(HexColor(0xFF0000))],
      stroke: Stroke(fill: [.solid(HexColor(0x0000FF))], weight: 2, align: .outside),
      effects: [.dropShadow(color: HexColor(0x000000))],
    );
    final RenderDesignText render = RenderDesignText.fromWidget(widget);
    addTearDown(render.dispose);
    expect(
      (render.text, render.fontName, render.fontSize, render.lineHeight, render.letterSpacing),
      (widget.text, widget.fontName, widget.fontSize, widget.lineHeight, widget.letterSpacing),
    );
    expect(
      (render.textAlignHorizontal, render.textLayout, render.verticalTrim, render.appearance),
      (widget.textAlignHorizontal, widget.layout, widget.verticalTrim, widget.appearance),
    );
    expect((render.fill, render.stroke, render.effects), (widget.fill, widget.stroke, widget.effects));
  });

  group('DesignText layout', () {
    testWidgets('auto width: the widest line rounded up, lines of the line height', (tester) async {
      await tester.pumpWidget(const Center(child: DesignText('Hello', fontName: _roboto, fontSize: 20)));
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
            fontName: _roboto,
            fontSize: 20,
            lineHeight: .pixels(lineHeight),
            verticalTrim: .capHeightToBaseline,
          ),
        ),
      );
      const double cap = _capHeight / _em * 20;
      expect(_sizeOf(tester).height, (2 * lineHeight + cap).roundToDouble());
      // The first baseline sits a cap height below the top.
      final RenderDesignText render = _render(tester);
      await tester.pump();
      expect(render.debugTextBaseline, moreOrLessEquals(cap, epsilon: 1e-9));
    });

    testWidgets('lines keep a fractional line height, which the text engine would round', (tester) async {
      const double lineHeight = 60.5;
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I\nI\nI',
          fontName: FontName('Roboto', 'Bold'),
          fontSize: 50,
          lineHeight: .pixels(lineHeight),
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

    testWidgets('the letters sit on the laid-out baseline, rounded once to whole pixels', (tester) async {
      for (double size = 20; size <= 40; size += 1.5) {
        final (Size box, Uint8List rgba) = await _capture(
          tester,
          DesignText(
            'H',
            fontName: _roboto,
            fontSize: size,
            lineHeight: const .pixels(32),
            verticalTrim: .capHeightToBaseline,
            fill: const <Fill>[.solid(_blue)],
          ),
        );
        final double baseline = _render(tester).debugTextBaseline!;
        // The row below the H's stem.
        final int w = box.width.toInt();
        int end = 0;
        for (int y = 0; y < box.height.toInt(); y++) {
          if (_pixel(rgba, w, w ~/ 2 - size ~/ 4, y)[3] > 128) end = y + 1;
        }
        expect(end, baseline.round(), reason: 'at $size, laid out at $baseline');
      }
    });

    testWidgets('a percent line height is of the font size', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Hi\nHi', fontName: _roboto, fontSize: 20, lineHeight: .percent(150)),
        ),
      );
      expect(_sizeOf(tester).height, 60);
    });

    testWidgets('centred text shares the rounding slack on both sides', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Hello', fontName: _roboto, fontSize: 21, textAlignHorizontal: .center),
        ),
      );
      await tester.pump();
      final RenderDesignText render = _render(tester);
      final double lineWidth = _lineWidth('Hello', 21);
      expect(render.debugTextOrigin!.dx, moreOrLessEquals((_sizeOf(tester).width - lineWidth) / 2, epsilon: 1e-6));
    });

    testWidgets('letter spacing follows every letter but the last, and each line aligns by its letters', (
      tester,
    ) async {
      // Where each letter's ink starts across the middle row.
      Future<List<int>> starts(HorizontalTextAlign align, LetterSpacing spacing, TextLayout layout) async {
        final (Size size, Uint8List rgba) = await _capture(
          tester,
          DesignText(
            'II',
            fontName: _roboto,
            fontSize: 40,
            letterSpacing: spacing,
            textAlignHorizontal: align,
            layout: layout,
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
      final List<int> plain = await starts(.left, LetterSpacing.none, TextLayout.autoWidth);
      final List<int> spaced = await starts(.left, spacing, TextLayout.autoWidth);
      expect(spaced.first, plain.first, reason: 'the first letter stays put');
      expect(spaced.last - spaced.first, plain.last - plain.first + 20);
      expect(_sizeOf(tester).width, (lineWidth + 20 - 1e-4).ceilToDouble(), reason: 'the last letter\'s isn\'t');
      for (final HorizontalTextAlign align in HorizontalTextAlign.values) {
        for (final TextLayout layout in <TextLayout>[TextLayout.autoWidth, const .fixedSize(width: 200, height: 60)]) {
          final List<int> at = await starts(align, spacing, layout);
          final double box = _sizeOf(tester).width;
          final double left = switch (align) {
            .left => 0,
            .center => (box - lineWidth - 20) / 2,
            .right => box - lineWidth - 20,
          };
          expect(at.first - plain.first, closeTo(left, 1), reason: '$align in $layout');
        }
      }
      await tester.pumpWidget(
        const Center(
          child: DesignText('II', fontName: _roboto, fontSize: 40, letterSpacing: .pixels(20)),
        ),
      );
      expect(_sizeOf(tester).width, (lineWidth + 20 - 1e-4).ceilToDouble(), reason: 'pixels are as a percent');
    });

    testWidgets('a spaced line that just fits a fixed width stays on one line, aligned by its letters', (tester) async {
      // A box fitted to its letters: the spacing after the last one isn't in its width.
      final double letters = _lineWidth('9.99', 40) + 3 * 4;
      // Where the first letter starts, drawn in the box.
      double? start;
      for (final HorizontalTextAlign align in HorizontalTextAlign.values) {
        for (final TextLayout layout in <TextLayout>[
          TextLayout.autoWidth,
          TextLayout.autoHeight(width: letters),
          TextLayout.fixedSize(width: letters, height: 60),
        ]) {
          await tester.pumpWidget(
            Center(
              child: DesignText(
                '9.99',
                fontName: _roboto,
                fontSize: 40,
                letterSpacing: const .percent(10),
                textAlignHorizontal: align,
                layout: layout,
              ),
            ),
          );
          await tester.pump();
          final RenderDesignText render = _render(tester);
          expect(render.debugParagraph!.numberOfLines, 1, reason: '$align in $layout');
          final double at = render.debugTextOrigin!.dx + render.debugParagraph!.getBoxesForRange(0, 1).first.left;
          // The auto width box is rounded up to whole pixels; its slack goes after the letters, around them or before.
          final double slack = layout is AutoWidth ? (_sizeOf(tester).width - letters) * (align.index / 2) : 0;
          start ??= at;
          expect(at - slack, closeTo(start, 1e-3), reason: '$align in $layout');
        }
      }
    });

    testWidgets('a percent line height rounds to whole pixels', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText('Hi\nHi', fontName: _roboto, fontSize: 24, lineHeight: .percent(80)),
        ),
      );
      expect(_render(tester).debugLineHeight, 19);
      expect(_sizeOf(tester).height, 38);
    });

    testWidgets('auto height wraps at the fixed width', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignText(
            'one two three four five six',
            fontName: _roboto,
            fontSize: 20,
            lineHeight: .pixels(24),
            layout: .autoHeight(width: 80),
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
            fontName: _roboto,
            fontSize: 20,
            lineHeight: .pixels(20),
            layout: .fixedSize(width: 100, height: 50, verticalAlign: .center),
            verticalTrim: .capHeightToBaseline,
          ),
        ),
      );
      await tester.pump();
      expect(_sizeOf(tester), const Size(100, 50));
      const double cap = _capHeight / _em * 20;
      expect(_render(tester).debugTextBaseline, moreOrLessEquals((50 - cap) / 2 + cap, epsilon: 1e-9));
    });

    testWidgets('switches layout in place: auto width, auto height, fixed size', (tester) async {
      Widget text(TextLayout layout) => Center(
        child: DesignText('one two three', fontName: _roboto, fontSize: 20, lineHeight: .pixels(24), layout: layout),
      );
      await tester.pumpWidget(text(TextLayout.autoWidth));
      final Size auto = _sizeOf(tester);
      expect(auto.height, 24);
      await tester.pumpWidget(text(const .autoHeight(width: 60)));
      expect(_sizeOf(tester).width, 60);
      expect(_sizeOf(tester).height, greaterThan(24));
      await tester.pumpWidget(text(const .fixedSize(width: 200, height: 40)));
      expect(_sizeOf(tester), const Size(200, 40));
      await tester.pumpWidget(text(TextLayout.autoWidth));
      expect(_sizeOf(tester), auto);
    });

    testWidgets('an app enum names a font as FontName does', (tester) async {
      await tester.pumpWidget(const Center(child: DesignText('Bold', fontName: _AppFont.robotoBold, fontSize: 20)));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        const Center(child: DesignText('Bold', fontName: FontName('Roboto', 'Bold'), fontSize: 20)),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing font is an error in debug, drawn with a fallback', (tester) async {
      await tester.pumpWidget(
        const Center(child: DesignText('Hi', fontName: FontName('Nowhere', 'Regular'), fontSize: 20)),
      );
      expect(tester.takeException().toString(), contains('No font file is named “Nowhere Regular”'));
      expect(_sizeOf(tester).height, greaterThan(0));
    });

    testWidgets('is labelled with its text', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const Directionality(
          textDirection: .ltr,
          child: Center(child: DesignText('Get started', fontName: _roboto, fontSize: 20)),
        ),
      );
      expect(find.bySemanticsLabel('Get started'), findsOneWidget);
      handle.dispose();
    });
  });

  group('DesignText painting', () {
    testWidgets('a plain fill paints as RichText does, pixel for pixel', (tester) async {
      const double size = 23;
      final double lineHeight = ((_ascender + _descender) / _em * size).roundToDouble();
      await tester.pumpWidget(
        const Center(
          child: DesignText('Plain Text', fontName: _roboto, fontSize: size),
        ),
      );
      await tester.pump();
      final Offset at = _render(tester).debugTextOrigin!;
      final Size box = _sizeOf(tester);

      final (Size designSize, Uint8List design) = await _capture(
        tester,
        const DesignText('Plain Text', fontName: _roboto, fontSize: size, fill: <Fill>[.solid(_blue)]),
      );
      final (Size textSize, Uint8List text) = await _capture(
        tester,
        SizedBox(
          width: box.width,
          height: box.height,
          child: Stack(
            clipBehavior: .none,
            children: <Widget>[
              Positioned(
                left: at.dx,
                top: at.dy,
                child: RichText(
                  textScaler: TextScaler.noScaling,
                  text: TextSpan(
                    text: 'Plain Text',
                    style: TextStyle(
                      fontFamily: DesignFonts.of(_roboto)!.flutterFamily,
                      fontSize: size,
                      height: lineHeight / size,
                      leadingDistribution: .even,
                      color: _blue.toColor(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      expect(designSize, textSize);
      expect(design, text);
    });

    testWidgets('an outside stroke leaves the fill whole and surrounds it', (tester) async {
      final (Size size, Uint8List rgba) = await _capture(
        tester,
        const DesignText(
          'I',
          fontName: FontName('Roboto', 'Bold'),
          fontSize: 100,
          fill: <Fill>[.solid(_white)],
          stroke: Stroke(fill: <Fill>[.solid(_red)], weight: 4, align: .outside),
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
        fontName: const FontName('Roboto', 'Bold'),
        fontSize: 100,
        fill: const <Fill>[.solid(_white)],
        stroke: stroke,
      );
      // The letter's own edges, from its fill alone.
      final (Size size, Uint8List plain) = await _capture(tester, letter());
      final int w = size.width.toInt();
      final (int left, int right, int y) = _stem(plain, w, size.height.toInt(), _white);
      final (_, Uint8List rgba) = await _capture(
        tester,
        letter(
          stroke: const Stroke(fill: <Fill>[.solid(_red)], weight: 4, align: .inside),
        ),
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
          fontName: FontName('Roboto', 'Bold'),
          fontSize: 100,
          fill: <Fill>[.solid(HexColor(0x0000FF, opacity: 50))],
          effects: <TextEffect>[.dropShadow(position: Position(x: 2), color: _red)],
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
          fontName: FontName('Roboto', 'Bold'),
          fontSize: 100,
          fill: <Fill>[.solid(_white)],
          stroke: Stroke(fill: <Fill>[.solid(_red)], weight: 3, align: .outside),
          effects: <TextEffect>[.dropShadow(position: Position(x: 4), color: _blue)],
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
          fontName: FontName('Roboto', 'Bold'),
          fontSize: 100,
          appearance: TextAppearance(opacity: 50),
          fill: <Fill>[.solid(_white)],
          stroke: Stroke(fill: <Fill>[.solid(_red)], weight: 4, align: .outside),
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
        fontName: const FontName('Roboto', 'Bold'),
        fontSize: 100,
        fill: const <Fill>[.solid(_white)],
        stroke: const Stroke(fill: <Fill>[.solid(_red)], weight: 2, align: .center),
        effects: effects,
      );
      final (Size size, Uint8List plain) = await _capture(tester, letter());
      final int w = size.width.toInt();
      // Between the stroke's two halves: the letter's white.
      final (int left, int right, int y) = _stem(plain, w, size.height.toInt(), _white);
      final (_, Uint8List rgba) = await _capture(
        tester,
        letter(
          effects: const <TextEffect>[.innerShadow(position: Position(x: 6), color: _blue)],
        ),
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

class _Bundle extends CachingAssetBundle {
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
