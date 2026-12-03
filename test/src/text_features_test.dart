import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints, Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// OpenType features turned on and off by `TypeDetails`.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  T laidOutText<T>(DesignText text, T Function(RenderDesignText render, Size box) use) {
    final RenderDesignText render = text.toRenderObject();
    try {
      return use(render, (render..layout(const BoxConstraints(), parentUsesSize: true)).size);
    } finally {
      render.dispose();
    }
  }

  T laidOut<T>(String text, Map<OpenTypeFeature, bool> features, T Function(RenderDesignText render, Size box) use) =>
      laidOutText(
        DesignText(
          text,
          typography: DesignTypography(
            fontName: roboto,
            fontSize: 40,
            details: TypeDetails.fromOpenTypeFeatures(features),
          ),
        ),
        use,
      );

  List<int> glyphs(String text, [Map<OpenTypeFeature, bool> features = const <OpenTypeFeature, bool>{}]) => laidOut(
    text,
    features,
    (RenderDesignText render, Size box) => <int>[for (final DrawnTextGlyph g in render.drawn.glyphsIn(box)) g.glyph],
  );

  double width(String text, [Map<OpenTypeFeature, bool> features = const <OpenTypeFeature, bool>{}]) =>
      laidOut(text, features, (RenderDesignText render, Size box) => box.width);

  List<int> glyphsOf(DesignText text) => laidOutText(
    text,
    (RenderDesignText render, Size box) => <int>[for (final DrawnTextGlyph g in render.drawn.glyphsIn(box)) g.glyph],
  );

  test('a feature turned on draws the glyphs it chooses, where the engine places them with it', () {
    expect(glyphs('Fig 1', <OpenTypeFeature, bool>{.ss01: true}), isNot(glyphs('Fig 1')), reason: 'a stylistic set');
  });

  test('a number style draws the font\'s old-style or proportional figures', () {
    DesignText numbers(String text, NumberStyle style) => DesignText(
      text,
      typography: DesignTypography(
        fontName: roboto,
        fontSize: 40,
        details: TypeDetails(numberStyle: style),
      ),
    );
    expect(glyphsOf(numbers('1234', .proportionalOldstyle)), isNot(glyphs('1234')), reason: 'old-style figures');
    expect(
      laidOutText(numbers('1111', .proportionalLining), (RenderDesignText render, Size box) => box.width),
      lessThan(width('1111')),
      reason: 'proportional ones narrower',
    );
    expect(glyphsOf(numbers('1234', .fontDefault)), glyphs('1234'));
  });

  test('small caps draw the font\'s small capitals, of the capitals too when forced, the text as typed', () {
    List<int> cased(TextCase textCase) => glyphsOf(
      DesignText(
        'Fig',
        typography: DesignTypography(fontName: roboto, fontSize: 40, letterCase: textCase),
      ),
    );
    final LoadedFont font = DesignFonts.of(roboto)!;
    List<int> shaped(TextCase textCase) => <int>[
      for (final ShapedGlyph g in font.shaper!.shape(
        'Fig',
        features: const TypeDetails().featureTags(letterCase: textCase),
      ))
        g.glyph,
    ];
    expect(cased(.smallCaps), shaped(.smallCaps));
    expect(cased(.smallCaps).first, glyphs('Fig').first, reason: 'a capital stays');
    expect(cased(.smallCaps)[1], isNot(glyphs('Fig')[1]));
    expect(cased(.forcedSmallCaps), shaped(.forcedSmallCaps));
    expect(cased(.forcedSmallCaps).first, isNot(cased(.smallCaps).first), reason: 'the F small too');
    expect(TextCase.smallCaps.apply('Fig'), 'Fig');
  });

  test('variations of a font without axes change nothing', () {
    expect(DesignFonts.of(roboto)!.varied(const VariableFontAxes(weight: 700)), same(DesignFonts.of(roboto)));
    List<int> varied(VariableFontAxes at) => laidOutText(
      DesignText(
        'Fig',
        typography: DesignTypography(fontName: roboto, fontSize: 40, variableFontAxes: at),
      ),
      (RenderDesignText render, Size box) => <int>[for (final DrawnTextGlyph g in render.drawn.glyphsIn(box)) g.glyph],
    );
    expect(varied(const VariableFontAxes(weight: 700)), varied(VariableFontAxes.none));
  });

  test('a default feature turned off is left out: ligatures, and kerning by the engine', () {
    expect(glyphs('fi'), hasLength(1), reason: 'Roboto joins f and i by default');
    expect(glyphs('fi', <OpenTypeFeature, bool>{.liga: false}), hasLength(2));
    expect(width('AVAV', <OpenTypeFeature, bool>{.kern: false}), greaterThan(width('AVAV')));
  });

  test('turning ligatures off preserves the spacing between f and i', () {
    double separation(LetterSpacing spacing) => laidOutText(
      DesignText(
        'fi',
        typography: DesignTypography(
          fontName: roboto,
          fontSize: 40,
          letterSpacing: spacing,
          details: const TypeDetails(ligatures: false),
        ),
      ),
      (RenderDesignText render, Size box) {
        final glyphs = render.drawn.glyphsIn(box);
        expect(glyphs, hasLength(2));
        return glyphs.last.at.dx - glyphs.first.at.dx;
      },
    );
    expect(separation(const .pixels(20)), closeTo(separation(.none) + 20, 0.01));
  });

  test('a feature the font lacks changes nothing', () {
    expect(glyphs('Fig 1', <OpenTypeFeature, bool>{.ss20: true}), glyphs('Fig 1'));
    expect(width('Fig 1', <OpenTypeFeature, bool>{.ss20: true}), width('Fig 1'));
  });

  test('a superscript the font has no form of for every letter is drawn smaller and raised, its line kept', () {
    const String text = 'x2 H2O';
    final RenderDesignText plain = const DesignText(
      text,
      typography: DesignTypography(fontName: roboto, fontSize: 40),
    ).toRenderObject();
    final RenderDesignText raised = const DesignText(
      text,
      typography: DesignTypography(
        fontName: roboto,
        fontSize: 40,
        details: TypeDetails(position: .superscript),
      ),
    ).toRenderObject();
    final RenderDesignText lowered = const DesignText(
      text,
      typography: DesignTypography(
        fontName: roboto,
        fontSize: 40,
        details: TypeDetails(position: .subscript),
      ),
    ).toRenderObject();
    try {
      final Size box = (plain..layout(const BoxConstraints(), parentUsesSize: true)).size;
      expect((raised..layout(const BoxConstraints(), parentUsesSize: true)).size.height, box.height);
      lowered.layout(const BoxConstraints(), parentUsesSize: true);
      expect(raised.drawn.letterStyleAt().fontSize, 24, reason: '0.6 of the size');
      expect(raised.drawn.linesIn(box).single.baseline, plain.drawn.linesIn(box).single.baseline);
      final double baseline = plain.drawn.glyphsIn(box).first.at.dy;
      expect(raised.drawn.glyphsIn(box).first.at.dy, moreOrLessEquals(baseline - 0.333 * 40, epsilon: 1));
      expect(lowered.drawn.glyphsIn(box).first.at.dy, moreOrLessEquals(baseline + 0.2 * 40, epsilon: 1));
    } finally {
      plain.dispose();
      raised.dispose();
      lowered.dispose();
    }
  });
}
