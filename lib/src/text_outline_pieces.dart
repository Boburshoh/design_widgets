import 'dart:math' as math;
import 'dart:ui';

import 'font_outlines.dart';
import 'outline_sink.dart';
import 'stroke_dashes.dart' show ProfileContour, dashedOutline;

/// An outline's contours taken segment by segment, in drawing coordinates (y down), as the pieces
/// [dashedOutline] lays dashes along: each contour turned to run anticlockwise, a text's letters' outer contours and
/// holes alike.
final class OutlinePieces {
  /// Collects an outline's exact line and curve segments.
  OutlinePieces() : _reverseProfiles = false;

  OutlinePieces._(this._reverseProfiles);

  /// Collects [glyph] at [scale] from font units, y down, placed at [at].
  factory OutlinePieces.fromGlyph(FontOutlines outlines, int glyph, {double scale = 1, Offset at = Offset.zero}) {
    final OutlinePieces pieces = OutlinePieces._(hasCffOutlines(outlines));
    outlines.writeOutline(glyph, _GlyphPieces(pieces, scale, at));
    return pieces;
  }

  final bool _reverseProfiles;
  final List<({List<List<Offset>> segments, bool closed, bool implicitClose})> _contours =
      <({List<List<Offset>> segments, bool closed, bool implicitClose})>[];
  final List<List<Offset>> _segments = <List<Offset>>[];
  Offset _at = Offset.zero;
  Offset _start = Offset.zero;
  bool _closed = false;

  /// Starts a contour at [to].
  void moveTo(Offset to) {
    _finish();
    _at = _start = to;
  }

  /// A straight segment to [to].
  void lineTo(Offset to) {
    if (to != _at) _segments.add(<Offset>[_at, to]);
    _at = to;
  }

  /// A quadratic segment towards [control], ending at [to].
  void quadTo(Offset control, Offset to) {
    _segments.add(<Offset>[_at, control, to]);
    _at = to;
  }

  /// A cubic segment by [c1] and [c2], ending at [to].
  void cubicTo(Offset c1, Offset c2, Offset to) {
    _segments.add(<Offset>[_at, c1, c2, to]);
    _at = to;
  }

  /// Ends the contour, back at its start.
  void close() {
    final bool implicit = _at != _start;
    lineTo(_start);
    _closed = true;
    _finish(implicitClose: implicit);
  }

  /// The contours, each its segments in turn.
  List<List<Path>> get contours {
    _finish();
    return <List<Path>>[for (final c in _contours) _dashPieces(c.segments)];
  }

  /// The contours for width profiles, in their original direction; only curves are sampled into short chords.
  List<ProfileContour> get profileContours {
    _finish();
    return <ProfileContour>[
      for (final c in _contours)
        _profileContour(_profileSegments(c.segments, implicitClose: c.implicitClose), c.closed),
    ];
  }

  List<List<Offset>> _profileSegments(List<List<Offset>> segments, {required bool implicitClose}) {
    if (!_reverseProfiles) return segments;
    final List<List<Offset>> reversed = <List<Offset>>[
      for (final List<Offset> segment in segments.reversed) segment.reversed.toList(),
    ];
    // Start a reversed CFF contour at its last explicit point, then close it at that same point.
    if (implicitClose) reversed.add(reversed.removeAt(0));
    return reversed;
  }

  void _finish({bool implicitClose = false}) {
    if (_segments.isEmpty) {
      _closed = false;
      return;
    }
    _contours.add((segments: List<List<Offset>>.of(_segments), closed: _closed, implicitClose: implicitClose));
    _segments.clear();
    _closed = false;
  }

  static List<Path> _dashPieces(List<List<Offset>> segments) {
    // The shoelace sum of its points, controls among them: positive running clockwise on screen.
    double area = 0;
    for (final List<Offset> segment in segments) {
      for (int i = 0; i < segment.length - 1; i++) {
        area += segment[i].dx * segment[i + 1].dy - segment[i + 1].dx * segment[i].dy;
      }
    }
    final Iterable<List<Offset>> laid = area > 0
        ? segments.reversed.map((List<Offset> s) => s.reversed.toList())
        : segments;
    return <Path>[for (final List<Offset> s in laid) _pathOf(s)];
  }

  static ProfileContour _profileContour(List<List<Offset>> segments, bool closed) {
    final List<Offset> points = <Offset>[];
    final List<bool> curved = <bool>[];
    Path path = Path();
    Offset? first;
    Offset? previous;
    bool? previousLine;

    void finish() {
      final PathMetric? metric = path.computeMetrics().firstOrNull;
      if (metric != null && metric.length > 0) {
        final int steps = previousLine == true ? 1 : math.max(8, (metric.length * 2).ceil());
        for (int k = 0; k < steps; k++) {
          points.add(k == 0 ? first! : metric.getTangentForOffset(metric.length * k / steps)!.position);
          curved.add(previousLine != true);
        }
      }
      path = Path();
      first = null;
    }

    for (final List<Offset> segment in segments) {
      final Path piece = _pathOf(segment);
      final PathMetric? own = piece.computeMetrics().firstOrNull;
      if (own == null || own.length <= 0) continue;
      final Offset start = own.getTangentForOffset(0)!.vector;
      final bool line = segment.length == 2;
      // Straight runs and sharp joins retain exact endpoints; adjacent smooth curves share their chord spacing.
      if (previous != null &&
          (line || previousLine == true || previous.dx * start.dx + previous.dy * start.dy < math.cos(math.pi / 36))) {
        finish();
      }
      first ??= segment.first;
      path.extendWithPath(piece, Offset.zero);
      previous = own.getTangentForOffset(own.length)!.vector;
      previousLine = line;
    }
    finish();
    if (!closed && segments.isNotEmpty) {
      points.add(segments.last.last);
      curved.add(false);
    }
    return (points: points, curved: curved, closed: closed);
  }

  static Path _pathOf(List<Offset> s) {
    final Path path = Path()..moveTo(s[0].dx, s[0].dy);
    return switch (s.length) {
      2 => path..lineTo(s[1].dx, s[1].dy),
      3 => path..quadraticBezierTo(s[1].dx, s[1].dy, s[2].dx, s[2].dy),
      _ => path..cubicTo(s[1].dx, s[1].dy, s[2].dx, s[2].dy, s[3].dx, s[3].dy),
    };
  }
}

/// Places a font's original contour commands into the shared collector.
final class _GlyphPieces implements OutlineSink {
  _GlyphPieces(this.pieces, this.scale, this.at);

  final OutlinePieces pieces;
  final double scale;
  final Offset at;

  Offset _place(double x, double y) => Offset(x * scale + at.dx, -y * scale + at.dy);

  @override
  void moveTo(double x, double y) => pieces.moveTo(_place(x, y));

  @override
  void lineTo(double x, double y) => pieces.lineTo(_place(x, y));

  @override
  void quadTo(double x1, double y1, double x, double y) => pieces.quadTo(_place(x1, y1), _place(x, y));

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x, double y) =>
      pieces.cubicTo(_place(x1, y1), _place(x2, y2), _place(x, y));

  @override
  void close() => pieces.close();
}
