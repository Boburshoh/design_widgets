import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/paints.dart' show isOpaque;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pixels.dart';

void main() {
  group('DesignRectangle', () {
    testWidgets('takes its explicit size', (tester) async {
      await tester.pumpWidget(const Center(child: DesignRectangle(width: 326, height: 157)));
      expect(tester.getSize(find.byType(DesignRectangle)), const Size(326, 157));
    });

    testWidgets('fills the parent with no size', (tester) async {
      await tester.pumpWidget(const Center(child: SizedBox(width: 200, height: 100, child: DesignRectangle())));
      expect(tester.getSize(find.byType(DesignRectangle)), const Size(200, 100));
    });

    testWidgets('paints a full spec without errors', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: DesignRectangle(
            width: 326,
            height: 157,
            appearance: ShapeAppearance(cornerRadius: .all(22)),
            fill: [
              .solid(HexColor(0xE7EEFF)),
              .linearGradient(
                stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000, opacity: 0))],
              ),
            ],
            stroke: Stroke.color(HexColor(0x3B5BDB), weight: 4, position: .outside),
            effects: [
              DropShadow(y: 2, blur: 5, color: HexColor(0x000000, opacity: 20)),
              InnerShadow(y: 0, blur: 9, spread: 2, color: HexColor(0x5C090A)),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    group('degenerate rectangles', () {
      const Map<String, StrokeSettings> styles = <String, StrokeSettings>{
        'solid': .basic(),
        'dashed': .basic(style: .dashed(dash: 4, gap: 2)),
        'custom dashes': .basic(style: .custom(<double>[1, 2, 3, 4])),
        'wedge': .basic(widthProfile: .wedge),
        'taper': .basic(widthProfile: .taper),
        'quarter taper': .basic(widthProfile: .quarterTaper),
        'eye': .basic(widthProfile: .eye),
        'mirrored taper': .basic(widthProfile: .mirroredTaper),
        'custom profile': .basic(widthProfile: StrokeWidthProfile(<StrokeWidthPoint>[StrokeWidthPoint(0.3, 0.7)])),
      };

      for (final Size size in const <Size>[Size.zero, Size(0, 10), Size(10, 0)]) {
        for (final StrokePosition position in StrokePosition.values) {
          testWidgets('${size.width} × ${size.height} paints and hit tests ${position.name} strokes', (tester) async {
            for (final MapEntry<String, StrokeSettings> style in styles.entries) {
              for (final StrokeSides? sides in const <StrokeSides?>[null, StrokeSides(top: 2, right: 4, left: 1)]) {
                await tester.pumpWidget(
                  Center(
                    child: DesignRectangle(
                      width: size.width,
                      height: size.height,
                      stroke: Stroke(
                        fill: const <Fill>[.solid(HexColor(0x000000))],
                        position: position,
                        weight: 4,
                        sides: sides,
                        settings: style.value,
                      ),
                    ),
                  ),
                );
                expect(tester.takeException(), isNull, reason: '${style.key}, sides: $sides');
                final RenderBox render = tester.renderObject<RenderBox>(find.byType(DesignRectangle));
                expect(render.hitTest(BoxHitTestResult(), position: Offset.zero), isFalse);
              }
            }
          });
        }
      }
    });

    testWidgets('smoothing paints a different shape than none', (tester) async {
      Future<ByteData> render(int smoothing) async {
        final Pixels pixels = await captureWidget(
          tester,
          DesignRectangle(
            width: 120,
            height: 120,
            appearance: ShapeAppearance(cornerRadius: const .all(30), cornerSmoothing: smoothing),
            fill: const [.solid(HexColor(0x000000))],
          ),
          alignment: Alignment.center,
          premultiplied: true,
        );
        return ByteData.sublistView(pixels.rgba);
      }

      final ByteData plain = await render(0);
      final ByteData squircle = await render(60);
      expect(
        squircle.buffer.asUint8List(),
        isNot(plain.buffer.asUint8List()),
        reason: 'a smoothed corner must not rasterize identically to a rounded rect',
      );
    });

    testWidgets('effects are listed topmost first, like fills', (tester) async {
      Future<List<int>> overlap(List<ShapeEffect> effects) async {
        final Pixels pixels = await captureWidget(
          tester,
          Padding(
            padding: const .all(20),
            child: DesignRectangle(width: 40, height: 40, fill: const [.solid(HexColor(0xFFFFFF))], effects: effects),
          ),
          alignment: Alignment.center,
          premultiplied: true,
        );
        // Where both shadows fall, past the box: at (65, 65) of the 80-wide capture.
        return pixels.pixelAt(65, 65);
      }

      const DropShadow red = DropShadow(x: 10, y: 10, blur: 0, color: HexColor(0xFF0000));
      const DropShadow blue = DropShadow(x: 14, y: 14, blur: 0, color: HexColor(0x0000FF));
      expect(await overlap(const <ShapeEffect>[red, blue]), <int>[255, 0, 0, 255]);
      expect(await overlap(const <ShapeEffect>[blue, red]), <int>[0, 0, 255, 255]);
    });

    testWidgets('a drop shadow shows through a see-through fill only when shown behind', (tester) async {
      Future<List<int>> inside(bool showBehind) async {
        final Pixels pixels = await captureWidget(
          tester,
          Padding(
            padding: const .all(20),
            child: DesignRectangle(
              width: 40,
              height: 40,
              fill: const [.solid(HexColor(0xFFFFFF, opacity: 50))],
              effects: [DropShadow(x: 10, y: 10, blur: 0, color: const HexColor(0x000000), showBehind: showBehind)],
            ),
          ),
          alignment: Alignment.center,
          premultiplied: true,
        );
        // Inside the box where the shadow falls under it: (50, 50) of the 80-wide capture.
        return pixels.pixelAt(50, 50);
      }

      // Knocked out: only the half-white fill, premultiplied.
      expect(await inside(false), <int>[128, 128, 128, 128]);
      // Behind: the black shadow under the half-white fill.
      expect(await inside(true), <int>[128, 128, 128, 255]);
    });

    testWidgets('a stroke paints over inner shadows', (tester) async {
      final Pixels pixels = await captureWidget(
        tester,
        const DesignRectangle(
          width: 100,
          height: 100,
          fill: [.solid(HexColor(0xFFFFFF))],
          stroke: Stroke.color(HexColor(0xFF0000), weight: 10, position: .inside),
          effects: [InnerShadow(y: 0, blur: 0, spread: 30, color: HexColor(0x000000))],
        ),
        alignment: Alignment.center,
        premultiplied: true,
      );
      List<int> at(int x, int y) => pixels.pixelAt(x, y);
      expect(at(5, 50), <int>[255, 0, 0, 255], reason: 'the stroke, untouched by the shadow');
      expect(at(20, 50), <int>[0, 0, 0, 255], reason: 'the fill, under the shadow');
      expect(at(50, 50), <int>[255, 255, 255, 255], reason: 'the fill, past the shadow');
    });

    testWidgets('rebuilds its geometry when the parent resizes it', (tester) async {
      const Key boundary = Key('boundary');
      Future<void> pumpAt(double width) => tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox(
              width: width,
              height: 40,
              child: const DesignRectangle(fill: [.solid(HexColor(0xE7EEFF))]),
            ),
          ),
        ),
      );

      await pumpAt(100);
      await pumpAt(300);
      expect(tester.getSize(find.byType(DesignRectangle)), const Size(300, 40));

      final Pixels captured = await capturePixels(tester, find.byKey(boundary), premultiplied: true);
      final ByteData pixels = ByteData.sublistView(captured.rgba);
      int pixelAt(int x, int y) => pixels.getUint32((y * captured.width + x) * 4);
      expect(pixelAt(290, 20), pixelAt(10, 20), reason: 'right edge must be filled');
    });

    testWidgets('an opaque gradient stroke hides the fill edge, as a solid one does', (tester) async {
      Future<Uint8List> render(List<Fill> fill) async => (await captureWidget(
        tester,
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .all(20)),
          fill: fill,
          stroke: const Stroke(
            fill: [
              .linearGradient(stops: [GradientStop(0, HexColor(0x00FF00)), GradientStop(100, HexColor(0x00FF00))]),
            ],
            weight: 4,
            position: .inside,
          ),
        ),
        alignment: Alignment.center,
        premultiplied: true,
      )).rgba;

      final Uint8List withFill = await render(const [.solid(HexColor(0xFF0000))]);
      final Uint8List without = await render(const []);
      final RRect centreLine = const CornerRadius.all(20).toRRect(const .fromLTWH(0, 0, 100, 100)).deflate(2);
      final List<Offset> changed = <Offset>[
        for (int y = 0; y < 100; y++)
          for (int x = 0; x < 100; x++)
            if (!centreLine.contains(Offset(x + 0.5, y + 0.5)) &&
                withFill.buffer.asUint32List()[y * 100 + x] != without.buffer.asUint32List()[y * 100 + x])
              Offset(x.toDouble(), y.toDouble()),
      ];
      expect(changed, isEmpty, reason: 'the fill shows outside the stroke');
    });

    testWidgets('an inside stroke heavier than the radius keeps the outer corner round', (tester) async {
      final Pixels captured = await captureWidget(
        tester,
        const DesignRectangle(
          width: 320,
          height: 200,
          appearance: ShapeAppearance(cornerRadius: .all(24)),
          fill: [.solid(HexColor(0xE7EEFF))],
          stroke: Stroke.color(HexColor(0x3366CC), weight: 60, position: .inside),
        ),
        alignment: Alignment.center,
        premultiplied: true,
      );
      final ByteData pixels = ByteData.sublistView(captured.rgba);
      int pixelAt(int x, int y) => pixels.getUint32((y * 320 + x) * 4);
      expect(pixelAt(1, 1), 0, reason: 'outside the round corner');
      expect(pixelAt(59, 59), 0x3366CCFF, reason: 'stroke, up to the square inner corner');
      expect(pixelAt(60, 60), 0xE7EEFFFF, reason: 'fill, past it');
    });

    testWidgets('an outside stroke keeps a sharp corner sharp', (tester) async {
      final Pixels captured = await captureWidget(
        tester,
        const Padding(
          padding: .all(16),
          child: DesignRectangle(
            width: 320,
            height: 200,
            fill: [.solid(HexColor(0xE7EEFF))],
            stroke: Stroke.color(HexColor(0x3366CC), weight: 16, position: .outside),
          ),
        ),
        alignment: Alignment.center,
        premultiplied: true,
      );
      final ByteData pixels = ByteData.sublistView(captured.rgba);
      expect(pixels.getUint32(0), 0x3366CCFF, reason: 'the very corner is stroke');
    });

    testWidgets('with no fill, a drop shadow is cast by the stroke as drawn, its dashes and all', (tester) async {
      final Pixels captured = await captureWidget(
        tester,
        const Padding(
          padding: .all(20),
          child: DesignRectangle(
            width: 100,
            height: 60,
            stroke: Stroke(
              fill: [.solid(HexColor(0x000000))],
              weight: 4,
              position: .center,
              settings: .basic(style: .dashed(dash: 8, gap: 8)),
            ),
            effects: [.dropShadow(x: 6, y: 6, blur: 0, color: HexColor(0x000000, opacity: 50))],
          ),
        ),
        alignment: Alignment.center,
        premultiplied: true,
      );
      final ByteData pixels = ByteData.sublistView(captured.rgba);
      final int width = captured.width;
      // The right side takes 4 periods of 15, a dash centred on each corner; the shadow moves them 6 down and right.
      int alphaAt(int x, int y) => pixels.getUint8(((20 + y) * width + 20 + x) * 4 + 3);
      expect(alphaAt(106, 21), 128, reason: 'a dash of the right side, moved');
      expect(alphaAt(106, 28), 0, reason: 'a gap of the right side, moved');
      expect(alphaAt(50, 50), 0, reason: 'within the shape, where a fill would be');
    });

    testWidgets('repaints when configuration changes', (tester) async {
      Future<void> pump(HexColor color) =>
          tester.pumpWidget(Center(child: DesignRectangle(width: 10, height: 10, fill: [.solid(color)])));
      await pump(const HexColor(0xFF0000));
      final RenderObject render = tester.renderObject(find.byType(DesignRectangle));
      await pump(const HexColor(0x00FF00));
      expect(render.debugNeedsPaint, isFalse);
      await pump(const HexColor(0x00FF00));
      expect(tester.takeException(), isNull);
    });
  });

  group('layer opacity', () {
    Future<List<int> Function(int, int)> capture(WidgetTester tester, Widget widget) async =>
        (await captureWidget(tester, widget, alignment: Alignment.center, premultiplied: true)).pixelAt;

    testWidgets('fades the layer as one: its fill doesn\'t show through its stroke', (tester) async {
      final List<int> Function(int, int) at = await capture(
        tester,
        const Padding(
          padding: EdgeInsets.all(10),
          child: DesignRectangle(
            width: 60,
            height: 60,
            appearance: ShapeAppearance(opacity: 50),
            fill: [.solid(HexColor(0xFF0000))],
            stroke: Stroke.color(HexColor(0x0000FF), weight: 8, position: .center),
          ),
        ),
      );
      // Premultiplied: the stroke over the fill's edge is the stroke alone, at half; the middle is the fill at half.
      expect(at(12, 40), <int>[0, 0, 128, 128]);
      expect(at(40, 40), <int>[128, 0, 0, 128]);
    });

    testWidgets('multiply mixes the layer with what is below it', (tester) async {
      Widget over(ShapeAppearance appearance) => Stack(
        textDirection: TextDirection.ltr,
        children: <Widget>[
          const DesignRectangle(width: 20, height: 20, fill: [.solid(HexColor(0xFF0000))]),
          DesignRectangle(width: 20, height: 20, appearance: appearance, fill: const [.solid(HexColor(0x808080))]),
        ],
      );
      // Red times mid grey: the red halves, the black stays black.
      expect((await capture(tester, over(const ShapeAppearance(blendMode: .multiply))))(10, 10), <int>[128, 0, 0, 255]);
      // At half opacity, halfway between red and the multiplied red.
      final List<int> half = (await capture(tester, over(const ShapeAppearance(opacity: 50, blendMode: .multiply))))(
        10,
        10,
      );
      expect(half[0], inInclusiveRange(191, 192));
      expect(half.sublist(1), <int>[0, 0, 255]);
      // Pass through, the default, and normal draw the grey over the red.
      expect((await capture(tester, over(const ShapeAppearance())))(10, 10), <int>[128, 128, 128, 255]);
      const ShapeAppearance normal = ShapeAppearance(blendMode: .normal);
      expect((await capture(tester, over(normal)))(10, 10), <int>[128, 128, 128, 255]);
    });

    testWidgets('an opacity of 0 paints nothing', (tester) async {
      final List<int> Function(int, int) at = await capture(
        tester,
        const DesignRectangle(
          width: 20,
          height: 20,
          appearance: ShapeAppearance(opacity: 0),
          fill: [.solid(HexColor(0xFF0000))],
          effects: [DropShadow(y: 0, blur: 0, color: HexColor(0x000000))],
        ),
      );
      expect(at(10, 10), <int>[0, 0, 0, 0]);
    });
  });

  // ignore_for_file: sized_box_for_whitespace
  group('parity with Container', () {
    Future<(Size, Uint8List)> capture(WidgetTester tester, Widget widget, {TextDirection textDirection = .ltr}) async {
      final Pixels pixels = await captureWidget(
        tester,
        widget,
        alignment: Alignment.center,
        textDirection: textDirection,
        premultiplied: true,
      );
      return (tester.getSize(find.byKey(captureKey)), pixels.rgba);
    }

    group('edge-case paints', () {
      const List<Fill> empty = <Fill>[
        .linearGradient(stops: <GradientStop>[]),
        .radialGradient(stops: <GradientStop>[]),
        .angularGradient(stops: <GradientStop>[]),
        .diamondGradient(stops: <GradientStop>[]),
      ];

      test('an empty gradient creates transparent paint', () {
        for (final Fill fill in empty) {
          final Paint paint = paintFor(fill, const Rect.fromLTWH(0, 0, 20, 20));
          expect(paint.color.a, 0, reason: '$fill');
          expect(paint.shader, isNull, reason: '$fill');
        }
      });

      test('an empty gradient is never opaque', () {
        for (final Fill fill in empty) {
          expect(isOpaque(fill), isFalse, reason: '$fill');
        }
      });

      testWidgets('angular and diamond gradients include stops past the sixteenth', (tester) async {
        await tester.runAsync(DesignShaders.load);
        final List<GradientStop> stops = <GradientStop>[
          for (int i = 0; i < 16; i++) GradientStop(i * 5.0, const HexColor(0xFF0000)),
          const GradientStop(85, HexColor(0x0000FF)),
          const GradientStop(100, HexColor(0x0000FF)),
        ];
        for (final (Fill fill, int x, int y) in <(Fill, int, int)>[
          (
            Fill.angularGradient(stops: stops, end: const GradientHandle(1, 0.5), width: const GradientHandle(0.5, 1)),
            80,
            32,
          ),
          (Fill.diamondGradient(stops: stops), 98, 50),
        ]) {
          final (_, Uint8List pixels) = await capture(
            tester,
            DesignRectangle(width: 100, height: 100, fill: <Fill>[fill]),
          );
          expect(tester.takeException(), isNull, reason: '$fill');
          final int at = (y * 100 + x) * 4;
          expect(pixels.sublist(at, at + 4), <int>[0, 0, 255, 255], reason: '$fill');
        }
      });

      testWidgets('tiny dashes are solid below a quarter pixel and remain dashes when magnified', (tester) async {
        addTearDown(tester.view.reset);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(500, 320);
        const StrokeStyle tiny = .custom(<double>[0.01, 0.01]);
        Future<Uint8List> pixels(StrokeStyle style, double scale) async {
          final (_, Uint8List rgba) = await capture(
            tester,
            SizedBox(
              width: 400,
              height: 280,
              child: Align(
                alignment: .topLeft,
                child: Transform.scale(
                  scale: scale,
                  alignment: .topLeft,
                  child: DesignRectangle(
                    width: 24,
                    height: 16,
                    stroke: Stroke(
                      fill: const <Fill>[.solid(HexColor(0xFF0000))],
                      position: .inside,
                      weight: 3,
                      settings: .basic(style: style),
                    ),
                  ),
                ),
              ),
            ),
          );
          return rgba;
        }

        expect(listEquals(await pixels(tiny, 1), await pixels(const .solid(), 1)), isTrue);
        expect(listEquals(await pixels(tiny, 16), await pixels(const .solid(), 16)), isFalse);
      });
    });

    Future<void> expectIdentical(
      WidgetTester tester,
      Widget container,
      Widget designBox, {
      TextDirection textDirection = .ltr,
      String? label,
    }) async {
      final (Size sizeA, Uint8List pixelsA) = await capture(tester, container, textDirection: textDirection);
      final (Size sizeB, Uint8List pixelsB) = await capture(tester, designBox, textDirection: textDirection);
      final String where = label == null ? '' : ' [$label]';
      expect(sizeA.isEmpty, isFalse, reason: 'a zero-size capture would compare vacuously');
      expect(sizeB, sizeA, reason: 'DesignRectangle must lay out like Container$where');
      expect(pixelsB, pixelsA, reason: 'DesignRectangle must rasterize like Container$where');
    }

    testWidgets('layer opacity on one fill paints as a see-through color', (tester) async {
      await expectIdentical(
        tester,
        Container(width: 100, height: 60, color: const Color(0xFF3366CC).withValues(alpha: 0.5)),
        const DesignRectangle(
          width: 100,
          height: 60,
          appearance: ShapeAppearance(opacity: 50),
          fill: [.solid(HexColor(0x3366CC))],
        ),
      );
    });

    testWidgets('width only', (tester) async {
      await expectIdentical(tester, Container(width: 100), const DesignRectangle(width: 100));
    });

    testWidgets('height only', (tester) async {
      await expectIdentical(tester, Container(height: 100), const DesignRectangle(height: 100));
    });

    testWidgets('width and height', (tester) async {
      await expectIdentical(tester, Container(width: 100, height: 100), const DesignRectangle(width: 100, height: 100));
    });

    testWidgets('width, height and color', (tester) async {
      await expectIdentical(
        tester,
        Container(width: 100, height: 100, color: Colors.red),
        DesignRectangle(width: 100, height: 100, fill: [.solid(.fromColor(Colors.red))]),
      );
    });

    testWidgets('diagonal linear gradient', (tester) async {
      await expectIdentical(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: .topLeft, end: .bottomRight, colors: [Colors.green, Colors.red]),
          ),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          fill: [
            .linearGradient(
              begin: const GradientHandle(0, 0),
              end: const GradientHandle(1, 1),
              stops: [GradientStop(0, .fromColor(Colors.green)), GradientStop(100, .fromColor(Colors.red))],
            ),
          ],
        ),
      );
    });

    const List<Alignment> allAlignments = <Alignment>[
      .topLeft,
      .topCenter,
      .topRight,
      .centerLeft,
      .center,
      .centerRight,
      .bottomLeft,
      .bottomCenter,
      .bottomRight,
    ];

    Widget gradientContainer(Alignment begin, Alignment end) => Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: begin, end: end, colors: const <Color>[Colors.green, Colors.red]),
      ),
    );

    Widget gradientBox(Alignment begin, Alignment end) => DesignRectangle(
      width: 100,
      height: 100,
      fill: [
        Fill.linearGradient(
          begin: .fromAlignment(begin),
          end: .fromAlignment(end),
          stops: [GradientStop(0, .fromColor(Colors.green)), GradientStop(100, .fromColor(Colors.red))],
        ),
      ],
    );

    testWidgets('every Alignment pair matches LinearGradient', (tester) async {
      for (final Alignment begin in allAlignments) {
        for (final Alignment end in allAlignments) {
          await expectIdentical(
            tester,
            gradientContainer(begin, end),
            gradientBox(begin, end),
            label: '$begin -> $end',
          );
        }
      }
    });

    testWidgets('default radial gradient matches RadialGradient in a square', (tester) async {
      await expectIdentical(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: const BoxDecoration(gradient: RadialGradient(colors: [Colors.green, Colors.red])),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          fill: [
            .radialGradient(
              stops: [GradientStop(0, .fromColor(Colors.green)), GradientStop(100, .fromColor(Colors.red))],
            ),
          ],
        ),
      );
    });

    testWidgets('radial gradient follows its three handles', (tester) async {
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 200,
          height: 100,
          fill: [
            .radialGradient(
              center: GradientHandle(0, 0.5),
              end: GradientHandle(1, 0.5),
              width: GradientHandle(0, 1),
              stops: [GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
            ),
          ],
        ),
      );
      int red(int x, int y) => pixels[(y * size.width.toInt() + x) * 4];
      expect(red(1, 50), lessThan(10), reason: 'next to the center: first stop');
      expect(red(100, 50), inInclusiveRange(118, 138), reason: 'halfway to end: midway color');
      expect(red(198, 50), greaterThan(245), reason: 'at end: last stop');
      expect(red(1, 26), inInclusiveRange(118, 138), reason: 'halfway to width: midway color');
      expect(red(1, 98), greaterThan(245), reason: 'at width: last stop');
    });

    testWidgets('a gradient\'s opacity fades every stop, on top of their own', (tester) async {
      DesignRectangle box(Fill fill) => DesignRectangle(width: 100, height: 100, fill: [fill]);
      await expectIdentical(
        tester,
        box(
          const .linearGradient(
            stops: [
              GradientStop(0, HexColor(0xFF0000, opacity: 50)),
              GradientStop(100, HexColor(0x0000FF, opacity: 25)),
            ],
          ),
        ),
        box(
          const .linearGradient(
            opacity: 50,
            stops: [GradientStop(0, HexColor(0xFF0000)), GradientStop(100, HexColor(0x0000FF, opacity: 50))],
          ),
        ),
      );
      await expectIdentical(
        tester,
        box(
          const .radialGradient(
            stops: [
              GradientStop(0, HexColor(0xFF0000, opacity: 40)),
              GradientStop(100, HexColor(0x0000FF, opacity: 40)),
            ],
          ),
        ),
        box(
          const .radialGradient(
            opacity: 40,
            stops: [GradientStop(0, HexColor(0xFF0000)), GradientStop(100, HexColor(0x0000FF))],
          ),
        ),
      );
    });

    testWidgets('an angular gradient turns clockwise from its end handle towards its width handle', (tester) async {
      await tester.runAsync(DesignShaders.load);
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 200,
          height: 200,
          fill: [
            .angularGradient(
              end: GradientHandle(1, 0.5),
              width: GradientHandle(0.5, 1),
              stops: [GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
            ),
          ],
        ),
      );
      int red(int x, int y) => pixels[(y * size.width.toInt() + x) * 4];
      expect(red(180, 101), lessThan(10), reason: 'just past the end handle: first stop');
      expect(red(100, 180), inInclusiveRange(58, 70), reason: 'a quarter turn, towards width');
      expect(red(20, 100), inInclusiveRange(122, 133), reason: 'half a turn');
      expect(red(100, 20), inInclusiveRange(185, 197), reason: 'three quarters');
      expect(red(180, 99), greaterThan(245), reason: 'just before the end handle again: last stop');
    });

    testWidgets('an angular gradient\'s seam is smoothed as the export smooths it, the center too', (tester) async {
      await tester.runAsync(DesignShaders.load);
      // A pixel of the capture is a pixel of the screen.
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The fill/angular_rotated case: its 1x export's pixels along the seam, where the last stop meets the first.
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 100,
          height: 60,
          fill: [
            .angularGradient(
              end: GradientHandle(1, 1),
              width: GradientHandle(0, 1),
              stops: [GradientStop(0, HexColor(0xFFCC33)), GradientStop(100, HexColor(0x6E2BD9))],
            ),
          ],
        ),
      );
      const Map<(int, int), List<int>> exported = <(int, int), List<int>>{
        (50, 30): [197, 139, 118],
        (51, 30): [135, 71, 188],
        (52, 31): [183, 124, 134],
        (53, 32): [234, 181, 74],
        (54, 32): [165, 105, 154],
        (55, 33): [200, 143, 114],
        (74, 44): [164, 103, 155],
        (99, 59): [165, 104, 155],
      };
      for (final MapEntry<(int, int), List<int>>(key: (int x, int y), value: List<int> rgb) in exported.entries) {
        final int at = (y * size.width.toInt() + x) * 4;
        for (int c = 0; c < 3; c++) {
          expect(pixels[at + c], closeTo(rgb[c], 3), reason: '($x, $y) channel $c');
        }
      }
    });

    testWidgets('zoomed in, an angular gradient\'s seam is smoothed over a pixel of the screen', (tester) async {
      await tester.runAsync(DesignShaders.load);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The seam runs right from the center, 0.4 of a screen pixel into a row.
      final (Size size, Uint8List pixels) = await capture(
        tester,
        SizedBox(
          width: 200,
          height: 200,
          child: Transform.scale(
            scale: 4,
            alignment: Alignment.topLeft,
            child: const Align(
              alignment: Alignment.topLeft,
              child: DesignRectangle(
                width: 50,
                height: 50,
                fill: [
                  .angularGradient(
                    center: GradientHandle(0.5, 0.502),
                    end: GradientHandle(1, 0.502),
                    width: GradientHandle(0.5, 1.002),
                    stops: [GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final List<int> greys = <int>[
        for (int y = 90; y < 110; y++)
          if (pixels[(y * size.width.toInt() + 150) * 4] case final int red when red > 20 && red < 235) y,
      ];
      expect(greys, <int>[100]);
    });

    testWidgets('a diamond gradient adds the distances along its two axes', (tester) async {
      await tester.runAsync(DesignShaders.load);
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 200,
          height: 200,
          fill: [
            .diamondGradient(
              end: GradientHandle(1, 0.5),
              width: GradientHandle(0.5, 1),
              stops: [GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
            ),
          ],
        ),
      );
      int red(int x, int y) => pixels[(y * size.width.toInt() + x) * 4];
      expect(red(150, 100), red(125, 125), reason: 'half way along one axis, a quarter along each');
      expect(red(150, 100), inInclusiveRange(120, 135));
      expect(red(175, 175), greaterThan(245), reason: 'past the diamond: last stop');
    });

    testWidgets('a gradient with one stop paints its color all over', (tester) async {
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 100,
          height: 60,
          fill: [
            .linearGradient(stops: [GradientStop(30, HexColor(0x0D99FF))]),
          ],
        ),
      );
      for (final (int x, int y) in const <(int, int)>[(2, 2), (50, 30), (97, 57)]) {
        final int at = (y * size.width.toInt() + x) * 4;
        expect(pixels.sublist(at, at + 4), [13, 153, 255, 255]);
      }
    });

    testWidgets('collinear radial handles paint the last stop', (tester) async {
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          width: 100,
          height: 100,
          fill: [
            .radialGradient(
              end: GradientHandle(1, 0.5),
              width: GradientHandle(0, 0.5),
              stops: [GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFF0000))],
            ),
          ],
        ),
      );
      final int center = (50 * size.width.toInt() + 50) * 4;
      expect(pixels.sublist(center, center + 3), [255, 0, 0]);
    });

    testWidgets('uniform corner radius', (tester) async {
      await expectIdentical(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(color: Colors.red, borderRadius: .circular(10)),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .all(10)),
          fill: [.solid(.fromColor(Colors.red))],
        ),
      );
    });

    testWidgets('every corner combination', (tester) async {
      const double r = 10;
      for (int mask = 0; mask < 16; mask++) {
        final bool tl = mask & 1 != 0;
        final bool tr = mask & 2 != 0;
        final bool br = mask & 4 != 0;
        final bool bl = mask & 8 != 0;
        await expectIdentical(
          tester,
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: .only(
                topLeft: tl ? const .circular(r) : .zero,
                topRight: tr ? const .circular(r) : .zero,
                bottomRight: br ? const .circular(r) : .zero,
                bottomLeft: bl ? const .circular(r) : .zero,
              ),
            ),
          ),
          DesignRectangle(
            width: 100,
            height: 100,
            appearance: ShapeAppearance(
              cornerRadius: .only(
                topLeft: tl ? r : 0,
                topRight: tr ? r : 0,
                bottomRight: br ? r : 0,
                bottomLeft: bl ? r : 0,
              ),
            ),
            fill: [.solid(.fromColor(Colors.red))],
          ),
          label: 'tl=$tl tr=$tr br=$br bl=$bl',
        );
      }
    });

    testWidgets('inside border', (tester) async {
      await expectIdentical(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.red,
            borderRadius: .circular(20),
            border: .all(color: Colors.green, width: 4),
          ),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .all(20)),
          fill: [.solid(.fromColor(Colors.red))],
          stroke: Stroke.color(.fromColor(Colors.green), weight: 4, position: .inside),
        ),
      );
    });

    // Colors as a Flutter developer writes them: hex, then alpha.
    Color flutter(int hex, [double opacity = 100]) => Color(0xFF000000 | hex).withValues(alpha: opacity / 100);
    const List<int> colors = <int>[
      0x000000,
      0xFFFFFF,
      0x010101,
      0xFEFEFE,
      0x7F7F7F,
      0x808080,
      0xFF0000,
      0x00FF00,
      0x0000FF,
      0x3366CC,
      0xD46060,
      0xE7EEFF,
      0x123456,
      0xABCDEF,
      0x9C27B0,
      0x20A060,
    ];
    const List<double> opacities = <double>[0, 1, 10, 20, 33.3, 40, 50, 66.7, 90, 99, 100];

    testWidgets('a drop shadow behind an opaque fill, as BoxShadow paints it', (tester) async {
      // flutter_test draws BoxShadow unblurred unless this is off; it must be back on before the test ends.
      debugDisableShadows = false;
      try {
        // DropShadow's blur is 2.3548σ; BoxShadow's blurRadius r is σ = 0.57735 r + 0.5.
        const double sigma = 4;
        for (final double radius in <double>[0, 12]) {
          await expectIdentical(
            tester,
            Padding(
              padding: const .all(20),
              child: Container(
                width: 60,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7EEFF),
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: const [
                    BoxShadow(offset: Offset(0, 2), blurRadius: (sigma - 0.5) / 0.57735, color: Color(0x33000000)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const .all(20),
              child: DesignRectangle(
                width: 60,
                height: 40,
                appearance: ShapeAppearance(cornerRadius: .all(radius)),
                fill: const [.solid(HexColor(0xE7EEFF))],
                effects: const [DropShadow(y: 2, blur: 2.3548 * sigma, color: HexColor(0x000000, opacity: 20))],
              ),
            ),
          );
        }
      } finally {
        debugDisableShadows = true;
      }
    });

    testWidgets('an opaque color, as Container and ColoredBox paint it', (tester) async {
      const DesignRectangle box = DesignRectangle(width: 326, height: 157, fill: [.solid(HexColor(0xE7EEFF))]);
      await expectIdentical(tester, Container(width: 326, height: 157, color: const Color(0xFFE7EEFF)), box);
      await expectIdentical(
        tester,
        const SizedBox(width: 326, height: 157, child: ColoredBox(color: Color(0xFFE7EEFF))),
        box,
      );
    });

    testWidgets('every color at every opacity', (tester) async {
      for (final int hex in colors) {
        for (final double opacity in opacities) {
          await expectIdentical(
            tester,
            Container(width: 40, height: 20, color: flutter(hex, opacity)),
            DesignRectangle(width: 40, height: 20, fill: [.solid(HexColor(hex, opacity: opacity))]),
            label: '${hex.toRadixString(16)} at $opacity%',
          );
        }
      }
    });

    testWidgets('stacked fills, as stacked ColoredBoxes', (tester) async {
      // Topmost first, as DesignRectangle lists them.
      const List<List<(int, double)>> stacks = <List<(int, double)>>[
        <(int, double)>[(0x3366CC, 50), (0xD46060, 100)],
        <(int, double)>[(0xFFFFFF, 40), (0x000000, 60)],
        <(int, double)>[(0xE7EEFF, 33.3), (0x123456, 66.7)],
        <(int, double)>[(0xFF0000, 20), (0x00FF00, 50), (0x0000FF, 100)],
        <(int, double)>[(0xABCDEF, 10), (0x9C27B0, 40), (0x20A060, 30)],
      ];
      for (final List<(int, double)> stack in stacks) {
        await expectIdentical(
          tester,
          SizedBox(
            width: 40,
            height: 20,
            child: Stack(
              fit: .expand,
              children: <Widget>[
                for (final (int hex, double opacity) in stack.reversed) ColoredBox(color: flutter(hex, opacity)),
              ],
            ),
          ),
          DesignRectangle(
            width: 40,
            height: 20,
            fill: [for (final (int hex, double opacity) in stack) .solid(HexColor(hex, opacity: opacity))],
          ),
          label: '$stack',
        );
      }
    });

    testWidgets('a see-through inside border over a fill', (tester) async {
      for (final double radius in <double>[0, 20]) {
        await expectIdentical(
          tester,
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: flutter(0xD46060),
              borderRadius: .circular(radius),
              border: .all(color: flutter(0x3366CC, 50), width: 4),
            ),
          ),
          DesignRectangle(
            width: 100,
            height: 100,
            appearance: ShapeAppearance(cornerRadius: .all(radius)),
            fill: const [.solid(HexColor(0xD46060))],
            stroke: const Stroke.color(HexColor(0x3366CC, opacity: 50), weight: 4, position: .inside),
          ),
          label: 'radius $radius',
        );
      }
    });
  });

  group('hit testing like Container', () {
    // Half-pixel steps keep probes off the outline itself.
    const Rect box = .fromLTWH(20, 20, 100, 100);
    final List<Offset> grid = <Offset>[
      for (double y = 10.5; y < 130; y += 2)
        for (double x = 10.5; x < 130; x += 2) Offset(x, y),
    ];

    Future<List<Offset>> hitsOf(WidgetTester tester, Widget widget) async {
      const Key listener = Key('listener');
      await tester.pumpWidget(
        Align(
          alignment: .topLeft,
          child: Padding(
            padding: const .all(20),
            child: Listener(key: listener, child: widget),
          ),
        ),
      );
      final RenderObject target = tester.renderObject(find.byKey(listener));
      return <Offset>[
        for (final Offset point in grid)
          if (tester.hitTestOnBinding(point).path.any((HitTestEntry entry) => entry.target == target)) point,
      ];
    }

    Future<void> expectSameHits(WidgetTester tester, Widget container, Widget rectangle) async {
      final List<Offset> expected = await hitsOf(tester, container);
      expect(await hitsOf(tester, rectangle), expected);
    }

    testWidgets('nothing painted is not hit', (tester) async {
      await expectSameHits(tester, Container(width: 100, height: 100), const DesignRectangle(width: 100, height: 100));
    });

    testWidgets('a fill is hit across a square box', (tester) async {
      await expectSameHits(
        tester,
        Container(width: 100, height: 100, color: Colors.red),
        DesignRectangle(width: 100, height: 100, fill: [.solid(.fromColor(Colors.red))]),
      );
    });

    testWidgets('a fully transparent fill is still hit', (tester) async {
      await expectSameHits(
        tester,
        Container(width: 100, height: 100, color: const Color(0x00000000)),
        const DesignRectangle(width: 100, height: 100, fill: [.solid(HexColor(0x000000, opacity: 0))]),
      );
    });

    testWidgets('a circle is hit only inside the circle', (tester) async {
      await expectSameHits(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(color: Colors.red, borderRadius: .circular(50)),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .all(50)),
          fill: [.solid(.fromColor(Colors.red))],
        ),
      );
    });

    testWidgets('each corner uses its own radius', (tester) async {
      await expectSameHits(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: const BoxDecoration(
            color: Colors.red,
            borderRadius: .only(topLeft: .circular(40), bottomRight: .circular(20)),
          ),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .only(topLeft: 40, bottomRight: 20)),
          fill: [.solid(.fromColor(Colors.red))],
        ),
      );
    });

    testWidgets('a stroke alone is hit inside the outline', (tester) async {
      await expectSameHits(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            borderRadius: .circular(30),
            border: .all(color: Colors.green, width: 4),
          ),
        ),
        DesignRectangle(
          width: 100,
          height: 100,
          appearance: const ShapeAppearance(cornerRadius: .all(30)),
          stroke: Stroke.color(.fromColor(Colors.green), weight: 4, position: .inside),
        ),
      );
    });

    testWidgets('a shadow alone is hit inside the outline, never on the shadow', (tester) async {
      await expectSameHits(
        tester,
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            borderRadius: .circular(30),
            boxShadow: const [BoxShadow(offset: Offset(8, 8), blurRadius: 6)],
          ),
        ),
        const DesignRectangle(
          width: 100,
          height: 100,
          appearance: ShapeAppearance(cornerRadius: .all(30)),
          effects: [DropShadow(x: 8, y: 8, blur: 6, color: HexColor(0x000000))],
        ),
      );
    });

    testWidgets('a smoothed corner is hit only inside its own outline', (tester) async {
      const CornerRadius radius = CornerRadius.all(30);
      final ui.Path outline = cornerPath(box, radius, 60);
      final List<Offset> inside = grid.where(outline.contains).toList();
      expect(
        inside,
        isNot(grid.where(radius.toRRect(box).contains).toList()),
        reason: 'the grid must tell a smoothed corner from a circular one',
      );
      expect(
        await hitsOf(
          tester,
          const DesignRectangle(
            width: 100,
            height: 100,
            appearance: ShapeAppearance(cornerRadius: radius, cornerSmoothing: 60),
            fill: [.solid(HexColor(0x000000))],
          ),
        ),
        inside,
      );
    });
  });
}
