import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DesignRectangle', () {
    testWidgets('takes its explicit size', (tester) async {
      await tester.pumpWidget(const Center(child: DesignRectangle(layout: ShapeLayout(width: 326, height: 157))));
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
            layout: ShapeLayout(width: 326, height: 157),
            appearance: ShapeAppearance(cornerRadius: .all(22)),
            fill: [
              .solid(HexColor(0xE7EEFF)),
              .linearGradient(
                stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000, opacity: 0))],
              ),
            ],
            stroke: Stroke(fill: [.solid(HexColor(0x3B5BDB))], weight: 4, align: .outside),
            effects: [
              DropShadow(position: Position(y: 2), blur: 5, color: HexColor(0x000000, opacity: 20)),
              InnerShadow(blur: 9, spread: 2, color: HexColor(0x5C090A)),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('smoothing paints a different shape than none', (tester) async {
      Future<ByteData> render(int smoothing) async {
        const Key boundary = Key('boundary');
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: boundary,
              child: DesignRectangle(
                layout: const ShapeLayout(width: 120, height: 120),
                appearance: ShapeAppearance(cornerRadius: const .all(30), cornerSmoothing: smoothing),
                fill: const [.solid(HexColor(0x000000))],
              ),
            ),
          ),
        );
        final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        late ByteData pixels;
        await tester.runAsync(() async {
          final ui.Image image = await render.toImage();
          pixels = (await image.toByteData())!;
          image.dispose();
        });
        return pixels;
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
        const Key boundary = Key('boundary');
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: boundary,
              child: Padding(
                padding: const .all(20),
                child: DesignRectangle(
                  layout: const ShapeLayout(width: 40, height: 40),
                  fill: const [.solid(HexColor(0xFFFFFF))],
                  effects: effects,
                ),
              ),
            ),
          ),
        );
        final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        late ByteData pixels;
        await tester.runAsync(() async {
          final ui.Image image = await render.toImage();
          pixels = (await image.toByteData())!;
          image.dispose();
        });
        // Where both shadows fall, past the box: at (65, 65) of the 80-wide capture.
        final int at = (65 * 80 + 65) * 4;
        return pixels.buffer.asUint8List(at, 4);
      }

      const DropShadow red = DropShadow(position: Position(x: 10, y: 10), color: HexColor(0xFF0000));
      const DropShadow blue = DropShadow(position: Position(x: 14, y: 14), color: HexColor(0x0000FF));
      expect(await overlap(const <ShapeEffect>[red, blue]), <int>[255, 0, 0, 255]);
      expect(await overlap(const <ShapeEffect>[blue, red]), <int>[0, 0, 255, 255]);
    });

    testWidgets('a stroke paints over inner shadows', (tester) async {
      const Key boundary = Key('boundary');
      await tester.pumpWidget(
        const Center(
          child: RepaintBoundary(
            key: boundary,
            child: DesignRectangle(
              layout: ShapeLayout(width: 100, height: 100),
              fill: [.solid(HexColor(0xFFFFFF))],
              stroke: Stroke(fill: [.solid(HexColor(0xFF0000))], weight: 10, align: .inside),
              effects: [InnerShadow(spread: 30, color: HexColor(0x000000))],
            ),
          ),
        ),
      );
      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late ByteData pixels;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        pixels = (await image.toByteData())!;
        image.dispose();
      });
      List<int> at(int x, int y) => pixels.buffer.asUint8List((y * 100 + x) * 4, 4);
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

      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late ByteData pixels;
      late int imageWidth;
      // toImage runs on the engine, so it needs real async, not fake time.
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        imageWidth = image.width;
        pixels = (await image.toByteData())!;
        image.dispose();
      });
      int pixelAt(int x, int y) => pixels.getUint32((y * imageWidth + x) * 4);
      expect(pixelAt(290, 20), pixelAt(10, 20), reason: 'right edge must be filled');
    });

    testWidgets('an opaque gradient stroke hides the fill edge, as a solid one does', (tester) async {
      const Key boundary = Key('boundary');
      Future<Uint8List> render(List<Fill> fill) async {
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: boundary,
              child: DesignRectangle(
                layout: const ShapeLayout(width: 100, height: 100),
                appearance: const ShapeAppearance(cornerRadius: .all(20)),
                fill: fill,
                stroke: const Stroke(
                  fill: [
                    .linearGradient(
                      stops: [GradientStop(0, HexColor(0x00FF00)), GradientStop(100, HexColor(0x00FF00))],
                    ),
                  ],
                  weight: 4,
                  align: .inside,
                ),
              ),
            ),
          ),
        );
        final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        late Uint8List bytes;
        await tester.runAsync(() async {
          final ui.Image image = await render.toImage();
          bytes = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
        });
        return bytes;
      }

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
      const Key boundary = Key('boundary');
      await tester.pumpWidget(
        const Center(
          child: RepaintBoundary(
            key: boundary,
            child: DesignRectangle(
              layout: ShapeLayout(width: 320, height: 200),
              appearance: ShapeAppearance(cornerRadius: .all(24)),
              fill: [.solid(HexColor(0xE7EEFF))],
              stroke: Stroke(fill: [.solid(HexColor(0x3366CC))], weight: 60, align: .inside),
            ),
          ),
        ),
      );
      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late ByteData pixels;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        pixels = (await image.toByteData())!;
        image.dispose();
      });
      int pixelAt(int x, int y) => pixels.getUint32((y * 320 + x) * 4);
      expect(pixelAt(1, 1), 0, reason: 'outside the round corner');
      expect(pixelAt(59, 59), 0x3366CCFF, reason: 'stroke, up to the square inner corner');
      expect(pixelAt(60, 60), 0xE7EEFFFF, reason: 'fill, past it');
    });

    testWidgets('an outside stroke keeps a sharp corner sharp', (tester) async {
      const Key boundary = Key('boundary');
      await tester.pumpWidget(
        const Center(
          child: RepaintBoundary(
            key: boundary,
            child: Padding(
              padding: .all(16),
              child: DesignRectangle(
                layout: ShapeLayout(width: 320, height: 200),
                fill: [.solid(HexColor(0xE7EEFF))],
                stroke: Stroke(fill: [.solid(HexColor(0x3366CC))], weight: 16, align: .outside),
              ),
            ),
          ),
        ),
      );
      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late ByteData pixels;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        pixels = (await image.toByteData())!;
        image.dispose();
      });
      expect(pixels.getUint32(0), 0x3366CCFF, reason: 'the very corner is stroke');
    });

    testWidgets('repaints when configuration changes', (tester) async {
      Future<void> pump(HexColor color) => tester.pumpWidget(
        Center(
          child: DesignRectangle(layout: const ShapeLayout(width: 10, height: 10), fill: [.solid(color)]),
        ),
      );
      await pump(const HexColor(0xFF0000));
      final RenderObject render = tester.renderObject(find.byType(DesignRectangle));
      await pump(const HexColor(0x00FF00));
      expect(render.debugNeedsPaint, isFalse);
      await pump(const HexColor(0x00FF00));
      expect(tester.takeException(), isNull);
    });
  });

  group('layer opacity', () {
    Future<List<int> Function(int, int)> capture(WidgetTester tester, Widget widget) async {
      const Key boundary = Key('opacity');
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(key: boundary, child: widget),
        ),
      );
      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late Uint8List rgba;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        rgba = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      final int w = render.size.width.toInt();
      return (int x, int y) => rgba.sublist((y * w + x) * 4, (y * w + x) * 4 + 4);
    }

    testWidgets('fades the layer as one: its fill doesn\'t show through its stroke', (tester) async {
      final List<int> Function(int, int) at = await capture(
        tester,
        const Padding(
          padding: EdgeInsets.all(10),
          child: DesignRectangle(
            layout: ShapeLayout(width: 60, height: 60),
            appearance: ShapeAppearance(opacity: 50),
            fill: [.solid(HexColor(0xFF0000))],
            stroke: Stroke(fill: [.solid(HexColor(0x0000FF))], weight: 8, align: .center),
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
          const DesignRectangle(layout: ShapeLayout(width: 20, height: 20), fill: [.solid(HexColor(0xFF0000))]),
          DesignRectangle(
            layout: const ShapeLayout(width: 20, height: 20),
            appearance: appearance,
            fill: const [.solid(HexColor(0x808080))],
          ),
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
          layout: ShapeLayout(width: 20, height: 20),
          appearance: ShapeAppearance(opacity: 0),
          fill: [.solid(HexColor(0xFF0000))],
          effects: [DropShadow(color: HexColor(0x000000))],
        ),
      );
      expect(at(10, 10), <int>[0, 0, 0, 0]);
    });
  });

  // ignore_for_file: sized_box_for_whitespace
  group('parity with Container', () {
    Future<(Size, Uint8List)> capture(WidgetTester tester, Widget widget, {TextDirection textDirection = .ltr}) async {
      const Key boundary = Key('parity');
      await tester.pumpWidget(
        Directionality(
          textDirection: textDirection,
          child: Center(
            child: RepaintBoundary(key: boundary, child: widget),
          ),
        ),
      );
      final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      late Uint8List bytes;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        bytes = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      return (render.size, bytes);
    }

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
          layout: ShapeLayout(width: 100, height: 60),
          appearance: ShapeAppearance(opacity: 50),
          fill: [.solid(HexColor(0x3366CC))],
        ),
      );
    });

    testWidgets('width only', (tester) async {
      await expectIdentical(tester, Container(width: 100), const DesignRectangle(layout: ShapeLayout(width: 100)));
    });

    testWidgets('height only', (tester) async {
      await expectIdentical(tester, Container(height: 100), const DesignRectangle(layout: ShapeLayout(height: 100)));
    });

    testWidgets('width and height', (tester) async {
      await expectIdentical(
        tester,
        Container(width: 100, height: 100),
        const DesignRectangle(layout: ShapeLayout(width: 100, height: 100)),
      );
    });

    testWidgets('width, height and color', (tester) async {
      await expectIdentical(
        tester,
        Container(width: 100, height: 100, color: Colors.red),
        DesignRectangle(layout: const ShapeLayout(width: 100, height: 100), fill: [.solid(.fromColor(Colors.red))]),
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
          layout: const ShapeLayout(width: 100, height: 100),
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
      layout: const ShapeLayout(width: 100, height: 100),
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
          layout: const ShapeLayout(width: 100, height: 100),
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
          layout: ShapeLayout(width: 200, height: 100),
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
      DesignRectangle box(Fill fill) =>
          DesignRectangle(layout: const ShapeLayout(width: 100, height: 100), fill: [fill]);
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

    testWidgets('collinear radial handles paint the last stop', (tester) async {
      final (Size size, Uint8List pixels) = await capture(
        tester,
        const DesignRectangle(
          layout: ShapeLayout(width: 100, height: 100),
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
          layout: const ShapeLayout(width: 100, height: 100),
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
            layout: const ShapeLayout(width: 100, height: 100),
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
          layout: const ShapeLayout(width: 100, height: 100),
          appearance: const ShapeAppearance(cornerRadius: .all(20)),
          fill: [.solid(.fromColor(Colors.red))],
          stroke: Stroke(fill: [.solid(.fromColor(Colors.green))], weight: 4, align: .inside),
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
                layout: const ShapeLayout(width: 60, height: 40),
                appearance: ShapeAppearance(cornerRadius: .all(radius)),
                fill: const [.solid(HexColor(0xE7EEFF))],
                effects: const [
                  DropShadow(position: Position(y: 2), blur: 2.3548 * sigma, color: HexColor(0x000000, opacity: 20)),
                ],
              ),
            ),
          );
        }
      } finally {
        debugDisableShadows = true;
      }
    });

    testWidgets('an opaque color, as Container and ColoredBox paint it', (tester) async {
      const DesignRectangle box = DesignRectangle(
        layout: ShapeLayout(width: 326, height: 157),
        fill: [.solid(HexColor(0xE7EEFF))],
      );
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
            DesignRectangle(
              layout: const ShapeLayout(width: 40, height: 20),
              fill: [.solid(HexColor(hex, opacity: opacity))],
            ),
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
            layout: const ShapeLayout(width: 40, height: 20),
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
            layout: const ShapeLayout(width: 100, height: 100),
            appearance: ShapeAppearance(cornerRadius: .all(radius)),
            fill: const [.solid(HexColor(0xD46060))],
            stroke: const Stroke(fill: [.solid(HexColor(0x3366CC, opacity: 50))], weight: 4, align: .inside),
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
      await expectSameHits(
        tester,
        Container(width: 100, height: 100),
        const DesignRectangle(layout: ShapeLayout(width: 100, height: 100)),
      );
    });

    testWidgets('a fill is hit across a square box', (tester) async {
      await expectSameHits(
        tester,
        Container(width: 100, height: 100, color: Colors.red),
        DesignRectangle(layout: const ShapeLayout(width: 100, height: 100), fill: [.solid(.fromColor(Colors.red))]),
      );
    });

    testWidgets('a fully transparent fill is still hit', (tester) async {
      await expectSameHits(
        tester,
        Container(width: 100, height: 100, color: const Color(0x00000000)),
        const DesignRectangle(
          layout: ShapeLayout(width: 100, height: 100),
          fill: [.solid(HexColor(0x000000, opacity: 0))],
        ),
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
          layout: const ShapeLayout(width: 100, height: 100),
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
          layout: const ShapeLayout(width: 100, height: 100),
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
          layout: const ShapeLayout(width: 100, height: 100),
          appearance: const ShapeAppearance(cornerRadius: .all(30)),
          stroke: Stroke(fill: [.solid(.fromColor(Colors.green))], weight: 4, align: .inside),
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
          layout: ShapeLayout(width: 100, height: 100),
          appearance: ShapeAppearance(cornerRadius: .all(30)),
          effects: [DropShadow(position: Position(x: 8, y: 8), blur: 6, color: HexColor(0x000000))],
        ),
      );
    });

    testWidgets('a smoothed corner is hit only inside its own outline', (tester) async {
      const CornerRadius radius = CornerRadius.all(30);
      final ui.Path outline = buildCornerPath(box, radius, 60);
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
            layout: ShapeLayout(width: 100, height: 100),
            appearance: ShapeAppearance(cornerRadius: radius, cornerSmoothing: 60),
            fill: [.solid(HexColor(0x000000))],
          ),
        ),
        inside,
      );
    });
  });
}
