import 'dart:ui' as ui;

import 'blur_quality.dart';
import 'effect_plan.dart';
import 'stroke.dart' show DashCap;

/// The canvas's end of a line for a dash's [cap].
ui.StrokeCap strokeCapOf(DashCap cap) => switch (cap) {
  .none => .butt,
  .square => .square,
  .round => .round,
};

/// Draws [commands] in turn on [canvas], within [clip] when there is one.
void drawAll(ui.Canvas canvas, List<DrawCommand> commands, {ui.Path? clip}) {
  if (commands.isEmpty) return;
  if (clip != null) {
    canvas
      ..save()
      ..clipPath(clip);
  }
  for (final DrawCommand command in commands) {
    command.draw(canvas);
  }
  if (clip != null) canvas.restore();
}

/// One shape drawn with one paint, within [clip] when there is one: what a shape's paint plan is made of.
sealed class DrawCommand {
  const DrawCommand(this.paint, {this.clip});

  /// What it's drawn with.
  final ui.Paint paint;

  /// Where it's cut to; null for nowhere.
  final ui.Path? clip;

  /// Draws it on [canvas], using [withPaint] in place of its paint when supplied.
  void draw(ui.Canvas canvas, {ui.Paint? withPaint}) {
    final ui.Path? clip = this.clip;
    if (clip == null) return _drawShape(canvas, withPaint ?? paint);
    canvas
      ..save()
      ..clipPath(clip);
    _drawShape(canvas, withPaint ?? paint);
    canvas.restore();
  }

  /// Draws it on [canvas] within [within] as well, when there is one.
  void drawWithin(ui.Canvas canvas, ui.Path? within) {
    if (within == null) return draw(canvas);
    canvas
      ..save()
      ..clipPath(within);
    draw(canvas);
    canvas.restore();
  }

  void _drawShape(ui.Canvas canvas, ui.Paint paint);
}

/// [path] drawn with [paint].
final class PathCommand extends DrawCommand {
  /// Draws [path] with [paint], within [clip].
  const PathCommand(this.path, super.paint, {super.clip});

  /// What's drawn.
  final ui.Path path;

  @override
  void _drawShape(ui.Canvas canvas, ui.Paint paint) => canvas.drawPath(path, paint);
}

/// A shadow's [path] in its color, blurred apart from the canvas as [pass] draws blurs.
final class BlurredCommand extends DrawCommand {
  /// Draws [path] in [shadow]'s color, blurred by its blur as [pass] draws blurs.
  BlurredCommand(this.path, this.shadow, this.pass) : super(ui.Paint()..color = shadow.color.toColor());

  /// The shadow's shape.
  final ui.Path path;

  /// The shadow.
  final CastShadow shadow;

  /// How it's blurred.
  final BlurPass pass;

  @override
  void _drawShape(ui.Canvas canvas, ui.Paint paint) => pass.paint(
    canvas,
    blur: shadow.blur,
    sigma: shadow.sigma,
    bounds: path.getBounds().inflate(blurCut(shadow.blur) + 2),
    paint: ui.Paint()..blendMode = shadow.canvasBlendMode,
    draw: (ui.Canvas canvas) => canvas.drawPath(path, paint),
  );
}

/// [rect] drawn with [paint].
final class RectCommand extends DrawCommand {
  /// Draws [rect] with [paint].
  const RectCommand(this.rect, super.paint);

  /// What's drawn.
  final ui.Rect rect;

  @override
  void _drawShape(ui.Canvas canvas, ui.Paint paint) => canvas.drawRect(rect, paint);
}

/// The ring between two rounded rects, as Flutter draws a rounded border.
final class RingCommand extends DrawCommand {
  /// Draws the ring between [outer] and [inner] with [paint].
  const RingCommand(this.outer, this.inner, super.paint);

  /// The ring's outer edge.
  final ui.RRect outer;

  /// The ring's inner edge.
  final ui.RRect inner;

  @override
  void _drawShape(ui.Canvas canvas, ui.Paint paint) => canvas.drawDRRect(outer, inner, paint);
}

/// The dashes of a stroke whose sides differ: rounded rects across the sides' bands, and strokes along the corners
/// cut to [band].
final class DashParts {
  /// Dashes of [rects] and of [arcs], each a path stroked as wide as it says, cut to [band], their ends [cap]ped.
  const DashParts({required this.rects, required this.arcs, required this.band, required this.cap});

  /// Each straight dash, across its side's band.
  final List<ui.RRect> rects;

  /// Each dash along a rounded corner and how wide it's stroked.
  final List<(ui.Path, double)> arcs;

  /// The whole band, which the corners' dashes are cut to.
  final ui.Path band;

  /// The ends of the corners' dashes.
  final DashCap cap;
}

/// [parts] drawn with [paint] as one shape.
final class DashPartsCommand extends DrawCommand {
  /// Draws [parts] with [paint].
  const DashPartsCommand(this.parts, super.paint);

  /// The dashes.
  final DashParts parts;

  @override
  void _drawShape(ui.Canvas canvas, ui.Paint paint) {
    // The parts meet and overlap: drawn as one shape, then painted through, so a see-through paint doesn't build up.
    final ui.Rect bounds = parts.band.getBounds();
    canvas.saveLayer(bounds, ui.Paint()..blendMode = paint.blendMode);
    // One path, so where a capped dash runs into the next their shared edge is smoothed once, not built up.
    final ui.Path rects = ui.Path();
    for (final ui.RRect rect in parts.rects) {
      rects.addRRect(rect);
    }
    canvas.drawPath(rects, ui.Paint());
    if (parts.arcs.isNotEmpty) {
      final ui.Paint stroking = ui.Paint()
        ..style = .stroke
        ..strokeCap = strokeCapOf(parts.cap);
      canvas
        ..save()
        ..clipPath(parts.band);
      for (final (ui.Path path, double width) in parts.arcs) {
        canvas.drawPath(path, stroking..strokeWidth = width);
      }
      canvas.restore();
    }
    canvas
      ..drawRect(bounds, ui.Paint.from(paint)..blendMode = .srcIn)
      ..restore();
  }
}
