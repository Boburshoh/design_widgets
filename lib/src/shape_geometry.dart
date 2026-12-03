import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;

import 'corner_radius.dart';
import 'effect_reach.dart' show boundsSlack;
import 'line_cap.dart';
import 'sided_outline.dart' show SidedOutline;
import 'stroke.dart';
import 'stroke_dashes.dart';
import 'stroke_painting.dart';
import 'stroke_profile_band.dart' show profiledPath;
import 'stroke_rendering.dart';

/// Everything within [bounds] but [path].
ui.Path outsideOf(ui.Path path, ui.Rect bounds) => ui.Path()
  ..fillType = .evenOdd
  ..addRect(bounds)
  ..addPath(path, .zero);

/// One stroke path, either closed around an area or open from its first point to its last.
@immutable
final class ShapeContour {
  /// Creates a contour with optional caps for its open endpoints.
  const ShapeContour({required this.path, required this.closed, this.startPoint = .none, this.endPoint = .none});

  /// The path the stroke follows.
  final ui.Path path;

  /// Whether the path closes around an area.
  final bool closed;

  /// The cap at the first point of an open path.
  final LineCap startPoint;

  /// The cap at the last point of an open path.
  final LineCap endPoint;
}

/// The rounded box a shape can use for its stroke band, shadows and glass.
abstract interface class RoundedBoxGeometry {
  /// The specified corner radii before they are fitted to the box.
  CornerRadius get cornerRadius;

  /// The outline moved out by [distance], when it is exactly a rounded rectangle.
  ui.RRect? roundedBoxAt(double distance);

  /// The fitted corner radii and smoothing for the glass bevel.
  ({CornerRadius radius, int smoothing}) get glassCorners;

  /// The glass clip when the box and corners alone leave any coverage outside the outline.
  ui.Path? get glassClip;
}

/// A stroke outline that follows the original contour even when shadow spread resizes the shape.
abstract interface class StrokeOutlineGeometry {
  /// Offsets the original contour by [distance] for stroke coverage.
  ui.Path strokeOutlineAt(double distance);
}

/// An open shape whose effects use the filled stroke band for coverage.
abstract interface class StrokeSurfaceGeometry {}

/// The stroke's coverage viewed as a filled surface for backdrop effects.
final class StrokeSurface extends ShapeGeometry {
  /// Uses the outline and bounds of the painted band.
  StrokeSurface(FilledBand band) : _ink = band.path, super(band.bounds);

  final ui.Path _ink;

  @override
  List<ui.Path> get fillRegions => <ui.Path>[_ink];

  @override
  List<ShapeContour> get strokeContours => const <ShapeContour>[];

  @override
  ui.Path outlineAt(double distance) => _ink;
}

/// A shape's fill regions, stroke contours and offset outlines.
///
/// It's made for one box; its outlines are made once, when first asked for. Equal geometries draw alike.
@immutable
abstract base class ShapeGeometry {
  /// The geometry of a shape in [box].
  ShapeGeometry(this.box);

  /// The layer's box, from its top-left: where its paints and blurs are placed.
  final ui.Rect box;

  /// The paths a fill covers, with each region using its own winding rule.
  List<ui.Path> get fillRegions;

  /// The contours a stroke follows, in drawing order.
  List<ShapeContour> get strokeContours;

  /// The sharp points of the outline that sampling along a path can miss.
  List<ui.Offset> get outlineVertices => const <ui.Offset>[];

  /// The union of the fill regions, also used to clip a backdrop effect.
  late final ui.Path? closedOutline = _fillOutline();

  /// The closed contours a stroke follows.
  late final ui.Path? closedStrokeOutline = _joinStrokes(closed: true);

  /// The open contours a stroke follows down their centers.
  late final ui.Path? openOutline = _joinStrokes(closed: false);

  ui.Path? _fillOutline() {
    final List<ui.Path> regions = fillRegions;
    ui.Path? outline;
    for (final ui.Path region in regions) {
      outline = outline == null ? region : ui.Path.combine(.union, outline, region);
    }
    return outline;
  }

  ui.Path? _joinStrokes({required bool closed}) {
    final List<ui.Path> paths = <ui.Path>[
      for (final ShapeContour contour in strokeContours)
        if (contour.closed == closed) contour.path,
    ];
    if (paths.length < 2) return paths.firstOrNull;
    final ui.Path outline = ui.Path();
    for (final ui.Path path in paths) {
      outline.addPath(path, .zero);
    }
    return outline;
  }

  /// Adjusts the closed outline by [distance] as a spread shadow sees it.
  ui.Path outlineAt(double distance);

  /// The rounded box for fast painting, or `null` when the shape draws from its outlines alone.
  RoundedBoxGeometry? get roundedBox => null;

  /// The outline that supports independent weights for [Stroke.sides], or `null` for uniform weight.
  SidedOutline? get sidedOutline => null;

  /// The pieces of each contour in order, with one whole dash pattern fitted to each piece. Only pieces of the same
  /// contour can share a dash at their ends.
  List<List<ui.Path>> dashPieces({required bool closed}) => <List<ui.Path>>[
    for (final ShapeContour contour in strokeContours)
      if (contour.closed == closed)
        for (final ui.Path path in _contourPaths(contour.path)) <ui.Path>[path],
  ];

  ui.Path _dashed(List<double> dashes, {required bool closed}) {
    final List<List<ui.Path>> pieces = dashPieces(closed: closed);
    if (pieces.length == 1) return dashedOutline(pieces.single, dashes, closed: closed);
    final ui.Path path = ui.Path();
    for (final List<ui.Path> contour in pieces) {
      path.addPath(dashedOutline(contour, dashes, closed: closed), .zero);
    }
    return path;
  }

  /// The band of [stroke] with its width profile restarted along each contour in its original direction.
  ui.Path widthBand(Stroke stroke, {required bool closed}) => profiledPath(<ProfileContour>[
    for (final ShapeContour contour in strokeContours)
      if (contour.closed == closed)
        for (final ui.PathMetric metric in contour.path.computeMetrics()) _sampleProfile(metric, closed: closed),
  ], stroke);

  /// Whether [position] is inside the outline: never inside an open one, which closes round nothing.
  bool contains(ui.Offset position) => closedOutline?.contains(position) ?? false;

  /// Whether [position] lies within [distance] of the outline: where a point hits an open outline's stroke.
  bool nearOutline(ui.Offset position, double distance) {
    final ui.Path? outline = openOutline;
    if (outline == null || !outline.getBounds().inflate(distance).contains(position)) return false;
    for (final ui.PathMetric metric in outline.computeMetrics()) {
      // The outline as chords at most a unit long, each measured as a straight segment.
      final int steps = math.max(1, metric.length.ceil());
      ui.Offset? from = metric.getTangentForOffset(0)?.position;
      for (int k = 1; k <= steps && from != null; k++) {
        final ui.Offset? to = metric.getTangentForOffset(metric.length * k / steps)?.position;
        if (to == null) break;
        if (_distanceToSegment(position, from, to) <= distance) return true;
        from = to;
      }
    }
    return false;
  }

  /// The band [stroke] paints at its position and weight along the closed outline; null when it paints nothing.
  /// A shape that offers [sidedOutline] draws a stroke whose sides differ itself.
  StrokeBand? closedBand(Stroke stroke) {
    final ui.Path? outline = closedStrokeOutline;
    if (outline == null || !stroke.weights.any((double w) => w > 0)) return null;
    return _closedBand(outline, stroke);
  }

  StrokeBand _closedBand(ui.Path outline, Stroke stroke) {
    if (stroke.styled) return _styledBand(outline, stroke);
    final double outer = stroke.outset;
    final double inner = outer - stroke.weight;
    final RoundedBoxGeometry? rounded = roundedBox;
    final ui.RRect? outerBox = rounded?.roundedBoxAt(outer);
    final ui.RRect? innerBox = outerBox == null ? null : rounded!.roundedBoxAt(inner);
    if (outerBox == null || innerBox == null) return _styledBand(outline, stroke);
    // Too thick for a hole: the band fills the whole outer shape.
    if (box.inflate(inner).isEmpty) return FilledBand(ui.Path()..addRRect(outerBox));
    // Sharp corners: one outline along the band's middle, as Flutter draws a border.
    if (outerBox.isRect) return RectBand(box.inflate((outer + inner) / 2), width: outer - inner);
    return RingBand(outerBox, innerBox);
  }

  /// [stroke] drawn by its settings: the outline, or its dashes, stroked with its caps, join and miter limit, twice as
  /// wide for an inside or outside stroke and cut to that side; or its band of varying width, cut alike.
  StrokeBand _styledBand(ui.Path outline, Stroke stroke) {
    final List<double> dashes = stroke.drawnSettings.dashes;
    final ui.Path? clip = switch (stroke.position) {
      .center => null,
      .inside => outline,
      // Wide enough for a miter at the limit and a square cap.
      .outside => outsideOf(
        outline,
        outline.getBounds().inflate(stroke.weight * (2 + stroke.drawnSettings.miterLimit) + boundsSlack),
      ),
    };
    if (stroke.profiled) return FilledBand(widthBand(stroke, closed: true), clip: clip);
    return StrokedBand(
      dashes.isEmpty ? outline : _dashed(dashes, closed: true),
      width: stroke.position == .center ? stroke.weight : 2 * stroke.weight,
      settings: stroke.drawnSettings,
      clip: clip,
    );
  }

  /// [stroke] on an open outline's middle: the outline, or its dashes, stroked [Stroke.weight] wide and joined by its
  /// settings, its end points cut square and its dashes' ends by the dash cap; or its band of varying width.
  StrokeBand? openBand(Stroke stroke) {
    final ui.Path? outline = openOutline;
    if (outline == null || stroke.weight <= 0) return null;
    if (stroke.profiled) return FilledBand(widthBand(stroke.copyWith(position: .center), closed: false));
    final BasicStrokeSettings settings = stroke.drawnSettings;
    final List<double> dashes = settings.dashes;
    return StrokedBand(
      dashes.isEmpty ? outline : _dashed(dashes, closed: false),
      width: stroke.weight,
      settings: dashes.isEmpty ? settings.copyWith(dashCap: .none) : settings,
    );
  }
}

Iterable<ui.Path> _contourPaths(ui.Path path) sync* {
  final List<ui.PathMetric> metrics = path.computeMetrics().toList();
  if (metrics.length == 1) {
    yield path;
  } else {
    for (final ui.PathMetric metric in metrics) {
      final ui.Path piece = metric.extractPath(0, metric.length);
      if (metric.isClosed) piece.close();
      yield piece;
    }
  }
}

ProfileContour _sampleProfile(ui.PathMetric metric, {required bool closed}) {
  const double cornerDot = 0.996194698; // cos(5°)
  final List<ui.Offset> points = <ui.Offset>[];
  final List<bool> curved = <bool>[];
  final ui.Tangent? first = metric.getTangentForOffset(0);
  if (first != null) {
    final int steps = math.max(8, (metric.length * 2).ceil());
    ui.Tangent from = first;
    double start = 0;
    void chord(double a, ui.Tangent from, double b, ui.Tangent to) {
      final double dot = from.vector.dx * to.vector.dx + from.vector.dy * to.vector.dy;
      // Shorten chords at abrupt turns so they do not cut across a corner.
      if (dot < cornerDot && b - a > 1 / 64) {
        final double middle = (a + b) / 2;
        final ui.Tangent at = metric.getTangentForOffset(middle)!;
        chord(a, from, middle, at);
        chord(middle, at, b, to);
      } else {
        points.add(from.position);
        curved.add(dot >= cornerDot && dot < 0.999999);
      }
    }

    for (int i = 1; i <= steps; i++) {
      final double end = metric.length * i / steps;
      final ui.Tangent to = metric.getTangentForOffset(end)!;
      chord(start, from, end, to);
      from = to;
      start = end;
    }
    if (!closed) {
      points.add(from.position);
      curved.add(false);
    }
  }
  return (points: points, curved: curved, closed: closed);
}

double _distanceToSegment(ui.Offset p, ui.Offset a, ui.Offset b) {
  final ui.Offset ab = b - a;
  final double lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (p - a).distance;
  final double t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lengthSquared).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}
