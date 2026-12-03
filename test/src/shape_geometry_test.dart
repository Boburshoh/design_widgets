import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show StrokeRendering;
import 'package:design_widgets/src/blur_quality.dart';
import 'package:design_widgets/src/draw_commands.dart';
import 'package:design_widgets/src/effect_plan.dart';
import 'package:design_widgets/src/rectangle_geometry.dart';
import 'package:design_widgets/src/render_design_shape.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:design_widgets/src/shape_geometry.dart';
import 'package:design_widgets/src/shape_paint_plan.dart';
import 'package:design_widgets/src/sided_outline.dart' show SidedOutline;
import 'package:design_widgets/src/stroke_painting.dart';
import 'package:flutter/foundation.dart' show ByteData, DebugPrintCallback, debugPrint;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// [path]'s bounds, how many contours it has and how long they are together, to two places: enough to tell its
/// shape. The expected values below were taken from the rectangle's paint plan as it was before its geometry was
/// taken apart from it.
String _measured(ui.Path path) {
  final ui.Rect b = path.getBounds();
  double length = 0;
  int contours = 0;
  for (final ui.PathMetric metric in path.computeMetrics()) {
    length += metric.length;
    contours++;
  }
  String r(double v) => v.toStringAsFixed(2);
  return '(${r(b.left)}, ${r(b.top)}, ${r(b.right)}, ${r(b.bottom)}), $contours, ${r(length)}';
}

const ui.Rect _box = ui.Rect.fromLTWH(0, 0, 60, 40);
const CornerRadius _round = CornerRadius.all(10);
const HexColor _blue = HexColor(0x2050E0);

RectangleGeometry _rectangle({CornerRadius corners = _round, int smoothing = 0}) =>
    RectangleGeometry(_box, cornerRadius: corners, cornerSmoothing: smoothing);

/// A shape of no sides or corners of its own: a diamond across its box.
final class _Diamond extends ShapeGeometry {
  _Diamond(super.box);

  @override
  late final List<ui.Path> fillRegions = <ui.Path>[outlineAt(0)];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[ShapeContour(path: fillRegions.single, closed: true)];

  @override
  ui.Path outlineAt(double distance) {
    final ui.Rect r = box.inflate(distance);
    return ui.Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.center.dx, r.bottom)
      ..lineTo(r.left, r.center.dy)
      ..close();
  }
}

const Glass _glass = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0);

final class _GlassDiamond extends LeafRenderObjectWidget {
  const _GlassDiamond();

  @override
  _RenderGlassDiamond createRenderObject(BuildContext context) => _RenderGlassDiamond();
}

final class _RenderGlassDiamond extends RenderDesignShape<GroupAppearance> {
  _RenderGlassDiamond()
    : super(
        appearance: const GroupAppearance(),
        fill: const <Fill>[],
        stroke: null,
        effects: const <ShapeEffect>[_glass],
        effectLayer: .rectangle,
      );

  @override
  ShapeGeometry geometryIn(ui.Rect box) => _Diamond(box);
}

final class _SquareAndLine extends ShapeGeometry {
  _SquareAndLine() : super(_box);

  @override
  late final List<ui.Path> fillRegions = <ui.Path>[outlineAt(0)];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[
    ShapeContour(path: fillRegions.single, closed: true),
    ShapeContour(
      path: ui.Path()
        ..moveTo(40, 14)
        ..lineTo(55, 14)
        ..lineTo(55, 28),
      closed: false,
    ),
  ];

  @override
  ui.Path outlineAt(double distance) => ui.Path()..addRect(const ui.Rect.fromLTRB(10, 10, 30, 30).inflate(distance));
}

final class _TestContours extends ShapeGeometry {
  _TestContours(this.strokeContours, {this.fillRegions = const <ui.Path>[]}) : super(_box);

  @override
  final List<ui.Path> fillRegions;

  @override
  final List<ShapeContour> strokeContours;

  @override
  ui.Path outlineAt(double distance) => closedOutline ?? closedStrokeOutline!;
}

Future<ByteData> _mixedPixels(StrokePosition position) async {
  const HexColor red = HexColor(0xFF0000);
  final ShapePaintPlan plan = ShapePaintPlan(
    geometry: _SquareAndLine(),
    stroke: Stroke.color(red, position: position, weight: 4),
    effects: EffectPlan<ShapeEffect>(const <ShapeEffect>[], layer: .rectangle),
    pixel: 1,
    pass: BlurPass.screen,
  );
  final Pixels pixels = await drawingPixels(
    60,
    40,
    (ui.Canvas canvas) => plan.paint(canvas, plan.fillsFor(const <Fill>[.solid(_blue)])),
    premultiplied: true,
  );
  return ByteData.sublistView(pixels.rgba);
}

int _pixel(ByteData pixels, int x, int y) => pixels.getUint32((y * 60 + x) * 4);

void main() {
  setUpAll(DesignShaders.load);

  testWidgets('diamond glass uses coverage and rectangle glass keeps its pixels and work', (tester) async {
    const ui.Color below = ui.Color(0xFF80C0FF);
    const List<int> unglazed = <int>[128, 192, 255, 255];
    const List<int> glazed = <int>[127, 191, 254, 255];
    Future<Pixels> draw(Widget shape) => captureWidget(
      tester,
      DesignBackdrop(
        below: const ColoredBox(color: below),
        child: Padding(padding: const EdgeInsets.all(10), child: shape),
      ),
      size: const ui.Size(80, 60),
    );
    final RenderWorkCounts counts = debugRenderWorkCounts;
    (int, int, int, int, int) work() => (
      counts.shapeGeometries,
      counts.shapePlans,
      counts.glassCaptures,
      counts.glassFrostPasses,
      counts.glassHeightMaps,
    );
    (int, int, int, int, int) since((int, int, int, int, int) before) {
      final (a, b, c, d, e) = work();
      final (x, y, z, u, v) = before;
      return (a - x, b - y, c - z, d - u, e - v);
    }

    final rectangleBefore = work();
    final Pixels rectangle = await draw(const DesignRectangle(effects: <ShapeEffect>[_glass]));
    for (int y = 0; y < rectangle.height; y++) {
      for (int x = 0; x < rectangle.width; x++) {
        final bool inside = x >= 10 && x < 70 && y >= 10 && y < 50;
        expect(rectangle.pixelAt(x, y), inside ? glazed : unglazed, reason: 'rectangle pixel at ($x, $y)');
      }
    }
    expect(since(rectangleBefore), (1, 1, 4, 8, 0));

    final diamondBefore = work();
    final Pixels diamond = await draw(const _GlassDiamond());
    final diamondWork = since(diamondBefore);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(diamond.pixelAt(40, 30), glazed);
    expect(diamond.pixelAt(12, 12), unglazed);
    expect(diamondWork, (1, 1, 4, 8, 1), reason: 'the diamond builds one height map and coverage mask');
  });

  test('fills each region by its winding and strokes both contours, centering the open stroke', () async {
    final _TestContours regions = _TestContours(
      const <ShapeContour>[],
      fillRegions: <ui.Path>[
        ui.Path()..addRect(const ui.Rect.fromLTRB(4, 4, 20, 20)),
        ui.Path()
          ..fillType = .evenOdd
          ..addRect(const ui.Rect.fromLTRB(25, 4, 55, 35))
          ..addRect(const ui.Rect.fromLTRB(31, 10, 49, 29)),
      ],
    );
    expect(regions.contains(const ui.Offset(8, 8)), isTrue);
    expect(regions.contains(const ui.Offset(27, 8)), isTrue);
    expect(regions.contains(const ui.Offset(40, 20)), isFalse, reason: 'the even-odd region keeps its hole');
    expect(regions.closedStrokeOutline, isNull);

    final DebugPrintCallback saved = debugPrint;
    final List<String> reports = <String>[];
    effectReports.forget();
    debugPrint = (String? message, {int? wrapWidth}) => reports.add(message!);
    try {
      for (final StrokePosition position in <StrokePosition>[.center, .inside, .inside]) {
        final ByteData pixels = await _mixedPixels(position);
        expect(_pixel(pixels, 20, 20), 0x2050E0FF, reason: 'the closed square fills');
        expect(_pixel(pixels, 52, 18), 0, reason: 'the open contour does not fill');
        expect(_pixel(pixels, 10, 20), 0xFF0000FF, reason: 'the square is stroked');
        expect((_pixel(pixels, 46, 12), _pixel(pixels, 46, 15)), (0xFF0000FF, 0xFF0000FF));
        expect(_pixel(pixels, 46, 16), 0, reason: 'the open stroke is centered');
        expect(_pixel(pixels, 8, 20), position == .center ? 0xFF0000FF : 0);
      }
      expect(reports.where((String report) => report.contains('inside stroke')), <String>[
        'DesignRectangle: an inside stroke on an open outline is drawn on the middle.',
      ]);
    } finally {
      debugPrint = saved;
      effectReports.forget();
    }
  });

  group('a rectangle\'s outline', () {
    test('moved out and in, each round corner with it, as the old plan grew it', () {
      final Map<String, RectangleGeometry> shapes = <String, RectangleGeometry>{
        'round': _rectangle(),
        'smooth': _rectangle(corners: const CornerRadius.all(12), smoothing: 60),
        'sharp': _rectangle(corners: .zero),
        'mixed': _rectangle(corners: const CornerRadius.only(topLeft: 14, bottomRight: 5)),
      };
      final Map<String, List<String>> expected = <String, List<String>>{
        'round': <String>[
          '(0.00, 0.00, 60.00, 40.00), 1, 182.43',
          '(-4.00, -4.00, 64.00, 44.00), 1, 207.40',
          '(3.00, 3.00, 57.00, 37.00), 1, 163.70',
        ],
        'smooth': <String>[
          '(0.00, 0.00, 60.00, 40.00), 1, 178.36',
          '(-4.00, -4.00, 64.00, 44.00), 1, 203.78',
          '(3.00, 3.00, 57.00, 37.00), 1, 159.77',
        ],
        'sharp': <String>[
          '(0.00, 0.00, 60.00, 40.00), 1, 200.00',
          '(-4.00, -4.00, 64.00, 44.00), 1, 232.00',
          '(3.00, 3.00, 57.00, 37.00), 1, 176.00',
        ],
        'mixed': <String>[
          '(0.00, 0.00, 60.00, 40.00), 1, 191.50',
          '(-4.00, -4.00, 64.00, 44.00), 1, 220.14',
          '(3.00, 3.00, 57.00, 37.00), 1, 170.00',
        ],
      };
      for (final MapEntry<String, RectangleGeometry> shape in shapes.entries) {
        expect(
          <String>[
            for (final double d in <double>[0, 4, -3]) _measured(shape.value.outlineAt(d)),
          ],
          expected[shape.key],
          reason: shape.key,
        );
        expect(_measured(shape.value.closedOutline!), expected[shape.key]!.first, reason: shape.key);
      }
    });

    test('moved side by side, as a stroke whose sides differ', () {
      const ({double top, double right, double bottom, double left}) by = (top: 4, right: 2, bottom: 0, left: 1);
      expect(
        _measured(_rectangle().sidedOutline.outlineBySides(by, .miter)),
        '(-1.00, -4.00, 62.00, 40.00), 1, 193.79',
      );
      final SidedOutline sharp = _rectangle(corners: .zero).sidedOutline;
      expect(_measured(sharp.outlineBySides(by, .miter)), '(-1.00, -4.00, 62.00, 40.00), 1, 214.00');
      expect(_measured(sharp.outlineBySides(by, .bevel)), '(-1.00, -4.00, 62.00, 40.00), 1, 211.60');
      expect(_measured(sharp.outlineBySides(by, .round)), '(-1.00, -4.00, 62.00, 40.00), 1, 211.94');
      expect(_measured(sharp.outlineBySides(by, .miter, bevel: true)), '(-1.00, -4.00, 62.00, 40.00), 1, 211.60');
      expect(
        _measured(_rectangle().outlineBySides((top: -4, right: -2, bottom: 0, left: -1), .miter)),
        '(1.00, 4.00, 58.00, 40.00), 1, 171.59',
      );
    });

    test('an inset that collapses the shorter side leaves no outline', () {
      final RectangleGeometry rounded = _rectangle();
      final RectangleGeometry smooth = _rectangle(corners: const CornerRadius.all(30), smoothing: 60);
      for (final RectangleGeometry shape in <RectangleGeometry>[rounded, smooth]) {
        expect(shape.outlineAt(-19).getBounds().isEmpty, isFalse);
        expect(shape.outlineAt(-20).getBounds().isEmpty, isTrue);
        expect(shape.outlineAt(-21).getBounds().isEmpty, isTrue);
      }
    });

    test('is a rounded rect while its corners aren\'t smoothed, so a glass needs no clip', () {
      expect(_rectangle().roundedBox.roundedBoxAt(2), ui.RRect.fromLTRBR(-2, -2, 62, 42, const ui.Radius.circular(12)));
      expect(_rectangle(smoothing: 60).roundedBox.roundedBoxAt(0), isNull);
      expect(_rectangle().roundedBox.glassClip, isNull);
      final RectangleGeometry smooth = _rectangle(smoothing: 60);
      expect(smooth.roundedBox.glassClip, same(smooth.closedOutline));
      expect(smooth.roundedBox.glassCorners, (radius: _round, smoothing: 60));
    });

    test('hits inside its corners only', () {
      expect(_rectangle().contains(const ui.Offset(30, 20)), isTrue);
      expect(_rectangle().contains(const ui.Offset(1, 1)), isFalse);
      expect(_rectangle(corners: .zero).contains(const ui.Offset(1, 1)), isTrue);
    });

    test('geometries of one box and corners are equal', () {
      expect(_rectangle(), _rectangle());
      expect(_rectangle().hashCode, _rectangle().hashCode);
      expect(_rectangle(), isNot(_rectangle(smoothing: 10)));
    });
  });

  group('a rectangle\'s stroke band, as the old plan drew it', () {
    test('a plain stroke on round corners is the ring between two rounded rects', () {
      final StrokeBand outside = _rectangle().closedBand(const Stroke.color(_blue, position: .outside, weight: 4))!;
      expect(outside, isA<RingBand>());
      expect((outside as RingBand).outer, ui.RRect.fromLTRBR(-4, -4, 64, 44, const ui.Radius.circular(14)));
      expect(outside.inner, ui.RRect.fromLTRBR(0, 0, 60, 40, const ui.Radius.circular(10)));
      final RingBand center =
          _rectangle().closedBand(const Stroke.color(_blue, position: .center, weight: 2))! as RingBand;
      expect(center.outer, ui.RRect.fromLTRBR(-1, -1, 61, 41, const ui.Radius.circular(11)));
      expect(center.inner, ui.RRect.fromLTRBR(1, 1, 59, 39, const ui.Radius.circular(9)));
    });

    test('a plain stroke on sharp corners is one rect along its middle', () {
      final StrokeBand band = _rectangle(corners: .zero)
          .closedBand(const Stroke.color(_blue, position: .inside, weight: 3))!;
      expect(band, isA<RectBand>());
      expect((band as RectBand).rect, const ui.Rect.fromLTRB(1.5, 1.5, 58.5, 38.5));
      expect(band.width, 3);
    });

    test('a stroke too thick for a hole fills the outer edge', () {
      final StrokeBand band = _rectangle().closedBand(const Stroke.color(_blue, position: .inside, weight: 30))!;
      expect(band, isA<FilledBand>());
      expect(_measured((band as FilledBand).path), '(0.00, 0.00, 60.00, 40.00), 1, 182.43');
      expect(band.clip, isNull);
    });

    test('smoothed corners stroke the outline twice as wide, cut to the stroke\'s side', () {
      final RectangleGeometry smooth = _rectangle(corners: const CornerRadius.all(12), smoothing: 60);
      final StrokedBand outside =
          smooth.closedBand(const Stroke.color(_blue, position: .outside, weight: 4))! as StrokedBand;
      expect(_measured(outside.path), '(0.00, 0.00, 60.00, 40.00), 1, 178.36');
      expect(outside.width, 8);
      expect(_measured(outside.clip!), '(-25.00, -25.00, 85.00, 65.00), 2, 578.36');
      final StrokedBand inside =
          smooth.closedBand(const Stroke.color(_blue, position: .inside, weight: 3))! as StrokedBand;
      expect(inside.width, 6);
      expect(inside.clip, same(smooth.closedOutline));
    });

    test('a dashed stroke strokes its dashes by its settings, cut to its side', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .outside,
        weight: 3,
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 6, gap: 4), dashCap: .round),
      );
      final StrokedBand band = _rectangle().closedBand(stroke)! as StrokedBand;
      expect(_measured(band.path), '(0.00, 0.00, 60.00, 40.00), 20, 109.25');
      expect(band.width, 6);
      expect(band.settings, stroke.drawnSettings);
      expect(_measured(band.clip!), '(-19.00, -19.00, 79.00, 59.00), 2, 534.43');
    });

    test('a stroke of a width profile fills its band', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .center,
        weight: 6,
        settings: StrokeSettings.basic(widthProfile: StrokeWidthProfile.eye),
      );
      final FilledBand band = _rectangle().closedBand(stroke)! as FilledBand;
      expect(_measured(band.path), '(-1.89, -2.05, 62.91, 43.00), 2, 390.80');
      expect(band.clip, isNull);
    });

    test('sides of their own weights fill the band between the edges moved side by side', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .outside,
        sides: StrokeSides(top: 4, left: 1, right: 2),
      );
      final FilledBand band = _rectangle().closedBand(stroke)! as FilledBand;
      expect(_measured(band.path), '(-1.00, -4.00, 62.00, 40.00), 2, 376.22');
    });

    test('dashed sides of their own weights are a rect for each side\'s dash, a cut stroke for each corner\'s', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .center,
        sides: StrokeSides(top: 4, right: 2, bottom: 1, left: 3),
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 5, gap: 3), dashCap: .square),
      );
      final DashParts parts = (_rectangle().closedBand(stroke)! as DashPartsBand).parts;
      expect(parts.rects, hasLength(20));
      expect(parts.arcs, hasLength(12));
      expect(parts.cap, DashCap.square);
    });

    test('a stroke of no weight paints nothing', () {
      expect(_rectangle().closedBand(const Stroke.color(_blue, position: .inside, weight: 0)), isNull);
    });
  });

  group('a shape of no sides or rounded box of its own', () {
    final _Diamond diamond = _Diamond(_box);

    test('an inset triangle draws its whole outside stroke', () async {
      final ui.Path triangle = ui.Path()
        ..moveTo(12, 27)
        ..lineTo(30, 23)
        ..lineTo(48, 27)
        ..close();
      final _TestContours geometry = _TestContours(<ShapeContour>[ShapeContour(path: triangle, closed: true)]);
      const Stroke stroke = Stroke.color(_blue, position: .outside, weight: 4);
      final StrokedBand band = geometry.closedBand(stroke)! as StrokedBand;
      expect(band.clip!.getBounds(), const ui.Rect.fromLTRB(-13, -2, 73, 52));

      Future<ByteData> pixels(void Function(ui.Canvas) draw) async =>
          ByteData.sublistView((await drawingPixels(60, 40, draw, premultiplied: true)).rgba);

      final ByteData actual = await pixels(strokeBandCommand(band, ui.Paint()..color = _blue.toColor()).draw);
      final ByteData reference = await pixels((ui.Canvas canvas) {
        canvas
          ..clipPath(outsideOf(triangle, _box))
          ..drawPath(
            triangle,
            ui.Paint()
              ..color = _blue.toColor()
              ..style = .stroke
              ..strokeWidth = 8,
          );
      });
      expect(actual.buffer.asUint8List(), reference.buffer.asUint8List());
    });

    test('strokes its outline, cut to the stroke\'s side', () {
      final StrokedBand band =
          diamond.closedBand(const Stroke.color(_blue, position: .outside, weight: 2))! as StrokedBand;
      expect(band.path, same(diamond.closedStrokeOutline));
      expect(band.width, 4);
      expect(band.clip!.getBounds(), _box.inflate(13));
      final StrokedBand center =
          diamond.closedBand(const Stroke.color(_blue, position: .center, weight: 2))! as StrokedBand;
      expect((center.width, center.clip), (2, null));
    });

    test('dashes all four sides of its outline as one piece', () {
      const Stroke dashed = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .center,
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 4)),
      );
      expect(diamond.dashPieces(closed: true), <List<ui.Path>>[
        <ui.Path>[diamond.closedStrokeOutline!],
      ]);
      final ui.Path dashes = (diamond.closedBand(dashed)! as StrokedBand).path;
      expect(dashes.computeMetrics().length, greaterThan(1));
      final Set<(bool, bool)> sides = <(bool, bool)>{};
      for (final ui.PathMetric dash in dashes.computeMetrics()) {
        final ui.Offset midpoint = dash.getTangentForOffset(dash.length / 2)!.position;
        sides.add((midpoint.dx < _box.center.dx, midpoint.dy < _box.center.dy));
      }
      expect(sides, <(bool, bool)>{(false, false), (false, true), (true, false), (true, true)});
    });

    test('a wedge is widest near the start of the diamond and the open line', () {
      const Stroke profiled = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .center,
        weight: 12,
        settings: StrokeSettings.basic(widthProfile: StrokeWidthProfile.wedge),
      );
      expect(diamond.closedBand(profiled), isA<FilledBand>());
      final ui.Path diamondBand = (diamond.closedBand(profiled)! as FilledBand).path;
      final ui.PathMetric edge = diamond.closedStrokeOutline!.computeMetrics().single;
      ui.Offset offEdge(double fraction, double distance) {
        final ui.Tangent p = edge.getTangentForOffset(edge.length * fraction)!;
        return p.position + ui.Offset(-p.vector.dy, p.vector.dx) * distance;
      }

      expect(diamondBand.contains(offEdge(1 / 8, 3)), isTrue);
      expect(diamondBand.contains(offEdge(7 / 8, 3)), isFalse);
      expect(diamondBand.contains(offEdge(7 / 8, 0.25)), isTrue);

      final _TestContours line = _TestContours(<ShapeContour>[
        ShapeContour(
          path: ui.Path()
            ..moveTo(50, 20)
            ..lineTo(10, 20),
          closed: false,
        ),
      ]);
      final ui.Path lineBand = (line.openBand(profiled)! as FilledBand).path;
      expect(lineBand.getBounds(), const ui.Rect.fromLTRB(10, 14, 50, 26));
      expect(lineBand.contains(const ui.Offset(45, 23)), isTrue);
      expect(lineBand.contains(const ui.Offset(15, 23)), isFalse);
      expect(lineBand.contains(const ui.Offset(15, 20.25)), isTrue);
    });

    test('dashes both closed squares without joining between them', () {
      final _TestContours squares = _TestContours(<ShapeContour>[
        ShapeContour(path: ui.Path()..addRect(const ui.Rect.fromLTRB(5, 5, 15, 15)), closed: true),
        ShapeContour(path: ui.Path()..addRect(const ui.Rect.fromLTRB(45, 5, 55, 15)), closed: true),
      ]);
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_blue)],
        position: .center,
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 4, gap: 4)),
      );
      final ui.Path path = (squares.closedBand(stroke)! as StrokedBand).path;
      final List<ui.Rect> bounds = <ui.Rect>[
        for (final ui.PathMetric dash in path.computeMetrics()) dash.extractPath(0, dash.length).getBounds(),
      ];
      expect(bounds.where((ui.Rect rect) => rect.right <= 15), hasLength(5));
      expect(bounds.where((ui.Rect rect) => rect.left >= 45), hasLength(5));
      expect(bounds, hasLength(10));
    });

    test('takes no stroke sides or rounded box and hits inside its outline', () {
      expect(diamond.sidedOutline, isNull);
      expect(diamond.roundedBox, isNull);
      expect(diamond.contains(const ui.Offset(30, 20)), isTrue);
      expect(diamond.contains(const ui.Offset(2, 2)), isFalse);
    });
  });
}
