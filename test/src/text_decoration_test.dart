import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;
import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter/widgets.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

/// A text's case and decoration.
void main() {
  test('UnderlineDetails.copyWith sets a row, or leaves it to the default', () {
    const UnderlineDetails underline = UnderlineDetails(style: .dotted, skipInk: false);
    expect(underline.copyWith(), underline);
    expect(
      underline.copyWith(thickness: const UnderlineLength.pixels(2), clear: {.style}),
      const UnderlineDetails(thickness: .pixels(2), skipInk: false),
    );
  });

  const FontName roboto = FontName('Roboto', 'Regular');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  test('upper and lower change every letter; title only each word\'s first, after a space or a hyphen', () {
    expect(TextCase.uppercase.apply('Hello there'), 'HELLO THERE');
    expect(TextCase.lowercase.apply('Hello There ABC'), 'hello there abc');
    expect(TextCase.titleCase.apply("hELLO wORLD foo-bar o'neil 1st"), "HELLO WORLD Foo-Bar O'neil 1st");
    expect(TextCase.asTyped.apply('aBc'), 'aBc');
    expect(TextCase.uppercase.apply('straße'), 'STRAßE', reason: 'ß\'s capitals are two letters, so it stays');
  });

  test('a font file gives its underline and strikeout', () {
    final FontFile file = FontFile.read(FontFace.read(testFontBytes('Roboto-Regular.ttf')));
    expect(
      (file.underlinePosition, file.underlineThickness, file.strikeoutPosition, file.strikeoutSize),
      (-150, 100, 512, 102),
    );
  });

  List<Rect> piecesOf(String text, TextDecorationLine decoration, {double size = 100}) {
    final RenderDesignText render = DesignText(
      text,
      typography: DesignTypography(fontName: roboto, fontSize: size, decoration: decoration),
    ).toRenderObject();
    try {
      render.layout(const BoxConstraints(), parentUsesSize: true);
      return render.drawn.decorationsIn(render.size);
    } finally {
      render.dispose();
    }
  }

  double baselineOf(String text, double size) {
    final RenderDesignText render = DesignText(
      text,
      typography: DesignTypography(fontName: roboto, fontSize: size),
    ).toRenderObject();
    try {
      final Size box = (render..layout(const BoxConstraints(), parentUsesSize: true)).size;
      return render.drawn.glyphsIn(box).first.at.dy;
    } finally {
      render.dispose();
    }
  }

  test('an underline: the font\'s thickness, its top half that below its position, under the letters but the spaces '
      'after them', () {
    const double em = 100 / 2048;
    final double baseline = baselineOf('HH', 100);
    final List<Rect> pieces = piecesOf('HH  ', .underline);
    expect(pieces, hasLength(1));
    expect(pieces.single.left, 0);
    expect(pieces.single.top, closeTo(baseline + 150 * em + 50 * em, 1e-6));
    expect(pieces.single.height, closeTo(100 * em, 1e-6));
    expect(pieces.single.right, closeTo(piecesOf('HH', .underline).single.right, 1e-6));
  });

  test('an underline 0 or less thick isn\'t drawn', () {
    for (final UnderlineLength thickness in <UnderlineLength>[
      const .pixels(0),
      const .percent(-2),
      const .pixels(-3),
    ]) {
      final RenderDesignText render = DesignText(
        'HH',
        typography: DesignTypography(
          fontName: roboto,
          fontSize: 100,
          decoration: .underline,
          underlineDetails: UnderlineDetails(thickness: thickness),
        ),
      ).toRenderObject();
      try {
        expect(
          (render..layout(const BoxConstraints(), parentUsesSize: true)).drawn.decorationsIn(render.size),
          isEmpty,
          reason: '$thickness',
        );
      } finally {
        render.dispose();
      }
    }
  });

  test('a strikethrough runs through the letters from the font\'s strikeout position down', () {
    const double em = 100 / 2048;
    final Rect piece = piecesOf('HH', .strikethrough).single;
    expect(piece.top, closeTo(baselineOf('HH', 100) - 512 * em, 1e-6));
    expect(piece.height, closeTo(102 * em, 1e-6));
  });

  test('an underline breaks where a letter reaches down through it, its thickness either side, at most 6.5', () {
    final List<Rect> small = piecesOf('HgH', .underline, size: 50);
    expect(small, hasLength(2));
    final List<Rect> big = piecesOf('HgH', .underline, size: 200);
    final double gap = big[1].left - big[0].right;
    final double smallGap = small[1].left - small[0].right;
    // The g crosses it 4 times as wide at 4 times the size; the margins grow with the thickness until 6.5.
    expect(gap - 4 * (smallGap - 2 * 100 * 50 / 2048), closeTo(2 * 6.5, 0.5));
    expect(piecesOf('HgH', .none), isEmpty);
  });

  test('dots: as wide as the line is thick, two widths apart from its start, each where it fits a piece whole', () {
    const List<Rect> pieces = <Rect>[
      Rect.fromLTRB(0, 20, 66.327, 24),
      Rect.fromLTRB(76.306, 20, 78.42, 24),
      Rect.fromLTRB(98.431, 20, 118.944, 24),
    ];
    final List<double> centres = <double>[
      for (final List<Offset> dot in textDecorationShapes(pieces, .dotted, left: 0))
        dot.map((Offset p) => p.dx).reduce(math.max) - 2,
    ];
    expect(centres.map((double x) => x.round()), <int>[2, 10, 18, 26, 34, 42, 50, 58, 106, 114]);
  });

  test(
    'a wave: half waves 1.75 thicknesses long, as many as fit with a quarter over, each piece taking up the last',
    () {
      const double t = 4, half = 7;
      final List<List<Offset>> waves = textDecorationShapes(
        const <Rect>[
          Rect.fromLTRB(0, 20, 66.327, 24),
          Rect.fromLTRB(85.455, 20, 91.623, 24),
          Rect.fromLTRB(98.431, 20, 118.944, 24),
        ],
        .wavy,
        left: 0,
      );
      // 9.5 half waves fit the first; the second is shorter than one; the third takes 2.93 as 3.
      expect(waves, hasLength(2));
      double reach(List<Offset> shape, bool right) => shape.map((Offset p) => p.dx).reduce(right ? math.max : math.min);
      expect(reach(waves[0], false), closeTo(-t / 3, 0.01), reason: 'a round end a third as thick');
      expect(reach(waves[0], true), closeTo(9 * half + t / 3, 0.01));
      expect(reach(waves[1], true), closeTo(98.431 + 3 * half + t / 3, 0.01));
      final double top = waves[1].map((Offset p) => p.dy).reduce(math.min);
      expect(
        top,
        closeTo(20 - t / 3, 0.01),
        reason: 'its middle between the band\'s edges, its stroke two thirds as thick',
      );
    },
  );

  test(
    'an underline\'s thickness and offset set, dots and waves leaving 0.6 as much room, no skipped ink, no slivers',
    () {
      const double size = 100, em = size / 2048;
      final double baseline = baselineOf('HgH', size);
      List<Rect> under(UnderlineStyle style, {UnderlineLength? thickness, bool skipInk = true}) {
        final RenderDesignText render = DesignText(
          'HgH',
          typography: DesignTypography(
            fontName: roboto,
            fontSize: size,
            decoration: .underline,
            underlineDetails: UnderlineDetails(
              style: style,
              thickness: thickness ?? UnderlineLength.auto,
              offset: const .pixels(4),
              skipInk: skipInk,
            ),
          ),
        ).toRenderObject();
        try {
          render.layout(const BoxConstraints(), parentUsesSize: true);
          return render.drawn.decorationsIn(render.size);
        } finally {
          render.dispose();
        }
      }

      final List<Rect> solid = under(.solid, thickness: const .pixels(5));
      expect(solid.first.top, closeTo(baseline + 4, 1e-6), reason: 'the offset is the line\'s top below the baseline');
      expect(solid.first.height, 5);
      final List<Rect> dotted = under(.dotted, thickness: const .pixels(5));
      expect(dotted[1].left - solid[1].left, closeTo(-0.4 * 5, 1e-6));
      expect(under(.solid, thickness: const .percent(10)).first.height, closeTo(10, 1e-9));
      expect(under(.wavy, skipInk: false), hasLength(1));
      expect(under(.solid).first.height, closeTo(100 * em, 1e-6), reason: 'Auto, the font\'s own thickness');
    },
  );

  group('a segment\'s underline details, set per range', () {
    DesignText underlined(List<StyledTextSegment> segments, [UnderlineDetails? details]) => DesignText.segments(
      segments,
      typography: DesignTypography(fontName: roboto, fontSize: 100, decoration: .underline, underlineDetails: details),
      fill: const <Fill>[.solid(HexColor(0x000000))],
    );

    ({List<Rect> pieces, double split}) laidOut(DesignText text) {
      final RenderDesignText render = text.toRenderObject();
      try {
        final Size box = (render..layout(const BoxConstraints(), parentUsesSize: true)).size;
        return (pieces: render.drawn.decorationsIn(box), split: render.drawn.glyphsIn(box)[2].at.dx);
      } finally {
        render.dispose();
      }
    }

    test('thickness and offset: the segment\'s own part at its own, the rest at the text\'s', () {
      final double baseline = baselineOf('xxxx', 100);
      final List<Rect> pieces = laidOut(
        underlined(const <StyledTextSegment>[
          StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
          StyledTextSegment(
            'xx',
            typography: DesignTypography(
              underlineDetails: UnderlineDetails(thickness: .pixels(8), offset: .pixels(12)),
            ),
          ),
        ], const UnderlineDetails(thickness: .pixels(2), offset: .pixels(4), skipInk: false)),
      ).pieces;
      expect(pieces, hasLength(2));
      expect(pieces[0].top, closeTo(baseline + 4, 1e-6));
      expect(pieces[0].height, closeTo(2, 1e-9));
      expect(pieces[1].top, closeTo(baseline + 12, 1e-6));
      expect(pieces[1].height, closeTo(8, 1e-9));
      expect(pieces[1].left, greaterThanOrEqualTo(pieces[0].right - 1e-6));
    });

    test('skip ink: off for the segment alone, its letters unbroken while the text\'s break', () {
      ({List<Rect> pieces, double split}) gg(bool firstSkips) => laidOut(
        underlined(<StyledTextSegment>[
          StyledTextSegment(
            'gg',
            typography: DesignTypography(underlineDetails: UnderlineDetails(skipInk: firstSkips)),
          ),
          const StyledTextSegment('gg', typography: DesignTypography(fontSize: 100)),
        ]),
      );
      final ({List<Rect> pieces, double split}) mixed = gg(false);
      final ({List<Rect> pieces, double split}) both = gg(true);
      List<Rect> before(({List<Rect> pieces, double split}) l) =>
          l.pieces.where((Rect r) => r.left < l.split - 1e-6).toList();
      List<Rect> after(({List<Rect> pieces, double split}) l) =>
          l.pieces.where((Rect r) => r.left >= l.split - 1e-6).toList();
      expect(before(mixed), hasLength(1), reason: 'not broken where the g\'s cross it');
      expect(before(both).length, greaterThan(1));
      expect(after(mixed).length, greaterThan(1), reason: 'the text\'s skip ink');
      expect(after(mixed), after(both));
    });

    test('an underline and the segment\'s own one inherit what neither sets', () {
      final List<Rect> plain = laidOut(
        underlined(const <StyledTextSegment>[
          StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
          StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        ], const UnderlineDetails(thickness: .pixels(5), skipInk: false)),
      ).pieces;
      final List<Rect> colored = laidOut(
        underlined(const <StyledTextSegment>[
          StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
          StyledTextSegment(
            'xx',
            typography: DesignTypography(underlineDetails: UnderlineDetails(color: .solid(HexColor(0xFF0000)))),
          ),
        ], const UnderlineDetails(thickness: .pixels(5), skipInk: false)),
      ).pieces;
      expect(colored, plain, reason: 'a color of its own leaves the line where it is');
    });

    Future<(Size, Uint8List)> capture(WidgetTester tester, DesignText text) async {
      final Pixels pixels = await captureWidget(tester, text, alignment: Alignment.center);
      return (tester.getSize(find.byKey(captureKey)), pixels.rgba);
    }

    List<int> pixel(Uint8List rgba, Size size, Offset at) {
      final int i = (at.dy.floor() * size.width.round() + at.dx.floor()) * 4;
      return rgba.sublist(i, i + 4);
    }

    testWidgets('color: the segment\'s underline in its own color, the rest in the fill', (WidgetTester tester) async {
      final DesignText text = underlined(const <StyledTextSegment>[
        StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        StyledTextSegment(
          'xx',
          typography: DesignTypography(underlineDetails: UnderlineDetails(color: .solid(HexColor(0xFF0000)))),
        ),
      ], const UnderlineDetails(thickness: .pixels(8), skipInk: false));
      final List<Rect> pieces = laidOut(text).pieces;
      final (Size size, Uint8List rgba) = await capture(tester, text);
      expect(pixel(rgba, size, pieces[0].center), <int>[0, 0, 0, 255]);
      expect(pixel(rgba, size, pieces[1].center), <int>[255, 0, 0, 255]);
    });

    testWidgets('color: an underline of the text\'s own color, a segment back to Auto in the fill', (
      WidgetTester tester,
    ) async {
      final DesignText text = underlined(const <StyledTextSegment>[
        StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        StyledTextSegment(
          'xx',
          typography: DesignTypography(underlineDetails: UnderlineDetails(color: UnderlineColor.auto)),
        ),
      ], const UnderlineDetails(thickness: .pixels(8), skipInk: false, color: .solid(HexColor(0x0000FF))));
      final List<Rect> pieces = laidOut(text).pieces;
      final (Size size, Uint8List rgba) = await capture(tester, text);
      expect(pixel(rgba, size, pieces[0].center), <int>[0, 0, 255, 255]);
      expect(pixel(rgba, size, pieces[1].center), <int>[0, 0, 0, 255]);
    });

    testWidgets('color: a segment struck through draws its line in the fill, under a text\'s underline color', (
      WidgetTester tester,
    ) async {
      final DesignText text = underlined(const <StyledTextSegment>[
        StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        StyledTextSegment('xx', typography: DesignTypography(decoration: .strikethrough)),
      ], const UnderlineDetails(thickness: .pixels(8), skipInk: false, color: .solid(HexColor(0x0000FF))));
      final List<Rect> pieces = laidOut(text).pieces;
      final (Size size, Uint8List rgba) = await capture(tester, text);
      expect(pixel(rgba, size, pieces[0].center), <int>[0, 0, 255, 255]);
      expect(pixel(rgba, size, pieces[1].center), <int>[0, 0, 0, 255]);
    });

    testWidgets('color, with a fill of the segment\'s own: its underline still in its color', (
      WidgetTester tester,
    ) async {
      final DesignText text = underlined(const <StyledTextSegment>[
        StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        StyledTextSegment(
          'xx',
          typography: DesignTypography(underlineDetails: UnderlineDetails(color: .solid(HexColor(0xFF0000)))),
          fill: <Fill>[.solid(HexColor(0x00FF00))],
        ),
      ], const UnderlineDetails(thickness: .pixels(8), skipInk: false));
      final List<Rect> pieces = laidOut(text).pieces;
      final (Size size, Uint8List rgba) = await capture(tester, text);
      expect(pixel(rgba, size, pieces[0].center), <int>[0, 0, 0, 255]);
      expect(pixel(rgba, size, pieces[1].center), <int>[255, 0, 0, 255]);
    });

    testWidgets('style: the segment\'s dots along its own part, the text\'s band along the rest', (
      WidgetTester tester,
    ) async {
      final DesignText text = underlined(const <StyledTextSegment>[
        StyledTextSegment('xx', typography: DesignTypography(fontSize: 100)),
        StyledTextSegment(
          'xx',
          typography: DesignTypography(underlineDetails: UnderlineDetails(style: .dotted)),
        ),
      ], const UnderlineDetails(thickness: .pixels(8), skipInk: false));
      final List<Rect> pieces = laidOut(text).pieces;
      final (Size size, Uint8List rgba) = await capture(tester, text);
      int gaps(Rect piece) => <int>[
        for (double x = piece.left + 2; x < piece.right - 2; x += 1)
          if (pixel(rgba, size, Offset(x, piece.center.dy))[3] == 0) 1,
      ].length;
      expect(gaps(pieces[0]), 0, reason: 'a band');
      expect(gaps(pieces[1]), greaterThan(10), reason: 'dots two thicknesses apart');
    });
  });

  test('an underline with its own color is painted apart, over the letters\' fill', () {
    final List<TextParts> drawn = <TextParts>[];
    final TextPaintPlan plan = TextPaintPlan(
      box: const Size(100, 40),
      at: Offset.zero,
      ink: const Rect.fromLTWH(0, 0, 100, 40),
      fill: const <Fill>[Fill.solid(HexColor(0x000000))],
      stroke: null,
      effects: const <TextEffect>[],
      decorationColors: const <HexColor>[HexColor(0xE63333)],
    );
    final PictureRecorder recorder = PictureRecorder();
    plan.paint(Canvas(recorder), _Parts(drawn), Offset.zero);
    recorder.endRecording().dispose();
    expect(drawn, <TextParts>[.letters, .decoration]);
  });
}

/// Notes which parts are drawn.
final class _Parts implements TextGlyphs {
  _Parts(this.drawn);

  @override
  Rect boundsOf({Stroke? stroke, TextParts parts = .all}) => Rect.zero;

  final List<TextParts> drawn;

  @override
  bool get hasIntrinsicColors => false;

  @override
  TextGlyphs get outlineGlyphs => this;

  @override
  TextGlyphs? get imageGlyphs => null;

  @override
  void draw(Canvas canvas, TextGlyphDraw drawing) => drawn.add(drawing.parts);
}
