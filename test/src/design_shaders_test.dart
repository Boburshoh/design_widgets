import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/design_shaders.dart'
    show
        blendProgram,
        blurProgram,
        debugForgetDesignShaders,
        glassProgram,
        gradientProgram,
        heightMapGlassProgram,
        imageProgram,
        noiseProgram,
        patternProgram,
        shaderPrograms,
        textureProgram;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

List<ui.FragmentProgram?> _programs() => <ui.FragmentProgram?>[
  blendProgram,
  gradientProgram,
  blurProgram,
  noiseProgram,
  glassProgram,
  heightMapGlassProgram,
  textureProgram,
  imageProgram,
  patternProgram,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(debugForgetDesignShaders);
  tearDown(() {
    shaderPrograms.replaceLoader(ui.FragmentProgram.fromAsset);
    debugForgetDesignShaders();
  });

  test('the programs are null until loaded, and set once they are', () async {
    expect(_programs(), everyElement(isNull));
    await Future.wait(<Future<void>>[DesignShaders.load(), DesignShaders.load()]);
    expect(_programs(), everyElement(isNotNull));
  });

  test('a load that fails is reported once and tried again on the next call', () async {
    final List<FlutterErrorDetails> reported = <FlutterErrorDetails>[];
    final FlutterExceptionHandler? handler = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = handler);
    shaderPrograms.replaceLoader((String asset) async => throw Exception('no $asset'));
    await expectLater(DesignShaders.load(), throwsException);
    expect(reported, hasLength(1));
    expect(reported.single.library, 'design_widgets');
    expect(_programs(), everyElement(isNull));

    shaderPrograms.replaceLoader(ui.FragmentProgram.fromAsset);
    await DesignShaders.load();
    expect(_programs(), everyElement(isNotNull));
    expect(reported, hasLength(1));
  });

  testWidgets('an angular gradient painted before the shaders load loads them and is painted again once they have', (
    WidgetTester tester,
  ) async {
    int read = 0;
    shaderPrograms.replaceLoader((String asset) {
      read++;
      return ui.FragmentProgram.fromAsset(asset);
    });
    const Key boundary = Key('capture');
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Center(
          child: RepaintBoundary(
            key: boundary,
            child: DesignRectangle(
              width: 40,
              height: 40,
              fill: <Fill>[
                .angularGradient(
                  end: GradientHandle(1, 0.5),
                  width: GradientHandle(0.5, 1),
                  stops: <GradientStop>[GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Just past the end handle, where the first stop lies.
    Future<int> red() async => (await capturePixels(tester, find.byKey(boundary))).pixelAt(36, 21)[0];

    expect(read, greaterThan(0), reason: 'the painting started the load');
    expect(await red(), 255, reason: 'its last stop all over, before the shaders are there');
    await tester.runAsync(DesignShaders.load);
    expect(gradientProgram, isNotNull);
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'it asked to be painted again');
    await tester.pump();
    expect(await red(), lessThan(10));
  });
}
