import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The effects a backdrop can show, or a drawing can leave out.
enum BackdropEffects {
  /// Neither effect.
  none(0),

  /// Glass.
  glass(1),

  /// Background blur.
  backgroundBlur(2),

  /// Glass and background blur together.
  both(3);

  const BackdropEffects(this._bits);

  final int _bits;

  /// The set described by the two effect flags.
  static BackdropEffects of({required bool glass, required bool backgroundBlur}) =>
      values[(glass ? 1 : 0) | (backgroundBlur ? 2 : 0)];

  /// Effects in either set.
  BackdropEffects adding(BackdropEffects other) => values[_bits | other._bits];

  /// Effects shared by both sets.
  BackdropEffects keeping(BackdropEffects other) => values[_bits & other._bits];

  /// Effects left after removing [other].
  BackdropEffects removing(BackdropEffects other) => values[_bits & ~other._bits];
}

/// Marks a render object that paints into a drawing itself when it omits effects, leaving its on-screen layer alone.
abstract interface class PaintsOutsideRetainedLayer {}

/// The effects omitted by [context]'s drawing.
BackdropEffects omittedBackdropEffectsIn(PaintingContext context) => switch (context) {
  BackdropPaintScope(:final BackdropEffects omittedEffects) => omittedEffects,
  _ => .none,
};

// Flutter creates the context that repaints a composited child, so this scope follows the synchronous paint call.
bool _preparingBackdropBoundaries = false;

/// Whether the framework is preparing a boundary that will be painted through for the screen.
bool get preparingBackdropBoundaries => _preparingBackdropBoundaries;

/// The repaint boundaries [context]'s drawing paints itself ([BackdropPaintScope.paintedThrough]); none for a context
/// of the framework's own.
Set<RenderObject> paintedThroughIn(PaintingContext context) => switch (context) {
  BackdropPaintScope(:final Set<RenderObject> paintedThrough) => paintedThrough,
  _ => const <RenderObject>{},
};

/// Carries into the contexts a drawing creates what it paints itself in place of the layers kept for the screen:
/// its frames when it omits effects, and the repaint boundaries it paints through.
mixin BackdropPaintScope on PaintingContext {
  /// What this drawing leaves out.
  BackdropEffects get omittedEffects;

  /// The repaint boundaries this drawing paints itself: each holds a layer that is handed what's below it for this
  /// paint, which the painting the boundary keeps was made without.
  Set<RenderObject> get paintedThrough;

  /// Lets Flutter service any pending paints of these boundaries before a backdrop is handed to them.
  void prepareBoundaries(List<RenderObject> boundaries) {
    if (omittedEffects != .none || boundaries.isEmpty) return;
    final LayerHandle<OffsetLayer> container = LayerHandle<OffsetLayer>(OffsetLayer());
    final bool wasPreparing = _preparingBackdropBoundaries;
    _preparingBackdropBoundaries = true;
    try {
      final PaintingContext context = _BoundaryPaintContext(container.layer!);
      for (final RenderObject boundary in boundaries.reversed) {
        context.paintChild(boundary, Offset.zero);
      }
    } finally {
      _preparingBackdropBoundaries = wasPreparing;
      container.layer = null;
    }
  }

  @override
  void paintChild(RenderObject child, Offset offset) {
    // Composited, it would bring the layer it keeps for the screen, with its effects or with an old backdrop.
    final bool drawsWithoutRetainedLayer =
        omittedEffects != .none &&
        (child is PaintsOutsideRetainedLayer ||
            omittedEffects.keeping(.backgroundBlur) != .none && child.isRepaintBoundary);
    if (drawsWithoutRetainedLayer || paintedThrough.contains(child)) {
      // The framework reports a failing paint and goes on with the parent's; painted here, it's reported here.
      try {
        child.paint(this, offset);
      } catch (exception, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: exception,
            stack: stack,
            library: 'design_widgets',
            context: ErrorDescription('while painting a layer in place of the one it keeps for the screen'),
          ),
        );
      }
      return;
    }
    super.paintChild(child, offset);
  }

  @override
  PaintingContext createChildContext(ContainerLayer childLayer, Rect bounds) =>
      omittedEffects != .none || paintedThrough.isNotEmpty
      ? _ScopedContext(childLayer, bounds, omittedEffects, paintedThrough)
      : super.createChildContext(childLayer, bounds);
}

// Flutter clears the dirty flag and maintains the boundary's layer in paintChild. Leave that layer out of the
// drawing so the boundary's visible paint can use the backdrop its frame hands over.
final class _BoundaryPaintContext extends PaintingContext {
  _BoundaryPaintContext(OffsetLayer container) : super(container, Rect.zero);

  @override
  void appendLayer(Layer layer) {}
}

final class _ScopedContext extends PaintingContext with BackdropPaintScope {
  _ScopedContext(super.containerLayer, super.estimatedBounds, this.omittedEffects, this.paintedThrough);

  @override
  final BackdropEffects omittedEffects;

  @override
  final Set<RenderObject> paintedThrough;
}
