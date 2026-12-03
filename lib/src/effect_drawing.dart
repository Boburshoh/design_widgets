import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// A drawing on a canvas or a context that can also paint composited children.
sealed class EffectDrawing {
  const EffectDrawing();

  /// The canvas for this part of the drawing.
  ui.Canvas get canvas;

  /// Paints this drawing on its current target.
  void paint();

  /// Places [around] around the drawing, rebinding it to the target when the filter runs.
  EffectDrawing wrapped(void Function(EffectDrawing inner) around) => switch (this) {
    CanvasDrawing(:final canvas, :final draw) => CanvasDrawing(
      canvas,
      (ui.Canvas target) => around(CanvasDrawing(target, draw)),
    ),
    ContextDrawing(:final context, :final draw) => ContextDrawing(
      context,
      (PaintingContext target) => around(ContextDrawing(target, draw)),
    ),
  };
}

/// A drawing that paints entirely on its canvas.
final class CanvasDrawing extends EffectDrawing {
  /// Draws [draw] onto [canvas].
  const CanvasDrawing(this.canvas, this.draw);

  @override
  final ui.Canvas canvas;

  /// Paints on the supplied canvas.
  final void Function(ui.Canvas canvas) draw;

  @override
  void paint() => draw(canvas);
}

/// A drawing that may add layers to its context.
final class ContextDrawing extends EffectDrawing {
  /// Draws [draw] into [context].
  const ContextDrawing(this.context, this.draw);

  /// The target that carries the drawing's layers.
  final PaintingContext context;

  /// Paints into the supplied context.
  final void Function(PaintingContext context) draw;

  @override
  ui.Canvas get canvas => context.canvas;

  @override
  void paint() => draw(context);
}
