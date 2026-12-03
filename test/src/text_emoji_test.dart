import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/emoji_sequence.dart' show TextEmoji;
import 'package:design_widgets/src/text_emoji.dart' show emojiBitmapSide, rasterizeEmoji;
import 'package:design_widgets/src/text_run.dart';
import 'package:design_widgets/src/text_runs.dart';
import 'package:design_widgets/src/text_style.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';
import 'font_broken_test.dart' show replaceTable;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _emojiRasterTests();
  const FontName font = FontName('Roboto', 'Regular');
  late FontOutlines outlines;
  setUpAll(() async {
    await addTestFont('Roboto-Regular.ttf');
    outlines = DesignFonts.of(font)!.outlines!;
  });

  TextEmoji? image(String text, [int start = 0]) => TextEmoji.at(text, start, text.length, outlines);

  test('an own-font symbol keeps its outline with either presentation selector', () {
    expect(outlines.glyphOf(0xA9), isNot(0));
    for (final String text in <String>['©', '©️', '©︎', '1️⃣']) {
      expect(image(text), isNull, reason: text);
    }
    expect(TextEmoji.hasAny('plain ©️', outlines), isFalse);
  });

  test('image sequences consume UTF-16 units as one immutable image', () {
    for (final String text in <String>['😀', '🇺🇸', '👩‍💻', '👍🏽']) {
      final TextEmoji emoji = image('A${text}B', 1)!;
      expect(emoji.start, 1);
      expect(emoji.end, 1 + text.length);
      expect(emoji.points, text.runes.toList());
      expect(() => emoji.points.add(0), throwsUnsupportedError);
    }
  });

  test('a fallback symbol consumes its color selector and leaves a text selector separate', () {
    expect(outlines.glyphOf(0x27A1), 0);
    expect(image('➡')!.points, <int>[0x27A1, 0xFE0F]);
    expect(image('➡️')!.end, 2);
    expect(image('➡︎')!.end, 1);
    expect(image('➡︎')!.points, <int>[0x27A1, 0xFE0F]);
  });

  test('only the image run takes its square metrics, while adjacent letters retain theirs', () {
    final TextRuns runs = TextRuns.resolve(
      fonts: DesignFonts.registry,
      text: 'A😀B',
      segments: const <StyledTextSegment>[],
      style: TypesetStyle.of(const DesignTypography(fontName: font, fontSize: 24)),
    );
    expect(runs.runs, hasLength(3));
    final TextRun emoji = runs.runs[1];
    expect(emoji.start, 1);
    expect(emoji.end, 3);
    expect(emoji.emoji, <int>[0x1F600]);
    expect(emoji.ascent, 24 * emojiAscent);
    expect(emoji.descent, 24 * emojiDescent);
    expect(emoji.lineHeight, 24);
    expect(runs.runs.first.emoji, isNull);
    expect(runs.runs.last.emoji, isNull);
    expect(runs.runs.first.lineHeight, runs.runs.last.lineHeight);
  });

  for (final StrokePosition position in StrokePosition.values) {
    for (final bool profiled in <bool>[false, true]) {
      final String kind = profiled ? 'a width profile' : 'dashes';
      testWidgets('an image glyph stays unstroked with $kind at ${position.name}', (tester) async {
        const double size = 96;
        final DesignText text = DesignText(
          'A😀B',
          typography: const DesignTypography(fontName: font, fontSize: size),
          fill: const <Fill>[],
          stroke: Stroke(
            position: position,
            weight: 4,
            fill: const <Fill>[.solid(HexColor(0xFF0000))],
            settings: profiled ? const .basic(widthProfile: .wedge) : const .basic(style: .dashed(dash: 6, gap: 4)),
          ),
        );
        expect(outlines.outline(0).getBounds().isEmpty, isFalse);
        final Pixels pixels = await captureWidget(tester, text, size: const Size(260, 130));
        final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
        final List<DrawnTextGlyph> glyphs = render.drawn.glyphsIn(const Size(260, 130));
        final DrawnTextGlyph emoji = glyphs[1];
        expect(render.drawn.emojiPointsAt(emoji.character), <int>[0x1F600]);
        final double em = size / outlines.unitsPerEm;
        // Even the widest miter of a neighbor's stroke cannot reach this part of the image box.
        final int left = (glyphs.first.at.dx + outlines.outline(glyphs.first.glyph).getBounds().right * em + 16).ceil();
        final int right = (glyphs.last.at.dx + outlines.outline(glyphs.last.glyph).getBounds().left * em - 16).floor();
        final int top = (emoji.at.dy.roundToDouble() - size * emojiAscent).ceil();
        expect(left, greaterThan(emoji.at.dx));
        expect(right, inExclusiveRange(left, emoji.at.dx + size));
        int redBetween = 0, redOutside = 0;
        for (int y = top; y < top + size; y++) {
          for (int x = 0; x < pixels.width; x++) {
            if (pixels.pixelAt(x, y)[3] == 0) continue;
            if (x >= left && x < right) {
              redBetween++;
            } else {
              redOutside++;
            }
          }
        }
        expect(redOutside, greaterThan(0));
        expect(redBetween, 0, reason: 'the missing glyph outline must not appear in the image box');
      });
    }
  }

  test('image layout is square at different sizes and exposes normalized points without painting', () {
    for (final double size in <double>[16, 32, 72]) {
      final RenderDesignText render = DesignText(
        '😀',
        typography: DesignTypography(fontName: font, fontSize: size),
      ).toRenderObject();
      try {
        render.layout(const BoxConstraints(), parentUsesSize: true);
        final Size box = render.size;
        expect(box, Size(size, size));
        expect(render.drawn.linesIn(box).single.baseline, closeTo(size * emojiAscent, 0.001));
        expect(render.drawn.emojiPointsAt(0), <int>[0x1F600]);
        expect(render.drawn.emojiPointsAt(1), <int>[0x1F600]);
        expect(render.drawn.glyphsIn(box).single.character, 0);
      } finally {
        render.dispose();
      }
    }
  });
}

ui.Paragraph _paragraph(String family, String text) {
  final ui.ParagraphBuilder builder = ui.ParagraphBuilder(ui.ParagraphStyle())
    ..pushStyle(ui.TextStyle(fontFamily: family, fontSize: emojiBitmapSide.toDouble()))
    ..addText(text);
  return builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
}

Future<Pixels> _oldEmoji(String family, String text, {required bool hard}) async {
  final ui.Paragraph paragraph = _paragraph(family, text);
  try {
    return await drawingPixels(emojiBitmapSide, emojiBitmapSide, (ui.Canvas canvas) {
      if (hard) {
        canvas.saveLayer(
          const Rect.fromLTWH(0, 0, 160, 160),
          ui.Paint()
            ..colorFilter = const ui.ColorFilter.matrix(<double>[
              1,
              0,
              0,
              0,
              0,
              0,
              1,
              0,
              0,
              0,
              0,
              0,
              1,
              0,
              0,
              0,
              0,
              0,
              127,
              0,
            ]),
        );
      }
      canvas.drawParagraph(paragraph, Offset.zero);
      if (hard) canvas.restore();
    });
  } finally {
    paragraph.dispose();
  }
}

Rect _ink(Pixels pixels) {
  Rect? bounds;
  for (int y = 0; y < pixels.height; y++) {
    for (int x = 0; x < pixels.width; x++) {
      if (pixels.rgba[4 * (y * pixels.width + x) + 3] == 0) continue;
      final Rect pixel = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
      bounds = bounds?.expandToInclude(pixel) ?? pixel;
    }
  }
  return bounds ?? Rect.zero;
}

void _emojiRasterTests() {
  if (Platform.isMacOS) {
    test('the platform emoji and its silhouette keep the former pixels', () async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      final String family = fonts.emojiFamily;
      final Uint8List bytes = await File('/System/Library/Fonts/Apple Color Emoji.ttc').readAsBytes();
      await (FontLoader(family)..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
      for (final String text in <String>['😀', '🇺🇸', '👍🏽', '👩‍💻']) {
        final ui.Paragraph paragraph = _paragraph(family, text);
        final List<ui.TextBox> boxes = paragraph.getBoxesForRange(
          0,
          text.length,
          boxHeightStyle: ui.BoxHeightStyle.max,
        );
        paragraph.dispose();
        for (final bool hard in <bool>[false, true]) {
          final Pixels old = await _oldEmoji(family, text, hard: hard);
          expect(_ink(old).isEmpty, isFalse);
          final ui.Image image = rasterizeEmoji(fonts, text, hard: hard);
          try {
            expect(
              listEquals((await imagePixels(image)).rgba, old.rgba),
              isTrue,
              reason: '$text, silhouette $hard, engine line boxes $boxes',
            );
          } finally {
            image.dispose();
          }
        }
      }
    });
  }

  test('a wide emoji advance and its complete line box fit in a centered square', () async {
    const String text = '☺';
    final Uint8List original = testFontBytes('Arimo-VF.ttf');
    final FontFace face = FontFace.read(original);
    final FontOutlines outlines = FontOutlines.read(face)!;
    final (int offset, int length) = face.tables['hmtx']!;
    final ByteData hmtx = ByteData.sublistView(Uint8List.fromList(original.sublist(offset, offset + length)));
    final int glyph = outlines.glyphOf(text.codeUnitAt(0));
    expect(glyph, isNot(0));
    hmtx.setUint16(4 * glyph, 3 * outlines.unitsPerEm ~/ 2);
    final FontRegistry registry = FontRegistry();
    addTearDown(registry.dispose);
    final FontName name = await registry.add(replaceTable(original, 'hmtx', hmtx));
    registry.emojiFamily = name.family;
    final String family = registry.of(name)!.flutterFamily;
    final ui.Paragraph paragraph = _paragraph(family, text);
    addTearDown(paragraph.dispose);
    final Rect box = paragraph.getBoxesForRange(0, 1, boxHeightStyle: ui.BoxHeightStyle.max).single.toRect();
    expect(box.width, 240);
    expect(box.width, greaterThan(box.height));
    final Pixels source = await drawingPixels(240, paragraph.height.ceil(), (canvas) {
      canvas.drawParagraph(paragraph, Offset.zero);
    });
    final Rect originalInk = _ink(source);
    expect(originalInk.isEmpty, isFalse);
    final ui.Image image = rasterizeEmoji(registry, text, hard: false);
    addTearDown(image.dispose);
    final Rect fitted = _ink(await imagePixels(image));
    final double scale = emojiBitmapSide / box.width;
    final double top = (emojiBitmapSide - box.height * scale) / 2;
    expect(fitted.left, closeTo((originalInk.left - box.left) * scale, 1.1));
    expect(fitted.right, closeTo((originalInk.right - box.left) * scale, 1.1));
    expect(fitted.top, closeTo(top + (originalInk.top - box.top) * scale, 1.1));
    expect(fitted.bottom, closeTo(top + (originalInk.bottom - box.top) * scale, 1.1));
  });
}
