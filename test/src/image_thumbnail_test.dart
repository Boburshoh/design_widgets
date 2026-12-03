import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/src/image_thumbnail.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('large picture pixel inspection runs on a worker isolate', () async {
    const int width = 513, height = 3;
    final ByteData rgba = ByteData(width * height * 4);
    final int before = debugRenderWorkCounts.imageWorkerInspections;
    final (bool opaque, ui.Image? thumbnail) = await inspectImagePixels(rgba, width, height);
    addTearDown(() => thumbnail?.dispose());

    expect((opaque, thumbnail?.width, thumbnail?.height), (false, 257, 2));
    expect(debugRenderWorkCounts.imageWorkerInspections - before, 1);
  });
}
