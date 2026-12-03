import 'dart:math' as math;
import 'dart:ui' as ui;

import 'draw_commands.dart';
import 'stroke.dart';
import 'stroke_rendering.dart';

/// [paint] set to stroke [width] wide with [settings]' dash caps, join and miter limit; without settings, with
/// square-cut ends and mitered corners to a limit of 4, the canvas's own.
ui.Paint strokePaint(ui.Paint paint, double width, [BasicStrokeSettings? settings]) => paint
  ..style = .stroke
  ..strokeWidth = width
  ..strokeCap = settings == null ? .butt : strokeCapOf(settings.dashCap)
  ..strokeJoin = switch (settings?.join) {
    null || .miter => .miter,
    .bevel => .bevel,
    .round => .round,
  }
  ..strokeMiterLimit = settings?.miterLimit ?? 4;

/// A stroke's band along a shape's edge, as the shape's geometry makes it, drawn in any one of the stroke's paints.
sealed class StrokeBand {
  const StrokeBand();

  DrawCommand _command(ui.Paint paint);

  /// Everything it paints lies within it.
  ui.Rect get bounds;
}

/// The band drawn with [paint], which it sets to stroke where it strokes.
DrawCommand strokeBandCommand(StrokeBand band, ui.Paint paint) => band._command(paint);

/// [path] stroked [width] wide as [settings] say (or with the canvas's own ends and joins), within [clip]: an inside or
/// outside stroke is drawn twice as wide and cut to its side.
final class StrokedBand extends StrokeBand {
  /// Strokes [path] [width] wide.
  const StrokedBand(this.path, {required this.width, this.settings, this.clip});

  /// What's stroked: the outline, or its dashes.
  final ui.Path path;

  /// How wide it's stroked.
  final double width;

  /// Its ends, joins and miter limit; null for the canvas's own.
  final BasicStrokeSettings? settings;

  /// The side it's cut to; null for none.
  final ui.Path? clip;

  @override
  DrawCommand _command(ui.Paint paint) => PathCommand(path, strokePaint(paint, width, settings), clip: clip);

  /// Half its width past [path] as far as a square end's corner or a miter at its limit reaches.
  @override
  ui.Rect get bounds {
    final double miter = switch (settings) {
      null => 4,
      final BasicStrokeSettings drawn when drawn.join == .miter => drawn.miterLimit,
      _ => 1,
    };
    return path.getBounds().inflate(width / 2 * math.max(math.sqrt2, miter));
  }
}

/// [path] filled, within [clip]: the band itself as a shape.
final class FilledBand extends StrokeBand {
  /// Fills [path].
  const FilledBand(this.path, {this.clip, this._paintBounds});

  /// The band.
  final ui.Path path;

  /// The side it's cut to; null for none.
  final ui.Path? clip;

  final ui.Rect? _paintBounds;

  @override
  DrawCommand _command(ui.Paint paint) => PathCommand(path, paint, clip: clip);

  @override
  ui.Rect get bounds => _paintBounds ?? path.getBounds();
}

/// [rect] stroked [width] wide: a sharp box's band along its middle, as Flutter draws a border.
final class RectBand extends StrokeBand {
  /// Strokes [rect].
  const RectBand(this.rect, {required this.width});

  /// The band's middle.
  final ui.Rect rect;

  /// The band's width.
  final double width;

  @override
  DrawCommand _command(ui.Paint paint) => RectCommand(rect, strokePaint(paint, width));

  @override
  ui.Rect get bounds => rect.inflate(width / 2);
}

/// The ring between two rounded rects, as Flutter draws a rounded border, pixel for pixel.
final class RingBand extends StrokeBand {
  /// The ring between [outer] and [inner].
  const RingBand(this.outer, this.inner);

  /// The band's outer edge.
  final ui.RRect outer;

  /// The band's inner edge.
  final ui.RRect inner;

  @override
  DrawCommand _command(ui.Paint paint) => RingCommand(outer, inner, paint);

  @override
  ui.Rect get bounds => outer.outerRect;
}

/// The dashes of a stroke whose sides differ, drawn as one shape.
final class DashPartsBand extends StrokeBand {
  /// Draws [parts].
  const DashPartsBand(this.parts);

  /// The dashes.
  final DashParts parts;

  @override
  DrawCommand _command(ui.Paint paint) => DashPartsCommand(parts, paint);

  @override
  ui.Rect get bounds => parts.band.getBounds();
}

/// How far [stroke] can paint past the outline it follows: its outside part, with the farthest miter corner.
double strokeReach(Stroke? stroke) =>
    stroke == null ? 0 : stroke.outset * math.max(1, stroke.drawnSettings.miterLimit) + 1;
