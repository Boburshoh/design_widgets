import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/blur_quality.dart' show blurCut, blurSigma;
import 'package:design_widgets/src/content_effects.dart' show ContentEffects;
import 'package:design_widgets/src/effect_plan.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const double _box = 40;
const double _margin = 8;

/// [widget], a [_box] square, drawn [_margin] in from the corner of a capture drawn with [blurs]: the alpha along
/// its middle row from the left edge up to the box's middle.
Future<List<int>> _row(WidgetTester tester, Widget widget, {BlurQuality? blurs}) async {
  // Drawn at the capture's own pixels, as an export is.
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final Widget placed = Padding(
    padding: const EdgeInsets.all(_margin),
    child: SizedBox.square(dimension: _box, child: widget),
  );
  final Pixels pixels = await captureWidget(
    tester,
    blurs == null ? placed : DesignBlurQuality(blurs: blurs, child: placed),
  );
  final int y = (_margin + _box / 2).toInt();
  return <int>[for (int x = 0; x < _margin + _box / 2; x++) pixels.pixelAt(x, y)[3]];
}

Widget _black(List<ShapeEffect> effects) =>
    DesignRectangle(width: _box, height: _box, fill: const <Fill>[.solid(HexColor(0x000000))], effects: effects);

/// The alpha of the pixels just outside the box's left edge then inside it, from the farthest out.
List<int> _edge(List<int> row, int reach) => row.sublist(_margin.toInt() - reach, _margin.toInt() + reach);

Matcher _within(List<int> expected, int levels) => predicate<List<int>>(
  (List<int> actual) =>
      actual.length == expected.length &&
      <int>[for (int i = 0; i < actual.length; i++) (actual[i] - expected[i]).abs()].every((int d) => d <= levels),
  'within $levels of $expected',
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignShaders.load();
  });

  group('an export blurs by a Gaussian cut just past the blur', () {
    test('a Gaussian of blur / 2.19 cut past 0.95 × blur, a blur of 1 a little wider', () {
      expect(blurSigma(21.9), closeTo(10, 1e-9));
      expect(blurCut(20), closeTo(19, 1e-9));
      expect(blurSigma(1), 0.61);
    });

    testWidgets('a black box\'s edge, from outside in, at a blur of 1, 2 and 3', (WidgetTester tester) async {
      Future<List<int>> edge(double blur, int reach) async =>
          _edge(await _row(tester, _black(<ShapeEffect>[.layerBlur(.uniform(blur))]), blurs: .export), reach);
      expect(await edge(1, 1), _within(<int>[42, 212], 2));
      // A blur of 2 is a shade narrower than expected, its sigma left at blur / 2.19.
      expect(await edge(2, 2), _within(<int>[10, 74, 181, 245], 3));
      expect(await edge(3, 3), _within(<int>[5, 34, 90, 165, 222, 251], 2));
    });

    testWidgets('a drop shadow\'s edge is the layer blur\'s outside the box', (WidgetTester tester) async {
      for (final double blur in <double>[2, 6]) {
        final List<int> blurred = await _row(tester, _black(<ShapeEffect>[.layerBlur(.uniform(blur))]), blurs: .export);
        final List<int> shadowed = await _row(
          tester,
          _black(<ShapeEffect>[.dropShadow(y: 0, blur: blur, color: const HexColor(0x000000))]),
          blurs: .export,
        );
        final int outside = _margin.toInt();
        expect(shadowed.sublist(0, outside), _within(blurred.sublist(0, outside), 1), reason: 'blur $blur');
      }
    });

    testWidgets('a frame\'s blur of its content blurs as a shape\'s does', (WidgetTester tester) async {
      final List<int> shape = await _row(tester, _black(const <ShapeEffect>[.layerBlur(.uniform(3))]), blurs: .export);
      final List<int> content = await _row(
        tester,
        ContentEffects(
          effects: EffectPlan(const <Effect>[LayerBlur(.uniform(3))], layer: .group),
          child: _black(const <ShapeEffect>[]),
        ),
        blurs: .export,
      );
      expect(content, _within(shape, 1));
    });

    testWidgets('the screen keeps the canvas\'s own blur, unless told to draw as an export', (
      WidgetTester tester,
    ) async {
      final Widget box = _black(const <ShapeEffect>[.layerBlur(.uniform(3))]);
      final List<int> unset = await _row(tester, box);
      expect(await _row(tester, box, blurs: .screen), unset);
      expect(_edge(unset, 3), isNot(_within(<int>[5, 34, 90, 165, 222, 251], 2)));
    });
  });
}
