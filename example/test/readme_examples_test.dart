import 'dart:io';
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'readme_button_example.dart' as readme;

// README example 2.
const DesignRectangle outlinedRectangle = DesignRectangle(
  width: 160,
  height: 100,
  appearance: ShapeAppearance(cornerRadius: .all(24), cornerSmoothing: 60),
  fill: <Fill>[.solid(HexColor(0xFFFFFF))],
  stroke: Stroke.color(HexColor(0x3B5BDB), weight: 2, position: .outside),
  effects: <ShapeEffect>[.dropShadow(blur: 12, color: HexColor(0x000000, opacity: 15))],
);

// README example 3.
const DesignEllipse arc = DesignEllipse(
  width: 148,
  height: 100,
  appearance: VectorAppearance(cornerRadius: 8, cornerSmoothing: 60),
  arc: EllipseArc(start: -45, sweep: 60, ratio: 45),
  fill: <Fill>[.solid(HexColor(0x8E7FEF))],
  stroke: Stroke.color(HexColor(0x2C3FA8), weight: 2, position: .inside),
);

const DesignLine line = DesignLine(
  width: 100,
  stroke: Stroke.color(HexColor(0x334AB1), position: .center, weight: 4),
  startPoint: .round,
  endPoint: .lineArrow,
);

// README example 4.
const DesignText textExample = DesignText.segments(
  <StyledTextSegment>[
    StyledTextSegment('Launch '),
    StyledTextSegment(
      'details',
      typography: DesignTypography(
        decoration: .underline,
        underlineDetails: UnderlineDetails(style: .wavy, thickness: .pixels(2)),
      ),
    ),
  ],
  typography: DesignTypography(
    fontName: FontName('Roboto', 'Regular'),
    fontSize: 18,
    details: TypeDetails(slashedZero: true),
  ),
  resizing: .autoHeight(width: 180),
  fill: <Fill>[.solid(HexColor(0x172554))],
);

// README example 5.
const DesignFrame tiles = DesignFrame(
  width: 150,
  height: 100,
  gridLayout: GridLayout(gapBetweenColumns: 8, gapBetweenRows: 8),
  children: <Widget>[
    FrameChild(
      gridPlacement: GridPlacement(row: 0, column: 0, columnSpan: 2),
      horizontalResizing: .fillContainer,
      child: DesignRectangle(height: 32, fill: <Fill>[.solid(HexColor(0x5C7CFA))]),
    ),
    FrameChild(
      gridPlacement: GridPlacement(row: 1, column: 1, horizontalAlign: .center),
      child: DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(HexColor(0x3B5BDB))]),
    ),
  ],
);

// README example 6.
const DesignGroup pair = DesignGroup(
  width: 88,
  height: 40,
  appearance: GroupAppearance(opacity: 80),
  children: <Widget>[
    DesignRectangle(width: 40, height: 40, fill: <Fill>[.solid(HexColor(0x3B5BDB))]),
    FrameChild(x: 48, child: DesignRectangle(width: 40, height: 40, fill: <Fill>[.solid(HexColor(0x5C7CFA))])),
  ],
);

// README example 7.
const Fill gradient = Fill.linearGradient(
  begin: GradientHandle(0, 0.5),
  end: GradientHandle(1, 0.5),
  stops: <GradientStop>[GradientStop(0, HexColor(0xFE8469)), GradientStop(100, HexColor(0xF05C3A))],
);

// README example 8.
const Fill picture = Fill.image(AssetImage('assets/image_fill.png'), scaleMode: .fit, rotation: 90, opacity: 80);

// README example 9.
final Fill pattern = Fill.pattern(
  source: const DesignRectangle(width: 10, height: 10, fill: <Fill>[Fill.solid(HexColor(0x4766C2))]),
  tileType: PatternTileType.horizontalHexagonal,
  spacing: const Offset(25, 25),
  alignment: Alignment.center,
);

// README example 10.
const Stroke dashed = Stroke(
  fill: <Fill>[.solid(HexColor(0x3B5BDB))],
  position: .outside,
  weight: 2,
  settings: .basic(style: .dashed(dash: 6, gap: 3), dashCap: .round, join: .round),
);

// README example 11.
const List<ShapeEffect> shapeEffects = <ShapeEffect>[
  .dropShadow(x: 2, y: 6, blur: 12),
  .noise(.mono(seed: 81, density: 40)),
  .layerBlur(.progressive(end: 8)),
];

// README example 12.
final FontRegistry brandFonts = FontRegistry();

Future<Widget> brandHeading(Uint8List fontFile) async {
  final FontName name = await brandFonts.add(fontFile);
  return DesignFontScope(
    fonts: brandFonts,
    child: DesignText('Heading', typography: DesignTypography(fontName: name)),
  );
}

// README example 13.
enum AppFont implements FontName {
  robotoBold('Roboto', 'Bold');

  const AppFont(this.family, this.style);

  @override
  final String family;

  @override
  final String style;
}

const DesignTypography heading = DesignTypography(fontName: AppFont.robotoBold, fontSize: 22);

void main() {
  test('every README Dart block has a compiled copy', () {
    final String readmeSource = File('../README.md').readAsStringSync();
    final String first = File('test/readme_button_example.dart').readAsStringSync();
    final String rest = File('test/readme_examples_test.dart').readAsStringSync();
    final List<String> snippets = <String>[
      for (final RegExpMatch match in RegExp(r'```dart\n(.*?)\n```', dotAll: true).allMatches(readmeSource)) match[1]!,
    ];
    expect(first.trim(), snippets.first);
    expect(snippets, hasLength(14));
    for (final String snippet in snippets.skip(1)) {
      expect(rest, contains(snippet));
    }
  });

  setUpAll(DesignWidgets.load);

  testWidgets('the README widgets and values can be used together', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: Column(
            mainAxisSize: .min,
            children: <Widget>[
              const readme.GetStartedButton(),
              outlinedRectangle,
              arc,
              line,
              textExample,
              tiles,
              pair,
              const DesignRectangle(
                width: 40,
                height: 40,
                fill: <Fill>[gradient],
                stroke: dashed,
                effects: shapeEffects,
              ),
              const DesignRectangle(width: 80, height: 56, fill: <Fill>[picture]),
              DesignRectangle(width: 40, height: 24, fill: <Fill>[pattern]),
              const DesignText('Roboto', typography: heading, fill: <Fill>[.solid(HexColor(0x172554))]),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(readme.GetStartedButton), findsOneWidget);
    expect(find.byType(DesignEllipse), findsOneWidget);
    expect(find.byType(DesignLine), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
