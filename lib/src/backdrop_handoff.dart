import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'blend_drawing.dart';
import 'effect.dart';
import 'glass_drawing.dart' show glassReach;
import 'layer_wrapper.dart';
import 'offscreen_picture.dart';
import 'pixel_grid.dart' show screenPixelOf, viewPixelRatioOf;

/// A render object that supplies backdrops to its own children, and mixes them in the order it draws them. It keeps
/// what it worked out of each child until told that the child changed.
abstract interface class BackdropsOwnChildren {
  /// Tells it that a layer below it mixes otherwise than it did: by another blend mode, reading what's below it or
  /// no longer, or kept together by a wrapper or no longer.
  void mixingChanged();
}

/// Tells the frame that mixes [layer] in, if one holds it, that [layer] mixes otherwise than it did.
void notifyMixingOf(RenderObject layer) {
  for (RenderObject? box = layer.parent; box != null; box = box.parent) {
    if (box case final BackdropsOwnChildren frame) return frame.mixingChanged();
  }
}

/// Tells the frames on both sides of [wrapper] that it now keeps its child's drawing together, or no longer does: the
/// one outside takes the child's layers apart otherwise, and the one inside is then drawn by the one outside.
void passThroughChanged(RenderObject wrapper) {
  notifyMixingOf(wrapper);
  if (walkLayerWrappers(wrapper, throughDrawing: true).last case final BackdropsOwnChildren inside) {
    inside.mixingChanged();
  }
}

/// A render object that draws with a blend mode the canvas has none of, Plus darker or Soft light: a frame holding it
/// mixes it with what's drawn below it by a shader.
abstract interface class RenderDesignBlended {
  /// Its Plus darker or Soft light, its own or its one fill's while it passes through; null for any other.
  LayerBlendMode? get designBlendMode;
}

/// A render object that draws what's below it within its own paint, as a background blur does: the frame holding it
/// hands it [backdrop] while it paints it.
abstract interface class RenderDesignBackdropped {
  /// Whether it draws what's below it, so its frame must hand it over.
  bool get drawsBackdrop;

  /// What's below it, for the time its frame paints it; null otherwise.
  set backdrop(BackdropPainter? painter);

  /// How far past its box, in its own units, it takes in what's below.
  double get backdropReach;
}

/// A render object that may draw a glass over what's below it. A glass shows nothing of a glass below it, so a layer
/// holding one is painted again without it for what a glass above it reads.
abstract interface class RenderDesignGlazed implements RenderDesignBackdropped {
  /// Whether it draws a glass.
  bool get drawsGlass;
}

/// A reader whose blur uses source layers that intersect its painted surface.
abstract interface class SelectsBlurSources {
  /// The source-selection bounds in the reader's coordinates.
  Rect? get blurSourceIntersection;

  /// Whether the downsampled blur uses the nearest source pixel.
  bool get usesNearestBlurSource;
}

/// A reader that can select the drawing for each of its effects.
abstract interface class ReadsBackdropEffects implements RenderDesignBackdropped {
  /// The effects that this layer draws from the backdrop.
  BackdropEffects get backdropEffects;

  /// Whether the layer has a reader active with these effects left out.
  @internal
  bool drawsBackdropIn(BackdropEffects omitted);

  /// The available drawings for the duration of this layer's paint.
  @internal
  set layerBackdrops(LayerBackdrops? drawings);
}

/// A layer that passes its backdrop on to readers that may need several drawings, including one omitting both effects.
abstract interface class HandsBackdropToLayers implements ReadsBackdropEffects, RenderDesignGlazed {}

/// The backdrop for the current paint and its variants that leave out additional effects.
final class LayerBackdrops {
  /// Carries a primary painter and any additional versions needed by its readers.
  const LayerBackdrops(this.full, [this._alternates = const <BackdropEffects, BackdropPainter>{}, this._blur]);

  /// The primary drawing, shared by any readers that have no separate version.
  final BackdropPainter full;
  final Map<BackdropEffects, BackdropPainter> _alternates;
  final BackdropPainter? _blur;

  /// The drawing sampled by the background blur.
  BackdropPainter get blur => _blur ?? omitting(.backgroundBlur);

  /// The effects for which an alternate drawing was handed over.
  BackdropEffects get effectsWithAlternates => _alternates.keys.fold(
    BackdropEffects.none,
    (BackdropEffects effects, BackdropEffects next) => effects.adding(next),
  );

  /// The drawing with [effects] left out. A single drawing serves all readers when no replay is needed.
  BackdropPainter omitting(BackdropEffects effects) => _alternates[effects.keeping(effectsWithAlternates)] ?? full;

  /// Applies the same placement or paint to every version of the backdrop.
  LayerBackdrops map(BackdropPainter Function(BackdropPainter) wrap) => LayerBackdrops(
    wrap(full),
    <BackdropEffects, BackdropPainter>{
      for (final MapEntry<BackdropEffects, BackdropPainter> entry in _alternates.entries) entry.key: wrap(entry.value),
    },
    _blur == null ? null : wrap(_blur),
  );
}

/// Stores the handed backdrop and describes the blur and glass that read it.
mixin DrawsDesignBackdrop on RenderBox implements ReadsBackdropEffects {
  /// Whether a background blur reads this layer's backdrop.
  @internal
  bool get drawsBackgroundBlur;

  /// The layer's glass, when it has one.
  @protected
  Glass? get backdropGlass => null;

  /// Whether the layer draws its glass.
  @internal
  bool get drawsGlass => backdropGlass != null;

  @override
  @internal
  BackdropEffects get backdropEffects => BackdropEffects.of(glass: drawsGlass, backgroundBlur: drawsBackgroundBlur);

  @override
  bool get drawsBackdrop => backdropEffects != .none;

  @override
  @internal
  bool drawsBackdropIn(BackdropEffects omitted) => backdropEffects.removing(omitted) != .none;

  @override
  double get backdropReach => switch (backdropGlass) {
    final Glass glass => glassReach(glass, screenPixelOf(this)),
    null => 0,
  };

  LayerBackdrops? _backdrops;

  /// What the painting parent handed to this layer for each reader.
  @protected
  LayerBackdrops? get handedBackdrops => _backdrops;

  @override
  set backdrop(BackdropPainter? painter) => _backdrops = painter == null ? null : LayerBackdrops(painter);

  @override
  @internal
  set layerBackdrops(LayerBackdrops? drawings) => _backdrops = drawings;

  /// What a frame makes its steps from: what this reads of what's below it, and the blend mode it's mixed by.
  (bool, BackdropEffects, LayerBlendMode?) get _mixing => (
    drawsBackdrop,
    backdropEffects,
    switch (this as RenderBox) {
      RenderDesignBlended(:final LayerBlendMode? designBlendMode) => designBlendMode,
      _ => null,
    },
  );

  (bool, BackdropEffects, LayerBlendMode?)? _mixingSeen;

  /// Tells the frame that mixes this layer in when it mixes otherwise than when it was last painted or last told.
  /// Call it after a change to what [drawsBackdrop], [drawsGlass] or a blend mode is worked out from.
  @protected
  void mixingMayHaveChanged() {
    // Not laid out yet, it's read by its frame after the layout that follows.
    if (!hasSize) return;
    final (bool, BackdropEffects, LayerBlendMode?) now = _mixing;
    if (now == _mixingSeen) return;
    _mixingSeen = now;
    notifyMixingOf(this);
  }

  /// Notes how it mixes as it's painted: its frame made its steps from the same.
  @protected
  void mixingPainted() => _mixingSeen = _mixing;
}

/// The effects drawn from the backdrop by [reader].
BackdropEffects backdropEffectsOf(RenderDesignBackdropped? reader) => switch (reader) {
  ReadsBackdropEffects(:final BackdropEffects backdropEffects) => backdropEffects,
  RenderDesignGlazed(drawsGlass: true) => .glass,
  _ => .none,
};

/// The [wanted] effects that [box] or any of its children draws.
BackdropEffects heldBackdropEffects(RenderObject box, BackdropEffects wanted) {
  BackdropEffects found = switch (box) {
    final RenderDesignBackdropped reader => backdropEffectsOf(reader).keeping(wanted),
    _ => .none,
  };
  if (found != wanted) {
    box.visitChildren((RenderObject child) {
      final BackdropEffects remaining = wanted.removing(found);
      if (remaining != .none) found = found.adding(heldBackdropEffects(child, remaining));
    });
  }
  return found;
}

/// The layer within [box] that draws what's below it through a chain of single-child wrappers.
/// A frame or group hands its own layers their backdrops. Only readers still visible within the drawing need one.
RenderDesignBackdropped? backdroppedIn(RenderObject box, {BackdropEffects omittedEffects = .none}) {
  for (final RenderObject layer in walkLayerWrappers(box, throughDrawing: true, throughForeign: true)) {
    if (layer case final RenderDesignBackdropped target) {
      if (omittedEffects != .none && target is ReadsBackdropEffects) {
        return target.drawsBackdropIn(omittedEffects) ? target : null;
      }
      return target.drawsBackdrop ? target : null;
    }
    if (layer is BackdropsOwnChildren) return null;
  }
  return null;
}

/// Converts [drawings] from the coordinates of [holder] to those of [layer].
LayerBackdrops backdropWithin(RenderObject holder, RenderDesignBackdropped layer, LayerBackdrops drawings) {
  final Matrix4 toHolder = (layer as RenderBox).getTransformTo(holder);
  final Matrix4? fromHolder = toHolder.isIdentity() ? null : Matrix4.tryInvert(toHolder);
  if (fromHolder == null) return drawings;
  BackdropPainter placed(BackdropPainter paint) => (ui.Canvas canvas) {
    canvas
      ..save()
      ..transform(fromHolder.storage);
    paint(canvas);
    canvas.restore();
  };
  return drawings.map(placed);
}

/// Gives [target] its backdrop drawings for the duration of [paint].
void paintWithBackdrops(RenderDesignBackdropped target, LayerBackdrops drawings, void Function() paint) {
  void hand(LayerBackdrops? value) {
    if (target case final ReadsBackdropEffects reader) {
      reader.layerBackdrops = value;
    } else {
      final BackdropEffects omit = target is RenderDesignGlazed && target.drawsGlass ? .glass : .none;
      target.backdrop = value?.omitting(omit);
    }
  }

  hand(drawings);
  try {
    paint();
  } finally {
    hand(null);
  }
}

/// The additional omissions a reader needs, given the effects present below it and those already left out.
/// When all readers can share one drawing it is the only entry.
List<BackdropEffects> backdropScopesFor(
  RenderDesignBackdropped target,
  BackdropEffects omitted,
  BackdropEffects below,
) {
  final BackdropEffects reads = backdropEffectsOf(target).removing(omitted);
  final BackdropEffects alternatives = reads.keeping(below);
  return switch (alternatives) {
    .none => const <BackdropEffects>[.none],
    .glass || .backgroundBlur
        when reads == alternatives && !(target is HandsBackdropToLayers && target.drawsBackdropIn(.both)) =>
      <BackdropEffects>[alternatives],
    .glass || .backgroundBlur => <BackdropEffects>[.none, alternatives],
    .both => <BackdropEffects>[.none, .glass, .backgroundBlur, if (target is HandsBackdropToLayers) .both],
  };
}

/// Paints a layer through [paintLayer] into [context] while [target], the layer within it that draws what's below it,
/// is handed the requested [sources] over its box, at the screen's pixels. [owner] is the render object [offset]
/// is from. [beforePaint] runs after all snapshots, so the alternate layers are painted before the visible ones.
///
/// [under] is what lies below [owner] itself, in [owner]'s own units, when a frame above handed it over. Each
/// source then holds only what [owner] has drawn, and [target] gets that over the corresponding drawing of [under].
void paintHandingBackdrop(
  PaintingContext context,
  Offset offset, {
  required Map<BackdropEffects, DrawingSoFar> sources,
  LayerBackdrops? under,
  void Function()? beforePaint,
  required RenderObject owner,
  required RenderDesignBackdropped target,
  required void Function(PaintingContext context, Offset offset) paintLayer,
}) {
  final RenderBox box = target as RenderBox;
  final Matrix4 toOwner = box.getTransformTo(owner);
  final Matrix4? fromOwner = Matrix4.tryInvert(toOwner);
  final Rect area = MatrixUtils.transformRect(
    toOwner,
    (Offset.zero & box.size).inflate(target.backdropReach),
  ).shift(offset);
  final (Rect, double)? pixels = sources.values.first.pixelsOver(area, viewPixelRatioOf(owner));
  if (fromOwner == null || pixels == null) {
    beforePaint?.call();
    return paintLayer(context, offset);
  }
  final (Rect bounds, double scale) = pixels;
  final SelectsBlurSources? selection = target is SelectsBlurSources ? target as SelectsBlurSources : null;
  final Rect? intersection = selection?.blurSourceIntersection;
  final bool nearest = (selection?.usesNearestBlurSource ?? false) && _isAxisAligned(context.canvas, toOwner);
  final Rect? filter = intersection == null ? null : MatrixUtils.transformRect(toOwner, intersection).shift(offset);
  final List<ui.Image> images = <ui.Image>[];
  final Map<BackdropEffects, BackdropPainter> painters = <BackdropEffects, BackdropPainter>{};
  try {
    BackdropPainter replay(ui.Image image, BackdropPainter? base, {FilterQuality quality = .low}) =>
        (ui.Canvas canvas) {
          canvas
            ..save()
            ..transform(fromOwner.storage);
          base?.call(canvas);
          canvas
            ..drawImageRect(
              image,
              Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
              bounds.shift(-offset),
              // Read between pixels where the layer is turned from them; where it isn't, each lands on its own.
              Paint()..filterQuality = quality,
            )
            ..restore();
        };
    for (final MapEntry<BackdropEffects, DrawingSoFar>(key: omission, value: drawing) in sources.entries) {
      final ui.Image image = drawing.imageOver(bounds, scale);
      images.add(image);
      painters[omission] = replay(image, under?.omitting(drawing.omittedEffects));
    }
    BackdropPainter? selected;
    if (filter != null || nearest) {
      final MapEntry<BackdropEffects, DrawingSoFar> source = sources.entries.firstWhere(
        (MapEntry<BackdropEffects, DrawingSoFar> entry) => entry.key.keeping(.backgroundBlur) != .none,
        orElse: () => sources.entries.first,
      );
      final ui.Image image = source.value.imageOver(bounds, scale, intersecting: filter);
      images.add(image);
      final BackdropPainter? base = under?.omitting(source.value.omittedEffects);
      if (nearest && base != null) {
        // Downsample the composed backdrop once. Sampling its separately painted parts can make an omitted
        // effect change the rounding of the retained layers.
        final ui.Image composed = _composeBlurSource(replay(image, base), bounds.shift(-offset), scale, toOwner, image);
        images.add(composed);
        selected = replay(composed, null, quality: .none);
      } else {
        selected = replay(image, base, quality: nearest ? .none : .low);
      }
    }
    beforePaint?.call();
    final BackdropPainter primary = painters.remove(sources.keys.first)!;
    paintWithBackdrops(target, LayerBackdrops(primary, painters, selected), () => paintLayer(context, offset));
  } finally {
    for (final ui.Image image in images) {
      image.dispose();
    }
  }
}

ui.Image _composeBlurSource(BackdropPainter draw, Rect bounds, double scale, Matrix4 toOwner, ui.Image source) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder)
    ..scale(scale, scale)
    ..translate(-bounds.left, -bounds.top)
    ..transform(toOwner.storage);
  draw(canvas);
  final ui.Picture picture = recorder.endRecording();
  try {
    return takeOffscreenPicture(() => picture.toImageSync(source.width, source.height));
  } finally {
    picture.dispose();
  }
}

bool _isAxisAligned(ui.Canvas canvas, Matrix4 toOwner) {
  final Matrix4 toDevice = Matrix4.fromFloat64List(canvas.getTransform())..multiply(toOwner);
  final List<double> transform = toDevice.storage;
  return transform[1].abs() + transform[4].abs() < 1e-9 || transform[0].abs() + transform[5].abs() < 1e-9;
}
