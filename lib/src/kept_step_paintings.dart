import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';

/// What a frame keeps of each of its layers that draws from what is below it (a glass, a background blur, a Plus
/// darker or Soft light layer): the layers it was painted into, with all that it was painted from. While that is
/// the same at the next paint, they are put back as they are: the layer isn't painted, and no picture is taken of
/// what's below it.
final class KeptStepPaintings {
  final Map<RenderBox, ({List<Object?> from, List<LayerHandle<Layer>> painted})> _kept =
      Map<RenderBox, ({List<Object?> from, List<LayerHandle<Layer>> painted})>.identity();

  /// Whether [layer] has a painting that can be reused with the current sources.
  bool matches(RenderBox layer, List<Object?> from) => listEquals(_kept[layer]?.from, from);

  /// Puts into [drawing] what [layer] painted last, when it was painted [from] the same; false when it wasn't, or
  /// nothing is kept of it.
  bool putBack(PaintingContext drawing, RenderBox layer, List<Object?> from) {
    final ({List<Object?> from, List<LayerHandle<Layer>> painted})? kept = _kept[layer];
    if (kept == null || !listEquals(kept.from, from)) return false;
    for (final LayerHandle<Layer> handle in kept.painted) {
      drawing.addLayer(handle.layer!);
    }
    return true;
  }

  /// Keeps [painted], the layers [layer] was painted into, [from] all it was painted from.
  void keep(RenderBox layer, List<Object?> from, List<Layer> painted) {
    final List<LayerHandle<Layer>> handles = <LayerHandle<Layer>>[
      for (final Layer one in painted) LayerHandle<Layer>(one),
    ];
    _release(_kept[layer]?.painted);
    _kept[layer] = (from: from, painted: handles);
  }

  /// Lets go of what's kept of every layer but [layers].
  void keepOnly(Set<RenderBox> layers) {
    _kept.removeWhere((RenderBox layer, ({List<Object?> from, List<LayerHandle<Layer>> painted}) kept) {
      if (layers.contains(layer)) return false;
      _release(kept.painted);
      return true;
    });
  }

  /// Lets go of what's kept of [layer].
  void forget(RenderBox layer) => _release(_kept.remove(layer)?.painted);

  /// Lets go of everything kept.
  void dispose() => keepOnly(const <RenderBox>{});

  static void _release(List<LayerHandle<Layer>>? handles) {
    for (final LayerHandle<Layer> handle in handles ?? const <LayerHandle<Layer>>[]) {
      handle.layer = null;
    }
  }
}
