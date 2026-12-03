import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const Key _capture = Key('capture');
const Size _sceneSize = Size(96, 80);
const double _width = 60, _height = 52;
const Widget _red = ColoredBox(color: Color(0xFFC04020), child: SizedBox(width: 28, height: 24));
const Widget _green = ColoredBox(color: Color(0xFF20C040), child: SizedBox(width: 28, height: 24));
const _Treatment _multiply = _Treatment('multiply', mode: .multiply);
const _Treatment _dropShadow = _Treatment(
  'drop shadow',
  effects: <ShapeEffect>[DropShadow(x: 28, y: 11, blur: 4, color: HexColor(0x203040))],
);

void _setTestView(WidgetTester tester) {
  addTearDown(tester.view.reset);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _sceneSize;
}

Widget _scene(Widget child, {bool backdrop = false}) => Directionality(
  textDirection: .ltr,
  child: RepaintBoundary(
    key: _capture,
    child: SizedBox.fromSize(
      size: _sceneSize,
      child: Stack(
        children: <Widget>[
          if (backdrop) const Positioned.fill(child: ColoredBox(color: Color(0xFF4080C0))),
          Positioned(left: 16, top: 12, child: child),
        ],
      ),
    ),
  ),
);

Future<Uint8List> _pixels(WidgetTester tester) async => (await capturePixels(tester, find.byKey(_capture))).rgba;

void _expectSamePixels(Uint8List actual, Uint8List expected) {
  expect(actual.length, expected.length);
  const List<String> channels = <String>['red', 'green', 'blue', 'alpha'];
  for (int i = 0; i < actual.length; i++) {
    if (actual[i] == expected[i]) continue;
    final int pixel = i ~/ 4;
    final int width = _sceneSize.width.toInt();
    expect(actual[i], expected[i], reason: '${channels[i % 4]} at (${pixel % width}, ${pixel ~/ width})');
  }
}

final class _Treatment {
  const _Treatment(this.name, {this.opacity = 100, this.mode = .passThrough, this.effects = const <ShapeEffect>[]});

  final String name;
  final double opacity;
  final LayerBlendMode mode;
  final List<ShapeEffect> effects;

  Widget around(Widget child, {required bool group}) {
    final List<Widget> children = <Widget>[FrameChild(x: 12, y: 10, child: child)];
    return group
        ? DesignGroup(
            width: _width,
            height: _height,
            appearance: GroupAppearance(opacity: opacity, blendMode: mode),
            effects: effects,
            children: children,
          )
        : DesignFrame(
            width: _width,
            height: _height,
            appearance: ShapeAppearance(opacity: opacity, blendMode: mode),
            effects: effects,
            children: children,
          );
  }
}

final class _CountPaint extends CustomPainter {
  _CountPaint(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFC04020));
  }

  @override
  bool shouldRepaint(covariant _CountPaint oldDelegate) => false;
}

void main() {
  setUpAll(DesignShaders.load);

  const List<_Treatment> treatments = <_Treatment>[
    _Treatment('opacity', opacity: 50),
    _multiply,
    _dropShadow,
    _Treatment('inner shadow', effects: <ShapeEffect>[InnerShadow(x: 3, y: 2, blur: 4, color: HexColor(0x203040))]),
    _Treatment('layer blur', effects: <ShapeEffect>[LayerBlur(.uniform(5))]),
    _Treatment(
      'progressive layer blur',
      effects: <ShapeEffect>[LayerBlur(ProgressiveBlur(startHandle: GradientHandle(0, 0.5), end: 5))],
    ),
    _Treatment('texture', effects: <ShapeEffect>[DesignTexture(clipToShape: true)]),
  ];
  final Map<String, Widget> compositing = <String, Widget>{
    'RepaintBoundary': const RepaintBoundary(child: _red),
    'FadeTransition': const FadeTransition(opacity: AlwaysStoppedAnimation<double>(1), child: _red),
    'ListView': SizedBox(
      width: 28,
      height: 24,
      child: ListView(padding: EdgeInsets.zero, primary: false, children: const <Widget>[_red]),
    ),
  };

  for (final bool group in <bool>[false, true]) {
    for (final _Treatment treatment in treatments) {
      for (final MapEntry<String, Widget> entry in compositing.entries) {
        testWidgets('${group ? 'group' : 'frame'} ${treatment.name} with ${entry.key}', (WidgetTester tester) async {
          _setTestView(tester);
          final bool backdrop = treatment.mode != .passThrough;
          await tester.pumpWidget(_scene(treatment.around(_red, group: group), backdrop: backdrop));
          final Uint8List expected = await _pixels(tester);
          await tester.pumpWidget(_scene(treatment.around(entry.value, group: group), backdrop: backdrop));
          expect(tester.takeException(), isNull);
          _expectSamePixels(await _pixels(tester), expected);
        });
      }
    }
  }

  testWidgets('a compositing frame clips as its corners go from square to round and back', (WidgetTester tester) async {
    _setTestView(tester);
    const int cornerAlpha = ((12 * 96) + 16) * 4 + 3;
    const int insideAlpha = ((28 * 96) + 32) * 4 + 3;
    for (final double radius in <double>[0, 12, 0]) {
      await tester.pumpWidget(
        _scene(
          DesignFrame(
            width: _width,
            height: _height,
            appearance: ShapeAppearance(cornerRadius: CornerRadius.all(radius)),
            children: const <Widget>[FrameChild(child: RepaintBoundary(child: _red))],
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'corner radius $radius');
      final Uint8List pixels = await _pixels(tester);
      expect(pixels[cornerAlpha], radius == 0 ? 255 : 0, reason: 'corner radius $radius');
      expect(pixels[insideAlpha], 255, reason: 'corner radius $radius');
    }
  });

  testWidgets('a frame changing only its opacity reuses the child painting', (WidgetTester tester) async {
    _setTestView(tester);
    int paints = 0;
    final Widget child = SizedBox(width: 28, height: 24, child: CustomPaint(painter: _CountPaint(() => paints++)));
    const int alpha = ((25 * 96) + 35) * 4 + 3;
    await tester.pumpWidget(_scene(const _Treatment('opacity', opacity: 50).around(child, group: false)));
    final int initialPaints = paints;
    final int initialAlpha = (await _pixels(tester))[alpha];
    await tester.pumpWidget(_scene(const _Treatment('opacity', opacity: 80).around(child, group: false)));
    final int updatedAlpha = (await _pixels(tester))[alpha];
    expect(paints, initialPaints);
    expect(initialAlpha, closeTo(128, 1));
    expect(updatedAlpha, closeTo(204, 1));
  });

  for (final (String name, _Treatment treatment, bool group) in <(String, _Treatment, bool)>[
    ('group drop shadow', _dropShadow, true),
    ('frame multiply', _multiply, false),
  ]) {
    Widget scene(Widget child) => _scene(treatment.around(child, group: group), backdrop: !group);

    testWidgets('a scrolled ListView under $name matches a fresh build', (WidgetTester tester) async {
      _setTestView(tester);
      final ScrollController scroll = ScrollController();
      final ScrollController fresh = ScrollController(initialScrollOffset: 24);
      addTearDown(scroll.dispose);
      addTearDown(fresh.dispose);
      Widget scrolling(ScrollController controller) => SizedBox(
        width: 28,
        height: 24,
        child: ListView(
          controller: controller,
          padding: EdgeInsets.zero,
          primary: false,
          children: const <Widget>[_red, _green],
        ),
      );

      await tester.pumpWidget(scene(scrolling(scroll)));
      final Uint8List before = await _pixels(tester);
      scroll.jumpTo(24);
      await tester.pump();
      final Uint8List after = await _pixels(tester);
      expect(listEquals(after, before), isFalse, reason: 'scrolling brings the green item into view');
      await tester.pumpWidget(scene(KeyedSubtree(key: UniqueKey(), child: scrolling(fresh))));
      _expectSamePixels(after, await _pixels(tester));
      await tester.pumpWidget(scene(_green));
      _expectSamePixels(after, await _pixels(tester));
    });

    testWidgets('a ticking FadeTransition under $name matches a fresh build', (WidgetTester tester) async {
      _setTestView(tester);
      final AnimationController opacity = AnimationController(
        vsync: tester,
        value: 0.25,
        duration: const Duration(milliseconds: 100),
      );
      addTearDown(opacity.dispose);
      await tester.pumpWidget(scene(FadeTransition(opacity: opacity, child: _red)));
      final Uint8List before = await _pixels(tester);
      opacity.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final Uint8List after = await _pixels(tester);
      expect(listEquals(after, before), isFalse, reason: 'the fade reaches full opacity');
      await tester.pumpWidget(
        scene(
          KeyedSubtree(
            key: UniqueKey(),
            child: const FadeTransition(opacity: AlwaysStoppedAnimation<double>(1), child: _red),
          ),
        ),
      );
      _expectSamePixels(after, await _pixels(tester));
      await tester.pumpWidget(scene(_red));
      _expectSamePixels(after, await _pixels(tester));
    });

    testWidgets('$name schedules no frame with an idle compositing child', (WidgetTester tester) async {
      _setTestView(tester);
      await tester.pumpWidget(scene(const RepaintBoundary(child: _red)));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }
}
