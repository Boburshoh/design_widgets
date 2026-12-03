import 'dart:math' as math;
import 'dart:ui' as ui;

import 'appearance.dart';
import 'corner_radius.dart';
import 'draw_commands.dart' show DashParts;
import 'effect_reach.dart' show boundsSlack;
import 'rectangle_corner_path.dart';
import 'rectangle_stroke_sides.dart' as side_paths;
import 'rectangle_width_band.dart';
import 'shape_geometry.dart';
import 'sided_outline.dart';
import 'stroke.dart';
import 'stroke_dashes.dart';
import 'stroke_painting.dart';
import 'stroke_rendering.dart';

/// A rectangle's corner radius and smoothing, used together by a frame's painters.
typedef FrameCorners = ({CornerRadius radius, int smoothing});

/// Holds a rectangle's geometry while its box and corners match.
final class KeptRectangleGeometry {
  RectangleGeometry? _geometry;

  /// The cached geometry for [box] and [corners].
  RectangleGeometry forBox(ui.Rect box, FrameCorners corners) {
    final RectangleGeometry? current = _geometry;
    if (current != null &&
        current.box == box &&
        current.cornerRadius == corners.radius &&
        current.cornerSmoothing == corners.smoothing) {
      return current;
    }
    return _geometry = RectangleGeometry(box, cornerRadius: corners.radius, cornerSmoothing: corners.smoothing);
  }

  /// Drops the geometry it holds, to be made again when next asked for.
  void forget() => _geometry = null;
}

/// A rectangle's geometry: [box] with [cornerRadius] corners, smoothed by [cornerSmoothing] percent. Its outline is a
/// rounded rect while its corners aren't smoothed, and each of a stroke's sides takes its own weight.
final class RectangleGeometry extends ShapeGeometry implements RoundedBoxGeometry, SidedOutline {
  /// The rectangle of [box], its corners rounded by [cornerRadius] and smoothed by [cornerSmoothing].
  RectangleGeometry(super.box, {this.cornerRadius = .zero, this.cornerSmoothing = 0});

  /// The rectangle in [box] with the corners specified by [appearance].
  RectangleGeometry.fromAppearance(ui.Rect box, ShapeAppearance appearance)
    : this(box, cornerRadius: appearance.cornerRadius, cornerSmoothing: appearance.cornerSmoothing);

  @override
  final CornerRadius cornerRadius;

  /// How smooth the rounded corners are, in whole percent.
  final int cornerSmoothing;

  late final CornerRadius _fittedRadii = fitCornerRadii(box, cornerRadius);

  @override
  late final List<ui.Path> fillRegions = <ui.Path>[outlineAt(0)];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[ShapeContour(path: fillRegions.single, closed: true)];

  @override
  List<ui.Offset> get outlineVertices => <ui.Offset>[
    if (cornerRadius.topLeft == 0) box.topLeft,
    if (cornerRadius.topRight == 0) box.topRight,
    if (cornerRadius.bottomRight == 0) box.bottomRight,
    if (cornerRadius.bottomLeft == 0) box.bottomLeft,
  ];

  /// Every round corner grows with the outline and shrinks with it; a sharp one stays sharp, as a miter keeps it.
  @override
  ui.Path outlineAt(double distance) {
    final ui.Rect edge = box.inflate(distance);
    if (distance < 0 && edge.isEmpty) return ui.Path();
    return cornerPath(edge, cornerRadius.expand(distance), cornerSmoothing);
  }

  @override
  RoundedBoxGeometry get roundedBox => this;

  @override
  ui.RRect? roundedBoxAt(double distance) =>
      cornerSmoothing == 0 ? cornerRadius.expand(distance).toRRect(box.inflate(distance)) : null;

  @override
  SidedOutline get sidedOutline => this;

  @override
  bool get hasSmoothedCorners => cornerSmoothing > 0 && !cornerRadius.isZero;

  @override
  ui.Path outlineBySides(SideOffsets by, LineJoin join, {bool bevel = false}) =>
      side_paths.sidedOutline(box, _fittedRadii, by, join, bevel: bevel, cubic: hasSmoothedCorners);

  /// Each side and each corner its own piece.
  @override
  List<List<ui.Path>> dashPieces({required bool closed}) => <List<ui.Path>>[
    if (closed) cornerOutlinePieces(box, cornerRadius, cornerSmoothing),
  ];

  @override
  ui.Path widthBand(Stroke stroke, {required bool closed}) =>
      rectangleWidthBand(box, cornerRadius, cornerSmoothing, stroke);

  @override
  ({CornerRadius radius, int smoothing}) get glassCorners => (radius: _fittedRadii, smoothing: cornerSmoothing);

  @override
  ui.Path? get glassClip => roundedBoxAt(0) == null ? closedOutline : null;

  @override
  StrokeBand? closedBand(Stroke stroke) {
    if (stroke.sides == null || !stroke.weights.any((double w) => w > 0)) return super.closedBand(stroke);
    if (stroke.drawnSettings.dashes.isNotEmpty) return DashPartsBand(_dashedSides(stroke));
    // Uneven sides: the band between the outer edge and the inner one, each moved side by side.
    final BasicStrokeSettings settings = stroke.drawnSettings;
    final bool cutToShape = hasSmoothedCorners && stroke.position != .center;
    final SideOffsets outer = outerOffsets(cutToShape ? stroke.copyWith(position: .outside) : stroke);
    final SideOffsets inner = innerOffsets(cutToShape ? stroke.copyWith(position: .inside) : stroke);
    final ui.Path band = outlineBySides(outer, settings.join, bevel: settings.miterLimit < math.sqrt2)
      ..addPath(outlineBySides(inner, .miter), ui.Offset.zero)
      ..fillType = .evenOdd;
    final ui.Path? clip = switch (stroke.position) {
      .inside when cutToShape => closedStrokeOutline!,
      .outside when cutToShape => outsideOf(closedStrokeOutline!, band.getBounds().inflate(boundsSlack)),
      _ => null,
    };
    return FilledBand(clip == null ? band : ui.Path.combine(.intersect, band, clip));
  }

  /// Dashes along a stroke whose sides differ: laid as any stroke's, each part as wide as its side's band; a dash
  /// turning a sharp corner fills the corner's outer square, as a miter does. A side's dash is the rectangle across its
  /// band; a rounded corner's is its stroke cut to the band.
  DashParts _dashedSides(Stroke stroke) {
    final BasicStrokeSettings settings = stroke.drawnSettings;
    final List<OutlineSidePiece> pieces = cornerOutlineSides(box, cornerRadius, cornerSmoothing);
    final StrokeSides w = stroke.weights;
    final SideOffsets out = outerOffsets(stroke), inner = innerOffsets(stroke);
    double weightOf(RectangleSide side) => switch (side) {
      .top => w.top,
      .right => w.right,
      .bottom => w.bottom,
      .left => w.left,
    };
    // How far a cap carries a side's dash on past its ends.
    double capOf(RectangleSide side) => settings.dashCap == .none ? 0 : weightOf(side) / 2;
    final List<ui.RRect> rects = <ui.RRect>[];
    final List<(ui.Path, double)> arcs = <(ui.Path, double)>[];
    for (final List<DashPart> run
        in dashRuns(<ui.Path>[for (final p in pieces) p.path], settings.dashes) ?? const <List<DashPart>>[]) {
      for (final (int k, DashPart part) in run.indexed) {
        final List<RectangleSide> sides = pieces[part.piece].sides;
        if (sides.length == 2) {
          // Twice the width, so an inside or outside band is covered before it's cut.
          arcs.add((part.metric.extractPath(part.from, part.to), 2 * sides.map(weightOf).reduce(math.max)));
        } else {
          final ui.Offset a = part.metric.getTangentForOffset(part.from)!.position;
          final ui.Offset b = part.metric.getTangentForOffset(part.to)!.position;
          final double cap = capOf(sides.single);
          final double lo = math.min(a.dx, b.dx) - cap, hi = math.max(a.dx, b.dx) + cap;
          final double top = math.min(a.dy, b.dy) - cap, bottom = math.max(a.dy, b.dy) + cap;
          final ui.Rect dash = switch (sides.single) {
            .top => ui.Rect.fromLTRB(lo, a.dy - out.top, hi, a.dy - inner.top),
            .right => ui.Rect.fromLTRB(a.dx + inner.right, top, a.dx + out.right, bottom),
            .bottom => ui.Rect.fromLTRB(lo, a.dy + inner.bottom, hi, a.dy + out.bottom),
            .left => ui.Rect.fromLTRB(a.dx - out.left, top, a.dx - inner.left, bottom),
          };
          // A round cap rounds each end across the side's own band.
          rects.add(ui.RRect.fromRectAndRadius(dash, ui.Radius.circular(settings.dashCap == .round ? cap : 0)));
        }
        if (k == run.length - 1) continue;
        final List<RectangleSide> from = sides, to = pieces[run[k + 1].piece].sides;
        // Straight on into straight: a sharp corner.
        if (from.length != 1 || to.length != 1 || from.single == to.single) continue;
        final ui.Offset at = part.metric.getTangentForOffset(part.to)!.position;
        final Set<RectangleSide> both = <RectangleSide>{from.single, to.single};
        final double dx = both.contains(RectangleSide.right) ? out.right : -out.left;
        final double dy = both.contains(RectangleSide.top) ? -out.top : out.bottom;
        if (dx != 0 && dy != 0) rects.add(ui.RRect.fromRectXY(ui.Rect.fromPoints(at, at.translate(dx, dy)), 0, 0));
      }
    }
    final ui.Path band = outlineBySides(out, settings.join, bevel: settings.miterLimit < math.sqrt2)
      ..addPath(outlineBySides(inner, .miter), ui.Offset.zero)
      ..fillType = .evenOdd;
    return DashParts(rects: rects, arcs: arcs, band: band, cap: settings.dashCap);
  }

  @override
  bool operator ==(Object other) =>
      other is RectangleGeometry &&
      other.box == box &&
      other.cornerRadius == cornerRadius &&
      other.cornerSmoothing == cornerSmoothing;

  @override
  int get hashCode => Object.hash(box, cornerRadius, cornerSmoothing);
}
