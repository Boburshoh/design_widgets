import 'dart:ui';

import 'line_cap.dart';
import 'line_stroke.dart';
import 'shape_geometry.dart';
import 'stroke.dart';
import 'stroke_painting.dart';

/// The open segment and ink coverage of a line.
final class LineGeometry extends ShapeGeometry implements StrokeSurfaceGeometry {
  /// Creates a line in the given box.
  LineGeometry(super.box, this.startPoint, this.endPoint);

  /// The cap at the first point of the line.
  final LineCap startPoint;

  /// The cap at the last point of the line.
  final LineCap endPoint;

  @override
  List<Path> get fillRegions => const <Path>[];

  @override
  late final List<ShapeContour> strokeContours = <ShapeContour>[
    ShapeContour(
      path: Path()
        ..moveTo(box.left, box.top)
        ..lineTo(box.right, box.top),
      closed: false,
      startPoint: startPoint,
      endPoint: endPoint,
    ),
  ];

  @override
  List<Offset> get outlineVertices => <Offset>[box.topLeft, box.topRight];

  @override
  Path outlineAt(double distance) => Path();

  @override
  FilledBand? openBand(Stroke stroke) =>
      stroke.weight <= 0 || box.width <= 0 ? null : lineBand(box, strokeContours.single, stroke);

  @override
  Path widthBand(Stroke stroke, {required bool closed}) => closed ? Path() : openBand(stroke)?.path ?? Path();
}
