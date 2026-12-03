import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show ShapeGeometry;
import 'package:design_widgets/src/blur_quality.dart';
import 'package:design_widgets/src/effect_plan.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:design_widgets/src/shape_paint_plan.dart';
import 'package:design_widgets/src/stroke_painting.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const ui.Rect _square = ui.Rect.fromLTWH(0, 0, 100, 100);
const HexColor _ink = HexColor(0x000000);
const HexColor _white = HexColor(0xFFFFFF);
const DesignEllipse _ring = DesignEllipse(arc: EllipseArc(ratio: 60));

ui.Offset _start(ui.PathMetric metric) => metric.getTangentForOffset(0)!.position;

Future<Pixels> _drawRingShadow(ui.Rect box, Fill fill, ShapeEffect effect, {Stroke? stroke}) {
  final ShapePaintPlan plan = ShapePaintPlan(
    geometry: _ring.geometryIn(box),
    stroke: stroke,
    effects: EffectPlan<ShapeEffect>(<ShapeEffect>[effect], layer: .rectangle),
    pixel: 1,
    pass: BlurPass.screen,
  );
  return drawingPixels(440, 160, (ui.Canvas canvas) {
    canvas.drawColor(const ui.Color(0xFFFFFFFF), .src);
    plan.paint(canvas, plan.fillsFor(<Fill>[fill]));
  });
}

void main() {
  setUpAll(DesignShaders.load);

  test('a whole ellipse starts at the right midpoint and travels clockwise in every box', () {
    for (final ui.Rect box in <ui.Rect>[
      _square,
      const ui.Rect.fromLTWH(0, 0, 160, 60),
      const ui.Rect.fromLTWH(0, 0, 61.5, 33.25),
    ]) {
      final ShapeGeometry shape = const DesignEllipse().geometryIn(box);
      final ui.PathMetric metric = shape.closedOutline!.computeMetrics().single;
      expect(_start(metric), box.centerRight);
      expect(metric.getTangentForOffset(0)!.vector, const ui.Offset(0, 1));
      expect(shape.closedOutline!.getBounds(), box);
    }
  });

  test('a negative sweep runs above the start and closes across the end', () {
    final ShapeGeometry shape = const DesignEllipse(arc: EllipseArc(sweep: -30, ratio: 40)).geometryIn(_square);
    final ui.PathMetric outline = shape.closedOutline!.computeMetrics().single;
    expect(_start(outline), const ui.Offset(100, 50));
    expect(outline.getTangentForOffset(0)!.vector, const ui.Offset(0, -1));
    expect(shape.contains(const ui.Offset(80, 23)), isTrue);
    expect(shape.contains(const ui.Offset(80, 77)), isFalse);
    expect(shape.contains(const ui.Offset(54, 46)), isFalse);
  });

  test('a whole ring has opposite contours and a center that misses', () {
    final ShapeGeometry ring = const DesignEllipse(arc: EllipseArc(start: -45, sweep: 135, ratio: 40))
        .geometryIn(_square);
    final List<ui.PathMetric> outlines = ring.closedOutline!.computeMetrics().toList();
    expect(outlines.map(_start), const <ui.Offset>[ui.Offset(100, 50), ui.Offset(30, 50)]);
    expect(ring.contains(_square.center), isFalse);
    expect(ring.contains(const ui.Offset(82, 50)), isTrue);
  });

  test('a ring shadow grows its hole by the same ratio as its box', () {
    final ShapeGeometry ring = _ring.geometryIn(const ui.Rect.fromLTWH(0, 0, 120, 90));
    final ui.Path spread = ring.outlineAt(4);
    expect(spread.getBounds(), const ui.Rect.fromLTRB(-4, -4, 124, 94));
    expect(spread.contains(const ui.Offset(98.25, 45)), isFalse);
    expect(spread.contains(const ui.Offset(98.5, 45)), isTrue);
    expect(spread.contains(const ui.Offset(60, 74.25)), isFalse);
    expect(spread.contains(const ui.Offset(60, 74.5)), isTrue);
  });

  for (final (String name, double distance, ui.Offset firstPoint) in <(String, double, ui.Offset)>[
    ('grows the corner radius', 4, const ui.Offset(133.351, 13.8789)),
    ('shrinks the corner radius', -3, const ui.Offset(132.053, 16.6075)),
    ('clamps the corner radius to zero', -12, const ui.Offset(128.083, 21.66548)),
  ]) {
    test('spread $distance on a rounded arc $name', () {
      final ShapeGeometry arc = const DesignEllipse(
        appearance: VectorAppearance(cornerRadius: 8),
        arc: EllipseArc(start: -45, sweep: 45.83333333333333, ratio: 40),
      ).geometryIn(const ui.Rect.fromLTWH(0, 0, 160, 90));
      final ui.Offset start = _start(arc.outlineAt(distance).computeMetrics().single);
      expect(start.dx, closeTo(firstPoint.dx, 0.001));
      expect(start.dy, closeTo(firstPoint.dy, 0.001));
    });
  }

  test('a ring drop shadow adds the outside stroke width to the spread', () async {
    final Pixels pixels = await _drawRingShadow(
      const ui.Rect.fromLTWH(20, 35, 120, 90),
      const Fill.solid(_white),
      const DropShadow(x: 220, y: 0, blur: 0, spread: 4, color: _ink),
      stroke: const Stroke.color(_white, weight: 5, position: .outside),
    );
    expect(pixels.pixelAt(232, 80), const <int>[0, 0, 0, 255]);
    expect(pixels.pixelAt(340, 80), const <int>[255, 255, 255, 255]);
    expect(pixels.pixelAt(343, 80), const <int>[0, 0, 0, 255]);
  });

  test('positive inner spread darkens the outer curve of a ring and leaves its inner edge clear', () async {
    final Pixels pixels = await _drawRingShadow(
      const ui.Rect.fromLTWH(30, 25, 120, 90),
      const Fill.solid(HexColor(0x8C80F0)),
      const InnerShadow(x: 0, y: 0, blur: 0, spread: 3, color: _ink),
    );
    expect(pixels.pixelAt(128, 69), const <int>[140, 128, 240, 255]);
    expect(pixels.pixelAt(124, 69), const <int>[255, 255, 255, 255]);
    expect(pixels.pixelAt(148, 69), const <int>[0, 0, 0, 255]);
  });

  test('a ring with negative inner spread and zero blur and offset keeps its fill', () async {
    final Pixels pixels = await _drawRingShadow(
      const ui.Rect.fromLTWH(30, 25, 120, 90),
      const Fill.solid(HexColor(0x8C80F0)),
      const InnerShadow(x: 0, y: 0, blur: 0, spread: -6, color: _ink),
    );
    const List<int> fill = <int>[140, 128, 240, 255];
    expect(pixels.pixelAt(128, 69), fill, reason: 'inside the fill next to the opening');
    expect(pixels.pixelAt(148, 69), fill, reason: 'inside the fill next to the outer edge');
    expect(pixels.pixelAt(124, 69), const <int>[255, 255, 255, 255], reason: 'in the opening');
  });

  test('zero sweep and a ratio of 100 percent have no outline', () {
    for (final EllipseArc arc in <EllipseArc>[
      const EllipseArc(sweep: 0, ratio: 40),
      const EllipseArc(sweep: 25, ratio: 100),
      const EllipseArc(ratio: 100),
    ]) {
      final ShapeGeometry shape = DesignEllipse(arc: arc).geometryIn(_square);
      expect(shape.fillRegions, isEmpty);
      expect(shape.strokeContours, isEmpty);
    }
  });

  test('rounding displaces an arc end and caps the drawn radius', () {
    ui.Offset start(double radius, [int smoothing = 0]) => _start(
      DesignEllipse(
        appearance: VectorAppearance(cornerRadius: radius, cornerSmoothing: smoothing),
        arc: const EllipseArc(start: -45, sweep: 25, ratio: 40),
      ).geometryIn(_square).closedOutline!.computeMetrics().single,
    );

    for (final (double radius, int smoothing, ui.Offset point) in <(double, int, ui.Offset)>[
      (2, 0, const ui.Offset(83.9411, 16.0589)),
      (8, 0, const ui.Offset(79.6985, 20.3015)),
      (20, 0, const ui.Offset(74.7487, 25.2513)),
      (10000, 0, const ui.Offset(74.7487, 25.2513)),
      (8, 60, const ui.Offset(76.3044, 23.6956)),
    ]) {
      expect((start(radius, smoothing) - point).distance, lessThan(0.001));
    }
  });

  for (final (StrokePosition position, int width) in <(StrokePosition, int)>[
    (.inside, 100),
    (.center, 104),
    (.outside, 108),
  ]) {
    test('a weight-four ${position.name} stroke has a width of $width', () async {
      final ShapeGeometry shape = const DesignEllipse().geometryIn(_square);
      final StrokeBand band = shape.closedBand(Stroke.color(_ink, weight: 4, position: position))!;
      final Pixels pixels = await drawingPixels(120, 120, (ui.Canvas canvas) {
        canvas.translate(10, 10);
        strokeBandCommand(band, ui.Paint()).draw(canvas);
      });
      expect(pixels.pixelAt((120 - width) ~/ 2, 60)[3], greaterThan(127));
      expect(pixels.pixelAt((120 - width) ~/ 2 - 1, 60)[3], 0);
      expect(pixels.pixelAt(60, 60)[3], 0);
    });
  }

  test('the right midpoint has a half-dash and then a gap toward the top', () async {
    final ShapeGeometry shape = const DesignEllipse().geometryIn(_square);
    final StrokeBand band = shape.closedBand(
      const Stroke(
        fill: <Fill>[.solid(_ink)],
        weight: 4,
        position: .center,
        settings: .basic(style: .dashed(dash: 7, gap: 5)),
      ),
    )!;
    final Pixels pixels = await drawingPixels(120, 120, (ui.Canvas canvas) {
      canvas.translate(10, 10);
      strokeBandCommand(band, ui.Paint()).draw(canvas);
    });
    expect(pixels.pixelAt(110, 59)[3], 255);
    expect(pixels.pixelAt(109, 54)[3], 0);
    expect(pixels.pixelAt(109, 50)[3], 255);
  });

  testWidgets('ring glass uses coverage and leaves the hole clear', (WidgetTester tester) async {
    final int maps = debugRenderWorkCounts.glassHeightMaps;
    final Pixels pixels = await captureWidget(
      tester,
      DesignBackdrop(
        below: const ColoredBox(color: ui.Color(0xFF80C0FF)),
        child: const DesignEllipse(
          arc: EllipseArc(ratio: 40),
          effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0)],
        ),
      ),
      size: const ui.Size(100, 100),
    );
    expect(pixels.pixelAt(50, 50), const <int>[128, 192, 255, 255]);
    expect(pixels.pixelAt(80, 50), const <int>[127, 191, 254, 255]);
    expect(debugRenderWorkCounts.glassHeightMaps - maps, 1);
  });
}
