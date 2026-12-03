import 'dart:math' as math;
import 'dart:ui';

/// A contour's sampled points and curve chords, retaining its original start, direction and closure.
typedef ProfileContour = ({List<Offset> points, List<bool> curved, bool closed});

/// The dashes of [pieces], an outline's sides and corners in turn, laid with [dashes]: each piece takes a whole number
/// of the pattern, the nearest, stretched to fit it, starting with its first dash centered on the piece's start.
/// Dashes meeting across pieces are one, turning the corner by the stroke's join, and so are the last piece's last and
/// the first's first, unless the outline isn't [closed]: an open one's end doesn't run on into its start.
///
/// Nonpositive elements are removed before laying the pattern. The remaining elements alternate dash and gap,
/// carrying that alternation across repeats even when their count is odd. An empty pattern draws the outline whole.
Path dashedOutline(List<Path> pieces, List<double> dashes, {bool closed = true}) {
  final List<List<DashPart>>? runs = dashRuns(pieces, dashes, closed: closed);
  final Path dashed = Path();
  if (runs == null) {
    for (final Path piece in pieces) {
      dashed.addPath(piece, Offset.zero);
    }
    return dashed;
  }
  for (final List<DashPart> run in runs) {
    final Path path = Path();
    for (final (int i, DashPart part) in run.indexed) {
      final Path drawn = part.metric.extractPath(part.from, part.to);
      i == 0 ? path.addPath(drawn, Offset.zero) : path.extendWithPath(drawn, Offset.zero);
    }
    dashed.addPath(path, Offset.zero);
  }
  return dashed;
}

/// A dash's stretch along one of the pieces, the [piece]th, [from] and [to] along it.
typedef DashPart = ({int piece, PathMetric metric, double from, double to});

/// The dashes of [pieces] as [dashedOutline] lays them along an outline [closed] or not, each a run of parts, one to a
/// piece it covers; null when [dashes] dash nothing.
List<List<DashPart>>? dashRuns(List<Path> pieces, List<double> dashes, {bool closed = true}) {
  final ({List<double> elements, double period})? pattern = _patternOf(dashes);
  if (pattern == null) return null;
  final List<(int, PathMetric)> metrics = <(int, PathMetric)>[
    for (final (int i, Path piece) in pieces.indexed)
      if (piece.computeMetrics().firstOrNull case final PathMetric m when m.length > 0) (i, m),
  ];
  // Each dash as the parts of pieces it covers, a part on a piece's end carried on by one starting the next.
  final List<List<DashPart>> runs = <List<DashPart>>[];
  bool open = false;
  for (final (int index, PathMetric metric) in metrics) {
    final double length = metric.length;
    final List<(double, double)> along = _dashesAlong(length, pattern.elements, pattern.period);
    if (along.isEmpty) open = false;
    for (final (double from, double to) in along) {
      final DashPart part = (piece: index, metric: metric, from: from, to: to);
      if (open && from <= _touch) {
        runs.last.add(part);
      } else {
        runs.add(<DashPart>[part]);
      }
      open = to >= length - _touch;
    }
  }
  // Round the outline's end to its start: a dash over the first corner is one with the last's.
  if (closed &&
      runs.length > 1 &&
      open &&
      runs.first.first.from <= _touch &&
      runs.first.first.piece == metrics.first.$1) {
    runs.last.addAll(runs.removeAt(0));
  }
  return runs;
}

/// A dash that starts or ends within this of a piece's end touches it, and is carried on by the next piece's.
const double _touch = 1e-6;

/// Whether [dashes] have no positive element or every dash and gap together is smaller than a quarter [pixel].
bool dashesNothing(List<double> dashes, {double pixel = 0}) {
  final ({List<double> elements, double period})? pattern = _patternOf(dashes);
  if (pattern == null) return true;
  if (pixel <= 0) return false;
  final List<double> elements = pattern.elements;
  // With an odd count, every element leads a pair over two repeats of the pattern.
  final int step = elements.length.isEven ? 2 : 1;
  for (int i = 0; i < elements.length; i += step) {
    if (elements[i] + elements[(i + 1) % elements.length] >= pixel / 4) return false;
  }
  return true;
}

/// The pattern's elements in turn, dash first, and its period: null when it dashes nothing.
({List<double> elements, double period})? _patternOf(List<double> dashes) {
  final List<double> elements = <double>[
    for (final double v in dashes)
      if (v > 0) v,
  ];
  if (elements.isEmpty) return null;
  final double period = elements.fold(0, (double a, double b) => a + b);
  if (period <= 0) return null;
  return (elements: elements, period: period);
}

/// The dashes along a piece [length] long: the pattern repeated a whole number of times, the nearest, stretched to
/// fit it, its first dash centered on the start. Elements alternate dash and gap, so a single element's repeats do.
List<(double, double)> _dashesAlong(double length, List<double> elements, double period) {
  final int times = math.max(1, (length / period).round());
  final double scale = length / (times * period);
  final List<(double, double)> dashes = <(double, double)>[];
  double at = -elements.first * scale / 2;
  for (int k = 0; at < length - _touch; k++) {
    final double size = elements[k % elements.length] * scale;
    if (k.isEven && size > 0) {
      final double from = math.max(at, 0), to = math.min(at + size, length);
      if (to > from) dashes.add((from, to));
    }
    at += size;
  }
  return dashes;
}
