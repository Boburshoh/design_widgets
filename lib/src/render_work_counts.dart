import 'package:flutter/foundation.dart' show visibleForTesting;

/// Work performed by frames, shapes, texts and effects in debug builds, for tests to read.
final class RenderWorkCounts {
  /// Layouts of a frame: its layers laid out and placed.
  int frameLayouts = 0;

  /// Dry layouts of a frame: its layers measured without being laid out, for its size, its baseline, or its size
  /// hugging across.
  int frameDryLayouts = 0;

  /// Lists of a frame's paint steps built, each through every frame below it that passes through.
  int frameSteps = 0;

  /// Transform layers made for a frame's turned layers, where none kept from the last paint could be used again.
  int turnLayers = 0;

  /// Paint plans a shape makes: its fill's outline, its stroke's band and its shadows' paths.
  int shapePlans = 0;

  /// Geometries a shape makes: its outline at its size, kept until its shape or its size changes.
  int shapeGeometries = 0;

  /// Lists of draw commands made for a stroke's band and paints.
  int strokeCommands = 0;

  /// Lists of paints made for a shape's fills.
  int fillPaints = 0;

  /// Image providers resolved for the configurations that use them.
  int imageResolutions = 0;

  /// Pictures whose pixels were inspected on a worker isolate.
  int imageWorkerInspections = 0;

  /// Image shaders made for placements of decoded images.
  int imageShaders = 0;

  /// Widget sources captured into pattern tiles.
  int patternTiles = 0;

  /// Image shaders released when their image or placement changes.
  int imageShaderDisposals = 0;

  /// Paints made from a decoded image.
  int imagePaints = 0;

  /// Image shaders that perform color adjustments.
  int imageAdjustments = 0;

  /// Actual text layouts, excluding dry and intrinsic measurements.
  int textLayouts = 0;

  /// Boxes a text works out from its lines: for a layout, or for a measurement not answered from a kept value.
  int textBoxes = 0;

  /// Typesets a text makes: its runs shaped anew, as after its text, its style or its fonts change.
  int textTypesets = 0;

  /// Paint plans a text makes: its letters' paths with its fills, stroke and effects.
  int textPaintPlans = 0;

  /// Images taken from an offscreen picture or layer, for effects and blending.
  int offscreenPictures = 0;

  /// Backdrop samples captured for glass.
  int glassCaptures = 0;

  /// Passes that frost those backdrop samples.
  int glassFrostPasses = 0;

  /// Height maps, each built with its own bevel and coverage mask.
  int glassHeightMaps = 0;

  /// Walks from a layer to the root for the screen's pixel there.
  int rootWalks = 0;

  /// Walks to locate the frame that anchors a texture's displaced drop shadows.
  int textureOriginWalks = 0;

  /// Transform queries for the texture shadow origin.
  int textureOriginTransforms = 0;
}

final RenderWorkCounts _counts = RenderWorkCounts();

/// Records debug work. Call this inside an assertion so release paints do no counting.
bool countRenderWork(void Function(RenderWorkCounts counts) count) {
  count(_counts);
  return true;
}

/// The running counts recorded by assertions.
@visibleForTesting
RenderWorkCounts get debugRenderWorkCounts => _counts;
