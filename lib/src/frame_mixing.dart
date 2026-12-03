import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'blend_drawing.dart';
import 'design_shaders.dart';
import 'frame_parent_data.dart';
import 'kept_step_paintings.dart';
import 'layer_wrapper.dart';
import 'offscreen_picture.dart';
import 'paint_version.dart';
import 'pixel_grid.dart' show screenTransformOf, viewPixelRatioOf;
import 'render_work_counts.dart';

/// One thing a frame draws: the last of [path], reached through the frames that pass through, the Plus darker or
/// Soft light it's mixed by, if any, and whether it draws what's below it ([RenderDesignBackdropped]).
typedef FramePaintStep = ({List<RenderBox> path, LayerBlendMode? mode, bool backdrop});

/// The backdrop requirement of a paint step.
extension FramePaintStepBackdrop on FramePaintStep {
  /// Whether the frame draws it with what's drawn before it at hand.
  bool get needsBelow => mode != null || backdrop;
}

/// Paints a frame's steps in order, handing each step the drawing beneath it when needed.
final class FrameMixing {
  /// Receives the frame's drawing order, clipping and placement operations, and backdrop refresh.
  FrameMixing({
    required this._owner,
    required this._drawn,
    required this._mixingFor,
    required this._clipsContent,
    required this._hasRoundedCorners,
    required this._clipPath,
    required this._paintPlaced,
    required this._refresh,
    required this._placing,
  });

  final RenderBox _owner;
  final List<RenderBox> Function(FrameChildRole) _drawn;
  final FrameMixing? Function(RenderBox) _mixingFor;
  final bool Function() _clipsContent;
  final bool Function() _hasRoundedCorners;
  final Path Function() _clipPath;
  final void Function(
    PaintingContext,
    Offset,
    RenderBox,
    PaintingContextCallback, {
    required bool compositing,
    RenderBox? step,
  })
  _paintPlaced;
  final OffscreenRefresh _refresh;

  /// A value that is another after the frame placed, turned or clipped its layers otherwise.
  final Object? Function() _placing;

  final KeptStepPaintings _paintings = KeptStepPaintings();

  /// Lets go of the layers kept of what its steps painted.
  void dispose() => _paintings.dispose();

  /// The steps as last made for each set of omitted effects: kept until [forgetSteps].
  final Map<BackdropEffects, List<FramePaintStep>> _kept = <BackdropEffects, List<FramePaintStep>>{};
  bool _foreign = false;

  /// What it draws, in order: its fills, its layers, its strokes; a layer that passes through to what's below (a frame
  /// or group left at Pass through, at full opacity and without effects) taken apart, so a Plus darker or Soft light
  /// layer inside it mixes with everything drawn before it here: with what's under that frame too.
  ///
  /// Kept until [forgetSteps]: until a layer is added, removed or moved, here or in a frame that passes through, or
  /// one of them says it mixes otherwise ([BackdropsOwnChildren.mixingChanged]).
  List<FramePaintStep> steps({BackdropEffects omittedEffects = .none}) =>
      _kept[omittedEffects] ??= _steps(omittedEffects);

  /// Whether one of its steps is a layer that doesn't say when it mixes otherwise, as one of an app's own: the steps
  /// are then made again each time the frame is to paint. As [steps] last found.
  bool get mixesUntoldLayers => _foreign;

  /// Drops the steps kept, to be made again when next asked for; false when none were kept.
  bool forgetSteps() {
    final bool kept = _kept.isNotEmpty;
    _kept.clear();
    return kept;
  }

  List<FramePaintStep> _steps(BackdropEffects omittedEffects) {
    assert(countRenderWork((RenderWorkCounts counts) => counts.frameSteps++));
    _foreign = false;
    return <FramePaintStep>[
      for (final FrameChildRole role in const <FrameChildRole>[.background, .content, .outline])
        for (final RenderBox child in _drawn(role))
          if (role == .content)
            ..._stepsOf(child, omittedEffects: omittedEffects)
          else
            (path: <RenderBox>[child], mode: null, backdrop: false),
    ];
  }

  /// Whether [child], and the layer in it that may read what's below, tell their frame when they mix otherwise.
  static bool _tellsOfMixing(RenderBox child) {
    if (child is RenderDesignBlended && child is! DrawsDesignBackdrop) return false;
    for (final RenderObject layer in walkLayerWrappers(child, throughDrawing: true, throughForeign: true)) {
      // A frame tells the one above it, also of what its own layers read through it.
      if (layer is BackdropsOwnChildren) return true;
      // A wrapper that hands a backdrop on to the layer it holds says nothing itself: that layer does.
      if (layer is RenderDesignBackdropped && layer is! LayerWrapper) return layer is DrawsDesignBackdrop;
    }
    return true;
  }

  /// Whether one of its layers draws what's below it: kept together inside another frame, this one is handed what's
  /// below it there, for those layers.
  bool takesBackdrop({BackdropEffects omittedEffects = .none}) =>
      steps(omittedEffects: omittedEffects).any((FramePaintStep step) => step.backdrop);

  /// Which effects its layers draw over what's below.
  BackdropEffects get backdropEffects => _backdropTargets.fold(
    BackdropEffects.none,
    (BackdropEffects effects, RenderDesignBackdropped target) => effects.adding(backdropEffectsOf(target)),
  );

  /// How far past its box, in its own units, its layers that draw what's below them take it in.
  double get backdropReach {
    final Rect box = Offset.zero & _owner.size;
    double reach = 0;
    for (final RenderDesignBackdropped target in _backdropTargets) {
      final RenderBox layer = target as RenderBox;
      final Rect read = MatrixUtils.transformRect(
        layer.getTransformTo(_owner),
        (Offset.zero & layer.size).inflate(target.backdropReach),
      );
      for (final double past in <double>[
        box.left - read.left,
        box.top - read.top,
        read.right - box.right,
        read.bottom - box.bottom,
      ]) {
        if (past > reach) reach = past;
      }
    }
    return reach;
  }

  /// The layers this frame hands a backdrop to in a screen paint.
  Iterable<RenderDesignBackdropped> get _backdropTargets => steps()
      .where((FramePaintStep step) => step.backdrop)
      .map((FramePaintStep step) => backdroppedIn(step.path.last))
      .nonNulls;

  Iterable<FramePaintStep> _stepsOf(RenderBox child, {required BackdropEffects omittedEffects}) sync* {
    if (_passedThrough(child) case final FrameMixing inner) {
      final List<FramePaintStep> inside = inner.steps(omittedEffects: omittedEffects);
      _foreign = _foreign || inner._foreign;
      if (inside.any((FramePaintStep s) => s.needsBelow)) {
        for (final FramePaintStep s in inside) {
          yield (path: <RenderBox>[child, ...s.path], mode: s.mode, backdrop: s.backdrop);
        }
        return;
      }
    }
    _foreign = _foreign || !_tellsOfMixing(child);
    yield (
      path: <RenderBox>[child],
      mode: switch (child) {
        RenderDesignBlended(:final LayerBlendMode? designBlendMode) => designBlendMode,
        _ => null,
      },
      backdrop: backdroppedIn(child, omittedEffects: omittedEffects) != null,
    );
  }

  /// The frame or group [child] draws when it passes through: no blend mode, fade or effects of its own between them.
  FrameMixing? _passedThrough(RenderBox child) {
    for (final RenderObject box in walkLayerWrappers(child)) {
      if (box is! RenderBox) return null;
      if (_mixingFor(box) case final FrameMixing frame) return frame;
    }
    return null;
  }

  /// [steps] in order, each painted once: into a drawing that keeps everything drawn so far, a Plus darker or Soft
  /// light one mixed with what it holds over its place, one that draws what's below it handed what it holds; then the
  /// drawing drawn here.
  ///
  /// [under] holds the drawings handed over from below this frame, in the frame's units.
  void paintSteps(PaintingContext context, Offset offset, List<FramePaintStep> steps, {LayerBackdrops? under}) {
    final ui.FragmentProgram? program = steps.any((FramePaintStep s) => s.mode != null) ? blendProgram : null;
    final int lastRead = steps.lastIndexWhere(
      (FramePaintStep step) => step.backdrop || step.mode != null && program != null,
    );
    final BackdropEffects omitted = omittedBackdropEffectsIn(context);
    if (omitted == .none) _refreshForBoundaries(steps, lastRead);
    if (lastRead < 0) {
      for (final FramePaintStep step in steps) {
        _paintPath(context, offset, step.path);
      }
      return;
    }
    final Rect bounds = _owner.paintBounds.shift(offset);
    final bool separates = steps.take(lastRead + 1).any((FramePaintStep step) {
      final RenderDesignBackdropped? reader = _readerOf(step, omitted);
      return reader is SelectsBlurSources && (reader as SelectsBlurSources).blurSourceIntersection != null;
    });
    final DrawingSoFar drawn = DrawingSoFar(context, bounds, separatesBackdropSources: separates);
    final List<BackdropEffects> effectsBelow = _effectsBelow(
      steps,
      omitted,
      under?.effectsWithAlternates ?? .none,
      lastRead,
    );
    final List<List<Object?>?> keys = _paintKeys(drawn, offset, steps, effectsBelow, program, under);
    final List<bool> reuse = <bool>[
      for (final (int i, FramePaintStep step) in steps.indexed)
        keys[i] != null && _paintings.matches(step.path.last, keys[i]!),
    ];
    final Map<BackdropEffects, int> limits = _replayLimits(steps, omitted, effectsBelow, reuse);
    final Map<BackdropEffects, DrawingSoFar> drawings = <BackdropEffects, DrawingSoFar>{
      omitted: drawn,
      for (final BackdropEffects scope in limits.keys)
        if (scope != omitted)
          scope: DrawingSoFar(context, bounds, omittedEffects: scope, separatesBackdropSources: separates),
    };
    try {
      _paintDrawings(offset, steps, program, under, effectsBelow, limits, drawings, keys, reuse);
      if (omitted == .none) _paintings.keepOnly(<RenderBox>{for (final FramePaintStep step in steps) step.path.last});
      drawn.drawOnScreen();
    } catch (_) {
      drawn.discard();
      rethrow;
    } finally {
      for (final DrawingSoFar drawing in drawings.values) {
        if (!identical(drawing, drawn)) drawing.discard();
      }
    }
  }

  List<List<Object?>?> _paintKeys(
    DrawingSoFar drawn,
    Offset offset,
    List<FramePaintStep> steps,
    List<BackdropEffects> effectsBelow,
    ui.FragmentProgram? program,
    LayerBackdrops? under,
  ) {
    BackdropEffects replays = .none;
    if (drawn.omittedEffects == .none && under == null) {
      for (final (int i, FramePaintStep step) in steps.indexed) {
        final RenderDesignBackdropped? reader = _readerOf(step, .none);
        replays = replays.adding(backdropEffectsOf(reader).keeping(effectsBelow[i]));
      }
    }
    // Glass over glass still repaints its prefix. For stacked blurs, a kept result can skip replaying its prefix.
    final bool keeps = drawn.omittedEffects == .none && under == null && replays.keeping(.glass) == .none;
    // At a repaint boundary the recording canvas has no transform from the layers above it, which can still
    // hold their old values while this paints. The render tree already has their positions for this frame.
    final Matrix4? toScreen = keeps ? screenTransformOf(_owner) : null;
    return <List<Object?>?>[
      for (final (int i, FramePaintStep step) in steps.indexed)
        if (toScreen != null && step.needsBelow)
          _paintedFrom(drawn, offset, toScreen, steps, i, mixes: program != null)
        else
          null,
    ];
  }

  void _paintDrawings(
    Offset offset,
    List<FramePaintStep> steps,
    ui.FragmentProgram? program,
    LayerBackdrops? under,
    List<BackdropEffects> effectsBelow,
    Map<BackdropEffects, int> limits,
    Map<BackdropEffects, DrawingSoFar> drawings,
    List<List<Object?>?> keys,
    List<bool> reuse,
  ) {
    final DrawingSoFar drawn = drawings.values.first;
    final List<DrawingSoFar> alternates = drawings.values.skip(1).toList()
      ..sort((a, b) => a.omittedEffects.index.compareTo(b.omittedEffects.index));
    for (final (int i, FramePaintStep step) in steps.indexed) {
      final Rect? source = drawn.separatesBackdropSources ? _knownPaintedBy(step.path.last)?.shift(offset) : null;
      void paintAlternates(int at) {
        while (at < alternates.length && i >= limits[alternates[at].omittedEffects]!) {
          at++;
        }
        if (at == alternates.length) return;
        final DrawingSoFar alternate = alternates[at];
        alternate.recordBackdropSource(
          source,
          () => _paintStep(
            alternate,
            offset,
            step,
            program,
            effectsBelow[i],
            drawings,
            under,
            () => paintAlternates(at + 1),
          ),
        );
      }

      void paint() => drawn.recordBackdropSource(
        source,
        () => _paintStep(drawn, offset, step, program, effectsBelow[i], drawings, under, () => paintAlternates(0)),
      );
      final List<Object?>? from = keys[i];
      if (from == null) {
        if (drawn.omittedEffects == .none) _paintings.forget(step.path.last);
        paint();
      } else if (reuse[i]) {
        paintAlternates(0);
        drawn.recordBackdropSource(source, () => _paintings.putBack(drawn, step.path.last, from));
      } else {
        final Layer? before = drawn.lastLayer;
        paint();
        _paintings.keep(step.path.last, from, drawn.layersAfter(before));
      }
    }
  }

  void _refreshForBoundaries(List<FramePaintStep> steps, int lastRead) {
    // A later step reads a picture of the layers below it, and a mixed layer is made a picture of as well.
    final bool samplesLayer = steps.indexed
        .take(lastRead + 1)
        .any(
          ((int, FramePaintStep) at) =>
              (at.$1 < lastRead || at.$2.mode != null) &&
              at.$2.path.last.needsCompositing &&
              holdsUntoldBoundary(at.$2.path.first),
        );
    // An app's repaint boundary can paint again without telling this frame.
    final bool paintsThrough = steps.any(
      (FramePaintStep step) => switch (step.backdrop ? backdroppedIn(step.path.last) : null) {
        final RenderDesignBackdropped target => _boundariesTo(target, step.path.last).isNotEmpty,
        null => false,
      },
    );
    _refresh.update(samplesLayer || paintsThrough, _owner.markNeedsPaint);
  }

  /// All that the layer of [steps]' step [at] is painted from, when that can be told: where it lies on the screen's
  /// pixels, how the frame places its layers, and the layers below it that reach what it reads, each by the number
  /// of its paints; null when one of those keeps no such number, or holds a repaint boundary that tells nobody.
  List<Object?>? _paintedFrom(
    DrawingSoFar drawn,
    Offset offset,
    Matrix4 toScreen,
    List<FramePaintStep> steps,
    int at, {
    required bool mixes,
  }) {
    final FramePaintStep step = steps[at];
    final RenderDesignBackdropped? target = _readerOf(step, .none);
    // A step reached through a group may have a paint version from the group but paint through a boundary of
    // the app's. The boundary schedules the refresh, and the frame then needs to draw the step again.
    if (target != null && _boundariesTo(target, step.path.last).isNotEmpty) return null;
    final Rect read = target == null ? _paintedBy(step) : _backdropReadBy(target);
    final double ratio = viewPixelRatioOf(_owner);
    final (Rect, double)? pixels = drawn.pixelsOver(read.shift(offset), ratio);
    if (pixels == null) return null;
    final Rect? firstRead = _screenPixels(toScreen, pixels.$1.shift(-offset), ratio);
    // Unknown screen pixels make every remaining lower step a dependency.
    List<Rect>? readPixels = firstRead == null ? null : <Rect>[firstRead];
    // The shader a mixed layer is drawn by may come after its first paint, which then drew it unmixed.
    final List<Object?> from = <Object?>[offset, toScreen, pixels, _placing(), step.mode, mixes];
    for (int i = at; i >= 0; i--) {
      final FramePaintStep below = steps[i];
      final bool own = i == at;
      if (!own && readPixels != null && _misses(below.path.last, readPixels, toScreen, ratio)) continue;
      final int? paints = paintVersionOf(below.path.first);
      // A picture is made of what a layer below paints, and of a mixed layer itself; a repaint boundary inside a
      // layer that only draws what's below it stays a layer of its own in what's kept.
      if (paints == null || (!own || step.mode != null) && holdsUntoldBoundary(below.path.first)) return null;
      from
        ..add(below.path.last)
        ..add(paints);

      if (own || readPixels == null) continue;
      final RenderDesignBackdropped? reader = _readerOf(below, .none);
      if (reader == null) continue;
      final (Rect, double)? capture = drawn.pixelsOver(_backdropReadBy(reader).shift(offset), ratio);
      final Rect? area = capture == null ? null : _screenPixels(toScreen, capture.$1.shift(-offset), ratio);
      if (area == null) {
        readPixels = null;
      } else {
        // Keep the read areas separate so the gaps between them do not become dependencies.
        readPixels.add(area);
      }
    }
    return from;
  }

  /// What [reader] takes in, in the frame's units.
  Rect _backdropReadBy(RenderDesignBackdropped reader) {
    final RenderBox layer = reader as RenderBox;
    return MatrixUtils.transformRect(
      layer.getTransformTo(_owner),
      (Offset.zero & layer.size).inflate(reader.backdropReach),
    );
  }

  /// Where [step]'s layer paints, in the frame's units.
  Rect _paintedBy(FramePaintStep step) =>
      MatrixUtils.transformRect(step.path.last.getTransformTo(_owner), step.path.last.paintBounds);

  bool _misses(RenderBox layer, List<Rect> readPixels, Matrix4 toScreen, double ratio) {
    final Rect? bounds = _knownPaintedBy(layer);
    final Rect? pixels = bounds == null ? null : _screenPixels(toScreen, bounds, ratio);
    return pixels != null && !readPixels.any(pixels.overlaps);
  }

  /// Where [layer] can draw in this frame, when its reach is known. A foreign layer can draw outside its paint box.
  Rect? _knownPaintedBy(RenderBox layer) => switch (_knownBoundsOf(layer)) {
    final Rect bounds => MatrixUtils.transformRect(layer.getTransformTo(_owner), bounds),
    null => null,
  };

  Rect? _knownBoundsOf(RenderBox layer) {
    if (_mixingFor(layer) case final FrameMixing frame) return frame._knownFrameBounds();
    return switch (layer) {
      HasKnownPaintBounds(:final Rect paintBounds) => paintBounds,
      final WrapsLayer wrapper => switch (wrapper.child) {
        null => wrapper.boundsWithChild(Rect.zero),
        final RenderBox child => switch (_knownBoundsOf(child)) {
          final Rect bounds => wrapper.boundsWithChild(bounds),
          null => null,
        },
      },
      _ => null,
    };
  }

  Rect? _knownFrameBounds() {
    Rect bounds = Offset.zero & _owner.size;
    for (final FrameChildRole role in FrameChildRole.values) {
      if (role == .content && _clipsContent()) continue;
      for (final RenderBox child in _drawn(role)) {
        final Rect? painted = _knownPaintedBy(child);
        if (painted == null) return null;
        bounds = bounds.expandToInclude(painted);
      }
    }
    return bounds;
  }

  /// A layer and a reader at a fractional edge can both use the same pixel. If perspective can cross a singularity
  /// within a box, its transformed corners give no safe bounds for ruling it out.
  static Rect? _screenPixels(Matrix4 toScreen, Rect bounds, double ratio) {
    final List<double> m = toScreen.storage;
    if (!bounds.isFinite || m[3] != 0 || m[7] != 0 || m[15] == 0) return null;
    final Rect pixels = wholePixelsOver(toScreen, bounds, ratio);
    return pixels.isFinite ? pixels : null;
  }

  static RenderDesignBackdropped? _readerOf(FramePaintStep step, BackdropEffects omitted) =>
      step.backdrop ? backdroppedIn(step.path.last, omittedEffects: omitted) : null;

  /// The effects each step can see below it, including effects handed over from outside the frame.
  static List<BackdropEffects> _effectsBelow(
    List<FramePaintStep> steps,
    BackdropEffects omitted,
    BackdropEffects under,
    int lastRead,
  ) {
    BackdropEffects wanted = .none;
    for (final FramePaintStep step in steps.take(lastRead + 1)) {
      wanted = wanted.adding(backdropEffectsOf(_readerOf(step, omitted)));
    }
    wanted = wanted.removing(omitted);
    final List<BackdropEffects> effects = List<BackdropEffects>.filled(steps.length, .none);
    BackdropEffects below = under.keeping(wanted);
    for (int i = 0; i <= lastRead; i++) {
      effects[i] = below;
      final BackdropEffects remaining = wanted.removing(below);
      if (i < lastRead && remaining != .none) {
        below = below.adding(heldBackdropEffects(steps[i].path.last, remaining));
      }
    }
    return effects;
  }

  /// How many lower steps each replay must paint. A replay can itself need another drawing with more effects left out.
  static Map<BackdropEffects, int> _replayLimits(
    List<FramePaintStep> steps,
    BackdropEffects omitted,
    List<BackdropEffects> effectsBelow,
    List<bool> reuse,
  ) {
    final Map<BackdropEffects, int> limits = <BackdropEffects, int>{omitted: steps.length};
    // Supersets of an omission are visited after it.
    for (final BackdropEffects scope in BackdropEffects.values) {
      final int? end = limits[scope];
      if (end == null) continue;
      for (int i = 0; i < end; i++) {
        if (effectsBelow[i].removing(scope) == .none || scope == omitted && reuse[i]) continue;
        final RenderDesignBackdropped? reader = _readerOf(steps[i], scope);
        if (reader == null) continue;
        for (final BackdropEffects extra in backdropScopesFor(reader, scope, effectsBelow[i])) {
          if (extra == .none) continue;
          final BackdropEffects replay = scope.adding(extra);
          if (i > (limits[replay] ?? -1)) limits[replay] = i;
        }
      }
    }
    return limits;
  }

  /// Paints [step] with the backdrop drawings its effects need. [beforePaint] advances the alternate drawings once
  /// their current contents have been read, so the visible layers are painted last.
  void _paintStep(
    DrawingSoFar drawn,
    Offset offset,
    FramePaintStep step,
    ui.FragmentProgram? program,
    BackdropEffects effectsBelow,
    Map<BackdropEffects, DrawingSoFar> drawings,
    LayerBackdrops? under,
    void Function() beforePaint,
  ) {
    void paintStep(PaintingContext c, Offset o) => _paintPath(c, o, step.path);
    final RenderDesignBackdropped? target = _readerOf(step, drawn.omittedEffects);
    if (target != null) {
      // A repaint boundary on the way keeps a painting made without what's handed over now: it's painted through.
      final List<RenderObject> boundaries = _boundariesTo(target, step.path.last).toList();
      drawn.prepareBoundaries(boundaries);
      drawn.paintedThrough.addAll(boundaries);
      try {
        return paintHandingBackdrop(
          drawn,
          offset,
          sources: <BackdropEffects, DrawingSoFar>{
            for (final BackdropEffects omit in backdropScopesFor(target, drawn.omittedEffects, effectsBelow))
              omit: drawings[drawn.omittedEffects.adding(omit)]!,
          },
          under: under,
          beforePaint: beforePaint,
          owner: _owner,
          target: target,
          paintLayer: paintStep,
        );
      } finally {
        drawn.paintedThrough.removeAll(boundaries);
      }
    }
    beforePaint();
    if (step.mode case final LayerBlendMode mode? when program != null) {
      paintDesignMixed(
        drawn,
        offset,
        program: program,
        blendMode: mode,
        area: _paintedBy(step),
        devicePixelRatio: viewPixelRatioOf(_owner),
        above: paintStep,
      );
    } else {
      paintStep(drawn, offset);
    }
  }

  /// The repaint boundaries from [layer] down to [target], the layer in it that draws what's below it: of an app's
  /// own, as none of this package's is one on the way to such a layer.
  static Iterable<RenderObject> _boundariesTo(RenderDesignBackdropped target, RenderBox layer) => walkLayerWrappers(
    layer,
    throughDrawing: true,
    throughForeign: true,
  ).takeWhile((RenderObject box) => !identical(box, target)).where((RenderObject box) => box.isRepaintBoundary);

  /// The last of [path], its first one of this frame's children and each next one of the frame the one before draws:
  /// placed, turned and clipped as each frame on the way places, turns and clips its own.
  void _paintPath(PaintingContext context, Offset offset, List<RenderBox> path) {
    final RenderBox child = path.first;
    // A picture carries these clips and transforms onto the screen. Only a layer that has to stay
    // separate needs its own clip or transform inside the drawing.
    final bool compositing = context is DrawingSoFar ? path.last.needsCompositing : _owner.needsCompositing;
    void inside(PaintingContext c, Offset o) {
      if (path.length == 1) return c.paintChild(child, o);
      _passedThrough(child)!._paintPath(c, o, path.sublist(1));
    }

    void placed(PaintingContext c, Offset o) {
      _paintPlaced(c, o, child, inside, compositing: compositing, step: path.length == 1 ? null : path.last);
    }

    if ((child.parentData! as FrameParentData).role != .content || !_clipsContent()) return placed(context, offset);
    final Rect box = Offset.zero & _owner.size;
    if (!_hasRoundedCorners()) {
      context.pushClipRect(compositing, offset, box, placed);
    } else {
      context.pushClipPath(compositing, offset, box, _clipPath(), placed);
    }
  }
}
