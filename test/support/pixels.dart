import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The key of the [RepaintBoundary] that [captureWidget] pumps its widget in.
const Key captureKey = Key('capture');

/// A captured image: [width] × [height] pixels as RGBA bytes, row by row from the top left.
final class Pixels {
  /// Wraps [rgba], four bytes a pixel, [width] pixels a row.
  const Pixels(this.width, this.height, this.rgba);

  /// The pixels in a row.
  final int width;

  /// The rows.
  final int height;

  /// The red, green, blue and alpha bytes of every pixel.
  final Uint8List rgba;

  /// The red, green, blue and alpha bytes of the pixel at [x], [y].
  Uint8List pixelAt(int x, int y) {
    final int at = (y * width + x) * 4;
    return rgba.sublist(at, at + 4);
  }
}

/// The pixels of [image] as RGBA: straight, or premultiplied by alpha when [premultiplied].
Future<Pixels> imagePixels(ui.Image image, {bool premultiplied = false}) async {
  final ByteData bytes = (await image.toByteData(format: premultiplied ? .rawRgba : .rawStraightRgba))!;
  return Pixels(image.width, image.height, bytes.buffer.asUint8List());
}

/// What the [RepaintBoundary] that [boundary] finds draws, at [pixelRatio] image pixels a logical pixel, as
/// [imagePixels] reads it.
Future<Pixels> capturePixels(
  WidgetTester tester,
  Finder boundary, {
  double pixelRatio = 1,
  bool premultiplied = false,
}) async {
  final RenderRepaintBoundary render = tester.renderObject<RenderRepaintBoundary>(boundary);
  late Pixels pixels;
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage(pixelRatio: pixelRatio);
    try {
      pixels = await imagePixels(image, premultiplied: premultiplied);
    } finally {
      image.dispose();
    }
  });
  return pixels;
}

/// [widget] pumped in a [RepaintBoundary] keyed [captureKey] at [alignment] of the view, in a [size] box when one
/// is given, then captured as [capturePixels] does.
Future<Pixels> captureWidget(
  WidgetTester tester,
  Widget widget, {
  Size? size,
  AlignmentGeometry alignment = Alignment.topLeft,
  TextDirection textDirection = TextDirection.ltr,
  double pixelRatio = 1,
  bool premultiplied = false,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: textDirection,
      child: Align(
        alignment: alignment,
        child: RepaintBoundary(
          key: captureKey,
          child: size == null ? widget : SizedBox.fromSize(size: size, child: widget),
        ),
      ),
    ),
  );
  return capturePixels(tester, find.byKey(captureKey), pixelRatio: pixelRatio, premultiplied: premultiplied);
}

/// What [draw] draws on a [width] × [height] canvas, as [imagePixels] reads it.
Future<Pixels> drawingPixels(
  int width,
  int height,
  void Function(ui.Canvas canvas) draw, {
  bool premultiplied = false,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(width, height);
  try {
    return await imagePixels(image, premultiplied: premultiplied);
  } finally {
    image.dispose();
    picture.dispose();
  }
}
