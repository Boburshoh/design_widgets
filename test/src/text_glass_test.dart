import 'dart:io';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show RenderDesignText;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const Size _size = Size(220, 205);
const Offset _at = Offset(32, 18);
const DesignTypography _type = DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 72);
const Fill _white = .solid(HexColor(0xFFFFFF));
const Fill _black = .solid(HexColor(0));
const Fill _tint = .solid(HexColor(0xFFFFFF, opacity: 20));
const Color _blue = Color(0xFF365C97);
const Color _red = Color(0xFFB52F57);
const Glass _still = Glass(refraction: 0, light: GlassLight(intensity: 0), dispersion: 0, frost: 0);
const Glass _bent = Glass(refraction: 80, light: GlassLight(intensity: 0), dispersion: 0, frost: 10);

DesignText _word(String text, {Glass? glass = _still, List<Fill> fill = const <Fill>[], Stroke? stroke}) =>
    DesignText(text, typography: _type, effects: <TextEffect>[?glass], fill: fill, stroke: stroke);

const Widget _stripes = Row(
  children: <Widget>[
    Expanded(
      child: ColoredBox(color: _blue, child: SizedBox.expand()),
    ),
    Expanded(
      child: ColoredBox(color: _red, child: SizedBox.expand()),
    ),
  ],
);

Widget _over(Widget text, {Widget below = const ColoredBox(color: Color(0xFFFFFFFF))}) => DesignBackdrop(
  below: below,
  child: Padding(
    padding: EdgeInsets.only(left: _at.dx, top: _at.dy),
    child: Align(alignment: Alignment.topLeft, child: text),
  ),
);

int _differing(Pixels a, Pixels b, Rect region) {
  int different = 0;
  for (int y = region.top.toInt(); y < region.bottom; y++) {
    for (int x = region.left.toInt(); x < region.right; x++) {
      final int at = 4 * (y * a.width + x);
      if (a.rgba[at] != b.rgba[at] || a.rgba[at + 1] != b.rgba[at + 1] || a.rgba[at + 2] != b.rgba[at + 2]) {
        different++;
      }
    }
  }
  return different;
}

void main() {
  final FontRegistry fonts = FontRegistry();
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Bold.ttf', registry: fonts);
    if (Platform.isMacOS) {
      final ByteData emoji = ByteData.sublistView(
        await File('/System/Library/Fonts/Apple Color Emoji.ttc').readAsBytes(),
      );
      await (FontLoader(fonts.emojiFamily)..addFont(Future<ByteData>.value(emoji))).load();
    } else {
      final FontName emoji = await addTestFont('Arimo-VF.ttf', registry: fonts);
      fonts.emojiFamily = emoji.family;
    }
  });
  tearDownAll(fonts.dispose);

  Future<Pixels> snap(WidgetTester tester, Widget widget) {
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    return captureWidget(
      tester,
      DesignFontScope(fonts: fonts, child: widget),
      size: _size,
    );
  }

  testWidgets('a glass draws with no fill or an invisible fill, and a visible fill goes over it', (tester) async {
    final Pixels bare = await snap(tester, _over(_word('HI')));
    final Pixels clear = await snap(tester, _over(_word('HI', fill: const <Fill>[.solid(HexColor(0, opacity: 0))])));
    final Pixels opaque = await snap(tester, _over(_word('HI', fill: const <Fill>[_white])));
    expect(bare.pixelAt(42, 53)[0], 254);
    expect(clear.rgba, bare.rgba);
    expect(opaque.pixelAt(42, 53)[0], 255);
  });

  testWidgets('the ring of an O draws glass and its hole shows the backdrop', (tester) async {
    final Pixels drawn = await snap(tester, _over(_word('O')));
    expect(drawn.pixelAt(40, 56)[0], 254);
    expect(drawn.pixelAt(56, 56)[0], 255);
  });

  testWidgets('a visible Outside stroke extends the glass coverage', (tester) async {
    const Stroke outside = Stroke(fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 10))], weight: 4, position: .outside);
    final Pixels withStroke = await snap(tester, _over(_word('H', stroke: outside)));
    final Pixels plain = await snap(tester, _over(_word('H')));
    final Pixels control = await snap(tester, _over(_word('H', glass: null, stroke: outside)));
    const Rect band = Rect.fromLTRB(32, 40, 36, 71);
    expect(_differing(withStroke, control, band), greaterThan(4));
    expect(_differing(plain, control, band), 0);
  });

  testWidgets('the emoji image keeps its artwork with glass on an unfilled text', (tester) async {
    final String face = Platform.isMacOS ? '😀' : '☺️';
    const Widget transparent = SizedBox.expand();
    final Pixels image = await snap(
      tester,
      _over(_word(face, glass: null, fill: const <Fill>[_black]), below: transparent),
    );
    final RenderDesignText render = tester.renderObject<RenderDesignText>(find.byType(DesignText));
    expect(render.drawn.emojiPointsAt(0), face.runes.toList());
    final int captures = debugRenderWorkCounts.glassCaptures;
    final int heights = debugRenderWorkCounts.glassHeightMaps;
    final Pixels glass = await snap(tester, _over(_word(face), below: transparent));
    int opaque = 0;
    for (int i = 3; i < image.rgba.length; i += 4) {
      if (image.rgba[i] == 255) opaque++;
    }
    expect(opaque, greaterThan(100), reason: 'the registry supplies the image glyph');
    expect(glass.rgba, image.rgba);
    expect(debugRenderWorkCounts.glassCaptures - captures, 4);
    expect(debugRenderWorkCounts.glassHeightMaps - heights, 1);
  });

  testWidgets('both lines of a text draw glass', (tester) async {
    final Pixels drawn = await snap(tester, _over(_word('H\nH')));
    final Pixels backdrop = await snap(tester, _over(_word('H\nH', glass: null)));
    expect(_differing(drawn, backdrop, const Rect.fromLTRB(32, 20, 85, 94)), greaterThan(200));
    expect(_differing(drawn, backdrop, const Rect.fromLTRB(32, 104, 85, 190)), greaterThan(200));
  });

  testWidgets('a rotated text keeps its glass inside the turned letters', (tester) async {
    final Pixels glass = await snap(tester, _over(Transform.rotate(angle: 0.28, child: _word('H'))));
    final Pixels ink = await snap(
      tester,
      _over(Transform.rotate(angle: 0.28, child: _word('H', glass: null, fill: const <Fill>[_black]))),
    );
    int covered = 0;
    for (int y = 0; y < glass.height; y++) {
      for (int x = 0; x < glass.width; x++) {
        if (ink.pixelAt(x, y)[0] == 0 && glass.pixelAt(x, y)[0] == 254) covered++;
        if (ink.pixelAt(x, y)[0] == 255) expect(glass.pixelAt(x, y)[0], greaterThanOrEqualTo(254));
      }
    }
    expect(covered, greaterThan(300));
  });

  testWidgets('both sizes share the glass when a mixed-size text has a fill', (tester) async {
    DesignText mixed(Glass? glass, List<Fill> fill) => DesignText.segments(
      const <StyledTextSegment>[
        StyledTextSegment('H'),
        StyledTextSegment('I', typography: DesignTypography(fontSize: 42)),
      ],
      typography: _type,
      fill: fill,
      effects: <TextEffect>[?glass],
    );
    final Pixels clear = await snap(tester, _over(mixed(_bent, const <Fill>[]), below: _stripes));
    final Pixels base = await snap(tester, _over(mixed(null, const <Fill>[]), below: _stripes));
    expect(clear.rgba, base.rgba);
    final Pixels tinted = await snap(tester, _over(mixed(_bent, const <Fill>[_tint]), below: _stripes));
    final Pixels control = await snap(tester, _over(mixed(null, const <Fill>[_tint]), below: _stripes));
    expect(_differing(tinted, control, const Rect.fromLTRB(32, 35, 110, 86)), greaterThan(20));
  });

  testWidgets('a text directly in a DesignBackdrop reads the two colors beneath it', (tester) async {
    final Pixels pixels = await snap(tester, _over(_word('HHH', glass: _bent), below: _stripes));
    final Pixels control = await snap(tester, _over(_word('HHH', glass: null), below: _stripes));
    expect(_differing(pixels, control, const Rect.fromLTRB(99, 40, 120, 76)), greaterThan(10));
  });

  testWidgets('glass goes over the same text’s background blur, beneath its translucent fill', (tester) async {
    const BackgroundBlur blur = BackgroundBlur(UniformBlur(24));
    DesignText word(List<TextEffect> effects) =>
        DesignText('HHH', typography: _type, fill: const <Fill>[_tint], effects: effects);
    final Pixels blurred = await snap(tester, _over(word(const <TextEffect>[blur]), below: _stripes));
    final Pixels glazed = await snap(tester, _over(word(const <TextEffect>[_bent]), below: _stripes));
    final Pixels combined = await snap(tester, _over(word(const <TextEffect>[_bent, blur]), below: _stripes));
    final Pixels ink = await snap(tester, _over(_word('HHH', glass: null, fill: const <Fill>[_black])));
    int compared = 0;
    for (int y = 44; y < 76; y++) {
      for (int x = 97; x < 128; x++) {
        if (ink.pixelAt(x, y)[0] != 0 || (blurred.pixelAt(x, y)[0] - glazed.pixelAt(x, y)[0]).abs() < 5) continue;
        expect(combined.pixelAt(x, y)[0], closeTo(glazed.pixelAt(x, y)[0], 1));
        compared++;
      }
    }
    expect(compared, greaterThan(10));
  });

  testWidgets('a second fill group keeps the glass above the background blur', (tester) async {
    DesignText word(List<TextEffect> effects) => DesignText.segments(
      const <StyledTextSegment>[
        StyledTextSegment('H', fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))]),
        StyledTextSegment('HH'),
      ],
      typography: _type,
      fill: const <Fill>[_tint],
      effects: effects,
    );
    final Pixels glazed = await snap(tester, _over(word(const <TextEffect>[_bent]), below: _stripes));
    final Pixels combined = await snap(
      tester,
      _over(word(const <TextEffect>[_bent, BackgroundBlur(UniformBlur(24))]), below: _stripes),
    );
    final Pixels ink = await snap(tester, _over(_word('HHH', glass: null, fill: const <Fill>[_black])));
    int compared = 0;
    for (int y = 44; y < 76; y++) {
      for (int x = 97; x < 128; x++) {
        if (ink.pixelAt(x, y)[0] != 0) continue;
        expect(combined.pixelAt(x, y)[0], closeTo(glazed.pixelAt(x, y)[0], 1));
        compared++;
      }
    }
    expect(compared, greaterThan(100));
  });

  for (final bool blended in <bool>[false, true]) {
    testWidgets('a text glass inside a frame that ${blended ? 'multiplies' : 'fades'} reads below the frame', (
      tester,
    ) async {
      final Pixels base = await snap(tester, _over(_word('HHH', glass: null), below: _stripes));
      final Pixels direct = await snap(tester, _over(_word('HHH', glass: _bent), below: _stripes));
      final Pixels ink = await snap(tester, _over(_word('HHH', glass: null, fill: const <Fill>[_black])));
      final Pixels nested = await snap(
        tester,
        _over(
          DesignFrame(
            width: 172,
            height: 100,
            clipContent: false,
            appearance: ShapeAppearance(opacity: blended ? 100 : 50, blendMode: blended ? .multiply : .passThrough),
            children: <Widget>[FrameChild(child: _word('HHH', glass: _bent))],
          ),
          below: _stripes,
        ),
      );
      int compared = 0;
      for (int y = 44; y < 76; y++) {
        for (int x = 98; x < 122; x++) {
          final int original = base.pixelAt(x, y)[0];
          final int glass = direct.pixelAt(x, y)[0];
          if (ink.pixelAt(x, y)[0] != 0 || (original - glass).abs() < 3) continue;
          final double expected = blended ? original * glass / 255 : (original + glass) / 2;
          expect(nested.pixelAt(x, y)[0], closeTo(expected, 2), reason: 'text at ($x, $y)');
          compared++;
        }
      }
      expect(compared, greaterThan(2));
    });
  }

  testWidgets('an upper glass text reads through a lower glass', (tester) async {
    Widget scene(bool lower) => DesignFrame(
      width: _size.width,
      height: _size.height,
      children: <Widget>[
        const FrameChild(child: SizedBox(width: 220, height: 205, child: _stripes)),
        if (lower)
          const FrameChild(
            x: 75,
            y: 23,
            child: DesignRectangle(
              width: 92,
              height: 68,
              fill: <Fill>[],
              effects: <ShapeEffect>[Glass(frost: 18, light: GlassLight(intensity: 0))],
            ),
          ),
        FrameChild(
          x: _at.dx,
          y: _at.dy,
          child: _word('HHH', glass: _bent),
        ),
      ],
    );
    final Pixels alone = await snap(tester, scene(false));
    final Pixels above = await snap(tester, scene(true));
    final Pixels ink = await snap(tester, _over(_word('HHH', glass: null, fill: const <Fill>[_black])));
    final Pixels base = await snap(tester, _over(_word('HHH', glass: null), below: _stripes));
    int compared = 0;
    for (int y = 45; y < 76; y++) {
      for (int x = 100; x < 120; x++) {
        if (ink.pixelAt(x, y)[0] != 0 || (base.pixelAt(x, y)[0] - alone.pixelAt(x, y)[0]).abs() < 3) continue;
        expect(above.pixelAt(x, y), alone.pixelAt(x, y));
        compared++;
      }
    }
    expect(compared, greaterThan(10));
    final int outside = _differing(alone, above, const Rect.fromLTRB(100, 25, 120, 34));
    expect(outside, greaterThan(10));
  });

  testWidgets('a glass over a still backdrop takes no more pictures on a sibling repaint', (tester) async {
    final RenderWorkCounts work = debugRenderWorkCounts;
    (int, int, int, int) counts() =>
        (work.glassCaptures, work.glassFrostPasses, work.glassHeightMaps, work.offscreenPictures);
    final (int captures, int frost, int maps, int pictures) = counts();
    final ValueNotifier<HexColor> under = ValueNotifier<HexColor>(const HexColor(0x365C97));
    final ValueNotifier<String> text = ValueNotifier<String>('HHH');
    addTearDown(under.dispose);
    addTearDown(text.dispose);
    final Pixels first = await snap(
      tester,
      DesignFrame(
        width: _size.width,
        height: _size.height,
        children: <Widget>[
          FrameChild(
            child: ValueListenableBuilder<HexColor>(
              valueListenable: under,
              builder: (_, HexColor value, _) =>
                  DesignRectangle(width: _size.width, height: _size.height, fill: <Fill>[.solid(value)]),
            ),
          ),
          FrameChild(
            x: _at.dx,
            y: _at.dy,
            child: ValueListenableBuilder<String>(
              valueListenable: text,
              builder: (_, String value, _) => _word(value, glass: _bent),
            ),
          ),
          const FrameChild(
            x: 208,
            y: 3,
            child: SizedBox(
              key: Key('sibling'),
              width: 8,
              height: 8,
              child: ColoredBox(color: _red),
            ),
          ),
        ],
      ),
    );
    expect(counts(), (captures + 4, frost + 8, maps + 1, pictures + 21));
    final (int, int, int, int) after = counts();
    tester.renderObject<RenderBox>(find.byKey(const Key('sibling'))).markNeedsPaint();
    await tester.pump();
    expect((await capturePixels(tester, find.byKey(captureKey))).rgba, first.rgba);
    expect(counts(), after);

    under.value = const HexColor(0xB52F57);
    await tester.pump();
    expect(counts(), (captures + 8, frost + 16, maps + 1, pictures + 35));
    expect((await capturePixels(tester, find.byKey(captureKey))).rgba, isNot(first.rgba));

    text.value = 'HO';
    await tester.pump();
    expect(counts(), (captures + 12, frost + 24, maps + 2, pictures + 56));
  });
}
