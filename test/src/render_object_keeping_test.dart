import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show RenderDesignFrame, RenderDesignRectangle, RenderDesignText;
import 'package:design_widgets/src/content_effects.dart' show RenderContentEffects;
import 'package:design_widgets/src/effect_plan.dart' show effectReports;
import 'package:design_widgets/src/frame_backdrop.dart' show RenderFrameBackdrop;
import 'package:design_widgets/src/layer_composite.dart' show RenderLayerComposite;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

Widget _host(Widget child) => Directionality(
  textDirection: .ltr,
  child: Align(alignment: .topLeft, child: child),
);

/// The outermost render object of type [T] in the tree.
T _only<T extends RenderObject>(WidgetTester tester) => tester.allRenderObjects.whereType<T>().first;

/// The names of the properties [object] lists for the inspector.
Set<String?> _propertiesOf(RenderObject object) => <String?>{
  for (final DiagnosticsNode property in object.toDiagnosticsNode().getProperties()) property.name,
};

/// A frame's render object given an auto layout and a grid at once, which the widgets never give it.
final class _TwoLayouts extends LeafRenderObjectWidget {
  const _TwoLayouts();

  @override
  RenderDesignFrame createRenderObject(BuildContext context) => RenderDesignFrame(
    designWidth: 40,
    designHeight: 30,
    autoLayout: const AutoLayout(direction: .horizontal),
    gridLayout: const GridLayout(),
    clipContent: true,
    cornerRadius: .zero,
    cornerSmoothing: 0,
  );
}

void main() {
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
  });

  testWidgets('a frame and the layers it is drawn in list their properties', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        const DesignFrame(
          width: 60,
          height: 40,
          appearance: ShapeAppearance(opacity: 50, cornerRadius: .all(6)),
          effects: <ShapeEffect>[.dropShadow(y: 2), .backgroundBlur(UniformBlur(4))],
        ),
      ),
    );

    expect(
      _propertiesOf(_only<RenderDesignFrame>(tester)),
      containsAll(<String>[
        'designWidth',
        'designHeight',
        'autoLayout',
        'gridLayout',
        'strokeInside',
        'clipContent',
        'cornerRadius',
        'cornerSmoothing',
        'scalesLayers',
      ]),
    );
    expect(_propertiesOf(_only<RenderLayerComposite>(tester)), containsAll(<String>['opacity', 'blendMode']));
    expect(
      _propertiesOf(_only<RenderContentEffects>(tester)),
      containsAll(<String>['effects', 'castsShadows', 'knockOut', 'blurDrawing']),
    );
    final RenderFrameBackdrop backdrop = _only<RenderFrameBackdrop>(tester);
    expect(
      _propertiesOf(backdrop),
      containsAll(<String>['blur', 'glass', 'cornerRadius', 'cornerSmoothing', 'filled', 'blurDrawing']),
    );
    expect(backdrop.blur, const BackgroundBlur(UniformBlur(4)));
    expect(backdrop.glass, isNull);
    expect(backdrop.corners, (radius: const CornerRadius.all(6), smoothing: 0));
    expect(backdrop.filled, isFalse);
    expect(backdrop.blurDrawing, BlurQuality.screen);
  });

  testWidgets('a hot reload makes a shape its geometry and a text its typeset again', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: .min,
          children: <Widget>[
            DesignRectangle(width: 40, height: 20, fill: <Fill>[.solid(HexColor(0x2050C0))]),
            DesignText(
              'Hamburg',
              typography: DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 14),
              fill: <Fill>[.solid(HexColor(0x000000))],
            ),
          ],
        ),
      ),
    );
    final int geometries = debugRenderWorkCounts.shapeGeometries;
    final int typesets = debugRenderWorkCounts.textTypesets;

    // Marked for paint and layout alone, each keeps what it made.
    _only<RenderDesignRectangle>(tester).markNeedsPaint();
    _only<RenderDesignText>(tester).markNeedsLayout();
    await tester.pump();
    expect(debugRenderWorkCounts.shapeGeometries, geometries);
    expect(debugRenderWorkCounts.textTypesets, typesets);

    _only<RenderDesignRectangle>(tester).reassemble();
    _only<RenderDesignText>(tester).reassemble();
    await tester.pump();
    expect(debugRenderWorkCounts.shapeGeometries, geometries + 1);
    expect(debugRenderWorkCounts.textTypesets, typesets + 1);
  });

  testWidgets('a frame given an auto layout and a grid stops at layout in a debug build', (tester) async {
    // The frame that stopped has no size, so what follows its layout fails too: the first failure is its own.
    final List<Object> failures = <Object>[];
    final FlutterExceptionHandler? report = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) => failures.add(details.exception);
    await tester.pumpWidget(_host(const _TwoLayouts()));
    FlutterError.onError = report;
    await tester.pumpWidget(const SizedBox.shrink());

    expect(
      failures.first,
      isA<AssertionError>().having((AssertionError e) => e.message, 'message', contains('not both')),
    );
  });

  test('a misuse is reported once', () {
    final DebugPrintCallback original = debugPrint;
    final List<String?> printed = <String?>[];
    debugPrint = (String? message, {int? wrapWidth}) => printed.add(message);
    addTearDown(() {
      debugPrint = original;
      effectReports.forget();
    });
    effectReports.forget();

    effectReports
      ..reportOnce('a frame has two layouts')
      ..reportOnce('a frame has two layouts');
    expect(printed, <String>['a frame has two layouts']);
  });
}
