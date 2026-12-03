import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show StrokeRendering;
import 'package:design_widgets/src/effect_plan.dart';
import 'package:design_widgets/src/rectangle_geometry.dart';
import 'package:design_widgets/src/render_design_shape.dart';
import 'package:design_widgets/src/shape_geometry.dart';
import 'package:design_widgets/src/sided_outline.dart' show SidedOutline;
import 'package:design_widgets/src/stroke_painting.dart';
import 'package:design_widgets/src/stroke_profile_band.dart' show variableWidthBand;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

// The contract a shape whose outline has a start and an end draws by, shown on a polyline made for these tests alone:
// what the first real open shape (a line, an arrow, a vector's open path) implements, and what the paint plan does
// with it. A 100 × 100 box; a centered stroke of weight 4.

/// What the plan asked of the polyline's geometry, by member.
final List<String> _asked = <String>[];

/// The members only a closed outline is asked for.
const Set<String> _closedOnly = <String>{'outlineAt moved', 'roundedBox', 'sidedOutline', 'contains'};

/// Straight segments through [points], from the first to the last: an open outline, stroked on its middle alone.
final class _Polyline extends ShapeGeometry {
  _Polyline(super.box, this.points);

  final List<ui.Offset> points;
  @override
  List<ui.Path> get fillRegions => const <ui.Path>[];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[ShapeContour(path: _path(), closed: false)];

  @override
  ui.Path outlineAt(double distance) {
    _asked.add('outlineAt moved');
    throw UnsupportedError('an open outline has no closed contour to move');
  }

  ui.Path _path() {
    _asked.add('outline');
    final ui.Path path = ui.Path()..moveTo(points.first.dx, points.first.dy);
    for (final ui.Offset p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  ui.Path widthBand(Stroke stroke, {required bool closed}) {
    _asked.add('widthBand');
    return variableWidthBand(
      contour: points,
      curved: <bool>[for (final ui.Offset _ in points) false],
      points: stroke.drawnSettings.widthProfile.points,
      weight: stroke.weight,
      join: stroke.drawnSettings.join,
      miterLimit: stroke.drawnSettings.miterLimit,
      closed: false,
    );
  }

  @override
  StrokeBand? openBand(Stroke stroke) {
    _asked.add('band');
    return super.openBand(stroke);
  }

  @override
  bool nearOutline(ui.Offset position, double distance) {
    _asked.add('nearOutline');
    return super.nearOutline(position, distance);
  }

  @override
  RoundedBoxGeometry? get roundedBox {
    _asked.add('roundedBox');
    return null;
  }

  @override
  SidedOutline? get sidedOutline {
    _asked.add('sidedOutline');
    return null;
  }

  @override
  bool contains(ui.Offset position) {
    _asked.add('contains');
    return super.contains(position);
  }

  @override
  bool operator ==(Object other) => other is _Polyline && other.box == box && listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(box, Object.hashAll(points));
}

/// The polyline's kind of layer: it would draw every effect, but its open outline doesn't take those needing an area.
const EffectLayer _polylineLayer = EffectLayer(
  'PolylineShape',
  'polyline',
  backgroundBlur: true,
  noise: true,
  glass: true,
);

/// A shape of the polyline through [points], as a real open shape's render object is: its geometry and its look.
final class _RenderPolyline extends RenderDesignShape<GroupAppearance> {
  _RenderPolyline({
    required this._points,
    required super.width,
    required super.height,
    required super.fill,
    required super.stroke,
    required super.effects,
  }) : super(appearance: const GroupAppearance(), effectLayer: _polylineLayer);

  List<ui.Offset> get points => _points;
  List<ui.Offset> _points;
  set points(List<ui.Offset> value) {
    if (listEquals(_points, value)) return;
    _points = value;
    shapeChanged();
  }

  @override
  ShapeGeometry geometryIn(ui.Rect box) => _Polyline(box, _points);
}

final class _PolylineShape extends LeafRenderObjectWidget {
  const _PolylineShape(this.points, {this.fill = const <Fill>[], this.stroke, this.effects = const <ShapeEffect>[]});

  final List<ui.Offset> points;
  final List<Fill> fill;
  final Stroke? stroke;
  final List<ShapeEffect> effects;

  @override
  _RenderPolyline createRenderObject(BuildContext context) =>
      _RenderPolyline(points: points, width: 100, height: 100, fill: fill, stroke: stroke, effects: effects);

  @override
  void updateRenderObject(BuildContext context, _RenderPolyline renderObject) {
    renderObject
      ..points = points
      ..fill = fill
      ..stroke = stroke
      ..effects = effects;
  }
}

const ui.Offset _start = ui.Offset(10, 20);
const ui.Offset _corner = ui.Offset(80, 20);
const ui.Offset _end = ui.Offset(80, 80);
const List<ui.Offset> _elbow = <ui.Offset>[_start, _corner, _end];
const List<ui.Offset> _straight = <ui.Offset>[ui.Offset(10, 50), ui.Offset(90, 50)];

const HexColor _red = HexColor(0xFF0000);
const Stroke _centered = Stroke.color(_red, position: .center, weight: 4);

/// [shape] drawn in a 100 × 100 box, as straight RGBA rows of 100 pixels.
Future<Uint8List> _drawn(WidgetTester tester, Widget shape) async =>
    (await captureWidget(tester, shape, size: const Size(100, 100))).rgba;

int _alpha(Uint8List rgba, int x, int y) => rgba[(y * 100 + x) * 4 + 3];

(int, int, int, int) _pixel(Uint8List rgba, int x, int y) {
  final int i = (y * 100 + x) * 4;
  return (rgba[i], rgba[i + 1], rgba[i + 2], rgba[i + 3]);
}

void main() {
  setUp(() {
    _asked.clear();
    effectReports.forget();
  });

  group('an open outline\'s geometry', () {
    final _Polyline elbow = _Polyline(const ui.Rect.fromLTWH(0, 0, 100, 100), _elbow);

    test('says its contour is open; a rectangle\'s is closed', () {
      expect(elbow.strokeContours.single.closed, isFalse);
      expect(elbow.closedOutline, isNull);
      expect(elbow.closedStrokeOutline, isNull);
      expect(_Polyline(elbow.box, _elbow).hashCode, elbow.hashCode);
      expect(_Polyline(elbow.box, _elbow), elbow);
      expect(RectangleGeometry(elbow.box).strokeContours.single.closed, isTrue);
    });

    test('closes round nothing: no point is inside it, a point near it is near it', () {
      expect(elbow.contains(const ui.Offset(60, 35)), isFalse, reason: 'inside the outline were it closed');
      expect(elbow.nearOutline(const ui.Offset(45, 21.9), 2), isTrue);
      expect(elbow.nearOutline(const ui.Offset(45, 22.1), 2), isFalse);
      expect(elbow.nearOutline(const ui.Offset(81.9, 50), 2), isTrue);
      expect(elbow.nearOutline(const ui.Offset(60, 35), 2), isFalse);
    });

    test('strokes its middle the stroke\'s weight wide, uncut, its end points square', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[.solid(_red)],
        position: .center,
        weight: 4,
        settings: StrokeSettings.basic(dashCap: .round, join: .bevel),
      );
      final StrokedBand band = elbow.openBand(stroke)! as StrokedBand;
      expect(band.path, same(elbow.strokeContours.single.path));
      expect((band.width, band.clip), (4, null));
      expect(band.settings, const BasicStrokeSettings(join: .bevel), reason: 'no dash, so no dash cap at its ends');
      expect(_asked.where(_closedOnly.contains), isEmpty);
    });

    test('dashes from its start to its end, its last dash not running on into its first', () {
      final _Polyline straight = _Polyline(elbow.box, _straight);
      const Stroke dashed = Stroke(
        fill: <Fill>[.solid(_red)],
        position: .center,
        weight: 4,
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 10), dashCap: .round),
      );
      final StrokedBand band = straight.openBand(dashed)! as StrokedBand;
      // 80 long takes 4 periods of 20, a dash centered on each end: 10–15, 25–35, 45–55, 65–75, 85–90.
      double x(ui.PathMetric m, double along) => m.getTangentForOffset(along)!.position.dx.roundToDouble();
      final List<(double, double)> dashes = <(double, double)>[
        for (final ui.PathMetric m in band.path.computeMetrics()) (x(m, 0), x(m, m.length)),
      ];
      expect(dashes, <(double, double)>[(10, 15), (25, 35), (45, 55), (65, 75), (85, 90)]);
      expect(band.settings!.dashCap, DashCap.round, reason: 'a dash\'s ends take the dash cap');
    });

    test('a width profile runs from its start (0) to its end (1), one band with no corner closing it', () {
      final _Polyline straight = _Polyline(elbow.box, _straight);
      const Stroke wedge = Stroke(
        fill: <Fill>[.solid(_red)],
        position: .center,
        weight: 8,
        settings: StrokeSettings.basic(widthProfile: StrokeWidthProfile.wedge),
      );
      final FilledBand band = straight.openBand(wedge)! as FilledBand;
      expect(band.clip, isNull);
      expect(band.path.computeMetrics(), hasLength(1));
      expect(band.path.contains(const ui.Offset(12, 46.5)), isTrue, reason: 'full width at the start');
      expect(band.path.contains(const ui.Offset(88, 49.5)), isFalse, reason: 'nothing left at the end');
    });

    test('an inside stroke also runs along its middle', () {
      const Stroke inside = Stroke.color(_red, position: .inside, weight: 4);
      final StrokedBand band = elbow.openBand(inside)! as StrokedBand;
      expect((band.path, band.width, band.clip), (elbow.openOutline, 4, null));
    });
  });

  group('an open outline drawn', () {
    testWidgets('a centered stroke is a band its weight wide along the path, asking nothing of a closed outline', (
      tester,
    ) async {
      final List<String> printed = await _printedBy(() async {
        final Uint8List rgba = await _drawn(tester, const _PolylineShape(_elbow, stroke: _centered));
        // Across the first segment, y 18 to 22.
        expect(<int>[for (int y = 16; y <= 23; y++) _alpha(rgba, 45, y)], <int>[0, 0, 255, 255, 255, 255, 0, 0]);
        // Across the second, x 78 to 82.
        expect(<int>[for (int x = 76; x <= 83; x++) _alpha(rgba, x, 50)], <int>[0, 0, 255, 255, 255, 255, 0, 0]);
        // Along it, red; the end points cut square; the corner mitered.
        for (final (int x, int y) in <(int, int)>[(10, 20), (45, 20), (79, 20), (80, 50), (80, 79), (81, 18)]) {
          expect(_pixel(rgba, x, y), (255, 0, 0, 255), reason: '($x, $y)');
        }
        expect((_alpha(rgba, 9, 20), _alpha(rgba, 80, 80)), (0, 0));
        // Nothing where the outline would close round an area.
        expect(_alpha(rgba, 60, 35), 0);
      });
      expect(_asked, containsAll(<String>['outline', 'band']));
      expect(_asked.where(_closedOnly.contains), isEmpty);
      expect(printed, isEmpty);
    });

    testWidgets('is hit on its stroke\'s band, not within the area it would close round', (tester) async {
      await _drawn(tester, const _PolylineShape(_elbow, stroke: _centered));
      final RenderBox shape = tester.renderObject<RenderBox>(find.byType(_PolylineShape));
      bool hits(double x, double y) => shape.hitTest(BoxHitTestResult(), position: ui.Offset(x, y));
      expect(<bool>[hits(45, 20), hits(45, 21.5), hits(80, 50), hits(78.5, 79)], everyElement(isTrue));
      expect(<bool>[hits(45, 23), hits(45, 17), hits(60, 35), hits(83, 50), hits(5, 20)], everyElement(isFalse));
      expect(_asked, contains('nearOutline'));
      expect(_asked.where(_closedOnly.contains), isEmpty);
    });

    testWidgets('dashes from its start to its end, the gaps empty', (tester) async {
      const Stroke dashed = Stroke(
        fill: <Fill>[.solid(_red)],
        position: .center,
        weight: 4,
        settings: StrokeSettings.basic(style: StrokeStyle.dashed(dash: 10)),
      );
      final Uint8List rgba = await _drawn(tester, const _PolylineShape(_straight, stroke: dashed));
      expect(
        <int>[
          for (final int x in <int>[9, 12, 20, 30, 40, 50, 60, 70, 80, 87, 90]) _alpha(rgba, x, 50),
        ],
        <int>[0, 255, 0, 255, 0, 255, 0, 255, 0, 255, 0],
      );
      expect(_asked.where(_closedOnly.contains), isEmpty);
    });

    testWidgets('a width profile is full at its start and none at its end', (tester) async {
      const Stroke wedge = Stroke(
        fill: <Fill>[.solid(_red)],
        position: .center,
        weight: 8,
        settings: StrokeSettings.basic(widthProfile: StrokeWidthProfile.wedge),
      );
      final Uint8List rgba = await _drawn(tester, const _PolylineShape(_straight, stroke: wedge));
      expect((_alpha(rgba, 14, 47), _alpha(rgba, 14, 52)), (255, 255));
      expect((_alpha(rgba, 86, 47), _alpha(rgba, 86, 52)), (0, 0));
      expect(_alpha(rgba, 86, 49), greaterThan(0));
      expect(_asked, contains('widthBand'));
      expect(_asked.where(_closedOnly.contains), isEmpty);
    });

    testWidgets('casts its drop shadow from its stroke as drawn, not from an area', (tester) async {
      const DropShadow shadow = DropShadow(y: 10, blur: 0, color: HexColor(0x000000));
      final List<String> printed = await _printedBy(() async {
        final Uint8List rgba = await _drawn(
          tester,
          const _PolylineShape(_elbow, stroke: _centered, effects: <ShapeEffect>[shadow]),
        );
        expect(_pixel(rgba, 45, 30), (0, 0, 0, 255), reason: 'the first segment\'s band, 10 down');
        expect(_pixel(rgba, 80, 50), (255, 0, 0, 255), reason: 'the stroke over its own shadow');
        expect((_alpha(rgba, 45, 26), _alpha(rgba, 60, 45)), (0, 0), reason: 'nothing within the area moved down');
      });
      expect(_asked.where(_closedOnly.contains), isEmpty);
      expect(printed, isEmpty);
    });

    testWidgets('leaves out what needs an area and centers an inside stroke, reporting each once', (tester) async {
      const List<ShapeEffect> effects = <ShapeEffect>[
        DropShadow(y: 10, blur: 0, spread: 2, color: HexColor(0x000000)),
        InnerShadow(y: 2, blur: 0, color: HexColor(0x000000)),
        BackgroundBlur(.uniform(4)),
        NoiseEffect(Noise.mono(color: HexColor(0x000000))),
        Glass(),
      ];
      const Widget everything = _PolylineShape(
        _elbow,
        fill: <Fill>[.solid(HexColor(0x0000FF))],
        stroke: _centered,
        effects: effects,
      );
      final List<String> printed = await _printedBy(() async {
        final Uint8List plain = await _drawn(tester, const _PolylineShape(_elbow, stroke: _centered));
        expect(await _drawn(tester, everything), plain);
        await tester.pumpWidget(const SizedBox());
        expect(await _drawn(tester, everything), plain, reason: 'drawn again');
        const Stroke inside = Stroke.color(_red, position: .inside, weight: 4);
        final Uint8List insideOnly = await _drawn(tester, const _PolylineShape(_elbow, stroke: inside));
        expect(insideOnly, plain);
        final RenderBox shape = tester.renderObject<RenderBox>(find.byType(_PolylineShape));
        expect(shape.hitTest(BoxHitTestResult(), position: const ui.Offset(45, 20)), isTrue);
      });
      expect(printed, <String>[
        'PolylineShape doesn\'t draw a DropShadow with a spread on an open outline yet: design_widgets draws the '
            'polyline without it.',
        'PolylineShape doesn\'t draw InnerShadow on an open outline yet: design_widgets draws the polyline without it.',
        'PolylineShape doesn\'t draw BackgroundBlur on an open outline yet: design_widgets draws the polyline without '
            'it.',
        'PolylineShape doesn\'t draw Noise on an open outline yet: design_widgets draws the polyline without it.',
        'PolylineShape doesn\'t draw Glass on an open outline yet: design_widgets draws the polyline without it.',
        'PolylineShape doesn\'t draw a fill on an open outline yet: design_widgets draws the polyline without it.',
        'PolylineShape: an inside stroke on an open outline is drawn on the middle.',
      ]);
      expect(_asked.where(_closedOnly.contains), isEmpty);
    });

    testWidgets('is drawn along its new outline once its shape changes', (tester) async {
      final Uint8List elbow = await _drawn(tester, const _PolylineShape(_elbow, stroke: _centered));
      final Uint8List straight = await _drawn(tester, const _PolylineShape(_straight, stroke: _centered));
      expect((_alpha(elbow, 45, 20), _alpha(elbow, 45, 50)), (255, 0));
      expect((_alpha(straight, 45, 20), _alpha(straight, 45, 50)), (0, 255));
    });

    testWidgets('a fill alone paints nothing, and says so', (tester) async {
      final List<String> printed = await _printedBy(() async {
        final Uint8List rgba = await _drawn(
          tester,
          const _PolylineShape(_elbow, fill: <Fill>[.solid(HexColor(0x0000FF))]),
        );
        expect(rgba.every((int c) => c == 0), isTrue);
      });
      expect(printed, <String>[
        'PolylineShape doesn\'t draw a fill on an open outline yet: design_widgets draws the polyline without it.',
      ]);
    });
  });
}

/// What [debugPrint] prints while [body] runs; put back before the test ends, as a widget test needs.
Future<List<String>> _printedBy(Future<void> Function() body) async {
  final List<String> printed = <String>[];
  final DebugPrintCallback saved = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) => printed.add(message!);
  try {
    await body();
  } finally {
    debugPrint = saved;
  }
  return printed;
}
