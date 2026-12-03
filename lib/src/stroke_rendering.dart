import 'dart:math' as math;

import 'fill.dart';
import 'paints.dart';
import 'stroke.dart';
import 'stroke_dashes.dart' show dashesNothing;

/// The actual paint, width and bounds of a stroke.
extension StrokeRendering on Stroke {
  /// The basic settings used for drawing.
  ///
  /// A pattern without positive elements is solid. Dynamic and brush settings use the basic defaults until drawn.
  BasicStrokeSettings get drawnSettings => switch (settings) {
    final BasicStrokeSettings basic
        when basic.widthProfile.points.isNotEmpty && basic.dashes.isNotEmpty && sides == null =>
      basic.copyWith(style: const StrokeStyle.solid()),
    final BasicStrokeSettings basic when basic.dashes.isNotEmpty && dashesNothing(basic.dashes) => basic.copyWith(
      style: const StrokeStyle.solid(),
    ),
    final BasicStrokeSettings basic => basic,
    DynamicStrokeSettings() || BrushStrokeSettings() => const BasicStrokeSettings(),
  };

  /// Whether its width follows a width profile: a solid stroke of one weight all round with a nonuniform profile.
  bool get profiled {
    final BasicStrokeSettings drawn = drawnSettings;
    return drawn.widthProfile.points.isNotEmpty && drawn.dashes.isEmpty && sides == null;
  }

  /// Each side's weight, defaulting to [Stroke.weight] all round.
  StrokeSides get weights => sides ?? StrokeSides.all(weight);

  /// Whether the band needs a width profile, dashes, or a different join from a solid mitered rectangle.
  bool get styled {
    final BasicStrokeSettings drawn = drawnSettings;
    return drawn.dashes.isNotEmpty || drawn.join != .miter || drawn.miterLimit < math.sqrt2 || profiled;
  }

  /// Whether it paints anything: some weight and a paint that shows.
  bool get shows => weights.any((double w) => w > 0) && fill.any((Fill f) => f.shows);

  /// How far the outer edge extends past the shape's edge: its furthest side's.
  double get outset => position.outset(weights.max);
}
