import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [widget] captured with a margin of 20 around it: its pixels' RGBA, and the capture's width.
Future<(Uint8List, int)> _capture(WidgetTester tester, Widget widget) async {
  const Key boundary = Key('capture');
  await tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: Center(
        child: RepaintBoundary(
          key: boundary,
          child: Padding(padding: const .all(20), child: widget),
        ),
      ),
    ),
  );
  final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  late Uint8List rgba;
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage();
    rgba = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
  });
  return (rgba, render.size.width.toInt());
}

int _alpha(Uint8List rgba, int width, int x, int y) => rgba[(y * width + x) * 4 + 3];

Widget _box(double width, double height, List<ShapeEffect> effects) => DesignRectangle(
  layout: ShapeLayout(width: width, height: height),
  fill: const <Fill>[.solid(HexColor(0x000000))],
  effects: effects,
);

void main() {
  group('LayerBlur', () {
    test('uniform and progressive blurs are alike by their values, and both shape and text effects', () {
      const ShapeEffect uniform = .layerBlur(blur: 4);
      const TextEffect textUniform = .layerBlur(blur: 4);
      expect(uniform, textUniform);
      expect(uniform, isNot(const UniformBlur(blur: 5)));
      const ShapeEffect progressive = .progressiveBlur(endBlur: 4);
      expect(
        progressive,
        const ProgressiveBlur(start: GradientHandle(0.5, 0), end: GradientHandle(0.5, 1), startBlur: 0, endBlur: 4),
      );
      expect(progressive, isNot(const ProgressiveBlur(start: GradientHandle(0, 0.5), endBlur: 4)));
      expect(const ProgressiveBlur(startBlur: 12, endBlur: 3).maxBlur, 12);
    });

    test('a blur reaches past the layer beyond its shadows', () {
      const DropShadow shadow = DropShadow(position: Position(y: 4), blur: 4, color: HexColor(0x000000));
      expect(effectsReach(const <ShapeEffect>[shadow]), effectReach(shadow));
      expect(
        effectsReach(const <ShapeEffect>[shadow, UniformBlur(blur: 8)]),
        effectReach(shadow) + effectReach(const UniformBlur(blur: 8)),
      );
    });

    testWidgets('a uniform blur softens every edge alike, as a shadow\'s blur does', (tester) async {
      final (Uint8List sharp, int width) = await _capture(tester, _box(40, 40, const <ShapeEffect>[]));
      expect((_alpha(sharp, width, 19, 40), _alpha(sharp, width, 20, 40)), (0, 255));

      final (Uint8List blurred, _) = await _capture(tester, _box(40, 40, const <ShapeEffect>[.layerBlur(blur: 8)]));
      // A sigma of 3.4: half the ink at the edge, next to none 4 sigmas out, all of it 6 sigmas in.
      expect(_alpha(blurred, width, 20, 40), inInclusiveRange(118, 160));
      expect(_alpha(blurred, width, 19, 40), inInclusiveRange(100, 138));
      expect(_alpha(blurred, width, 7, 40), lessThan(4));
      expect(_alpha(blurred, width, 40, 40), 255);
      // The top edge as much as the left one.
      expect(_alpha(blurred, width, 40, 20), _alpha(blurred, width, 20, 40));
    });

    testWidgets('a progressive blur is sharp at its start and blurred at its end', (tester) async {
      final (Uint8List rgba, int width) = await _capture(
        tester,
        _box(40, 80, const <ShapeEffect>[.progressiveBlur(startBlur: 0, endBlur: 12)]),
      );
      // The left edge, at x 20: near the top, crisp; three quarters down, a blur of 9, soft.
      expect(_alpha(rgba, width, 19, 22), lessThan(25));
      expect(_alpha(rgba, width, 20, 22), greaterThan(230));
      expect(_alpha(rgba, width, 19, 80), inInclusiveRange(95, 135));
      expect(_alpha(rgba, width, 20, 80), inInclusiveRange(118, 160));
      // A quarter down, in between.
      final int quarter = _alpha(rgba, width, 19, 40);
      expect(quarter, inExclusiveRange(_alpha(rgba, width, 19, 22), _alpha(rgba, width, 19, 80)));
    });

    testWidgets('a progressive blur follows its handles, and keeps its end blur past them', (tester) async {
      // From the right edge's middle, sharp, to the left edge's, blurred.
      final (Uint8List rgba, int width) = await _capture(
        tester,
        _box(80, 40, const <ShapeEffect>[
          .progressiveBlur(start: GradientHandle(1, 0.5), end: GradientHandle(0, 0.5), endBlur: 12),
        ]),
      );
      // The top edge, at y 20: soft on the left, crisp on the right.
      expect(_alpha(rgba, width, 24, 19), greaterThan(60));
      expect(_alpha(rgba, width, 96, 19), lessThan(25));
      // The left edge lies past the end handle: blurred by the end blur.
      expect(_alpha(rgba, width, 19, 40), inInclusiveRange(90, 150));
    });

    testWidgets('a progressive blur with alike ends is a uniform blur', (tester) async {
      final (Uint8List uniform, _) = await _capture(tester, _box(40, 40, const <ShapeEffect>[.layerBlur(blur: 6)]));
      final (Uint8List progressive, _) = await _capture(
        tester,
        _box(40, 40, const <ShapeEffect>[.progressiveBlur(startBlur: 6, endBlur: 6)]),
      );
      expect(progressive, uniform);
    });

    testWidgets('a blur blurs the drop shadows too', (tester) async {
      const DropShadow shadow = DropShadow(position: Position(y: 10), color: HexColor(0x000000));
      final (Uint8List sharp, int width) = await _capture(tester, _box(40, 40, const <ShapeEffect>[shadow]));
      final (Uint8List blurred, _) = await _capture(
        tester,
        _box(40, 40, const <ShapeEffect>[shadow, .layerBlur(blur: 8)]),
      );
      // The shadow's bottom edge, at y 70.
      expect((_alpha(sharp, width, 40, 69), _alpha(sharp, width, 40, 70)), (255, 0));
      expect(_alpha(blurred, width, 40, 70), inInclusiveRange(100, 138));
    });

    testWidgets('a text blurs its letters', (tester) async {
      DesignFonts.reset();
      await DesignFonts.add(File('test/fonts/Roboto-Bold.ttf').readAsBytesSync());
      Widget text(List<TextEffect> effects) => DesignText(
        'I',
        fontName: const FontName('Roboto', 'Bold'),
        fontSize: 40,
        fill: const <Fill>[.solid(HexColor(0x000000))],
        effects: effects,
      );
      final (Uint8List sharp, _) = await _capture(tester, text(const <TextEffect>[]));
      final (Uint8List blurred, _) = await _capture(tester, text(const <TextEffect>[.layerBlur(blur: 6)]));
      int inked(Uint8List rgba) =>
          <int>[for (int i = 3; i < rgba.length; i += 4) rgba[i]].where((int a) => a > 0).length;
      int darkest(Uint8List rgba) =>
          <int>[for (int i = 3; i < rgba.length; i += 4) rgba[i]].reduce((a, b) => a > b ? a : b);
      expect(inked(blurred), greaterThan(inked(sharp)));
      expect(darkest(sharp), 255);
      expect(darkest(blurred), lessThan(255));
      DesignFonts.reset();
    });
  });
}
