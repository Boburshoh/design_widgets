import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets_example/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(DesignWidgets.load);

  testWidgets('every gallery page builds and paints when selected', (WidgetTester tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    expect(find.text('Linear fill · smoothed corners'), findsOneWidget);
    expect(find.byType(DesignBlend), findsOneWidget);
    expect(tester.takeException(), isNull);

    final Finder arc = find.text('Ellipse · rounded arc');
    await tester.ensureVisible(arc);
    expect(find.byType(DesignEllipse), findsNWidgets(2));
    expect(
      tester.widgetList<DesignEllipse>(find.byType(DesignEllipse)).map((DesignEllipse e) => e.arc),
      const <EllipseArc>[EllipseArc(start: -45, sweep: 60, ratio: 45), EllipseArc(ratio: 56)],
    );
    expect(tester.widget<DesignEllipse>(find.byType(DesignEllipse).last).fill.single, isA<AngularGradientFill>());
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Line · round and arrow caps'));
    expect(
      tester.widgetList<DesignLine>(find.byType(DesignLine)).map((DesignLine line) => (line.startPoint, line.endPoint)),
      <(LineCap, LineCap)>[(LineCap.round, LineCap.lineArrow), (LineCap.circleArrow, LineCap.diamondArrow)],
    );

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('Segments · different fills'), findsOneWidget);
    expect(find.byType(DesignText), findsNWidgets(7));
    final DesignText truncated = tester.widget<DesignText>(find.byType(DesignText).last);
    expect((truncated.truncateText, truncated.maxLines), (true, 2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Frames'));
    await tester.pumpAndSettle();
    expect(find.text('Grid · two columns and two rows'), findsOneWidget);
    expect(find.byType(DesignFrame), findsNWidgets(5));
    expect(
      tester
          .widgetList<DesignFrame>(find.byType(DesignFrame))
          .where((DesignFrame f) => f.autoLayout?.alignTextBaseline ?? false),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Effects'));
    await tester.pumpAndSettle();
    expect(find.text('Shadows · drop and inner'), findsOneWidget);
    expect(find.text('Glass · text'), findsOneWidget);
    await tester.ensureVisible(find.text('Glass · text'));
    await tester.pumpAndSettle();
    expect(find.byType(DesignBackdrop), findsNWidgets(4));
    expect(tester.widget<DesignText>(find.byType(DesignText)).effects, const <TextEffect>[.glass(depth: 12)]);
    expect(find.byType(DesignBlurQuality), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Images page shows all four modes of the same bundled picture', (WidgetTester tester) async {
    const AssetImage source = AssetImage('assets/image_fill.png');
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    final Finder rectangles = find.byType(DesignRectangle);
    final BuildContext context = tester.element(rectangles.first);
    await tester.runAsync(() => precacheImage(source, context));

    await tester.tap(find.text('Images'));
    await tester.pumpAndSettle();

    final List<ImageFill> pictures = tester
        .widgetList<DesignRectangle>(rectangles)
        .expand((DesignRectangle rectangle) => rectangle.fill.whereType<ImageFill>())
        .toList();
    expect(pictures.map((ImageFill picture) => picture.scaleMode).toSet(), ImageScaleMode.values.toSet());
    expect(pictures.where((ImageFill picture) => picture.filters != const ImageFilters()), hasLength(1));
    expect(
      tester
          .widgetList<DesignRectangle>(rectangles)
          .expand((DesignRectangle rectangle) => rectangle.stroke?.fill ?? const <Fill>[])
          .whereType<ImageFill>(),
      hasLength(1),
    );
    expect(pictures.map((ImageFill picture) => picture.image).toSet(), <AssetImage>{source});
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Images page builds the example Pattern', (WidgetTester tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Images'));
    await tester.pumpAndSettle();
    final Finder title = find.text('Pattern · hexagonal');
    expect(title, findsOneWidget);
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    final PatternFill pattern = tester
        .widgetList<DesignRectangle>(find.byType(DesignRectangle))
        .expand((DesignRectangle rectangle) => rectangle.fill.whereType<PatternFill>())
        .single;
    expect(pattern.tileType, PatternTileType.horizontalHexagonal);
    expect(pattern.spacing, const Offset(25, 25));
    expect(tester.takeException(), isNull);
  });
}
