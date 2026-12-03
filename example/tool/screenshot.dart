import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets_example/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders each gallery page to `screenshots/<page>.png` at the package root, the pictures the README and pub.dev
/// show. Run it from the example folder: `flutter test tool/screenshot.dart`.
void main() {
  const List<String> pages = <String>['Shapes', 'Text', 'Frames', 'Effects', 'Images'];
  const double width = 1000, pixelRatio = 2;

  testWidgets('example screenshots', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(width * pixelRatio, 3000 * pixelRatio)
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await DesignWidgets.load();
      final FontLoader chrome = FontLoader('Roboto')
        ..addFont(rootBundle.load('fonts/Roboto-Regular.ttf'))
        ..addFont(rootBundle.load('fonts/Roboto-Bold.ttf'));
      await chrome.load();
    });

    final GlobalKey boundary = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: boundary, child: const ExampleApp()));
    await tester.runAsync(
      () => precacheImage(const AssetImage('assets/image_fill.png'), tester.element(find.byType(ExampleApp))),
    );

    for (final String page in pages) {
      tester.view.physicalSize = const Size(width * pixelRatio, 3000 * pixelRatio);
      await tester.tap(find.text(page));
      await _settle(tester);

      final double top = tester.getTopLeft(find.byType(PageView)).dy;
      final double content = tester.getSize(find.byType(Wrap)).height;
      tester.view.physicalSize = Size(width * pixelRatio, (top + content + 40) * pixelRatio);
      await _settle(tester);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        final RenderRepaintBoundary render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final ui.Image image = await render.toImage(pixelRatio: pixelRatio);
        try {
          final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
          final File file = File('../screenshots/${page.toLowerCase()}.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }
  });
}

/// Lets pictures, patterns and offscreen effects arrive before the page is captured.
Future<void> _settle(WidgetTester tester) async {
  for (int round = 0; round < 4; round++) {
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  }
  await tester.pumpAndSettle();
}
