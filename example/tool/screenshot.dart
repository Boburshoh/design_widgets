import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets_example/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders the example page to `screenshots/example.png` at the package root, the picture the README and pub.dev
/// show. Run it from the example folder: `flutter test tool/screenshot.dart`.
void main() {
  testWidgets('example screenshot', (tester) async {
    tester.view
      ..physicalSize = const Size(880, 960)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // Widget tests don't load the pubspec's fonts, so register them with the engine directly.
    await tester.runAsync(() async {
      for (final String font in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf']) {
        await DesignFonts.add(File('fonts/$font').readAsBytesSync());
      }
    });

    final GlobalKey boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: boundary, child: const ExampleApp()),
    );

    await tester.runAsync(() async {
      final RenderRepaintBoundary render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final File file = File('../screenshots/example.png');
      await file.parent.create();
      await file.writeAsBytes(png!.buffer.asUint8List());
    });
  });
}
