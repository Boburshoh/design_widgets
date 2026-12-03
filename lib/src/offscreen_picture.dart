import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';

import 'render_work_counts.dart';

/// Takes one image from an offscreen picture or layer.
ui.Image takeOffscreenPicture(ui.Image Function() take) {
  assert(countRenderWork((RenderWorkCounts counts) => counts.offscreenPictures++));
  return take();
}

/// Refreshes a painting that samples an independently updated layer, without requesting a frame on its own.
final class OffscreenRefresh {
  int? _callback;

  /// Asks [repaint] to run before the next paint, if a frame has been scheduled and the sampling remains active.
  void update(bool samplesLayer, VoidCallback repaint) {
    if (!samplesLayer) return cancel();
    _callback ??= SchedulerBinding.instance.scheduleFrameCallback((Duration _) {
      _callback = null;
      repaint();
    }, scheduleNewFrame: false);
  }

  /// Removes the pending callback when no image is sampled or its owner detaches.
  void cancel() {
    final int? callback = _callback;
    if (callback == null) return;
    SchedulerBinding.instance.cancelFrameCallbackWithId(callback);
    _callback = null;
  }
}
