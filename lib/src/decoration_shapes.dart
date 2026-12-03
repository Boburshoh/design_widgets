import 'dart:math' as math;
import 'dart:ui';

import 'text_tolerances.dart';
import 'typography.dart';

/// The interval between successive dot starts, in dot diameters.
const int _dotInterval = 2;

/// The number of segments along the outline of a dot.
const int _dotSegments = 32;

/// The length of a half wave relative to the decoration band's height.
const double _halfWaveLength = 1.75;

/// The fraction of a half wave allowed past the end of a piece.
const double _halfWaveOverhang = 0.25;

/// The divisor of the band's height for the width on either side of the wave's centerline.
const int _waveWidthDivisor = 3;

/// The number of segments along a half wave.
const int _halfWaveSegments = 12;

/// The number of segments along a rounded wave cap.
const int _waveCapSegments = 12;

/// The shapes a line's decoration is drawn as, from its [pieces]: a band each piece for [UnderlineStyle.solid];
/// round dots or a wave, from the line's start at [left], for the others. A wave takes up where the text's last left
/// off, [halvesBefore] half waves drawn before these pieces, the lines before included. Each shape is a closed outline,
/// its points in order.
List<List<Offset>> textDecorationShapes(
  List<Rect> pieces,
  UnderlineStyle style, {
  required double left,
  int halvesBefore = 0,
}) => switch (style) {
  .solid => <List<Offset>>[
    for (final Rect r in pieces) <Offset>[r.topLeft, r.bottomLeft, r.bottomRight, r.topRight],
  ],
  .dotted => _dots(pieces, left),
  .wavy => _waves(pieces, rising: halvesBefore.isEven),
};

/// How many half waves a wavy decoration draws along [pieces]: as many as fit each, a quarter of one over.
int textDecorationHalfWaves(List<Rect> pieces) => pieces.isEmpty
    ? 0
    : pieces
          .map((Rect piece) => _halvesIn(piece, _halfWaveLength * pieces.first.height))
          .fold(0, (int a, int b) => a + b);

int _halvesIn(Rect piece, double half) =>
    half <= 0 || piece.width < half ? 0 : (piece.width / half + _halfWaveOverhang).floor();

/// Round dots as wide as [pieces] are tall, two of their widths apart from the line's start at [left], each where
/// it fits a piece whole.
List<List<Offset>> _dots(List<Rect> pieces, double left) {
  final double t = pieces.first.height, y = pieces.first.center.dy;
  if (t <= 0) return const <List<Offset>>[];
  return <List<Offset>>[
    for (final Rect piece in pieces)
      for (
        int k = math.max(0, ((piece.left - left) / (_dotInterval * t) - dotStartTolerance).ceil());
        left + _dotInterval * t * k + t <= piece.right + dotEndTolerance;
        k++
      )
        _circle(Offset(left + _dotInterval * t * k + t / 2, y), t / 2),
  ];
}

List<Offset> _circle(Offset center, double radius) => <Offset>[
  for (int i = 0; i < _dotSegments; i++)
    center + Offset(math.cos(-2 * math.pi * i / _dotSegments), math.sin(-2 * math.pi * i / _dotSegments)) * radius,
];

/// A wave along [pieces], between their top and bottom: half waves 1.75 times as long as the pieces are tall, each
/// from one edge to the other with its control points halfway across, as many as fit a piece (a quarter of one
/// over), from [rising] on and each piece taking up where the last left off; its stroke a third as thick each side,
/// rounded at a piece's ends.
List<List<Offset>> _waves(List<Rect> pieces, {required bool rising}) {
  final double t = pieces.first.height, half = _halfWaveLength * t, width = t / _waveWidthDivisor;
  if (t <= 0) return const <List<Offset>>[];
  final double top = pieces.first.top, bottom = top + t;
  final List<List<Offset>> shapes = <List<Offset>>[];
  for (final Rect piece in pieces) {
    final int count = _halvesIn(piece, half);
    if (count == 0) continue;
    final List<Offset> centre = <Offset>[], normals = <Offset>[];
    for (int i = 0; i < count; i++) {
      final double x0 = piece.left + i * half, y0 = rising == i.isEven ? bottom : top;
      final double y1 = y0 == bottom ? top : bottom;
      for (int j = i == 0 ? 0 : 1; j <= _halfWaveSegments; j++) {
        final double s = j / _halfWaveSegments, u = 1 - s;
        // The cubic from (x0, y0) to (x0 + half, y1) with both control points at its middle across.
        final double x = x0 + half * (1.5 * u * s + s * s * s), y = y0 + (y1 - y0) * (3 * u * s * s + s * s * s);
        final double dx = half * (1.5 - 3 * s + 3 * s * s), dy = (y1 - y0) * 6 * u * s;
        final double length = math.sqrt(dx * dx + dy * dy);
        centre.add(Offset(x, y));
        normals.add(Offset(dy / length, -dx / length));
      }
    }
    if (count.isOdd) rising = !rising;
    final Offset along = const Offset(1, 0);
    shapes.add(<Offset>[
      for (int i = 0; i < centre.length; i++) centre[i] + normals[i] * width,
      for (int k = 1; k < _waveCapSegments; k++)
        centre.last +
            (normals.last * math.cos(math.pi * k / _waveCapSegments) +
                    along * math.sin(math.pi * k / _waveCapSegments)) *
                width,
      for (int i = centre.length - 1; i >= 0; i--) centre[i] - normals[i] * width,
      for (int k = 1; k < _waveCapSegments; k++)
        centre.first -
            (normals.first * math.cos(math.pi * k / _waveCapSegments) +
                    along * math.sin(math.pi * k / _waveCapSegments)) *
                width,
    ]);
  }
  return shapes;
}
