import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show RenderDesignRectangle;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Key _layer = Key('layer');

/// Whether a tap at [position] reaches the layer.
bool _hitsLayer(WidgetTester tester, Offset position) {
  final RenderDesignRectangle layer = tester.renderObject<RenderDesignRectangle>(find.byKey(_layer));
  final HitTestResult result = tester.hitTestOnBinding(position);
  return result.path.any((HitTestEntry entry) => entry.target == layer);
}

Widget _host(Widget frame) => Directionality(
  textDirection: .ltr,
  child: Align(alignment: .topLeft, child: frame),
);

void main() {
  testWidgets('a layer drawn past an unclipped frame takes a tap where it is drawn', (WidgetTester tester) async {
    Widget frame({required bool clipContent}) => _host(
      DesignFrame(
        width: 100,
        height: 60,
        clipContent: clipContent,
        children: const <Widget>[
          FrameChild(
            x: 80,
            y: 10,
            child: DesignRectangle(key: _layer, width: 60, height: 20, fill: <Fill>[.solid(HexColor(0x2050C0))]),
          ),
        ],
      ),
    );

    await tester.pumpWidget(frame(clipContent: false));
    expect(_hitsLayer(tester, const Offset(90, 20)), isTrue);
    expect(_hitsLayer(tester, const Offset(120, 20)), isTrue);
    expect(_hitsLayer(tester, const Offset(150, 20)), isFalse);

    await tester.pumpWidget(frame(clipContent: true));
    expect(_hitsLayer(tester, const Offset(90, 20)), isTrue);
    expect(_hitsLayer(tester, const Offset(120, 20)), isFalse);
  });

  testWidgets('a tap in a corner the clipping rounds off misses the layer', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        const DesignFrame(
          width: 100,
          height: 100,
          appearance: ShapeAppearance(cornerRadius: .all(40)),
          children: <Widget>[
            FrameChild(
              child: DesignRectangle(key: _layer, width: 100, height: 100, fill: <Fill>[.solid(HexColor(0x2050C0))]),
            ),
          ],
        ),
      ),
    );
    expect(_hitsLayer(tester, const Offset(50, 50)), isTrue);
    expect(_hitsLayer(tester, const Offset(3, 3)), isFalse);
    expect(_hitsLayer(tester, const Offset(97, 97)), isFalse);
  });
}
