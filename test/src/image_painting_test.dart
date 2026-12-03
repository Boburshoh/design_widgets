import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show paintAwaitingImages;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture, listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';
import '../support/test_picture.dart';

const ui.Color _red = ui.Color(0xFFD23C8C);
const ui.Color _green = ui.Color(0xFF20B040);
const ui.Color _blue = ui.Color(0xFF2964C5);
const ui.Color _yellow = ui.Color(0xFFEEBF30);
const List<int> _clear = <int>[0, 0, 0, 0];
const List<int> _redPixel = <int>[210, 60, 140, 255];
const List<int> _bluePixel = <int>[41, 100, 197, 255];

ui.Image _quarters() => makePicture(40, 20, (ui.Canvas canvas) {
  for (final (int index, ui.Color color) in <ui.Color>[_red, _green, _blue, _yellow].indexed) {
    canvas.drawRect(ui.Rect.fromLTWH(index.isOdd ? 20 : 0, index >= 2 ? 10 : 0, 20, 10), ui.Paint()..color = color);
  }
});

ui.Image _withHole() => makePicture(80, 40, (ui.Canvas canvas) {
  canvas.drawColor(_red, .src);
  canvas.drawRect(const ui.Rect.fromLTWH(24, 12, 32, 16), ui.Paint()..blendMode = .clear);
});

Widget _host(Widget child) => Directionality(
  textDirection: .ltr,
  child: Align(
    alignment: .topLeft,
    child: RepaintBoundary(key: captureKey, child: child),
  ),
);

Future<Pixels> _painted(WidgetTester tester, Widget child) async {
  final RenderWorkCounts counts = debugRenderWorkCounts;
  final int resolutions = counts.imageResolutions;
  final int paints = counts.imagePaints;
  await tester.pumpWidget(_host(child));
  if (counts.imageResolutions != resolutions) {
    await finishPicture(tester, painted: () => counts.imagePaints > paints);
  }
  return capturePixels(tester, find.byKey(captureKey));
}

DesignRectangle _shape(ImageFill fill, double width, double height) =>
    DesignRectangle(width: width, height: height, fill: <Fill>[fill]);

void main() {
  setUpAll(() async {
    await addTestFont('Roboto-Regular.ttf');
    await DesignShaders.load();
  });

  for (final (double width, double height) in <(double, double)>[(130, 42), (40, 90), (100, 50)]) {
    for (final ImageScaleMode mode in ImageScaleMode.values) {
      testWidgets('${mode.name} paints a picture in a ${width.toInt()} × ${height.toInt()} box', (tester) async {
        final ImageFill fill = ImageFill(
          TestPicture(_quarters),
          scaleMode: mode,
          imageTransform: const ImageTransform(m00: 1.25, m02: -0.125, m11: 1.5, m12: -0.25),
        );
        final Pixels pixels = await _painted(tester, _shape(fill, width, height));
        final int x = (width / 4).floor(), y = mode == .fit && height > width ? 40 : (height / 4).floor();
        expect(
          pixels.pixelAt(x, mode == .tile ? 4 : y),
          mode == .tile && x >= 20 ? <int>[32, 176, 64, 255] : _redPixel,
        );
        final bool emptyCorner = mode == .crop || mode == .fit && width != height * 2;
        expect(pixels.pixelAt(1, 1), emptyCorner ? _clear : _redPixel);
      });
    }
  }

  for (final (int angle, List<int> upperLeft) in <(int, List<int>)>[
    (0, _redPixel),
    (90, _bluePixel),
    (180, <int>[238, 191, 48, 255]),
    (270, <int>[32, 176, 64, 255]),
  ]) {
    testWidgets('Fit turns the picture clockwise by $angle degrees', (tester) async {
      final ImageFill fill = ImageFill(TestPicture(_quarters), scaleMode: .fit, rotation: angle);
      final Pixels pixels = await _painted(tester, _shape(fill, 40, 40));
      expect(pixels.pixelAt(14, 14), upperLeft);
      expect(pixels.pixelAt(1, 1), _clear);
    });
  }

  for (final (double percent, int repeat) in <(double, int)>[(50, 20), (200, 80)]) {
    testWidgets('Tile at $percent% repeats every $repeat pixels from the top left', (tester) async {
      final ImageFill fill = ImageFill(TestPicture(_quarters), scaleMode: .tile, scalingFactor: percent);
      final Pixels pixels = await _painted(tester, _shape(fill, 180, 90));
      expect(pixels.pixelAt(2, 2), _redPixel);
      expect(pixels.pixelAt(repeat + 2, 2), _redPixel);
      expect(pixels.pixelAt(repeat - 2, 2), <int>[32, 176, 64, 255]);
      expect(pixels.pixelAt(2, repeat ~/ 2 + 2), _redPixel);
    });
  }

  testWidgets('an image multiplies against the paint below it and leaves the hole clear', (tester) async {
    final ImageFill picture = ImageFill(TestPicture(_withHole), blendMode: .multiply);
    Widget shape(ImageFill fill) =>
        DesignRectangle(width: 80, height: 40, fill: <Fill>[fill, const Fill.solid(HexColor(0x2964C5))]);
    final Pixels full = await _painted(tester, shape(picture));
    expect(full.pixelAt(10, 10), <int>[34, 24, 108, 255]);
    expect(full.pixelAt(40, 20), _bluePixel);
  });

  testWidgets('paint opacity and layer opacity multiply on a picture', (tester) async {
    final ImageFill half = ImageFill(TestPicture(_withHole), opacity: 50);
    final Pixels paint = await _painted(tester, _shape(half, 80, 40));
    expect(paint.pixelAt(10, 10).last, 128);
    expect(paint.pixelAt(40, 20), _clear);
    final Pixels layer = await _painted(
      tester,
      DesignRectangle(width: 80, height: 40, appearance: const ShapeAppearance(opacity: 50), fill: <Fill>[half]),
    );
    expect(layer.pixelAt(10, 10).last, 64);
    expect(layer.pixelAt(40, 20), _clear);
  });

  testWidgets('a gradient paints over the picture and the picture reveals the gradient through its own hole', (
    tester,
  ) async {
    final ImageFill picture = ImageFill(TestPicture(_withHole));
    const Fill gradient = Fill.linearGradient(
      begin: GradientHandle(0, 0.5),
      end: GradientHandle(1, 0.5),
      stops: <GradientStop>[
        GradientStop(0, HexColor(0x2964C5, opacity: 0)),
        GradientStop(25, HexColor(0x2964C5, opacity: 0)),
        GradientStop(50, HexColor(0x2964C5)),
        GradientStop(100, HexColor(0x2964C5)),
      ],
    );
    final Pixels over = await _painted(tester, DesignRectangle(width: 80, height: 40, fill: <Fill>[gradient, picture]));
    expect(over.pixelAt(10, 10), _redPixel);
    expect(over.pixelAt(70, 10), _bluePixel);
    final Pixels under = await _painted(
      tester,
      DesignRectangle(width: 80, height: 40, fill: <Fill>[picture, gradient]),
    );
    expect(under.pixelAt(70, 10), _redPixel);
    expect(under.pixelAt(48, 20), _bluePixel);
  });

  for (final (StrokePosition position, bool paintsInside) in <(StrokePosition, bool)>[
    (.inside, true),
    (.center, true),
    (.outside, false),
  ]) {
    testWidgets('an equal-sized Fill picture on an ${position.name} stroke respects the picture edge', (tester) async {
      final TestPicture provider = TestPicture(_quarters);
      final ImageFill picture = ImageFill(provider);
      final Pixels pixels = await _painted(
        tester,
        SizedBox(
          width: 56,
          height: 36,
          child: Center(
            child: DesignRectangle(
              width: 40,
              height: 20,
              stroke: Stroke(fill: <Fill>[picture], position: position, weight: 8),
            ),
          ),
        ),
      );
      expect(pixels.pixelAt(10, 10), paintsInside ? _redPixel : _clear);
      expect(pixels.pixelAt(6, 10), _clear);
      expect(pixels.pixelAt(28, 18), _clear);
      expect(provider.configurations, hasLength(1));
    });
  }

  testWidgets('a round corner clips a picture on a shape and a frame', (tester) async {
    final List<Fill> fills = <Fill>[.image(TestPicture(() => colorPicture(_red)))];
    const ShapeAppearance round = ShapeAppearance(cornerRadius: CornerRadius.all(8));
    final Pixels shape = await _painted(tester, DesignRectangle(width: 30, height: 20, fill: fills, appearance: round));
    final Pixels frame = await _painted(tester, DesignFrame(width: 30, height: 20, fill: fills, appearance: round));
    for (final Pixels pixels in <Pixels>[shape, frame]) {
      expect(pixels.pixelAt(0, 0), _clear);
      expect(pixels.pixelAt(15, 10), _redPixel);
    }
  });

  testWidgets('a text and an individual run paint the picture inside the selected letters', (tester) async {
    final List<Fill> fills = <Fill>[.image(TestPicture(() => colorPicture(_red)))];
    const DesignTypography type = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 32);
    final Pixels text = await _painted(tester, DesignText('HH', typography: type, fill: fills));
    final Pixels run = await _painted(
      tester,
      DesignText.segments(
        <StyledTextSegment>[StyledTextSegment('H', fill: fills), const StyledTextSegment('H')],
        typography: type,
        fill: const <Fill>[.solid(HexColor(0x2964C5))],
      ),
    );
    bool has(Pixels pixels, List<int> color, int from, int to) {
      for (int y = 0; y < pixels.height; y++) {
        for (int x = from; x < to; x++) {
          if (listEquals(pixels.pixelAt(x, y), color)) return true;
        }
      }
      return false;
    }

    expect(has(text, _redPixel, 0, text.width), isTrue);
    final int half = run.width ~/ 2;
    expect(has(run, _redPixel, 0, half), isTrue);
    expect(has(run, _bluePixel, half, run.width), isTrue);
    expect(has(run, _redPixel, half, run.width), isFalse);
    expect(run.pixelAt(0, 0), _clear);
  });

  testWidgets('a picture arrives after the first paint using the local configuration', (tester) async {
    final TestPicture picture = TestPicture();
    await tester.pumpWidget(
      MediaQuery(data: const MediaQueryData(devicePixelRatio: 2.5), child: _host(_shape(ImageFill(picture), 40, 20))),
    );
    expect(picture.configurations.map((ImageConfiguration c) => c.devicePixelRatio), <double>[2.5]);
    expect(picture.configurations.single.textDirection, TextDirection.ltr);
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _clear);
    final int paints = debugRenderWorkCounts.imagePaints;
    picture.frames.show(colorPicture(_red));
    await finishPicture(tester, painted: () => debugRenderWorkCounts.imagePaints > paints);
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _redPixel);
  });

  testWidgets('offscreen paint can skip an unavailable picture or wait for its first frame', (tester) async {
    final TestPicture picture = TestPicture();
    await tester.pumpWidget(_host(_shape(ImageFill(picture), 40, 20)));
    final RenderBox box = tester.renderObject(find.byType(DesignRectangle));
    void paint() {
      box.markNeedsPaint();
      box.owner!.flushPaint();
    }

    final List<ImageProvider<Object>> checked = <ImageProvider<Object>>[];
    expect(
      await paintAwaitingImages(
        paint,
        canLoad: (provider) {
          checked.add(provider);
          return false;
        },
      ),
      isFalse,
    );
    expect(checked, <ImageProvider<Object>>[picture]);

    final bool? again = await tester.runAsync(() async {
      final Future<bool> waiting = paintAwaitingImages(paint);
      picture.frames.show(colorPicture(_red));
      return waiting;
    });
    expect(again, isTrue);
    await tester.pump();
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _redPixel);
    expect(await paintAwaitingImages(paint), isFalse);
  });

  testWidgets('a live provider can replace its picture and a different fill releases the old stream', (tester) async {
    final TestPicture first = TestPicture(() => colorPicture(_red));
    final TestPicture second = TestPicture(() => colorPicture(_blue));
    expect((await _painted(tester, _shape(ImageFill(first), 40, 20))).pixelAt(10, 10), _redPixel);
    final int paints = debugRenderWorkCounts.imagePaints;
    first.frames.show(colorPicture(_blue));
    await finishPicture(tester, painted: () => debugRenderWorkCounts.imagePaints > paints);
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _bluePixel);
    expect((await _painted(tester, _shape(ImageFill(second), 40, 20))).pixelAt(10, 10), _bluePixel);
    expect(first.frames.listens, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(second.frames.listens, isFalse);
  });

  testWidgets('a failed picture is clear and reports the error once across repaints', (tester) async {
    final TestPicture picture = TestPicture();
    final Widget shape = _shape(ImageFill(picture), 40, 20);
    await tester.pumpWidget(_host(shape));
    final StateError error = StateError('picture unavailable');
    picture.frames.fail(error);
    await finishPicture(tester);
    expect(tester.takeException(), same(error));
    await tester.pumpWidget(_host(shape));
    expect(tester.takeException(), isNull);
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _clear);
    expect(picture.configurations, hasLength(1));
  });

  testWidgets('an animated picture leaves the stream after its first frame', (tester) async {
    final _AnimatedPicture picture = _AnimatedPicture();
    final int paints = debugRenderWorkCounts.imagePaints;
    await tester.pumpWidget(_host(_shape(ImageFill(picture), 20, 20)));
    await tester.pump();
    await finishPicture(tester, painted: () => debugRenderWorkCounts.imagePaints > paints);
    await tester.pump(const Duration(milliseconds: 250));
    expect((await capturePixels(tester, find.byKey(captureKey))).pixelAt(10, 10), _redPixel);
    expect(picture.codec.requests, 1);
    expect(picture.codec.disposed, isTrue);
  });

  testWidgets('the drop and inner shadows follow the image alpha even at reduced paint opacity', (tester) async {
    final ImageFill picture = ImageFill(TestPicture(_withHole), opacity: 50);
    Widget shape(ShapeEffect shadow) =>
        DesignRectangle(width: 80, height: 40, fill: <Fill>[picture], effects: <ShapeEffect>[shadow]);
    final Pixels drop = await _painted(tester, shape(const DropShadow(x: 8, y: 0, blur: 0, color: HexColor(0))));
    expect(drop.pixelAt(28, 20)[3], 255);
    expect(drop.pixelAt(40, 20), _clear);
    expect(drop.pixelAt(72, 20)[3], 128);
    final Pixels inner = await _painted(tester, shape(const InnerShadow(x: 8, y: 0, blur: 0, color: HexColor(0))));
    expect(inner.pixelAt(40, 20), _clear);
    expect(inner.pixelAt(60, 20), <int>[0, 0, 0, 255]);
    expect(inner.pixelAt(72, 20)[3], 128);
  });

  testWidgets('a blurred picture inner shadow keeps the shifted mask past the clipping edge', (tester) async {
    final Pixels inner = await _painted(
      tester,
      DesignBlurQuality(
        blurs: .export,
        child: DesignRectangle(
          width: 80,
          height: 40,
          fill: <Fill>[.image(TestPicture(_withHole))],
          effects: const <ShapeEffect>[InnerShadow(x: 8, y: 5, blur: 5, color: HexColor(0))],
        ),
      ),
    );
    expect(inner.pixelAt(2, 20)[0], lessThan(_redPixel[0]));
    expect(inner.pixelAt(60, 20)[0], lessThan(_redPixel[0]));
    expect(inner.pixelAt(40, 20), _clear);
    expect(inner.pixelAt(79, 20), _redPixel);
    expect(inner.pixelAt(70, 39), _redPixel);
  });

  for (final (String name, ShapeEffect effect) in <(String, ShapeEffect)>[
    ('glass', const Glass(depth: 12, refraction: 60, dispersion: 60, frost: 12, splay: 20)),
    ('background blur', const BackgroundBlur(UniformBlur(12))),
  ]) {
    testWidgets('a picture leaves its frame’s backdrop sharp through its hole with $name', (tester) async {
      final List<Fill> fill = <Fill>[.image(TestPicture(_withHole), opacity: 50)];
      Widget scene(List<ShapeEffect> effects) => DesignFrame(
        width: 80,
        height: 40,
        children: <Widget>[
          const DesignRectangle(width: 80, height: 40, fill: <Fill>[.solid(HexColor(0x2964C5))]),
          const FrameChild(
            x: 40,
            child: DesignRectangle(width: 40, height: 40, fill: <Fill>[.solid(HexColor(0xE63333))]),
          ),
          DesignFrame(width: 80, height: 40, fill: fill, effects: effects),
        ],
      );
      final Pixels reference = await _painted(tester, scene(const <ShapeEffect>[]));
      final Pixels painted = await _painted(tester, scene(<ShapeEffect>[effect]));
      expect(painted.pixelAt(39, 7), isNot(reference.pixelAt(39, 7)));
      expect(painted.pixelAt(39, 20), _bluePixel);
      expect(painted.pixelAt(40, 20), <int>[230, 51, 51, 255]);
    });
  }

  testWidgets('changing the picture a hundred times keeps only the current stream and its image', (tester) async {
    final ui.Image reference = colorPicture(_red);
    addTearDown(reference.dispose);
    final RenderWorkCounts counts = debugRenderWorkCounts;
    int liveShaders() => counts.imageShaders - counts.imageShaderDisposals;
    final int before = liveShaders();
    TestPicture? previous;
    for (int i = 0; i < 100; i++) {
      final TestPicture picture = TestPicture(reference.clone);
      final int paints = counts.imagePaints;
      await tester.pumpWidget(_host(_shape(ImageFill(picture), 40, 20)));
      await finishPicture(tester, painted: () => counts.imagePaints > paints);
      expect(previous?.frames.listens ?? false, isFalse, reason: 'replacement $i');
      expect(picture.frames.listens, isTrue);
      expect(reference.debugGetOpenHandleStackTraces(), hasLength(3));
      expect(liveShaders(), before + 1);
      previous = picture;
    }
    await tester.pumpWidget(const SizedBox());
    expect(previous!.frames.listens, isFalse);
    expect(reference.debugGetOpenHandleStackTraces(), hasLength(1));
    expect(liveShaders(), before);
  });
}

final class _AnimatedPicture extends ImageProvider<_AnimatedPicture> {
  final _TwoFrameCodec codec = _TwoFrameCodec();

  @override
  Future<_AnimatedPicture> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_AnimatedPicture>(this);

  @override
  void resolveStreamForKey(
    ImageConfiguration configuration,
    ImageStream stream,
    _AnimatedPicture key,
    ImageErrorListener handleError,
  ) => stream.setCompleter(MultiFrameImageStreamCompleter(codec: SynchronousFuture<ui.Codec>(codec), scale: 1));
}

final class _TwoFrameCodec implements ui.Codec {
  int requests = 0;
  bool disposed = false;

  @override
  final int frameCount = 2;

  @override
  final int repetitionCount = -1;

  @override
  Future<ui.FrameInfo> getNextFrame() async => _TestFrame(colorPicture(requests++ == 0 ? _red : _blue));

  @override
  void dispose() => disposed = true;
}

final class _TestFrame implements ui.FrameInfo {
  _TestFrame(this.image);

  @override
  final ui.Image image;

  @override
  final Duration duration = const Duration(milliseconds: 50);
}
