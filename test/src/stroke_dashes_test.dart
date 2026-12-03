import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show OutlinePieces, StrokeRendering;
import 'package:design_widgets/src/rectangle_corner_path.dart';
import 'package:design_widgets/src/stroke_dashes.dart';
import 'package:flutter_test/flutter_test.dart';

/// The dashes a dashed stroke lays along an outline.
void main() {
  const Rect box = Rect.fromLTWH(0, 0, 100, 60);
  List<PathMetric> dashesOf(Rect rect, CornerRadius radius, int smoothing, List<double> dashes) =>
      dashedOutline(cornerOutlinePieces(rect, radius, smoothing), dashes).computeMetrics().toList();

  test('each side takes a whole number of the pattern, a dash centered on each corner and shared by its sides', () {
    // 100 / 16 is 6.25 periods, so 6 of 16.67; 60 / 16 is 3.75, so 4 of 15: 20 dashes in all.
    final List<PathMetric> dashes = dashesOf(box, .zero, 0, const <double>[8, 8]);
    expect(dashes, hasLength(20));
    final List<double> lengths = <double>[for (final PathMetric m in dashes) m.length]..sort();
    // Along the left and right: 15 / 2; along the top and bottom: 16.67 / 2; a corner's: half of each.
    expect(lengths.first, closeTo(7.5, 1e-4));
    expect(lengths.last, closeTo(100 / 12, 1e-4));
    expect(lengths, contains(closeTo(100 / 24 + 7.5 / 2, 1e-4)));
  });

  test('sides are laid anticlockwise, each from its own start: [4, 8, 12, 16] reads right to left along the top', () {
    final List<PathMetric> dashes = dashesOf(box, .zero, 0, const <double>[4, 8, 12, 16]);
    // The top's dashes, past its corners: 100 / 40 rounds up to 3 periods, so each length is 5/6 of the pattern's.
    final List<Rect> top = <Rect>[
      for (final PathMetric m in dashes)
        if (m.extractPath(0, m.length).getBounds() case final Rect b when b.bottom < 1e-6 && b.left > 1 && b.right < 99)
          b,
    ]..sort((Rect a, Rect b) => a.left.compareTo(b.left));
    expect(
      <List<double>>[
        for (final Rect r in top) <double>[r.left, r.right],
      ],
      <List<Matcher>>[
        <Matcher>[closeTo(15, 1e-4), closeTo(25, 1e-4)],
        <Matcher>[closeTo(31 + 2 / 3, 1e-4), closeTo(35, 1e-4)],
        <Matcher>[closeTo(48 + 1 / 3, 1e-4), closeTo(58 + 1 / 3, 1e-4)],
        <Matcher>[closeTo(65, 1e-4), closeTo(68 + 1 / 3, 1e-4)],
        <Matcher>[closeTo(81 + 2 / 3, 1e-4), closeTo(91 + 2 / 3, 1e-4)],
      ],
    );
  });

  test('a rounded corner is a piece of its own: its arc takes two periods, a dash on its middle', () {
    // dash_r16: the arcs are 25.13 long, 2 periods of 12.57; the straight top 68, 4 of 17.
    final List<PathMetric> dashes = dashesOf(box, const .all(16), 0, const <double>[8, 8]);
    final Offset middle = const Offset(100 - 16 + 16 * 0.70710678, 16 - 16 * 0.70710678);
    final PathMetric onArc = dashes.singleWhere(
      (PathMetric m) => (m.getTangentForOffset(m.length / 2)!.position - middle).distance < 1e-3,
    );
    expect(onArc.length, closeTo(25.1327 / 4, 0.05));
  });

  test('[0, g] draws dashes and gaps each g long', () {
    // 100 / 8 rounds to 13 elements of 7.69, alternately dash and gap; 60 / 8 to 8 of 7.5.
    final List<PathMetric> dashes = dashesOf(box, .zero, 0, const <double>[0, 8]);
    final List<double> lengths = <double>[for (final PathMetric m in dashes) m.length]..sort();
    expect(lengths.last, closeTo(100 / 13, 1e-4));
    // The top's 13 end on a gap, so the left's first dash, centered on the corner, lies there alone.
    expect(lengths.first, closeTo(7.5 / 2, 1e-4));
  });

  test('nonpositive elements are removed without keeping their dash or gap role', () {
    expect(dashesNothing(const <double>[0, 8, 0, 4]), isFalse);
    expect(dashesNothing(const <double>[0, 0]), isTrue);
    expect(dashesNothing(const <double>[]), isTrue);
    expect(dashesNothing(const <double>[0, 8]), isFalse);
    expect(dashesNothing(const <double>[0.5, 8]), isFalse);
    expect(dashesNothing(const <double>[0, 8, 0]), isFalse);
    final Path whole = dashedOutline(cornerOutlinePieces(box, .zero, 0), const <double>[0, 0]);
    expect(whole.computeMetrics().fold(0.0, (double a, PathMetric m) => a + m.length), closeTo(320, 1e-3));
  });

  test('every contour runs anticlockwise, a letter\'s outer outline and its holes alike', () {
    // The same square drawn clockwise and anticlockwise: both come out anticlockwise, from the same corner on.
    List<Offset> starts(OutlinePieces pieces) => <Offset>[
      for (final Path piece in pieces.contours.single) piece.computeMetrics().single.getTangentForOffset(0)!.position,
    ];
    final OutlinePieces clockwise = OutlinePieces()
      ..moveTo(Offset.zero)
      ..lineTo(const Offset(10, 0))
      ..lineTo(const Offset(10, 10))
      ..lineTo(const Offset(0, 10))
      ..close();
    final OutlinePieces anticlockwise = OutlinePieces()
      ..moveTo(Offset.zero)
      ..lineTo(const Offset(0, 10))
      ..lineTo(const Offset(10, 10))
      ..lineTo(const Offset(10, 0))
      ..close();
    expect(starts(clockwise), <Offset>[Offset.zero, const Offset(0, 10), const Offset(10, 10), const Offset(10, 0)]);
    expect(starts(anticlockwise), starts(clockwise));
  });

  test('smooth curve joins share one spacing along the contour', () {
    final OutlinePieces pieces = OutlinePieces()
      ..moveTo(const Offset(2, 0))
      ..quadTo(const Offset(2, 2), const Offset(0, 2))
      ..quadTo(const Offset(-2, 2), const Offset(-2, 0))
      ..quadTo(const Offset(-2, -2), const Offset(0, -2))
      ..quadTo(const Offset(2, -2), const Offset(2, 0))
      ..close();
    final Path path = Path()
      ..moveTo(2, 0)
      ..quadraticBezierTo(2, 2, 0, 2)
      ..quadraticBezierTo(-2, 2, -2, 0)
      ..quadraticBezierTo(-2, -2, 0, -2)
      ..quadraticBezierTo(2, -2, 2, 0)
      ..close();
    final PathMetric metric = path.computeMetrics().single;
    final ProfileContour contour = pieces.profileContours.single;
    final int steps = (metric.length * 2).ceil();
    expect(contour.points, hasLength(steps));
    expect(contour.curved, everyElement(isTrue));
    expect(contour.closed, isTrue);
    for (int i = 0; i < steps; i++) {
      expect(contour.points[i], metric.getTangentForOffset(metric.length * i / steps)!.position);
    }
  });

  test('a stroke with settings compares and hashes by them', () {
    const Stroke plain = Stroke.color(HexColor(0), weight: 2, position: .center);
    const Stroke dashed = Stroke(
      fill: <Fill>[.solid(HexColor(0))],
      weight: 2,
      position: .center,
      settings: .basic(style: .dashed(dash: 4)),
    );
    expect(plain == dashed, isFalse);
    expect(
      dashed,
      const Stroke(
        fill: <Fill>[.solid(HexColor(0))],
        weight: 2,
        position: .center,
        settings: .basic(style: .dashed(dash: 4, gap: 4)),
      ),
    );
    expect(plain.styled, isFalse);
    expect(dashed.styled, isTrue);
    // A miter angle over 90° is a miter limit under √2: a rectangle's square corners are beveled.
    expect(
      const Stroke(fill: <Fill>[], weight: 1, position: .center, settings: .basic(miterAngle: 112.89)).styled,
      isTrue,
    );
  });
}
