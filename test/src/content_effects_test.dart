import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/content_effects.dart' show ContentEffects;
import 'package:design_widgets/src/effect_plan.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const Widget _square = DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(HexColor(0xFFFFFF))]);

void main() {
  Future<List<int> Function(int, int)> capture(WidgetTester tester, Widget widget) async =>
      (await captureWidget(tester, widget, alignment: Alignment.center, premultiplied: true)).pixelAt;

  // Two squares, 0–20 and 30–50, apart in a 60×20 box.
  const Widget squares = SizedBox(
    width: 60,
    height: 20,
    child: Stack(
      textDirection: .ltr,
      children: <Widget>[
        Positioned(left: 0, child: _square),
        Positioned(left: 30, child: _square),
      ],
    ),
  );

  testWidgets('a drop shadow falls from every layer of the content, behind them', (tester) async {
    final List<int> Function(int, int) at = await capture(
      tester,
      Padding(
        padding: const EdgeInsets.all(10),
        child: ContentEffects(
          effects: EffectPlan(const <Effect>[
            TextDropShadow(x: 5, y: 0, blur: 0, color: HexColor(0x0000FF)),
          ], layer: .group),
          child: squares,
        ),
      ),
    );
    // Content at 10–30 and 40–60 across; the shadow shows at 30–35 and 60–65.
    expect(at(20, 20), <int>[255, 255, 255, 255]);
    expect(at(32, 20), <int>[0, 0, 255, 255]);
    expect(at(62, 20), <int>[0, 0, 255, 255]);
    expect(at(37, 20)[3], 0);
  });

  testWidgets('an inner shadow falls inside the content only', (tester) async {
    final List<int> Function(int, int) at = await capture(
      tester,
      Padding(
        padding: const EdgeInsets.all(10),
        child: ContentEffects(
          effects: EffectPlan(const <Effect>[
            TextInnerShadow(x: 5, y: 0, blur: 0, color: HexColor(0x0000FF)),
          ], layer: .group),
          child: squares,
        ),
      ),
    );
    expect(at(12, 20), <int>[0, 0, 255, 255]);
    expect(at(25, 20), <int>[255, 255, 255, 255]);
    expect(at(42, 20), <int>[0, 0, 255, 255]);
    expect(at(35, 20)[3], 0);
  });

  testWidgets('a layer blur blurs the content and its shadows as one', (tester) async {
    final List<int> Function(int, int) at = await capture(
      tester,
      Padding(
        padding: const EdgeInsets.all(20),
        child: ContentEffects(
          effects: EffectPlan(const <Effect>[
            TextDropShadow(y: 10, blur: 0, color: HexColor(0x0000FF)),
            LayerBlur(.uniform(4)),
          ], layer: .group),
          child: squares,
        ),
      ),
    );
    // The first square's left edge, at x 20, and its shadow's bottom edge, at y 50: each about half covered.
    expect(at(20, 30)[3], inInclusiveRange(110, 170));
    expect(at(30, 50)[3], inInclusiveRange(90, 150));
    // Its middle, well inside, stays white.
    expect(at(30, 30), <int>[255, 255, 255, 255]);
  });
}
