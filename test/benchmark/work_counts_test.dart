import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart'
    show FontShaper, LoadedFontReading, RenderDesignFrame, RenderDesignRectangle, RenderDesignText, ShapedGlyph;
import 'package:design_widgets/src/font_shaping.dart' show shapeMetrics;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:design_widgets/src/text_work_counts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';
import '../support/test_picture.dart';

const HexColor _black = HexColor(0x000000);
const HexColor _red = HexColor(0xE03020);
const HexColor _blue = HexColor(0x2050C0);
const HexColor _yellow = HexColor(0xFFFF00);
const DesignTypography _type = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 12);
const Glass _glass = Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2);

Widget _host(Widget child) => Directionality(
  textDirection: .ltr,
  child: Align(alignment: .topLeft, child: child),
);

/// What a pump of [after] costs once [before] is drawn: each count's growth.
Future<RenderWorkCounts> _costOf(WidgetTester tester, Widget before, Widget after) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(_host(before));
  final RenderWorkCounts was = _copyOf(debugRenderWorkCounts);
  await tester.pumpWidget(_host(after));
  final RenderWorkCounts now = debugRenderWorkCounts;
  return RenderWorkCounts()
    ..frameLayouts = now.frameLayouts - was.frameLayouts
    ..frameDryLayouts = now.frameDryLayouts - was.frameDryLayouts
    ..frameSteps = now.frameSteps - was.frameSteps
    ..turnLayers = now.turnLayers - was.turnLayers
    ..shapePlans = now.shapePlans - was.shapePlans
    ..shapeGeometries = now.shapeGeometries - was.shapeGeometries
    ..strokeCommands = now.strokeCommands - was.strokeCommands
    ..fillPaints = now.fillPaints - was.fillPaints
    ..textLayouts = now.textLayouts - was.textLayouts
    ..textBoxes = now.textBoxes - was.textBoxes
    ..textTypesets = now.textTypesets - was.textTypesets
    ..textPaintPlans = now.textPaintPlans - was.textPaintPlans
    ..offscreenPictures = now.offscreenPictures - was.offscreenPictures
    ..rootWalks = now.rootWalks - was.rootWalks;
}

RenderWorkCounts _copyOf(RenderWorkCounts counts) => RenderWorkCounts()
  ..frameLayouts = counts.frameLayouts
  ..frameDryLayouts = counts.frameDryLayouts
  ..frameSteps = counts.frameSteps
  ..turnLayers = counts.turnLayers
  ..shapePlans = counts.shapePlans
  ..shapeGeometries = counts.shapeGeometries
  ..strokeCommands = counts.strokeCommands
  ..fillPaints = counts.fillPaints
  ..textLayouts = counts.textLayouts
  ..textBoxes = counts.textBoxes
  ..textTypesets = counts.textTypesets
  ..textPaintPlans = counts.textPaintPlans
  ..offscreenPictures = counts.offscreenPictures
  ..rootWalks = counts.rootWalks;

/// The work of every text's typeset in the tree, added up.
_TextWork _textWork(WidgetTester tester) {
  int paragraphs = 0, paths = 0, layouts = 0, fitClusters = 0, boxQueries = 0, glyphQueries = 0;
  for (final RenderDesignText text in tester.allRenderObjects.whereType<RenderDesignText>()) {
    final TextWorkCounts counts = text.debugWorkCounts!;
    paragraphs += counts.paragraphs;
    paths += counts.paths;
    layouts += counts.layouts;
    fitClusters += counts.fitClusters;
    boxQueries += counts.boxQueries;
    glyphQueries += counts.glyphQueries;
  }
  return (
    paragraphs: paragraphs,
    paths: paths,
    layouts: layouts,
    fitClusters: fitClusters,
    boxQueries: boxQueries,
    glyphQueries: glyphQueries,
  );
}

typedef _TextWork = ({int paragraphs, int paths, int layouts, int fitClusters, int boxQueries, int glyphQueries});

Widget _rectangles(HexColor fill, HexColor stroke, {double weight = 2}) => Wrap(
  children: <Widget>[
    for (int i = 0; i < 200; i++)
      Padding(
        padding: const EdgeInsets.all(4),
        child: DesignRectangle(
          width: 20,
          height: 12,
          fill: <Fill>[.solid(fill)],
          stroke: Stroke.color(stroke, position: .inside, weight: weight),
          effects: const <ShapeEffect>[.dropShadow(y: 2, blur: 2)],
        ),
      ),
  ],
);

Widget _texts(HexColor color) => Wrap(
  children: <Widget>[
    for (int i = 0; i < 200; i++) DesignText('Text $i', typography: _type, fill: <Fill>[.solid(color)]),
  ],
);

/// A column of 25 texts that fill its width and 25 rectangles, the thirteenth text saying [edited].
Widget _column(String edited) => DesignFrame(
  width: 160,
  autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed, gap: 2),
  children: <Widget>[
    for (int i = 0; i < 25; i++) ...<Widget>[
      FrameChild(
        horizontalResizing: .fillContainer,
        child: DesignText(
          i == 12 ? edited : 'Layer $i',
          typography: _type,
          resizing: const .autoHeight(width: 100),
          fill: const <Fill>[.solid(_black)],
        ),
      ),
      const FrameChild(child: DesignRectangle(width: 40, height: 6, fill: <Fill>[.solid(_blue)])),
    ],
  ],
);

/// Hugging frames nested [depth] deep, two in each, a text in each of the innermost: the first leaf says [edited].
Widget _nested(int depth, String edited, {bool first = true}) => depth == 0
    ? DesignText(first ? edited : 'A', typography: _type, fill: const <Fill>[.solid(_black)])
    : DesignFrame(
        autoLayout: AutoLayout(direction: depth.isEven ? .horizontal : .vertical, gap: 1),
        children: <Widget>[
          FrameChild(child: _nested(depth - 1, edited, first: first)),
          FrameChild(child: _nested(depth - 1, edited, first: false)),
        ],
      );

/// A column hugging its width under a heading, [heading], with ten columns that fill it across, each holding two
/// texts and a column that fills it in turn.
Widget _filled(String heading) => DesignFrame(
  autoLayout: const AutoLayout(direction: .vertical, gap: 2),
  children: <Widget>[
    FrameChild(child: DesignText(heading, typography: _type)),
    for (int i = 0; i < 10; i++)
      FrameChild(
        horizontalResizing: .fillContainer,
        child: DesignFrame(
          width: 30,
          autoLayout: const AutoLayout(direction: .vertical, horizontalResizing: .fixed, gap: 4),
          children: <Widget>[
            FrameChild(child: DesignText('Row $i', typography: _type)),
            const FrameChild(child: DesignText('more', typography: _type)),
            const FrameChild(
              horizontalResizing: .fillContainer,
              child: DesignFrame(
                width: 10,
                autoLayout: AutoLayout(direction: .vertical, horizontalResizing: .fixed),
                children: <Widget>[FrameChild(child: DesignText('end', typography: _type))],
              ),
            ),
          ],
        ),
      ),
  ],
);

/// A layer beside a frame that holds a layer, another out of the way, [reader] (a glass unless given) over the first
/// and a layer over that.
Widget _glazed({
  HexColor outside = _red,
  HexColor under = _red,
  HexColor beside = _red,
  HexColor above = _red,
  Widget reader = const DesignRectangle(width: 40, height: 30, effects: <ShapeEffect>[_glass]),
}) => Row(
  mainAxisSize: .min,
  children: <Widget>[
    DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(outside)]),
    DesignFrame(
      width: 80,
      height: 60,
      fill: const <Fill>[.solid(HexColor(0x808080))],
      children: <Widget>[
        FrameChild(x: 5, y: 5, child: DesignRectangle(width: 30, height: 30, fill: <Fill>[.solid(under)])),
        FrameChild(x: 64, y: 2, child: DesignRectangle(width: 12, height: 8, fill: <Fill>[.solid(beside)])),
        FrameChild(x: 15, y: 15, child: reader),
        FrameChild(x: 60, y: 48, child: DesignRectangle(width: 15, height: 10, fill: <Fill>[.solid(above)])),
      ],
    ),
  ],
);

Widget _textByGlass(HexColor color, double x) => DesignFrame(
  width: 160,
  height: 60,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    const FrameChild(x: 5, y: 5, child: DesignRectangle(width: 30, height: 30, fill: <Fill>[.solid(_red)])),
    FrameChild(
      x: x,
      y: 20,
      child: DesignText('Ab', typography: _type, fill: <Fill>[.solid(color)]),
    ),
    const FrameChild(x: 15, y: 15, child: DesignRectangle(width: 40, height: 30, effects: <ShapeEffect>[_glass])),
  ],
);

/// A frame holding [under] and a glass over it.
Widget _over(Widget under) => DesignFrame(
  width: 80,
  height: 60,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    FrameChild(x: 5, y: 5, child: under),
    const FrameChild(x: 15, y: 15, child: DesignRectangle(width: 40, height: 30, effects: <ShapeEffect>[_glass])),
  ],
);

Widget _stackedBlurs({required bool lowerBlur, HexColor above = _red}) => DesignFrame(
  width: 120,
  height: 90,
  children: <Widget>[
    for (int i = 0; i < 12; i++)
      FrameChild(
        x: i * 10,
        child: DesignRectangle(width: 10, height: 90, fill: <Fill>[.solid(i.isEven ? _red : _blue)]),
      ),
    FrameChild(
      x: 20,
      y: 15,
      child: DesignRectangle(
        width: 50,
        height: 40,
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: <ShapeEffect>[if (lowerBlur) const .backgroundBlur(UniformBlur(4))],
      ),
    ),
    const FrameChild(
      x: 34,
      y: 25,
      child: DesignRectangle(
        width: 50,
        height: 40,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
      ),
    ),
    FrameChild(x: 62, y: 30, child: DesignRectangle(width: 12, height: 8, fill: <Fill>[.solid(above)])),
  ],
);

Widget _sideBySideBlurs({int firstFill = 0xFFFFFF, HexColor dot = _black}) => DesignFrame(
  width: 124,
  height: 90,
  children: <Widget>[
    for (int i = 0; i < 12; i++)
      FrameChild(
        x: i * 10,
        child: DesignRectangle(width: 10, height: 90, fill: <Fill>[.solid(i.isEven ? _red : _blue)]),
      ),
    FrameChild(x: 6, y: 30, child: DesignRectangle(width: 6, height: 6, fill: <Fill>[.solid(dot)])),
    for (int i = 0; i < 6; i++)
      FrameChild(
        x: 2 + i * 20,
        y: 20,
        child: DesignRectangle(
          width: 16,
          height: 40,
          fill: <Fill>[.solid(HexColor(i == 0 ? firstFill : 0xFFFFFF, opacity: 30))],
          effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(4))],
        ),
      ),
  ],
);

Widget _blurOverGlass({HexColor dot = _black, HexColor beside = _black, HexColor above = _black}) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    FrameChild(x: 4, y: 30, child: DesignRectangle(width: 8, height: 30, fill: <Fill>[.solid(dot)])),
    FrameChild(x: 100, y: 76, child: DesignRectangle(width: 8, height: 8, fill: <Fill>[.solid(beside)])),
    const FrameChild(
      x: 14,
      y: 20,
      child: DesignRectangle(
        width: 40,
        height: 50,
        effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 20)],
      ),
    ),
    const FrameChild(
      x: 14,
      y: 25,
      child: DesignRectangle(
        width: 50,
        height: 40,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(2))],
      ),
    ),
    FrameChild(x: 30, y: 40, child: DesignRectangle(width: 8, height: 8, fill: <Fill>[.solid(above)])),
  ],
);

/// A frame holding a layer of [under] and, over it, a glass in what [holder] makes of it.
Widget _held(Widget Function(Widget glass) holder, HexColor under) => DesignFrame(
  width: 80,
  height: 60,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    FrameChild(x: 5, y: 5, child: DesignRectangle(width: 30, height: 30, fill: <Fill>[.solid(under)])),
    FrameChild(
      x: 15,
      y: 15,
      child: holder(const DesignRectangle(width: 40, height: 30, effects: <ShapeEffect>[_glass])),
    ),
  ],
);

final class _ChangingPainter extends CustomPainter {
  _ChangingPainter(this.color) : super(repaint: color);

  final ValueNotifier<Color> color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width + 8, size.height), Paint()..color = color.value);
  }

  @override
  bool shouldRepaint(_ChangingPainter oldDelegate) => oldDelegate.color != color;
}

/// A frame holding a turned frame that passes through, in it a layer composited on its own and a Soft light layer;
/// beside the turned frame a layer of [color].
Widget _turned(HexColor color) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    FrameChild(x: 80, y: 60, child: DesignRectangle(width: 30, height: 20, fill: <Fill>[.solid(color)])),
    const FrameChild(
      x: 20,
      y: 10,
      rotation: 12,
      child: DesignFrame(
        width: 60,
        height: 50,
        children: <Widget>[
          FrameChild(
            x: 4,
            y: 4,
            child: RepaintBoundary(child: DesignRectangle(width: 30, height: 20, fill: <Fill>[.solid(_blue)])),
          ),
          FrameChild(
            x: 20,
            y: 15,
            child: DesignRectangle(
              width: 30,
              height: 25,
              appearance: ShapeAppearance(blendMode: .softLight),
              fill: <Fill>[.solid(_red)],
            ),
          ),
        ],
      ),
    ),
  ],
);

/// A text of [count] short paragraphs of one length in a box 200 wide.
Widget _paragraphs(int count) => DesignText(
  <String>[for (int i = 0; i < count; i++) 'Paragraph ${i % 10} of them'].join('\n'),
  typography: _type,
  resizing: const .autoHeight(width: 200),
  fill: const <Fill>[.solid(_black)],
);

/// A line of a variable font between two of its weights, in a box [width] wide.
Widget _varied(FontName font, double width) => DesignText(
  'Wavy Tomato Avenue',
  typography: DesignTypography(fontName: font, fontSize: 16, variableFontAxes: const VariableFontAxes(weight: 550)),
  resizing: .autoHeight(width: width),
  fill: const <Fill>[.solid(_black)],
);

void main() {
  late FontName arimo, devanagari;

  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
    arimo = await addTestFont('Arimo-VF.ttf');
    devanagari = await addTestFont('NotoSansDevanagari-Regular.ttf');
  });

  testWidgets('200 rectangles share one image resolution and keep their geometry when the paint fades', (tester) async {
    final TestPicture picture = TestPicture(() => colorPicture(const Color(0xFF2050C0)));
    Widget scene(double opacity) => Wrap(
      children: <Widget>[
        for (int i = 0; i < 200; i++)
          DesignRectangle(width: 20, height: 12, fill: <Fill>[.image(picture, opacity: opacity)]),
      ],
    );
    final RenderWorkCounts counts = debugRenderWorkCounts;
    (int, int, int, int) work() =>
        (counts.imageResolutions, counts.imageShaders, counts.imagePaints, counts.shapePlans);
    final (int resolutions, int shaders, int paints, int plans) = work();
    await tester.pumpWidget(_host(scene(100)));
    await finishPicture(tester, painted: () => counts.imagePaints >= paints + 200);
    expect(picture.configurations, hasLength(1));
    expect(work(), (resolutions + 1, shaders + 200, paints + 200, plans + 200));
    for (final RenderDesignRectangle rectangle in tester.allRenderObjects.whereType<RenderDesignRectangle>()) {
      rectangle.markNeedsPaint();
    }
    await tester.pump();
    expect(work(), (resolutions + 1, shaders + 200, paints + 200, plans + 200));
    await tester.pumpWidget(_host(scene(50)));
    expect(work(), (resolutions + 1, shaders + 200, paints + 400, plans + 200));
  });

  testWidgets('zero adjustments do no image adjustment work', (tester) async {
    final TestPicture picture = TestPicture(() => colorPicture(const Color(0xFF2050C0)));
    Widget scene(ImageFilters filters, {double opacity = 100}) => DesignRectangle(
      width: 7,
      height: 7,
      fill: <Fill>[.image(picture, filters: filters, opacity: opacity)],
    );
    final RenderWorkCounts counts = debugRenderWorkCounts;
    final int before = counts.imageAdjustments;
    final int paints = counts.imagePaints;
    await tester.pumpWidget(_host(scene(const ImageFilters())));
    await finishPicture(tester, painted: () => counts.imagePaints > paints);
    expect(counts.imageAdjustments, before);
    await tester.pumpWidget(_host(scene(const ImageFilters(exposure: 0.5))));
    expect(counts.imageAdjustments, before + 1);
    await tester.pumpWidget(_host(scene(const ImageFilters(exposure: 0.5), opacity: 40)));
    expect(counts.imageAdjustments, before + 1);
    await tester.pumpWidget(_host(scene(const ImageFilters(exposure: 0))));
    expect(counts.imageAdjustments, before + 1);
  });

  testWidgets("200 rectangles with a drop shadow, the fill's colour changing", (WidgetTester tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _rectangles(_blue, _black), _rectangles(_red, _black));
    expect(cost.shapePlans, 0);
    expect(cost.shapeGeometries, 0);
    expect(cost.strokeCommands, 0);
    expect(cost.fillPaints, 200);
    expect(cost.offscreenPictures, 0);
  });

  testWidgets("200 rectangles with a drop shadow, the stroke's colour changing", (WidgetTester tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _rectangles(_blue, _black), _rectangles(_blue, _red));
    expect(cost.shapeGeometries, 0);
    // The plan and its bands stay: each shape makes its stroke's commands once, and no fill again.
    expect(cost.shapePlans, 0);
    expect(cost.strokeCommands, 200);
    expect(cost.fillPaints, 0);
  });

  testWidgets("200 rectangles with a drop shadow, the stroke's weight changing", (WidgetTester tester) async {
    final RenderWorkCounts cost = await _costOf(
      tester,
      _rectangles(_blue, _black),
      _rectangles(_blue, _black, weight: 3),
    );
    // Another band: the plan is made again, with the band for the stroke's own shadow taken from it.
    expect(cost.shapeGeometries, 0);
    expect(cost.shapePlans, 200);
    expect(cost.strokeCommands, 400);
    expect(cost.fillPaints, 200);
  });

  testWidgets('200 texts, the colour changing', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_texts(_black)));
    final _TextWork first = _textWork(tester);
    final RenderWorkCounts cost = await _costOf(tester, _texts(_black), _texts(_red));
    // The same typesets as before, with nothing more built in them.
    expect(cost.textTypesets, 0);
    expect(cost.textLayouts, 0);
    expect(_textWork(tester), first);
    expect((first.paragraphs, first.paths), (200, 200));
    expect(cost.textPaintPlans, 200);
  });

  testWidgets("a column of 25 filling texts and 25 rectangles, one text's string changing", (tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _column('Layer 12'), _column('Layer twelve'));
    // The text edited, and none of the other 24.
    expect(cost.textLayouts, 1);
    expect(cost.textTypesets, 1);
    expect(cost.textBoxes, 7);
    expect(cost.textPaintPlans, 1);
    expect(cost.shapePlans, 0);
    expect(cost.frameLayouts, 1);
    expect(cost.frameDryLayouts, 0);
    expect(cost.frameSteps, 1);
  });

  testWidgets("hugging frames nested 8 deep with 256 texts, one leaf's string changing", (tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _nested(8, 'A'), _nested(8, 'AB'));
    expect(cost.textLayouts, 1);
    expect(cost.textBoxes, 4);
    // The eight frames on the leaf's path.
    expect(cost.frameLayouts, 8);
    expect(cost.frameDryLayouts, 7);
    // Each of those eight makes its steps once; the 247 frames off the path keep theirs.
    expect(cost.frameSteps, 8);
  });

  testWidgets('a hugging column of ten columns that fill it across, its heading growing', (tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _filled('Head'), _filled('A much longer heading than before'));
    // The column and the twenty inside it, each made wider.
    expect(cost.frameLayouts, 21);
    // What each column inside needs across is as it was, and kept: none is measured again.
    expect(cost.frameDryLayouts, 0);
  });

  testWidgets('a frame with a glass, a layer changing outside it, above the glass, beside it and under it', (
    WidgetTester tester,
  ) async {
    final RenderWorkCounts outside = await _costOf(tester, _glazed(), _glazed(outside: _blue));
    final RenderWorkCounts above = await _costOf(tester, _glazed(), _glazed(above: _blue));
    final RenderWorkCounts beside = await _costOf(tester, _glazed(), _glazed(beside: _blue));
    final RenderWorkCounts under = await _costOf(tester, _glazed(), _glazed(under: _blue));
    // What the glass painted is kept while what it reads stays: the frame painted again for a layer over the
    // glass, or for one under it in the order that the glass doesn't reach, takes no picture.
    expect((outside.offscreenPictures, above.offscreenPictures, beside.offscreenPictures), (0, 0, 0));
    // With another layer under it the glass is drawn anew: what is below it, four samples frosted, the glass.
    expect(under.offscreenPictures, 14);
    // No layer mixes otherwise than before: the frame keeps its steps.
    expect((outside.frameSteps, above.frameSteps, under.frameSteps), (0, 0, 0));
    // The layer that changed makes its fill's paints; the glass, painted again over the same backdrop, makes none.
    expect((outside.fillPaints, above.fillPaints, beside.fillPaints, under.fillPaints), (1, 1, 1, 1));
  });

  for (final (String place, double x, int pictures) in <(String, double, int)>[('beside', 110, 0), ('under', 20, 14)]) {
    testWidgets('changing the fill of text $place a glass', (WidgetTester tester) async {
      final RenderWorkCounts cost = await _costOf(tester, _textByGlass(_red, x), _textByGlass(_blue, x));
      expect(cost.offscreenPictures, pictures);
    });
  }

  testWidgets('a frame with a glass draws it anew after a hot reload', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_glazed()));
    final int before = debugRenderWorkCounts.offscreenPictures;
    tester.allRenderObjects.whereType<RenderDesignFrame>().single.reassemble();
    await tester.pump();
    expect(debugRenderWorkCounts.offscreenPictures - before, 14);
  });

  testWidgets('a background blur over another keeps its painting while only layers above change', (tester) async {
    final int beforeSingle = debugRenderWorkCounts.offscreenPictures;
    await tester.pumpWidget(_host(_stackedBlurs(lowerBlur: false)));
    final int single = debugRenderWorkCounts.offscreenPictures - beforeSingle;
    await tester.pumpWidget(const SizedBox.shrink());
    final int before = debugRenderWorkCounts.offscreenPictures;
    await tester.pumpWidget(_host(_stackedBlurs(lowerBlur: true)));
    final int first = debugRenderWorkCounts.offscreenPictures - before;
    final int afterFirst = debugRenderWorkCounts.offscreenPictures;
    for (int frame = 0; frame < 3; frame++) {
      tester.binding.scheduleFrame();
      await tester.pump();
    }
    final int idle = debugRenderWorkCounts.offscreenPictures - afterFirst;
    final int beforeAbove = debugRenderWorkCounts.offscreenPictures;
    await tester.pumpWidget(_host(_stackedBlurs(lowerBlur: true, above: _blue)));
    final int above = debugRenderWorkCounts.offscreenPictures - beforeAbove;

    expect((single, first, idle, above), (1, 2, 0, 0));
  });

  testWidgets('six background blurs side by side repaint only the affected blur', (WidgetTester tester) async {
    final Widget scene = _sideBySideBlurs();
    final int before = debugRenderWorkCounts.offscreenPictures;
    await tester.pumpWidget(_host(scene));
    final int first = debugRenderWorkCounts.offscreenPictures - before;

    final RenderWorkCounts fill = await _costOf(tester, scene, _sideBySideBlurs(firstFill: 0x00FF00));
    final RenderWorkCounts dot = await _costOf(tester, scene, _sideBySideBlurs(dot: _yellow));
    expect((first, fill.offscreenPictures, dot.offscreenPictures), (6, 1, 1));
  });

  testWidgets('a background blur repaints when a dot only the glass below it reads changes', (
    WidgetTester tester,
  ) async {
    final Widget scene = _blurOverGlass();
    final int before = debugRenderWorkCounts.offscreenPictures;
    await tester.pumpWidget(_host(scene));
    final int first = debugRenderWorkCounts.offscreenPictures - before;

    final RenderWorkCounts dot = await _costOf(tester, scene, _blurOverGlass(dot: _yellow));
    final RenderWorkCounts beside = await _costOf(tester, scene, _blurOverGlass(beside: _yellow));
    final RenderWorkCounts above = await _costOf(tester, scene, _blurOverGlass(above: _yellow));
    expect((first, dot.offscreenPictures, beside.offscreenPictures, above.offscreenPictures), (15, 15, 0, 0));
  });

  testWidgets('a frame with a Soft light layer, a layer changing above it, beside it and under it', (tester) async {
    const Widget mixed = DesignRectangle(
      width: 40,
      height: 30,
      appearance: ShapeAppearance(blendMode: .softLight),
      fill: <Fill>[.solid(_red)],
    );
    Future<int> pictures({HexColor above = _red, HexColor beside = _red, HexColor under = _red}) async =>
        (await _costOf(
          tester,
          _glazed(reader: mixed),
          _glazed(reader: mixed, above: above, beside: beside, under: under),
        )).offscreenPictures;
    expect((await pictures(above: _blue), await pictures(beside: _blue)), (0, 0));
    // What is below it, the layer itself, and the two mixed.
    expect(await pictures(under: _blue), 3);
  });

  testWidgets('a glass over a layer that composites on its own, three frames passing with nothing changed', (
    WidgetTester tester,
  ) async {
    Future<int> pictures(Widget under) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_host(_over(under)));
      final int before = debugRenderWorkCounts.offscreenPictures;
      for (int frame = 0; frame < 3; frame++) {
        tester.binding.scheduleFrame();
        await tester.pump();
      }
      return debugRenderWorkCounts.offscreenPictures - before;
    }

    const Widget layer = DesignRectangle(width: 30, height: 30, fill: <Fill>[.solid(_red)]);
    // A group that fades is a repaint boundary of this package's: it tells the frame when it paints again.
    expect(
      await pictures(
        const DesignGroup(width: 30, height: 30, appearance: GroupAppearance(opacity: 50), children: <Widget>[layer]),
      ),
      0,
    );
    // One of the app's tells nobody: the frame paints with every frame, and the glass is drawn anew each time.
    expect(await pictures(const RepaintBoundary(child: layer)), 42);
  });

  testWidgets('a glass inside a group that fades and a frame that casts a shadow, a layer under it changing', (
    WidgetTester tester,
  ) async {
    Future<int> pictures(Widget Function(Widget glass) holder) async =>
        (await _costOf(tester, _held(holder, _red), _held(holder, _blue))).offscreenPictures;
    Widget group(Widget glass, {double opacity = 100}) => DesignGroup(
      width: 40,
      height: 30,
      appearance: GroupAppearance(opacity: opacity),
      children: <Widget>[glass],
    );
    Widget frame(Widget glass, ShapeEffect effect) =>
        DesignFrame(width: 40, height: 30, effects: <ShapeEffect>[effect], children: <Widget>[glass]);
    // In the frame itself, and in a group that passes through: what is below it, four samples frosted, the glass.
    expect(await pictures((Widget glass) => glass), 14);
    expect(await pictures(group), 14);
    // Kept together, the group is handed what's below it by the frame: one picture more.
    expect(await pictures((Widget glass) => group(glass, opacity: 50)), 15);
    // An inner shadow is cast from a picture of the frame's layers: one more again.
    expect(await pictures((Widget glass) => frame(glass, const .innerShadow(x: 4, y: 4, blur: 0))), 16);
    // A drop shadow lies under the layers it's cast from, and the glass draws it: the layers are captured, the
    // shadow cast, and they are captured again over it.
    expect(await pictures((Widget glass) => frame(glass, const .dropShadow(x: 4, y: 4, blur: 0))), 31);
  });

  testWidgets('a frame with glass behind an app repaint boundary reads only on its visible paints', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<Color> color = ValueNotifier<Color>(_red.toColor());
    addTearDown(color.dispose);
    final Widget scene = DesignFrame(
      width: 120,
      height: 90,
      fill: const <Fill>[.solid(HexColor(0x808080))],
      children: <Widget>[
        for (int i = 0; i < 12; i++)
          FrameChild(
            x: i * 10,
            child: DesignRectangle(width: 10, height: 90, fill: <Fill>[.solid(i.isEven ? _red : _blue)]),
          ),
        FrameChild(
          x: 20,
          y: 15,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ChangingPainter(color),
              child: const DesignFrame(
                width: 70,
                height: 56,
                children: <Widget>[
                  FrameChild(x: 2, y: 2, child: DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(_black)])),
                  FrameChild(x: 6, y: 6, child: DesignRectangle(width: 50, height: 40, effects: <ShapeEffect>[_glass])),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    final int start = debugRenderWorkCounts.offscreenPictures;
    await captureWidget(tester, scene, size: const Size(160, 140));
    final int first = debugRenderWorkCounts.offscreenPictures - start;

    await tester.pump();
    color.value = _black.toColor();
    final int beforeChange = debugRenderWorkCounts.offscreenPictures;
    await tester.pump();
    final int changed = debugRenderWorkCounts.offscreenPictures - beforeChange;

    await tester.pumpWidget(const SizedBox.shrink());
    expect((first, changed), (15, 15));
  });

  testWidgets('a turned frame that passes through, a layer beside it changing', (WidgetTester tester) async {
    final RenderWorkCounts cost = await _costOf(tester, _turned(_black), _turned(_blue));
    // The turned frame is drawn step by step, each step in the transform layer it had at the last paint.
    expect(cost.turnLayers, 0);
    expect(cost.frameSteps, 0);
  });

  testWidgets('a text of 500 and of 1000 paragraphs', (WidgetTester tester) async {
    final Map<int, _TextWork> work = <int, _TextWork>{};
    for (final int count in <int>[500, 1000]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_host(SingleChildScrollView(child: _paragraphs(count))));
      work[count] = _textWork(tester);
    }
    final _TextWork half = work[500]!, whole = work[1000]!;
    expect((half.layouts, half.paragraphs, half.paths), (1, 1, 1));
    expect((whole.layouts, whole.paragraphs, whole.paths), (1, 1, 1));
    // Twice the text is twice the work: each line walks its own glyph boundaries, and each glyph is asked of once
    // where it starts. Only a line's width is asked of the engine as a range's boxes, which takes it longer the more
    // lines there are.
    expect((half.fitClusters, whole.fitClusters), (9500, 19000));
    expect((half.glyphQueries, whole.glyphQueries), (45500, 91000));
    expect((half.boxQueries, whole.boxQueries), (500, 1000));
  });

  testWidgets('an unchanged repaint of a 2,000-letter Devanagari paragraph shapes nothing', (tester) async {
    final String indic = List<String>.filled(500, 'नमस्ते').join(' ');
    final String latin = List<String>.filled(500, 'name').join(' ');
    ({int micros, int glyphs, int lookups}) firstShape(String text, FontName font) {
      final FontShaper shaper = DesignFonts.of(font)!.shaper!;
      shaper.shape(text.split(' ').first);
      final Stopwatch clock = Stopwatch()..start();
      final List<ShapedGlyph> glyphs = shaper.shape(text);
      clock.stop();
      return (micros: clock.elapsedMicroseconds, glyphs: glyphs.length, lookups: shapeMetrics[glyphs]?.lookups ?? 0);
    }

    final (:micros, :glyphs, :lookups) = firstShape(indic, devanagari);
    final baseline = firstShape(latin, _type.fontName!);
    expect((glyphs, baseline.glyphs), (2999, 2499));
    debugPrint(
      'First shaping of 2,000 letters. Devanagari $micros µs with $lookups lookups. '
      'Latin ${baseline.micros} µs with ${baseline.lookups} lookups.',
    );
    await tester.pumpWidget(
      _host(
        RepaintBoundary(
          child: DesignText(
            indic,
            typography: DesignTypography(fontName: devanagari, fontSize: 12),
            resizing: const .autoHeight(width: 640),
            fill: const <Fill>[.solid(_black)],
          ),
        ),
      ),
    );
    final RenderDesignText render = tester.allRenderObjects.whereType<RenderDesignText>().single;
    final TextWorkCounts before = render.debugWorkCounts!;
    final (int, int) work = (before.shapes, before.lookups);
    expect(work.$1, 1);
    expect(work.$2, greaterThan(0));
    render.markNeedsPaint();
    expect(render.debugNeedsPaint, isTrue);
    await tester.pump();
    expect(render.debugNeedsPaint, isFalse);
    final TextWorkCounts after = render.debugWorkCounts!;
    expect((after.shapes, after.lookups), work);
    debugPrint('Devanagari first paint shapes ${work.$1} and lookup applications ${work.$2}. Repaint adds zero.');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets("a variable font's line, its box narrowing", (WidgetTester tester) async {
    await tester.pumpWidget(_host(_varied(arimo, 300)));
    final _TextWork wide = _textWork(tester);
    await tester.pumpWidget(_host(_varied(arimo, 90)));
    final _TextWork narrow = _textWork(tester);
    expect((wide.layouts, narrow.layouts), (1, 2));
    // The paragraph and one for each pair of letters kerned, measured at the font's default weight; at the second
    // width only the paragraph's lines, the pairs' kernings kept.
    expect((wide.paragraphs, narrow.paragraphs), (18, 19));
  });
}
