import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Makes a picture whose first frame and later replacements can be delivered by the test.
final class TestPicture extends ImageProvider<TestPicture> {
  /// Creates a provider with an optional immediately available picture.
  TestPicture([this.make]);

  /// Makes the first picture for each new stream.
  final ui.Image Function()? make;

  /// The configurations used to resolve this provider.
  final List<ImageConfiguration> configurations = <ImageConfiguration>[];

  /// The provider's most recently resolved stream.
  late TestPictureStream frames;

  @override
  Future<TestPicture> obtainKey(ImageConfiguration configuration) {
    configurations.add(configuration);
    return SynchronousFuture<TestPicture>(this);
  }

  @override
  void resolveStreamForKey(
    ImageConfiguration configuration,
    ImageStream stream,
    TestPicture key,
    ImageErrorListener handleError,
  ) {
    // The live stream belongs to the test, without an image cache retaining it.
    frames = TestPictureStream();
    if (make case final ui.Image Function() picture) frames.show(picture());
    stream.setCompleter(frames);
  }
}

/// A stream fed by the test.
final class TestPictureStream extends ImageStreamCompleter {
  /// Whether at least one listener holds the stream.
  bool get listens => hasListeners;

  /// Transfers ownership of [image] to the stream as its current picture.
  void show(ui.Image image) => setImage(ImageInfo(image: image));

  /// Reports a provider failure to its listeners.
  void fail(Object error) => reportError(exception: error, stack: StackTrace.current);
}

/// Draws an image in memory at the given pixel dimensions.
ui.Image makePicture(int width, int height, void Function(ui.Canvas) draw) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final ui.Picture picture = recorder.endRecording();
  try {
    return picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
}

/// Draws a 4 × 4 image in one color.
ui.Image colorPicture(ui.Color color) => makePicture(4, 4, (ui.Canvas canvas) => canvas.drawColor(color, .src));

/// Pumps while engine readback finishes, optionally waiting for a specific paint.
Future<void> finishPicture(WidgetTester tester, {bool Function()? painted}) async {
  for (int attempt = 0; attempt < 60; attempt++) {
    if (painted?.call() ?? false) return;
    // Decoding and alpha readback complete on the engine's task runners.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
    if (painted == null) return;
  }
  expect(painted!(), isTrue, reason: 'the decoded picture should have painted');
}
