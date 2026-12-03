import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import 'render_work_counts.dart';

typedef _Thumbnail = (Uint8List, int, int);
typedef _Inspection = ({bool opaque, _Thumbnail? thumbnail, bool onWorker});

// Static fields are per isolate: a worker isolate still sees `false` after the caller sets it.
bool _isCallerIsolate = false;

/// Checks a picture's opacity and makes its reduced texture if it exceeds 512 pixels on either side.
Future<(bool, ui.Image?)> inspectImagePixels(ByteData rgba, int width, int height) async {
  assert(() {
    _isCallerIsolate = true;
    return true;
  }());
  final _Inspection result = await compute(_inspect, (rgba, width, height), debugLabel: 'Inspect image pixels');
  assert(
    countRenderWork((RenderWorkCounts counts) {
      if (result.onWorker) counts.imageWorkerInspections++;
    }),
  );
  final _Thumbnail? thumbnail = result.thumbnail;
  return (result.opaque, thumbnail == null ? null : await _decode(thumbnail.$1, thumbnail.$2, thumbnail.$3));
}

_Inspection _inspect((ByteData, int, int) picture) {
  final (ByteData rgba, int width, int height) = picture;
  final Uint8List pixels = rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
  bool onWorker = false;
  assert(() {
    onWorker = !_isCallerIsolate;
    return true;
  }());
  return (opaque: _opaque(pixels), thumbnail: _reduce(pixels, width, height), onWorker: onWorker);
}

bool _opaque(Uint8List pixels) {
  for (int byte = 3; byte < pixels.length; byte += 4) {
    if (pixels[byte] != 255) return false;
  }
  return true;
}

_Thumbnail? _reduce(Uint8List pixels, int width, int height) {
  if (width <= 512 && height <= 512) return null;
  List<int> sums = pixels;
  int weight = 1;
  do {
    sums = _half(sums, width, height);
    width = (width + 1) ~/ 2;
    height = (height + 1) ~/ 2;
    weight *= 4;
  } while (width > 512 || height > 512);
  return (_rgba(sums, weight), width, height);
}

// Carry the sums through each halving so edge replication and byte rounding occur at their own stages.
Uint32List _half(List<int> rgba, int width, int height) {
  final Uint32List half = Uint32List(((width + 1) ~/ 2) * ((height + 1) ~/ 2) * 4);
  int output = 0;
  for (int y = 0; y < height; y += 2) {
    final int bottom = math.min(y + 1, height - 1);
    for (int x = 0; x < width; x += 2) {
      final int right = math.min(x + 1, width - 1);
      final int a = 4 * (y * width + x), b = 4 * (y * width + right);
      final int c = 4 * (bottom * width + x), d = 4 * (bottom * width + right);
      for (int channel = 0; channel < 4; channel++) {
        half[output++] = rgba[a + channel] + rgba[b + channel] + rgba[c + channel] + rgba[d + channel];
      }
    }
  }
  return half;
}

Uint8List _rgba(List<int> sums, int weight) {
  final Uint8List rgba = Uint8List(sums.length);
  for (int i = 0; i < sums.length; i += 4) {
    final int alphaSum = sums[i + 3];
    if (alphaSum == 0) continue;
    final int alpha = (alphaSum / weight).round();
    rgba[i + 3] = alpha;
    for (int channel = 0; channel < 3; channel++) {
      final int straight = (sums[i + channel] * 255 / alphaSum).round();
      rgba[i + channel] = (straight * alpha / 255).round();
    }
  }
  return rgba;
}

Future<ui.Image> _decode(Uint8List bytes, int width, int height) async {
  final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final ui.ImageDescriptor descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: .rgba8888,
    );
    try {
      final ui.Codec codec = await descriptor.instantiateCodec();
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
