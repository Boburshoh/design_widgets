import 'dart:math' show max;

import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const HexColor _black = HexColor(0x000000);
const Glass _glass = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 12);
const ShapeEffect _drop = .dropShadow(x: 12, y: 12, blur: 0, color: _black);
const ShapeEffect _inner = .innerShadow(x: 12, y: 12, blur: 0, color: _black);

/// A 120 × 80 glass with [fill].
Widget _glazed([List<Fill> fill = const <Fill>[]]) =>
    DesignRectangle(width: 120, height: 80, fill: fill, effects: const <ShapeEffect>[_glass]);

/// Stripes 10 wide of red and blue, 200 × 160, with [holder] placed at [at].
Widget _overStripes(Widget holder, {Offset at = const Offset(40, 40)}) => DesignFrame(
  width: 200,
  height: 160,
  fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
  children: <Widget>[
    for (int i = 0; i < 20; i++)
      FrameChild(
        x: i * 10,
        child: DesignRectangle(width: 10, height: 160, fill: <Fill>[.solid(HexColor(i.isEven ? 0xFF0000 : 0x0000FF))]),
      ),
    FrameChild(x: at.dx, y: at.dy, child: holder),
  ],
);

Widget _group(GroupAppearance appearance) =>
    DesignGroup(width: 120, height: 80, appearance: appearance, children: <Widget>[_glazed()]);

Widget _frame(List<ShapeEffect> effects, [List<Fill> fill = const <Fill>[]]) =>
    DesignFrame(width: 120, height: 80, clipContent: false, effects: effects, children: <Widget>[_glazed(fill)]);

/// Each scene with what it reads at places of the picture: the middles of a red and a blue stripe under the glass
/// (85 and 95, 80), inside its left edge and its top left corner, inside its bottom right corner, and past its edges.
final Map<String, (Widget, Map<(int, int), (int, int, int)>)> _scenes = {
  'in the frame': (_glazed(), {(85, 80): (168, 0, 86), (95, 80): (86, 0, 168), (165, 80): (255, 0, 0)}),
  'in a group': (_group(const GroupAppearance()), {(85, 80): (168, 0, 86), (95, 80): (86, 0, 168)}),
  'in a group at 50%, which fades its picture over the stripes': (
    _group(const GroupAppearance(opacity: 50)),
    {(85, 80): (211, 0, 44), (95, 80): (44, 0, 211), (42, 80): (206, 0, 49)},
  ),
  'in a group at Multiply, which multiplies its picture with the stripes': (
    _group(const GroupAppearance(blendMode: .multiply)),
    {(85, 80): (166, 0, 0), (95, 80): (0, 0, 166)},
  ),
  'in an unfilled frame with a drop shadow, cast from the box of the glass though it has no fill': (
    _frame(const <ShapeEffect>[_drop]),
    {
      (85, 80): (168, 0, 86),
      (95, 80): (86, 0, 168),
      (165, 80): (0, 0, 0),
      (100, 125): (0, 0, 0),
      (165, 125): (0, 0, 0),
      (155, 115): (30, 0, 134),
    },
  ),
  'with a 30% white fill, in an unfilled frame with a drop shadow': (
    _frame(const <ShapeEffect>[_drop], const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))]),
    {(85, 80): (195, 77, 137), (95, 80): (137, 77, 195), (165, 80): (0, 0, 0), (155, 115): (98, 77, 171)},
  ),
  'in an unfilled frame with an inner shadow, drawn over the glass': (
    _frame(const <ShapeEffect>[_inner]),
    {(85, 80): (168, 0, 86), (95, 80): (86, 0, 168), (42, 80): (0, 0, 0), (45, 45): (0, 0, 0), (165, 80): (255, 0, 0)},
  ),
  'in an unfilled frame with a layer blur, which blurs its picture': (
    _frame(const <ShapeEffect>[.layerBlur(UniformBlur(8))]),
    {(85, 80): (149, 0, 106), (95, 80): (106, 1, 149), (165, 80): (247, 1, 8)},
  ),
};

const Size _reviewSize = Size(120, 90);
const Fill _whiteTint = .solid(HexColor(0xFFFFFF, opacity: 30));
const Widget _reviewGlass = DesignRectangle(
  width: 50,
  height: 40,
  effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2)],
);
const Widget _strongerGlass = DesignRectangle(
  width: 50,
  height: 40,
  effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 6)],
);
const Widget _reviewBlur = DesignRectangle(
  width: 50,
  height: 40,
  fill: <Fill>[_whiteTint],
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(6))],
);

Widget _reviewStripes(Widget holder, {bool glassBelow = false, double rotation = 0}) => DesignFrame(
  width: _reviewSize.width,
  height: _reviewSize.height,
  fill: const <Fill>[.solid(HexColor(0x808080))],
  children: <Widget>[
    for (int i = 0; i < 12; i++)
      FrameChild(
        x: i * 10,
        child: DesignRectangle(width: 10, height: 90, fill: <Fill>[.solid(HexColor(i.isEven ? 0xE03020 : 0x2050C0))]),
      ),
    if (glassBelow) const FrameChild(x: 4, y: 4, child: _reviewGlass),
    FrameChild(x: 20, y: 15, rotation: rotation, child: holder),
  ],
);

// At 100% this frame passes through. At 99.99% it is drawn as one layer.
Widget _reviewGroup(
  double opacity,
  List<Widget> children, {
  bool clip = false,
  double radius = 0,
  List<Fill> fill = const <Fill>[],
}) => DesignFrame(
  width: 70,
  height: 56,
  clipContent: clip,
  appearance: ShapeAppearance(opacity: opacity, cornerRadius: .all(radius)),
  fill: fill,
  children: children,
);

const Widget _placedGlass = FrameChild(x: 6, y: 6, child: _reviewGlass);

const ShapeEffect _holderBlur = .backgroundBlur(UniformBlur(4));
const Glass _holderGlass = Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2);

Widget _readingHolder(ShapeEffect? effect, Widget layer, {List<Fill> fill = const <Fill>[_whiteTint]}) => DesignFrame(
  width: 140,
  height: 100,
  clipContent: false,
  fill: fill,
  effects: <ShapeEffect>[?effect],
  children: <Widget>[FrameChild(x: 10, y: 10, child: layer)],
);

const Widget _readingBlur = DesignRectangle(
  width: 120,
  height: 80,
  fill: <Fill>[_whiteTint],
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
);
const Map<(int, int), (int, int, int)> _blurReading = {
  (85, 80): (234, 130, 151),
  (95, 80): (147, 130, 238),
  (42, 80): (255, 130, 131),
  (45, 45): (244, 130, 142),
  (155, 115): (139, 130, 246),
  (35, 80): (77, 77, 255),
  (165, 80): (255, 77, 77),
  (175, 80): (0, 0, 255),
};

Widget _readingBlurApart(ShapeEffect? effect) => DesignFrame(
  width: 140,
  height: 100,
  clipContent: false,
  children: <Widget>[
    FrameChild(
      child: DesignRectangle(width: 140, height: 100, fill: const <Fill>[_whiteTint], effects: <ShapeEffect>[?effect]),
    ),
    const FrameChild(x: 10, y: 10, child: _readingBlur),
  ],
);

final Map<String, (Widget, Map<(int, int), (int, int, int)>)> _frameBackdropReadings = {
  'a glass in an unfilled frame reads across its background blur': (
    _readingHolder(_holderBlur, _glazed(), fill: const <Fill>[]),
    {
      (85, 80): (168, 0, 86),
      (95, 80): (86, 0, 168),
      (42, 80): (160, 0, 94),
      (45, 45): (166, 0, 88),
      (155, 115): (86, 0, 168),
      (35, 80): (0, 0, 255),
      (165, 80): (255, 0, 0),
      (175, 80): (0, 0, 255),
    },
  ),
  'a glass reads its frame fill with the frame glass left out': (
    _readingHolder(_glass, _glazed()),
    {
      (85, 80): (193, 77, 137),
      (95, 80): (136, 77, 194),
      (42, 80): (189, 77, 141),
      (45, 45): (192, 77, 137),
      (155, 115): (137, 77, 193),
      (35, 80): (137, 77, 194),
      (165, 80): (195, 77, 137),
      (175, 80): (0, 0, 255),
    },
  ),
  'a background blur draws the striped backdrop inside a filled and blurred frame': (
    _readingHolder(_holderBlur, _readingBlur),
    _blurReading,
  ),
  'a background blur draws the striped backdrop with the filled blur drawn apart': (
    _readingBlurApart(_holderBlur),
    _blurReading,
  ),
};

Future<Pixels> _drawReading(WidgetTester tester, Widget holder) => captureWidget(
  tester,
  DesignBlurQuality(
    blurs: .export,
    child: _overStripes(holder, at: const Offset(30, 30)),
  ),
  size: const Size(200, 160),
);

const Key _upperBlurKey = Key('upper background blur');
const Widget _upperBlur = DesignRectangle(
  key: _upperBlurKey,
  width: 50,
  height: 40,
  fill: <Fill>[_whiteTint],
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
);
const Widget _placedUpperBlur = FrameChild(x: 18, y: 12, child: _upperBlur);

Widget _lowerBlur(bool blurred) => DesignRectangle(
  width: 50,
  height: 40,
  fill: const <Fill>[_whiteTint],
  effects: <ShapeEffect>[if (blurred) _holderBlur],
);

Widget _blurPair(bool blurred, {double opacity = 100}) =>
    _reviewGroup(opacity, <Widget>[FrameChild(child: _lowerBlur(blurred)), _placedUpperBlur]);

Widget _wrappedLowerBlur(bool blurred, double opacity) => _reviewStripes(
  _reviewGroup(100, <Widget>[
    FrameChild(child: _reviewGroup(opacity, <Widget>[FrameChild(child: _lowerBlur(blurred))])),
    _placedUpperBlur,
  ]),
);

final Map<String, Widget Function(bool)> _stackedBlurScenes = {
  'two overlapping layers of one frame': (blurred) => _reviewStripes(_blurPair(blurred)),
  'the lower blur in a group that passes through': (blurred) => _wrappedLowerBlur(blurred, 100),
  'the lower blur in a group at 60%': (blurred) => _wrappedLowerBlur(blurred, 60),
  // Fade both layers together so the comparison reads the upper blur through the group's opacity over the same stripes.
  'the upper blur in a group at 60%': (blurred) => _reviewStripes(_blurPair(blurred, opacity: 60)),
  'the upper blur in a Padding': (blurred) => _reviewStripes(
    _reviewGroup(100, <Widget>[
      FrameChild(child: _lowerBlur(blurred)),
      const FrameChild(
        x: 16,
        y: 10,
        child: Padding(padding: EdgeInsets.all(2), child: _upperBlur),
      ),
    ]),
  ),
  'both blurs in a turned frame': (blurred) => _reviewStripes(_blurPair(blurred), rotation: 15),
  'three blurs, each over the last': (blurred) => _reviewStripes(
    _reviewGroup(100, <Widget>[
      FrameChild(child: _lowerBlur(blurred)),
      FrameChild(x: 8, y: 6, child: _lowerBlur(blurred)),
      _placedUpperBlur,
    ]),
  ),
  'a glass below both blurs': (blurred) => _reviewStripes(_blurPair(blurred), glassBelow: true),
  'a glass between the two blurs': (blurred) => _reviewStripes(
    _reviewGroup(100, <Widget>[
      FrameChild(child: _lowerBlur(blurred)),
      const FrameChild(x: 9, y: 6, child: _reviewGlass),
      _placedUpperBlur,
    ]),
  ),
  // The lower blur crosses a stripe edge under the stem of I and is visible above and below the text box.
  'the upper blur on text': (blurred) => _reviewStripes(
    _reviewGroup(100, <Widget>[
      FrameChild(
        x: 19,
        child: DesignRectangle(
          width: 4,
          height: 52,
          fill: const <Fill>[_whiteTint],
          effects: <ShapeEffect>[if (blurred) _holderBlur],
        ),
      ),
      const FrameChild(
        x: 13,
        y: 12,
        child: DesignText(
          'I',
          key: _upperBlurKey,
          typography: DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 60),
          alignment: TextAlignment(vertical: .middle),
          resizing: .fixedSize(width: 18, height: 32),
          fill: <Fill>[_whiteTint],
          effects: <TextEffect>[.backgroundBlur(UniformBlur(8))],
        ),
      ),
    ]),
  ),
  'the lower blur in DesignBackdrop.below and the upper in its child': (blurred) => DesignBackdrop(
    below: _reviewStripes(_reviewGroup(100, <Widget>[FrameChild(child: _lowerBlur(blurred))])),
    child: const Align(
      alignment: .topLeft,
      child: Padding(padding: EdgeInsets.only(left: 38, top: 27), child: _upperBlur),
    ),
  ),
};

(int, int) _pixelGaps(Pixels first, Pixels second, bool Function(int x, int y) isInside) {
  int inside = 0, outside = 0;
  for (int y = 0; y < first.height; y++) {
    for (int x = 0; x < first.width; x++) {
      final int at = (y * first.width + x) * 4;
      int gap = 0;
      for (int channel = at; channel < at + 4; channel++) {
        gap = max(gap, (first.rgba[channel] - second.rgba[channel]).abs());
      }
      if (isInside(x, y)) {
        inside = max(inside, gap);
      } else {
        outside = max(outside, gap);
      }
    }
  }
  return (inside, outside);
}

const Widget _smallBlur = DesignRectangle(
  width: 50,
  height: 40,
  fill: <Fill>[_whiteTint],
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(3))],
);
const Widget _blackBlock = DesignRectangle(width: 20, height: 20, fill: <Fill>[.solid(_black)]);

(Widget, Widget) _ownAndApart(
  List<Widget> layers, {
  double opacity = 100,
  double rotation = 0,
  bool glassBelow = false,
  List<ShapeEffect> effects = const <ShapeEffect>[_holderBlur],
}) {
  Widget scene({required bool own}) => _reviewStripes(
    DesignFrame(
      width: 70,
      height: 56,
      clipContent: false,
      appearance: ShapeAppearance(opacity: opacity),
      fill: own ? const <Fill>[_whiteTint] : const <Fill>[],
      effects: own ? effects : const <ShapeEffect>[],
      children: <Widget>[
        if (!own)
          FrameChild(
            child: DesignRectangle(width: 70, height: 56, fill: const <Fill>[_whiteTint], effects: effects),
          ),
        ...layers,
      ],
    ),
    rotation: rotation,
    glassBelow: glassBelow,
  );
  return (scene(own: true), scene(own: false));
}

final Map<String, (Widget, Widget)> _ownBackdropScenes = <String, (Widget, Widget)>{
  'a glass in a frame with a background blur': _ownAndApart(const <Widget>[_placedGlass]),
  'a filled background blur in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(x: 6, y: 6, child: _smallBlur),
  ]),
  'a padded glass in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(
      x: 2,
      y: 2,
      child: Padding(padding: EdgeInsets.only(left: 7, top: 3), child: _reviewGlass),
    ),
  ]),
  'a glass in a passing-through group in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(
      x: 2,
      y: 2,
      child: DesignFrame(width: 60, height: 50, children: <Widget>[FrameChild(x: 4, y: 4, child: _reviewGlass)]),
    ),
  ]),
  'a glass in a faded group in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(
      x: 2,
      y: 2,
      child: DesignFrame(
        width: 60,
        height: 50,
        appearance: ShapeAppearance(opacity: 60),
        children: <Widget>[FrameChild(x: 4, y: 4, child: _reviewGlass)],
      ),
    ),
  ]),
  'a glass in a faded frame with a background blur': _ownAndApart(const <Widget>[_placedGlass], opacity: 60),
  'a glass in a turned frame with a background blur': _ownAndApart(const <Widget>[_placedGlass], rotation: 15),
  'a glass over a black rectangle in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(x: 2, y: 2, child: _blackBlock),
    _placedGlass,
  ]),
  'a glass in a frame with a background blur over a glass': _ownAndApart(const <Widget>[
    _placedGlass,
  ], glassBelow: true),
  'two overlapping glasses in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(x: 2, y: 2, child: _reviewGlass),
    FrameChild(x: 16, y: 12, child: _reviewGlass),
  ]),
  'a glass beside a background blur in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(x: 2, y: 2, child: DesignRectangle(width: 30, height: 50, effects: <ShapeEffect>[_holderGlass])),
    FrameChild(
      x: 36,
      y: 2,
      child: DesignRectangle(
        width: 30,
        height: 50,
        fill: <Fill>[_whiteTint],
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(3))],
      ),
    ),
  ]),
  'a glass in a faded frame with a background blur over a glass': _ownAndApart(
    const <Widget>[_placedGlass],
    opacity: 60,
    glassBelow: true,
  ),
  'a background blur over a black rectangle in a frame with a background blur': _ownAndApart(const <Widget>[
    FrameChild(x: 20, y: 14, child: _blackBlock),
    FrameChild(x: 6, y: 6, child: _reviewBlur),
  ]),
  'a glass in a frame with a glass': _ownAndApart(
    const <Widget>[_placedGlass],
    effects: const <ShapeEffect>[_holderGlass],
  ),
  'a background blur in a frame with a glass': _ownAndApart(
    const <Widget>[FrameChild(x: 6, y: 6, child: _reviewBlur)],
    effects: const <ShapeEffect>[_holderGlass],
  ),
};

final Map<String, Widget Function(double)> _groupScenes = <String, Widget Function(double)>{
  'a glass in a group': (double opacity) => _reviewStripes(_reviewGroup(opacity, const <Widget>[_placedGlass])),
  'a turned glass in a group': (double opacity) =>
      _reviewStripes(_reviewGroup(opacity, const <Widget>[FrameChild(x: 6, y: 6, rotation: 20, child: _reviewGlass)])),
  'a glass in a turned group': (double opacity) =>
      _reviewStripes(_reviewGroup(opacity, const <Widget>[_placedGlass]), rotation: 15),
  'a padded glass in a group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[
      FrameChild(
        x: 6,
        y: 6,
        child: Padding(padding: EdgeInsets.only(left: 7, top: 3), child: _reviewGlass),
      ),
    ]),
  ),
  'a glass past the box of a clipping round group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[FrameChild(x: 30, y: 30, child: _reviewGlass)], clip: true, radius: 12),
  ),
  'a glass in a group in a group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, <Widget>[
      FrameChild(x: 4, y: 4, child: _reviewGroup(opacity, const <Widget>[FrameChild(x: 3, y: 3, child: _reviewGlass)])),
    ]),
  ),
  'a glass in a filled group': (double opacity) => _reviewStripes(
    _reviewGroup(
      opacity,
      const <Widget>[
        FrameChild(child: DesignRectangle(width: 20, height: 56, fill: <Fill>[.solid(HexColor(0x2050C0))])),
        _placedGlass,
      ],
      fill: const <Fill>[_whiteTint],
    ),
  ),
  'a glass past the box of an unclipped group': (double opacity) =>
      _reviewStripes(_reviewGroup(opacity, const <Widget>[FrameChild(x: 40, y: 30, child: _reviewGlass)])),
  'a glass in a group behind a sized box': (double opacity) => _reviewStripes(
    SizedBox(
      width: 80,
      height: 60,
      child: Align(alignment: .bottomRight, child: _reviewGroup(opacity, const <Widget>[_placedGlass])),
    ),
  ),
  'two overlapping glasses in a group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[
      FrameChild(x: 2, y: 2, child: _reviewGlass),
      FrameChild(x: 16, y: 12, child: _strongerGlass),
    ]),
  ),
  'a glass in a group over a glass below the group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[FrameChild(x: 6, y: 6, child: _strongerGlass)]),
    glassBelow: true,
  ),
  'a background blur in a group over a glass below the group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[FrameChild(x: 6, y: 6, child: _reviewBlur)]),
    glassBelow: true,
  ),
  'a glass over a background blur in a group, with a glass below the group': (double opacity) => _reviewStripes(
    _reviewGroup(opacity, const <Widget>[
      FrameChild(child: _reviewBlur),
      FrameChild(x: 14, y: 10, child: _reviewGlass),
    ]),
    glassBelow: true,
  ),
  'a background blur over another in the group': (double opacity) => _reviewStripes(_blurPair(true, opacity: opacity)),
  'a background blur in the group over another below it': (double opacity) => _reviewStripes(
    _reviewGroup(100, <Widget>[
      FrameChild(child: _lowerBlur(true)),
      FrameChild(child: _reviewGroup(opacity, const <Widget>[_placedUpperBlur])),
    ]),
  ),
};

void main() {
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
  });

  testWidgets('a glass reads through Padding but never through a Column', (WidgetTester tester) async {
    const Widget faded = DesignFrame(
      width: 70,
      height: 56,
      appearance: ShapeAppearance(opacity: 60),
      children: <Widget>[
        FrameChild(
          x: 6,
          y: 6,
          child: DesignRectangle(
            width: 50,
            height: 40,
            fill: <Fill>[.solid(HexColor(0xE03020, opacity: 40))],
            effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2)],
          ),
        ),
      ],
    );
    Widget column({required bool extra}) => Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: <Widget>[faded, if (extra) const SizedBox(width: 1, height: 1)],
    );
    Future<Pixels> drawFresh(Widget holder) async {
      await tester.pumpWidget(const SizedBox.shrink());
      return captureWidget(
        tester,
        DesignFrame(
          width: 120,
          height: 90,
          fill: const <Fill>[.solid(HexColor(0x808080))],
          children: <Widget>[
            for (int i = 0; i < 12; i++)
              FrameChild(
                x: i * 10,
                child: DesignRectangle(
                  width: 10,
                  height: 90,
                  fill: <Fill>[.solid(HexColor(i.isEven ? 0xE03020 : 0x2050C0))],
                ),
              ),
            FrameChild(x: 20, y: 15, child: holder),
          ],
        ),
        size: const Size(120, 90),
      );
    }

    final Pixels aloneInColumn = await drawFresh(column(extra: false));
    final Pixels besideExtra = await drawFresh(column(extra: true));
    final Pixels padded = await drawFresh(const Padding(padding: EdgeInsets.zero, child: faded));
    final Pixels direct = await drawFresh(faded);

    expect(aloneInColumn.rgba, orderedEquals(besideExtra.rgba));

    int mostDifferent = 0;
    for (int i = 0; i < padded.rgba.length; i++) {
      mostDifferent = max(mostDifferent, (padded.rgba[i] - direct.rgba[i]).abs());
    }
    expect(mostDifferent, lessThanOrEqualTo(8), reason: 'the largest channel difference with Padding');
    expect(padded.rgba, isNot(orderedEquals(aloneInColumn.rgba)));
  });

  for (final MapEntry<String, (Widget, Map<(int, int), (int, int, int)>)>(key: name, value: (holder, reads))
      in _scenes.entries) {
    testWidgets('a glass $name shows what is below its holder', (WidgetTester tester) async {
      final Pixels drawn = await captureWidget(tester, _overStripes(holder), size: const Size(200, 160));
      for (final MapEntry<(int, int), (int, int, int)>(key: (x, y), value: (red, green, blue)) in reads.entries) {
        final List<int> pixel = drawn.pixelAt(x, y);
        final int off = <int>[pixel[0] - red, pixel[1] - green, pixel[2] - blue].map((int d) => d.abs()).reduce(max);
        expect(off, lessThanOrEqualTo(6), reason: 'at $x, $y: ${pixel.take(3)} for $red, $green, $blue');
      }
    });
  }

  testWidgets('a glass reads its frame\'s own fill and background blur', (WidgetTester tester) async {
    final Widget holder = DesignFrame(
      width: 140,
      height: 100,
      clipContent: false,
      fill: const <Fill>[_whiteTint],
      effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(4))],
      children: <Widget>[FrameChild(x: 10, y: 10, child: _glazed())],
    );
    final Pixels drawn = await captureWidget(
      tester,
      DesignBlurQuality(
        blurs: .export,
        child: _overStripes(holder, at: const Offset(30, 30)),
      ),
      size: const Size(200, 160),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    const Map<(int, int), (int, int, int)> reads = <(int, int), (int, int, int)>{
      (85, 80): (189, 77, 140),
      (95, 80): (140, 77, 189),
      (42, 80): (182, 77, 148),
      (45, 45): (188, 77, 141),
      (155, 115): (139, 77, 190),
      (35, 80): (77, 77, 255),
      (165, 80): (255, 77, 77),
      (175, 80): (0, 0, 255),
    };
    for (final MapEntry<(int, int), (int, int, int)>(key: (x, y), value: (red, green, blue)) in reads.entries) {
      final List<int> pixel = drawn.pixelAt(x, y);
      final int off = <int>[pixel[0] - red, pixel[1] - green, pixel[2] - blue].map((int d) => d.abs()).reduce(max);
      expect(off, lessThanOrEqualTo(6), reason: 'at $x, $y: ${pixel.take(3)} for $red, $green, $blue');
    }
  });

  for (final MapEntry<String, Widget Function(double)>(key: scene, value: atOpacity) in _groupScenes.entries) {
    testWidgets('$scene draws alike at 100% and 99.99%', (WidgetTester tester) async {
      Future<Pixels> draw(double opacity) => captureWidget(tester, atOpacity(opacity), size: _reviewSize);
      final Pixels passedThrough = await draw(100);
      await tester.pumpWidget(const SizedBox.shrink());
      final Pixels keptTogether = await draw(99.99);
      await tester.pumpWidget(const SizedBox.shrink());
      int largestGap = 0;
      for (int i = 0; i < passedThrough.rgba.length; i++) {
        largestGap = max(largestGap, (passedThrough.rgba[i] - keptTogether.rgba[i]).abs());
      }
      expect(largestGap, lessThanOrEqualTo(8));
    });
  }

  for (final MapEntry<String, (Widget, Map<(int, int), (int, int, int)>)>(key: name, value: (holder, reads))
      in _frameBackdropReadings.entries) {
    testWidgets(name, (WidgetTester tester) async {
      final Pixels drawn = await _drawReading(tester, holder);
      await tester.pumpWidget(const SizedBox.shrink());
      for (final MapEntry<(int, int), (int, int, int)>(key: (x, y), value: (red, green, blue)) in reads.entries) {
        final List<int> pixel = drawn.pixelAt(x, y);
        final int off = <int>[pixel[0] - red, pixel[1] - green, pixel[2] - blue].map((int d) => d.abs()).reduce(max);
        expect(off, lessThanOrEqualTo(6), reason: 'at $x, $y: ${pixel.take(3)} for $red, $green, $blue');
      }
    });
  }

  testWidgets('a lower background blur changes nothing under a background blur', (WidgetTester tester) async {
    for (final bool own in <bool>[true, false]) {
      Future<Pixels> draw(ShapeEffect? effect) async {
        await tester.pumpWidget(const SizedBox.shrink());
        return _drawReading(tester, own ? _readingHolder(effect, _readingBlur) : _readingBlurApart(effect));
      }

      final Pixels atFour = await draw(_holderBlur);
      final Pixels atTwelve = await draw(const .backgroundBlur(UniformBlur(12)));
      final Pixels removed = await draw(null);
      for (final (Pixels first, Pixels second) in [(atFour, atTwelve), (atFour, removed), (atTwelve, removed)]) {
        final (int inside, int outside) = _pixelGaps(first, second, (x, y) => x >= 40 && x < 160 && y >= 40 && y < 120);
        expect(inside, lessThanOrEqualTo(1), reason: 'inside the upper blur, own = $own');
        expect(outside, greaterThan(8), reason: 'outside the upper blur, own = $own');
      }
    }
  });

  group('a background blur leaves out the blur below it', () {
    for (final MapEntry<String, Widget Function(bool)>(key: name, value: scene) in _stackedBlurScenes.entries) {
      testWidgets(name, (WidgetTester tester) async {
        final Pixels blurred = await captureWidget(tester, scene(true), size: _reviewSize);
        await tester.pumpWidget(const SizedBox.shrink());
        final Pixels unblurred = await captureWidget(tester, scene(false), size: _reviewSize);
        final RenderBox upper = tester.renderObject<RenderBox>(find.byKey(_upperBlurKey));
        final Rect box = Offset.zero & upper.size;
        final (int inside, int outside) = _pixelGaps(blurred, unblurred, (x, y) {
          // Only pixels wholly inside the turned box are covered by the upper blur.
          bool covers(double x, double y) => box.inflate(0.0001).contains(upper.globalToLocal(Offset(x, y)));
          return covers(x.toDouble(), y.toDouble()) &&
              covers(x + 1.0, y.toDouble()) &&
              covers(x.toDouble(), y + 1.0) &&
              covers(x + 1.0, y + 1.0);
        });
        await tester.pumpWidget(const SizedBox.shrink());
        expect(outside, greaterThan(8), reason: 'the lower blur is visible outside the upper blur');
        expect(inside, lessThanOrEqualTo(1), reason: 'the largest channel difference inside the upper blur');
      });
    }
  });

  group('own draws as apart', () {
    for (final MapEntry<String, (Widget, Widget)>(key: name, value: (own, apart)) in _ownBackdropScenes.entries) {
      testWidgets(name, (WidgetTester tester) async {
        final Pixels onFrame = await captureWidget(tester, own, size: _reviewSize);
        await tester.pumpWidget(const SizedBox.shrink());
        final Pixels onRectangle = await captureWidget(tester, apart, size: _reviewSize);
        await tester.pumpWidget(const SizedBox.shrink());

        int largestGap = 0;
        for (int i = 0; i < onFrame.rgba.length; i++) {
          largestGap = max(largestGap, (onFrame.rgba[i] - onRectangle.rgba[i]).abs());
        }
        expect(largestGap, lessThanOrEqualTo(8), reason: 'the largest channel difference');
      });
    }
  });
}
