import 'dart:ui' show Path, PathMetric, Rect;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints, TextScaler;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

typedef _Outline = ({Rect bounds, double length});

void main() {
  const FontName flex = FontName('Roboto Flex', 'Regular');
  const FontName roboto = FontName('Roboto', 'Regular');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('RobotoFlex-VF.ttf');
    await addTestFont('Roboto-Regular.ttf');
  });

  _Outline outline(DesignText text, {int at = 0}) {
    final RenderDesignText render = text.toRenderObject();
    try {
      render.layout(const BoxConstraints(), parentUsesSize: true);
      final DrawnText drawn = render.drawn;
      final DrawnTextGlyph glyph = drawn.glyphsIn(render.size).singleWhere((DrawnTextGlyph g) => g.character == at);
      final Path path = drawn.letterStyleAt(at).outlines!.outline(glyph.glyph);
      return (
        bounds: path.getBounds(),
        length: path.computeMetrics().fold(0.0, (double sum, PathMetric contour) => sum + contour.length),
      );
    } finally {
      render.dispose();
    }
  }

  DesignText lettering(
    double size, {
    double? opticalSize,
    double? weight,
    NumberPosition? position,
    FontName font = flex,
    TextScaler? scaler,
  }) => DesignText(
    'R',
    typography: DesignTypography(
      fontName: font,
      fontSize: size,
      variableFontAxes: VariableFontAxes(opticalSize: opticalSize, weight: weight),
      details: position == null ? null : TypeDetails(position: position),
    ),
    textScaler: scaler,
  );

  test('automatic optical size changes the outline in font units with font size', () {
    final _Outline small = outline(lettering(12));
    final _Outline large = outline(lettering(48));
    expect(small, isNot(large));
    expect(small, outline(lettering(12, opticalSize: 12)));
    expect(large, outline(lettering(48, opticalSize: 48)));
  });

  test('an explicit optical size keeps the same outline in font units across sizes', () {
    expect(outline(lettering(12, opticalSize: 24)), outline(lettering(48, opticalSize: 24)));
  });

  test('automatic optical size uses each segment’s own scaled size', () {
    const DesignText text = DesignText.segments(
      <StyledTextSegment>[StyledTextSegment('R'), StyledTextSegment('R', typography: DesignTypography(fontSize: 24))],
      typography: DesignTypography(fontName: flex, fontSize: 12),
      textScaler: TextScaler.linear(2),
    );
    expect(outline(text), outline(lettering(24, opticalSize: 24)));
    expect(outline(text, at: 1), outline(lettering(48, opticalSize: 48)));
    expect(outline(lettering(12, scaler: const TextScaler.linear(2))), outline(text));
  });

  test('automatic optical size stays inside the font’s axis range', () {
    expect(outline(lettering(6)), outline(lettering(6, opticalSize: 8)));
    expect(outline(lettering(200)), outline(lettering(200, opticalSize: 144)));
  });

  test('synthesized superscript and subscript use the size before shrinking', () {
    final _Outline expected = outline(lettering(48, opticalSize: 48, weight: 500));
    expect(outline(lettering(48, position: .superscript)), expected);
    expect(outline(lettering(48, position: .subscript)), expected);
  });

  test('a font without an optical size axis keeps its outline', () {
    expect(outline(lettering(12, font: roboto)), outline(lettering(48, font: roboto)));
    expect(outline(lettering(12, font: roboto)), outline(lettering(12, font: roboto, opticalSize: 48)));
  });
}
