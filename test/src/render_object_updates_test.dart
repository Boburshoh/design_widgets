import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show RenderDesignFrame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/pixels.dart';

const Size _size = Size(120, 90);
const Size _flowSize = Size(160, 140);
const HexColor _black = HexColor(0x000000);
const HexColor _red = HexColor(0xE03020);
const HexColor _blue = HexColor(0x2050C0);
const Fill _gray = .solid(HexColor(0x808080));
const DesignTypography _type = DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 16);

Widget _rectangle(HexColor color, double width, double height) =>
    DesignRectangle(width: width, height: height, fill: <Fill>[.solid(color)]);

const Stroke _inked = Stroke.color(_black, position: .inside, weight: 4);
const List<Fill> _frosted = <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))];

/// A rectangle with [stroke] and a drop shadow, over a background blur when [blurred].
Widget _stroked(Stroke stroke, {List<Fill> fill = const <Fill>[.solid(_blue)], bool blurred = false}) => Padding(
  padding: const EdgeInsets.all(10),
  child: DesignRectangle(
    width: 60,
    height: 40,
    fill: fill,
    stroke: stroke,
    effects: <ShapeEffect>[const .dropShadow(x: 3, y: 5, blur: 2), if (blurred) const .backgroundBlur(UniformBlur(6))],
  ),
);

/// A frame of stripes with [layer] over them, for what reads what's below it.
Widget _overStripes(
  Widget layer, {
  HexColor second = _blue,
  Stroke? stroke,
  (int, HexColor)? stripe,
  bool glassBelow = false,
}) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[_gray],
  stroke: stroke,
  children: <Widget>[
    for (int i = 0; i < 12; i++)
      FrameChild(
        x: i * 10,
        child: _rectangle(
          switch (stripe) {
            (final int index, final HexColor color) when index == i => color,
            _ => i.isEven ? _red : second,
          },
          10,
          90,
        ),
      ),
    if (glassBelow) const FrameChild(x: 4, y: 4, child: _glazed),
    FrameChild(x: 20, y: 15, child: layer),
  ],
);

/// A rectangle with a glass and no fill.
const Widget _glazed = DesignRectangle(width: 50, height: 40, effects: <ShapeEffect>[_glass]);

Widget _tintedGlass(HexColor color) => DesignRectangle(
  width: 50,
  height: 40,
  fill: <Fill>[.solid(color.copyWith(opacity: 40))],
  effects: const <ShapeEffect>[_glass],
);

Widget _tintedBlur(HexColor color) => DesignRectangle(
  width: 50,
  height: 40,
  fill: <Fill>[.solid(color.copyWith(opacity: 30))],
  effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
);

Widget _strokedOverStripes(HexColor color) =>
    _overStripes(_glazed, stroke: Stroke.color(color, position: .inside, weight: 3));

Widget _besideGlass(Widget below) => DesignFrame(
  width: 110,
  height: 80,
  fill: const <Fill>[_gray],
  children: <Widget>[
    FrameChild(x: 85, y: 65, child: below),
    const FrameChild(x: 30, y: 20, child: _glazed),
  ],
);

Widget _overflowingTextUnderGlass(HexColor color) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[_gray],
  children: <Widget>[
    FrameChild(
      x: 5,
      y: 5,
      child: DesignText(
        'Ab\nAb\nAb\nAb',
        typography: _type,
        alignment: const TextAlignment(horizontal: .center),
        resizing: const .fixedSize(width: 100, height: 10),
        fill: <Fill>[.solid(color)],
      ),
    ),
    const FrameChild(x: 30, y: 40, child: _glazed),
  ],
);

Widget _translatedRectangle(HexColor color) =>
    Transform.translate(offset: const Offset(-40, -35), child: _rectangle(color, 20, 10));

Widget _unclippedFrame(HexColor color, {required bool blurred}) => DesignFrame(
  width: 20,
  height: 10,
  clipContent: false,
  effects: <ShapeEffect>[if (blurred) const .backgroundBlur(UniformBlur(2))],
  children: <Widget>[FrameChild(x: -40, y: -35, child: _rectangle(color, 20, 10))],
);

Widget _translatedBlend(HexColor color) => DesignBlend(
  blendMode: .normal,
  backdrop: const DesignRectangle(width: 20, height: 10, fill: <Fill>[_gray]),
  child: _translatedRectangle(color),
);

Widget _shadowedBlur(HexColor color) => DesignFrame(
  width: 20,
  height: 10,
  fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 50))],
  effects: <ShapeEffect>[
    const .backgroundBlur(UniformBlur(2)),
    .dropShadow(x: -40, y: -35, blur: 0, color: color),
  ],
);

Widget _scrollingStripes(ScrollController controller, HexColor color) => SizedBox(
  width: _flowSize.width,
  height: _flowSize.height,
  child: ListView(
    controller: controller,
    children: <Widget>[
      const SizedBox(height: 7),
      Align(alignment: .topLeft, child: _strokedOverStripes(color)),
      const SizedBox(height: 300),
    ],
  ),
);

Widget _touchingReader(HexColor color, Widget reader, double readerX) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[_gray],
  children: <Widget>[
    FrameChild(x: 60.1, y: 10, child: _rectangle(color, 20, 60)),
    FrameChild(x: readerX, y: 15, child: reader),
  ],
);

/// A gray frame holding [below] at [x], 10 and, over part of it, [reader]: a glass unless given. What the reader
/// painted is kept by the frame while what it reads stays the same.
Widget _under(Widget below, {double x = 10, Widget reader = _glazed, bool clipContent = true, double radius = 0}) =>
    DesignFrame(
      width: 110,
      height: 80,
      fill: const <Fill>[_gray],
      clipContent: clipContent,
      appearance: ShapeAppearance(cornerRadius: .all(radius)),
      children: <Widget>[
        FrameChild(x: x, y: 10, child: below),
        FrameChild(x: 30, y: 20, child: reader),
      ],
    );

/// A frame without a fill holding a glass, its layers casting a drop shadow when [shadows].
Widget _shadowing({required bool shadows}) => DesignFrame(
  width: 60,
  height: 50,
  effects: <ShapeEffect>[if (shadows) const .dropShadow(x: 6, y: 6, blur: 0)],
  children: const <Widget>[_glazed],
);

/// A layer mixed with what's below it by [blendMode].
Widget _mixed(LayerBlendMode blendMode) => DesignRectangle(
  width: 50,
  height: 40,
  appearance: ShapeAppearance(blendMode: blendMode),
  fill: const <Fill>[.solid(HexColor(0xE0B080))],
);

/// A see-through layer that blurs what's below it when [blurs].
Widget _blurring({required bool blurs}) => DesignRectangle(
  width: 50,
  height: 40,
  fill: _frosted,
  effects: <ShapeEffect>[if (blurs) const .backgroundBlur(UniformBlur(8))],
);

/// A frame without a fill holding [layer], which passes through unless it fades or blends.
Widget _holding(Widget layer, {double opacity = 100, LayerBlendMode blendMode = .passThrough, double rotation = 0}) =>
    DesignFrame(
      width: 70,
      height: 56,
      appearance: ShapeAppearance(opacity: opacity, blendMode: blendMode),
      children: <Widget>[FrameChild(x: 6, y: 6, rotation: rotation, child: layer)],
    );

Widget _holdingOverOwnBlur({
  Widget layer = _glazed,
  List<Fill> fill = _frosted,
  double blur = 4,
  double opacity = 100,
  (int, HexColor)? stripe,
  bool glassBelow = false,
}) => _overStripes(
  DesignFrame(
    width: 70,
    height: 56,
    clipContent: false,
    fill: fill,
    effects: <ShapeEffect>[.backgroundBlur(UniformBlur(blur))],
    appearance: ShapeAppearance(opacity: opacity),
    children: <Widget>[FrameChild(x: 6, y: 6, child: layer)],
  ),
  stripe: stripe,
  glassBelow: glassBelow,
);

Widget _placed(List<(double, double, Widget)> layers, {double opacity = 100, List<Fill> fill = const <Fill>[]}) =>
    DesignFrame(
      width: 70,
      height: 56,
      fill: fill,
      appearance: ShapeAppearance(opacity: opacity),
      children: <Widget>[for (final (double x, double y, Widget layer) in layers) FrameChild(x: x, y: y, child: layer)],
    );

Widget _stackedBlurs({
  double? lower = 4,
  List<Fill> lowerFill = _frosted,
  double upper = 8,
  (int, HexColor)? stripe,
  double opacity = 100,
}) => _overStripes(
  _placed(<(double, double, Widget)>[
    (
      0,
      0,
      DesignRectangle(
        width: 50,
        height: 40,
        fill: lowerFill,
        effects: <ShapeEffect>[if (lower != null) .backgroundBlur(UniformBlur(lower))],
      ),
    ),
    (
      14,
      10,
      DesignRectangle(
        width: 50,
        height: 40,
        fill: _frosted,
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(upper))],
      ),
    ),
  ], opacity: opacity),
  stripe: stripe,
);

const Widget _frostyGlass = DesignRectangle(
  width: 40,
  height: 50,
  effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 20)],
);

const Widget _wideBlur = DesignRectangle(
  width: 50,
  height: 50,
  fill: _frosted,
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(20))],
);

const Widget _tintBlur = DesignRectangle(
  width: 50,
  height: 40,
  fill: _frosted,
  effects: <ShapeEffect>[.backgroundBlur(UniformBlur(2))],
);

const Widget _thinGlass = DesignRectangle(
  width: 50,
  height: 40,
  effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 1)],
);

const Widget _softLightLayer = DesignRectangle(
  width: 50,
  height: 40,
  appearance: ShapeAppearance(blendMode: .softLight),
  fill: <Fill>[.solid(HexColor(0xE0B080))],
);

(Widget, Widget) _backdropChainChange({
  required double dotX,
  required Widget lower,
  required double upperX,
  required Widget upper,
}) {
  Widget scene(HexColor dot) => DesignFrame(
    width: 120,
    height: 90,
    fill: const <Fill>[_gray],
    children: <Widget>[
      FrameChild(x: dotX, y: 30, child: _rectangle(dot, 8, 30)),
      FrameChild(x: 14, y: 20, child: lower),
      FrameChild(x: upperX, y: 25, child: upper),
    ],
  );

  return (scene(_black), scene(const HexColor(0xFFFF00)));
}

Widget _glassInColumn(Widget frame, Widget? extra, {MainAxisSize mainAxisSize = .min}) =>
    Column(mainAxisSize: mainAxisSize, crossAxisAlignment: .start, children: <Widget>[frame, ?extra]);

Widget _glassInFixedColumn(Widget frame, Widget? extra) =>
    SizedBox(width: 80, height: 70, child: _glassInColumn(frame, extra, mainAxisSize: .max));

typedef _GlassHolder = Widget Function(Widget frame, Widget? extra, Color color);

const String _coloredColumn = 'fixed-size column inside a box that changes color';
const Widget _extraChild = SizedBox(width: 1, height: 1);

final Map<String, _GlassHolder> _glassHolders = <String, _GlassHolder>{
  'column': (frame, extra, _) => _glassInColumn(frame, extra),
  'fixed-size column': (frame, extra, _) => _glassInFixedColumn(frame, extra),
  'fixed-size stack': (frame, extra, _) =>
      SizedBox(width: 80, height: 70, child: Stack(children: <Widget>[frame, ?extra])),
  'padded fixed-size column': (frame, extra, _) => Padding(
    padding: const EdgeInsets.all(2),
    child: _glassInFixedColumn(Padding(padding: const EdgeInsets.all(1), child: frame), extra),
  ),
  _coloredColumn: (frame, extra, color) => ColoredBox(color: color, child: _glassInFixedColumn(frame, extra)),
};

final Map<String, ({(Widget, Widget) pair, bool changesPixels})> _glassInAppWidgetCases = {
  for (final MapEntry<String, _GlassHolder>(key: name, value: hold) in _glassHolders.entries)
    for (final (String change, bool startsWithExtra, HexColor tint) in const <(String, bool, HexColor)>[
      ('loses a child as the glass changes tint', true, _blue),
      ('loses a child while the glass keeps its tint', true, _red),
      ('gains a child as the glass changes tint', false, _blue),
      ('gains a child while the glass keeps its tint', false, _red),
    ])
      'a faded frame with a glass where the $name $change': (
        pair: (
          _overStripes(
            hold(
              _holding(_tintedGlass(_red), opacity: 60),
              startsWithExtra ? _extraChild : null,
              const Color(0x20FFFFFF),
            ),
          ),
          _overStripes(
            hold(
              _holding(_tintedGlass(tint), opacity: 60),
              startsWithExtra ? null : _extraChild,
              const Color(0x40000000),
            ),
          ),
        ),
        changesPixels: tint != _red || name == _coloredColumn,
      ),
};

Widget _fadedMixedLayers(HexColor color) =>
    _placed(<(double, double, Widget)>[(0, 0, _rectangle(color, 40, 30)), (10, 6, _mixed(.softLight))], opacity: 60);

Widget _mixedOverFade(double opacity) => _placed(<(double, double, Widget)>[
  (0, 0, _placed(<(double, double, Widget)>[(0, 0, _rectangle(_black, 40, 30))], opacity: opacity)),
  (10, 6, _mixed(.softLight)),
]);

Widget _keyedLayersUnderGlass({required bool reversed}) {
  final List<Widget> layers = <Widget>[
    FrameChild(key: const ValueKey<int>(1), x: 20, y: 10, child: _rectangle(_red, 40, 40)),
    FrameChild(key: const ValueKey<int>(2), x: 40, y: 20, child: _rectangle(_blue, 40, 40)),
  ];
  return DesignFrame(
    width: 110,
    height: 80,
    fill: const <Fill>[_gray],
    children: <Widget>[
      ...(reversed ? layers.reversed : layers),
      const FrameChild(x: 30, y: 20, child: _glazed),
    ],
  );
}

const Widget _paddedGlass = Padding(padding: EdgeInsets.only(left: 7, top: 3), child: _glazed);

const Widget _shadowCastingGlass = DesignFrame(
  width: 60,
  height: 50,
  effects: <ShapeEffect>[.dropShadow(x: 30, y: 6, blur: 0)],
  children: <Widget>[_glazed],
);

const Widget _warmGlass = DesignRectangle(
  width: 50,
  height: 40,
  fill: <Fill>[.solid(HexColor(0xE0B080, opacity: 20))],
  effects: <ShapeEffect>[_glass],
);

/// A frame without a fill holding [layers] one over the other, each a little further on.
Widget _stacked(List<Widget> layers) => DesignFrame(
  width: 80,
  height: 60,
  children: <Widget>[for (final (int i, Widget layer) in layers.indexed) FrameChild(x: i * 12, y: i * 8, child: layer)],
);

/// A row whose two layers overlap, the first drawn over the second when [firstOnTop].
Widget _overlapping({required bool firstOnTop}) => DesignFrame(
  autoLayout: AutoLayout(direction: .horizontal, gap: -20, canvasStacking: firstOnTop ? .firstOnTop : .lastOnTop),
  children: <Widget>[
    FrameChild(child: _mixed(.softLight)),
    FrameChild(child: _rectangle(_red, 40, 30)),
  ],
);

/// Stripes under a frame turned by [rotation], which holds a layer composited on its own and a Soft light layer and
/// passes through at full opacity; beside it a layer of [color].
Widget _turnedThrough(HexColor color, double rotation, {double opacity = 100}) => DesignFrame(
  width: 120,
  height: 90,
  fill: const <Fill>[_gray],
  children: <Widget>[
    for (int i = 0; i < 12; i++) FrameChild(x: i * 10, child: _rectangle(i.isEven ? _red : _blue, 10, 90)),
    FrameChild(x: 85, y: 65, child: _rectangle(color, 30, 20)),
    FrameChild(
      x: 20,
      y: 12,
      rotation: rotation,
      child: DesignFrame(
        width: 60,
        height: 50,
        appearance: ShapeAppearance(opacity: opacity),
        children: <Widget>[
          FrameChild(x: 4, y: 4, child: RepaintBoundary(child: _rectangle(_black, 30, 20))),
          FrameChild(x: 20, y: 15, child: _mixed(.softLight)),
        ],
      ),
    ),
  ],
);

/// A frame of two layers, the second past its box on the right.
Widget _frame({
  double? width = 100,
  double? height = 70,
  ShapeAppearance appearance = const ShapeAppearance(),
  List<Fill> fill = const <Fill>[_gray],
  Stroke? stroke,
  List<ShapeEffect> effects = const <ShapeEffect>[],
  bool clipContent = true,
  AutoLayout? autoLayout,
  GridLayout? gridLayout,
  double x = 10,
}) => DesignFrame(
  width: width,
  height: height,
  appearance: appearance,
  fill: fill,
  stroke: stroke,
  effects: effects,
  clipContent: clipContent,
  autoLayout: autoLayout,
  gridLayout: gridLayout,
  children: <Widget>[
    FrameChild(x: x, y: 10, child: _rectangle(_red, 30, 30)),
    FrameChild(x: 80, y: 30, child: _rectangle(_blue, 30, 30)),
  ],
);

Widget _text(
  String text, {
  DesignTypography typography = _type,
  DesignParagraph paragraph = const DesignParagraph(),
  TextAlignment alignment = const TextAlignment(),
  TextResizing resizing = const .autoHeight(width: 100),
  VerticalTrim verticalTrim = .standard,
  bool truncateText = false,
  int? maxLines,
  TextWrapStyle wrapStyle = .auto,
  bool hangingPunctuation = false,
  bool hangingLists = false,
  TextScaler? textScaler,
  TextAppearance appearance = const TextAppearance(),
  List<Fill> fill = const <Fill>[.solid(_black)],
  Stroke? stroke,
  List<TextEffect> effects = const <TextEffect>[],
}) => Padding(
  padding: const EdgeInsets.all(8),
  child: DesignText(
    text,
    typography: typography,
    paragraph: paragraph,
    alignment: alignment,
    resizing: resizing,
    verticalTrim: verticalTrim,
    truncateText: truncateText,
    maxLines: maxLines,
    wrapStyle: wrapStyle,
    hangingPunctuation: hangingPunctuation,
    hangingLists: hangingLists,
    textScaler: textScaler,
    appearance: appearance,
    fill: fill,
    stroke: stroke,
    effects: effects,
  ),
);

Widget _segments(List<StyledTextSegment> segments) => Padding(
  padding: const EdgeInsets.all(8),
  child: DesignText.segments(
    segments,
    typography: _type,
    resizing: const .autoHeight(width: 100),
    fill: const <Fill>[.solid(_black)],
  ),
);

Widget _blurs(BlurQuality blurs, Widget child) => DesignBlurQuality(blurs: blurs, child: child);

final class _ChangingPainter extends CustomPainter {
  _ChangingPainter(this.color) : super(repaint: color);

  final ValueNotifier<Color> color;

  @override
  void paint(Canvas canvas, Size size) {
    // The glass covers its whole box, so leave a strip of the painter visible beside it.
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width + 8, size.height), Paint()..color = color.value);
  }

  @override
  bool shouldRepaint(_ChangingPainter oldDelegate) => oldDelegate.color != color;
}

const String _long = 'Sphinx of black quartz, judge my vow at once';
const Glass _glass = Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2);

/// Each property of a render object: a widget, and the same widget with that property changed.
final Map<String, (Widget, Widget)> _cases = <String, (Widget, Widget)>{
  'a background blur over a glass that takes in a dot beside the blur': _backdropChainChange(
    dotX: 4,
    lower: _frostyGlass,
    upperX: 14,
    upper: _tintBlur,
  ),
  'a Soft light layer over a glass that takes in a dot beside the layer': _backdropChainChange(
    dotX: 4,
    lower: _frostyGlass,
    upperX: 14,
    upper: _softLightLayer,
  ),
  'a glass over a background blur that spreads a dot beside the glass': _backdropChainChange(
    dotX: 26,
    lower: _wideBlur,
    upperX: 50,
    upper: _thinGlass,
  ),
  'a background blur over a frame at 99.99% whose glass takes in a dot beside the blur': _backdropChainChange(
    dotX: 4,
    lower: const DesignFrame(
      width: 40,
      height: 50,
      clipContent: false,
      appearance: ShapeAppearance(opacity: 99.99),
      children: <Widget>[_frostyGlass],
    ),
    upperX: 14,
    upper: _tintBlur,
  ),
  'a Soft light layer over a background blur that spreads a dot beside the layer': _backdropChainChange(
    dotX: 26,
    lower: _wideBlur,
    upperX: 50,
    upper: _softLightLayer,
  ),
  'the radius of a lower background blur under another': (_stackedBlurs(), _stackedBlurs(lower: 12)),
  'the fill of a lower background blur under another': (
    _stackedBlurs(),
    _stackedBlurs(lowerFill: const <Fill>[.solid(HexColor(0x2050C0, opacity: 30))]),
  ),
  'a lower layer losing its background blur under another': (_stackedBlurs(), _stackedBlurs(lower: null)),
  'a lower layer gaining a background blur under another': (_stackedBlurs(lower: null), _stackedBlurs()),
  'the radius of an upper background blur over another': (_stackedBlurs(), _stackedBlurs(upper: 12)),
  'a stripe under two background blurs': (_stackedBlurs(), _stackedBlurs(stripe: (5, _black))),
  'a frame with two background blurs fading': (_stackedBlurs(), _stackedBlurs(opacity: 60)),
  'the tint of a glass in a frame with its own blur': (
    _holdingOverOwnBlur(layer: _tintedGlass(_red)),
    _holdingOverOwnBlur(layer: _tintedGlass(_blue)),
  ),
  'a stripe below a frame with its own blur and a glass inside': (
    _holdingOverOwnBlur(),
    _holdingOverOwnBlur(stripe: (5, _black)),
  ),
  'the blur of a frame with its own blur and a glass inside': (_holdingOverOwnBlur(), _holdingOverOwnBlur(blur: 9)),
  'the fill of a frame with its own blur and a glass inside': (
    _holdingOverOwnBlur(),
    _holdingOverOwnBlur(fill: const <Fill>[.solid(HexColor(0x000000, opacity: 30))]),
  ),
  'a frame with its own blur and a glass inside losing its fill': (
    _holdingOverOwnBlur(),
    _holdingOverOwnBlur(fill: const <Fill>[]),
  ),
  'a frame with its own blur gaining a glass inside': (
    _holdingOverOwnBlur(layer: _rectangle(_black, 50, 40)),
    _holdingOverOwnBlur(),
  ),
  'a frame with its own blur losing a glass inside': (
    _holdingOverOwnBlur(),
    _holdingOverOwnBlur(layer: _rectangle(_black, 50, 40)),
  ),
  'a frame with its own blur and a glass inside fading': (_holdingOverOwnBlur(), _holdingOverOwnBlur(opacity: 60)),
  'a glass appearing below a frame with its own blur and a glass inside': (
    _holdingOverOwnBlur(),
    _holdingOverOwnBlur(glassBelow: true),
  ),
  'the fill of a glass behind a repaint boundary in a group that passes through': (
    _overStripes(_holding(RepaintBoundary(child: _tintedGlass(_red)))),
    _overStripes(_holding(RepaintBoundary(child: _tintedGlass(_blue)))),
  ),
  'the fill of a background blur behind a repaint boundary in a group that passes through': (
    _overStripes(_holding(RepaintBoundary(child: _tintedBlur(const HexColor(0xFFFFFF))))),
    _overStripes(_holding(RepaintBoundary(child: _tintedBlur(_black)))),
  ),
  for (final MapEntry(key: name, value: scene) in _glassInAppWidgetCases.entries) name: scene.pair,
  'a scaling transform above a glass while its frame changes stroke': (
    Transform.scale(scale: 1, alignment: .topLeft, child: _strokedOverStripes(_black)),
    Transform.scale(scale: 0.8, alignment: .topLeft, child: _strokedOverStripes(_red)),
  ),
  'the stripes beneath a turned glass held by a faded frame': (
    _overStripes(_holding(_glazed, opacity: 60, rotation: 20)),
    _overStripes(_holding(_glazed, opacity: 60, rotation: 20), second: _black),
  ),
  'the stripes beneath a padded glass held by a faded frame': (
    _overStripes(_holding(_paddedGlass, opacity: 60)),
    _overStripes(_holding(_paddedGlass, opacity: 60), second: _black),
  ),
  'the stripes beneath a glass held by two faded frames': (
    _overStripes(_holding(_holding(_glazed, opacity: 80), opacity: 60)),
    _overStripes(_holding(_holding(_glazed, opacity: 80), opacity: 60), second: _black),
  ),
  'a layer under a glass held in the same group': (
    _overStripes(_placed(<(double, double, Widget)>[(0, 0, _rectangle(_red, 30, 30)), (10, 10, _glazed)])),
    _overStripes(_placed(<(double, double, Widget)>[(0, 0, _rectangle(_black, 30, 30)), (10, 10, _glazed)])),
  ),
  'a layer two groups deep under Soft light': (
    _overStripes(
      _placed(<(double, double, Widget)>[
        (0, 0, _placed(<(double, double, Widget)>[(0, 0, _rectangle(_red, 30, 30))])),
        (10, 10, _mixed(.softLight)),
      ]),
    ),
    _overStripes(
      _placed(<(double, double, Widget)>[
        (0, 0, _placed(<(double, double, Widget)>[(0, 0, _rectangle(_black, 30, 30))])),
        (10, 10, _mixed(.softLight)),
      ]),
    ),
  ),
  'the fill of a frame holding a glass': (
    _overStripes(_placed(const <(double, double, Widget)>[(6, 6, _glazed)], fill: const <Fill>[.solid(_black)])),
    _overStripes(_placed(const <(double, double, Widget)>[(6, 6, _glazed)], fill: const <Fill>[.solid(_red)])),
  ),
  'a layer mixed by Soft light in a faded frame under a glass': (
    _under(_fadedMixedLayers(_red)),
    _under(_fadedMixedLayers(_black)),
  ),
  'a layer mixed by Soft light in a faded frame in a group under a glass': (
    _under(_holding(_fadedMixedLayers(_red))),
    _under(_holding(_fadedMixedLayers(_black))),
  ),
  'a group fading further under Soft light in another group': (
    _overStripes(_mixedOverFade(60)),
    _overStripes(_mixedOverFade(30)),
  ),
  'an offstage layer beneath a glass coming onstage': (
    _under(Offstage(child: _rectangle(_red, 60, 40))),
    _under(Offstage(offstage: false, child: _rectangle(_red, 60, 40))),
  ),
  'an Opacity layer beneath a glass fading further': (
    _under(Opacity(opacity: 0.8, child: _rectangle(_red, 60, 40))),
    _under(Opacity(opacity: 0.4, child: _rectangle(_red, 60, 40))),
  ),
  'a layer moving from above a glass to below it': (
    _stacked(<Widget>[_glazed, _rectangle(_red, 50, 40)]),
    _stacked(<Widget>[_rectangle(_red, 50, 40), _glazed]),
  ),
  'the unclipped content of a plain frame reaching under a glass': (
    _besideGlass(_unclippedFrame(_red, blurred: false)),
    _besideGlass(_unclippedFrame(_black, blurred: false)),
  ),
  'the fill of a glass behind a repaint boundary in a faded group': (
    _overStripes(_holding(RepaintBoundary(child: _tintedGlass(_red)), opacity: 60)),
    _overStripes(_holding(RepaintBoundary(child: _tintedGlass(_blue)), opacity: 60)),
  ),
  'two keyed layers beneath a glass trading paint order': (
    _keyedLayersUnderGlass(reversed: false),
    _keyedLayersUnderGlass(reversed: true),
  ),
  'one stripe beneath a glass extending past its faded frame': (
    _overStripes(_placed(const <(double, double, Widget)>[(40, 30, _glazed)], opacity: 60), stripe: (10, _red)),
    _overStripes(_placed(const <(double, double, Widget)>[(40, 30, _glazed)], opacity: 60), stripe: (10, _black)),
  ),
  'one stripe beneath a glass extending past its group': (
    _overStripes(_placed(const <(double, double, Widget)>[(40, 30, _glazed)]), stripe: (10, _red)),
    _overStripes(_placed(const <(double, double, Widget)>[(40, 30, _glazed)]), stripe: (10, _black)),
  ),
  'one stripe beneath the drop shadow of a frame holding a glass': (
    _overStripes(_shadowCastingGlass, stripe: (9, _red)),
    _overStripes(_shadowCastingGlass, stripe: (9, _black)),
  ),
  'a Soft light layer in a faded frame becoming a glass': (
    _overStripes(_holding(_mixed(.softLight), opacity: 60)),
    _overStripes(_holding(_warmGlass, opacity: 60)),
  ),
  'a glass in a faded frame becoming a Soft light layer': (
    _overStripes(_holding(_warmGlass, opacity: 60)),
    _overStripes(_holding(_mixed(.softLight), opacity: 60)),
  ),
  'a group holding a glass starting to fade': (
    _overStripes(_holding(_glazed)),
    _overStripes(_holding(_glazed, opacity: 60)),
  ),
  'a faded group holding a glass returning to full opacity': (
    _overStripes(_holding(_glazed, opacity: 60)),
    _overStripes(_holding(_glazed)),
  ),
  'a text with lines overflowing its box under a glass': (
    _overflowingTextUnderGlass(_red),
    _overflowingTextUnderGlass(_black),
  ),
  'a translated rectangle reaching under a glass': (
    _besideGlass(_translatedRectangle(_red)),
    _besideGlass(_translatedRectangle(_black)),
  ),
  'the unclipped content of a background-blurred frame reaching under a glass': (
    _besideGlass(_unclippedFrame(_red, blurred: true)),
    _besideGlass(_unclippedFrame(_black, blurred: true)),
  ),
  'a translated blend child reaching under a glass': (
    _besideGlass(_translatedBlend(_red)),
    _besideGlass(_translatedBlend(_black)),
  ),
  'the shadow of a background-blurred frame reaching under a glass': (
    _besideGlass(_shadowedBlur(_red)),
    _besideGlass(_shadowedBlur(_black)),
  ),
  'a turning transform above a glass while its frame changes stroke': (
    Transform.rotate(angle: 0, child: _strokedOverStripes(_black)),
    Transform.rotate(angle: 0.3, child: _strokedOverStripes(_red)),
  ),
  "a rectangle's width": (_rectangle(_blue, 60, 40), _rectangle(_blue, 80, 40)),
  "a rectangle's height": (_rectangle(_blue, 60, 40), _rectangle(_blue, 60, 60)),
  "a rectangle's fill": (_rectangle(_blue, 60, 40), _rectangle(_red, 60, 40)),
  "a rectangle's stroke": (
    _rectangle(_blue, 60, 40),
    const DesignRectangle(
      width: 60,
      height: 40,
      fill: <Fill>[.solid(_blue)],
      stroke: Stroke.color(_red, position: .inside, weight: 4),
    ),
  ),
  "a rectangle's stroke colour": (_stroked(const Stroke.color(_red, position: .inside, weight: 4)), _stroked(_inked)),
  "a rectangle's stroke going see-through": (
    _stroked(_inked),
    _stroked(const Stroke.color(HexColor(0x000000, opacity: 40), position: .inside, weight: 4)),
  ),
  "a rectangle's stroke losing its paints": (
    _stroked(_inked),
    _stroked(const Stroke(fill: <Fill>[], position: .inside, weight: 4)),
  ),
  "a rectangle's stroke weight": (_stroked(_inked), _stroked(const Stroke.color(_black, position: .inside, weight: 9))),
  "the stroke colour of a rectangle with no fill, under its shadow": (
    _stroked(const Stroke.color(_red, position: .center, weight: 6), fill: const <Fill>[]),
    _stroked(const Stroke.color(_blue, position: .center, weight: 6), fill: const <Fill>[]),
  ),
  "a rectangle's stroke colour over a background blur": (
    _overStripes(_stroked(const Stroke.color(_red, position: .inside, weight: 4), fill: _frosted, blurred: true)),
    _overStripes(_stroked(_inked, fill: _frosted, blurred: true)),
  ),
  "a rectangle's fill over a background blur": (
    _overStripes(_stroked(_inked, fill: _frosted, blurred: true)),
    _overStripes(_stroked(_inked, fill: const <Fill>[.solid(HexColor(0x2050C0, opacity: 30))], blurred: true)),
  ),
  "a rectangle's effects": (
    const Padding(
      padding: EdgeInsets.all(10),
      child: DesignRectangle(width: 60, height: 40, fill: <Fill>[_gray]),
    ),
    const Padding(
      padding: EdgeInsets.all(10),
      child: DesignRectangle(
        width: 60,
        height: 40,
        fill: <Fill>[_gray],
        effects: <ShapeEffect>[.dropShadow(y: 4, blur: 4)],
      ),
    ),
  ),
  "a rectangle's appearance": (
    const DesignRectangle(width: 60, height: 40, fill: <Fill>[_gray]),
    const DesignRectangle(
      width: 60,
      height: 40,
      appearance: ShapeAppearance(opacity: 60, cornerRadius: .all(12)),
      fill: <Fill>[_gray],
    ),
  ),
  "a rectangle's blur drawing": (
    _blurs(
      .screen,
      const Padding(
        padding: EdgeInsets.all(20),
        child: DesignRectangle(
          width: 60,
          height: 40,
          fill: <Fill>[.solid(_blue)],
          effects: <ShapeEffect>[.layerBlur(UniformBlur(8))],
        ),
      ),
    ),
    _blurs(
      .export,
      const Padding(
        padding: EdgeInsets.all(20),
        child: DesignRectangle(
          width: 60,
          height: 40,
          fill: <Fill>[.solid(_blue)],
          effects: <ShapeEffect>[.layerBlur(UniformBlur(8))],
        ),
      ),
    ),
  ),
  "a text's characters": (_text('Hamburg'), _text('Quiz')),
  "a text's segments": (
    _segments(const <StyledTextSegment>[StyledTextSegment('Ham'), StyledTextSegment('burg')]),
    _segments(const <StyledTextSegment>[
      StyledTextSegment('Ham'),
      StyledTextSegment('burg', fill: <Fill>[.solid(_red)]),
    ]),
  ),
  "a text's typography": (
    _text('Hamburg'),
    _text('Hamburg', typography: const DesignTypography(fontName: FontName('Roboto', 'Regular'), fontSize: 24)),
  ),
  "a text's paragraph": (_text('One\nTwo'), _text('One\nTwo', paragraph: const DesignParagraph(paragraphSpacing: 14))),
  "a text's alignment": (_text('Hamburg'), _text('Hamburg', alignment: const TextAlignment(horizontal: .center))),
  "a text's resizing": (_text(_long), _text(_long, resizing: const .autoHeight(width: 60))),
  "a text's vertical trim": (_text('Hamburg'), _text('Hamburg', verticalTrim: .capHeightToBaseline)),
  "a text's truncation": (_text(_long, maxLines: 1), _text(_long, maxLines: 1, truncateText: true)),
  "a text's most lines": (_text(_long, maxLines: 1, truncateText: true), _text(_long, maxLines: 2, truncateText: true)),
  "a text's wrap style": (_text(_long), _text(_long, wrapStyle: .balance)),
  "a text's hanging punctuation": (
    _text('“Quartz”', alignment: const TextAlignment(horizontal: .left)),
    _text('“Quartz”', alignment: const TextAlignment(horizontal: .left), hangingPunctuation: true),
  ),
  "a text's hanging lists": (
    _text('One\nTwo', paragraph: const DesignParagraph(listStyle: .bulleted)),
    _text('One\nTwo', paragraph: const DesignParagraph(listStyle: .bulleted), hangingLists: true),
  ),
  "a text's scaler": (_text('Hamburg'), _text('Hamburg', textScaler: const TextScaler.linear(1.5))),
  "a text's appearance": (_text('Hamburg'), _text('Hamburg', appearance: const TextAppearance(opacity: 40))),
  "a text's fill": (_text('Hamburg'), _text('Hamburg', fill: const <Fill>[.solid(_red)])),
  "a text's stroke": (
    _text('Hamburg'),
    _text('Hamburg', stroke: const Stroke.color(_red, position: .outside, weight: 2)),
  ),
  "a text's effects": (_text('Hamburg'), _text('Hamburg', effects: const <TextEffect>[.dropShadow(y: 3, blur: 2)])),
  "a text's blur drawing": (
    _blurs(.screen, _text('Hamburg', effects: const <TextEffect>[.layerBlur(UniformBlur(4))])),
    _blurs(.export, _text('Hamburg', effects: const <TextEffect>[.layerBlur(UniformBlur(4))])),
  ),
  "a frame's width": (_frame(), _frame(width: 70)),
  "a frame's height": (_frame(), _frame(height: 50)),
  "a frame's auto layout": (
    _frame(autoLayout: const AutoLayout(direction: .horizontal, gap: 4)),
    _frame(autoLayout: const AutoLayout(direction: .vertical, gap: 4)),
  ),
  "a frame's grid": (
    _frame(gridLayout: const GridLayout()),
    _frame(gridLayout: const GridLayout(columns: <GridTrack>[.fixed(20), .fillContainer()])),
  ),
  "a frame's stroke inside its auto layout": (
    _frame(
      autoLayout: const AutoLayout(direction: .horizontal),
      stroke: const Stroke.color(_black, position: .inside, weight: 2),
    ),
    _frame(
      autoLayout: const AutoLayout(direction: .horizontal),
      stroke: const Stroke.color(_black, position: .inside, weight: 9),
    ),
  ),
  "a frame's clipping": (_frame(), _frame(clipContent: false)),
  "a frame's corner radius": (_frame(x: 0), _frame(x: 0, appearance: const ShapeAppearance(cornerRadius: .all(24)))),
  "a frame's corner smoothing": (
    _frame(x: 0, appearance: const ShapeAppearance(cornerRadius: .all(24))),
    _frame(x: 0, appearance: const ShapeAppearance(cornerRadius: .all(24), cornerSmoothing: 100)),
  ),
  "a frame child's place": (_frame(), _frame(x: 40)),
  "a frame's opacity": (_frame(), _frame(appearance: const ShapeAppearance(opacity: 40))),
  "a frame's blend mode": (
    _overStripes(_frame(width: 60, height: 50)),
    _overStripes(_frame(width: 60, height: 50, appearance: const ShapeAppearance(blendMode: .multiply))),
  ),
  "the effects of a frame's content": (
    _frame(fill: const <Fill>[], clipContent: false, effects: const <ShapeEffect>[.dropShadow(y: 3, blur: 2)]),
    _frame(fill: const <Fill>[], clipContent: false, effects: const <ShapeEffect>[.dropShadow(y: 9, blur: 2)]),
  ),
  "whether a frame's content casts its shadows": (
    _frame(fill: const <Fill>[], clipContent: false, effects: const <ShapeEffect>[.dropShadow(y: 6, blur: 2)]),
    _frame(clipContent: false, effects: const <ShapeEffect>[.dropShadow(y: 6, blur: 2)]),
  ),
  "where a frame's content hides its shadows": (
    _frame(
      x: 0,
      fill: const <Fill>[],
      effects: const <ShapeEffect>[.dropShadow(x: -6, y: -6, blur: 0, showBehind: true)],
    ),
    _frame(
      x: 0,
      fill: const <Fill>[],
      appearance: const ShapeAppearance(cornerRadius: .all(24)),
      effects: const <ShapeEffect>[.dropShadow(x: -6, y: -6, blur: 0, showBehind: true)],
    ),
  ),
  "the blur drawing of a frame's content": (
    _blurs(.screen, _frame(fill: const <Fill>[], effects: const <ShapeEffect>[.layerBlur(UniformBlur(4))])),
    _blurs(.export, _frame(fill: const <Fill>[], effects: const <ShapeEffect>[.layerBlur(UniformBlur(4))])),
  ),
  "a frame's background blur": (
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(3))],
      ),
    ),
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(12))],
      ),
    ),
  ),
  "a frame's glass": (
    _overStripes(_frame(width: 60, height: 50, fill: const <Fill>[], effects: const <ShapeEffect>[_glass])),
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[],
        effects: const <ShapeEffect>[Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 12)],
      ),
    ),
  ),
  "the corners of a frame's background blur": (
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
      ),
    ),
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        appearance: const ShapeAppearance(cornerRadius: .all(20)),
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
      ),
    ),
  ),
  "whether a frame's background blur lies under a fill": (
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
      ),
    ),
    _overStripes(
      _frame(
        width: 60,
        height: 50,
        fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
      ),
    ),
  ),
  "the blur drawing of a frame's background blur": (
    _blurs(
      .screen,
      _overStripes(
        _frame(
          width: 60,
          height: 50,
          fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
          effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
        ),
      ),
    ),
    _blurs(
      .export,
      _overStripes(
        _frame(
          width: 60,
          height: 50,
          fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
          effects: const <ShapeEffect>[.backgroundBlur(UniformBlur(8))],
        ),
      ),
    ),
  ),
  'a layer of a frame taking Soft light': (_overStripes(_mixed(.passThrough)), _overStripes(_mixed(.softLight))),
  'a layer of a frame taking a background blur': (
    _overStripes(_blurring(blurs: false)),
    _overStripes(_blurring(blurs: true)),
  ),
  'a layer of a frame that passes through taking Soft light': (
    _overStripes(_holding(_mixed(.passThrough))),
    _overStripes(_holding(_mixed(.softLight))),
  ),
  'a layer two frames down taking Soft light': (
    _overStripes(_holding(_holding(_mixed(.passThrough)))),
    _overStripes(_holding(_holding(_mixed(.softLight)))),
  ),
  'a frame holding a Soft light layer ceasing to pass through': (
    _overStripes(_holding(_mixed(.softLight))),
    _overStripes(_holding(_mixed(.softLight), opacity: 60)),
  ),
  'a frame holding a Soft light layer starting to pass through': (
    _overStripes(_holding(_mixed(.softLight), blendMode: .normal)),
    _overStripes(_holding(_mixed(.softLight))),
  ),
  'a layer of a faded frame taking Soft light': (
    _overStripes(_holding(_mixed(.passThrough), opacity: 60)),
    _overStripes(_holding(_mixed(.softLight), opacity: 60)),
  ),
  'a layer behind a repaint boundary taking a background blur': (
    _overStripes(RepaintBoundary(child: _blurring(blurs: false))),
    _overStripes(RepaintBoundary(child: _blurring(blurs: true))),
  ),
  'a layer behind a repaint boundary taking a glass': (
    _overStripes(const RepaintBoundary(child: DesignRectangle(width: 50, height: 40))),
    _overStripes(const RepaintBoundary(child: _glazed)),
  ),
  'the stripes under a glass behind a repaint boundary': (
    _overStripes(const RepaintBoundary(child: _glazed)),
    _overStripes(const RepaintBoundary(child: _glazed), second: _black),
  ),
  // Its frame isn't told of this one: it paints again with every frame while it paints through a boundary.
  'a padding between a repaint boundary and the glass behind it': (
    _overStripes(
      const RepaintBoundary(
        child: Padding(padding: EdgeInsets.zero, child: _glazed),
      ),
    ),
    _overStripes(
      const RepaintBoundary(
        child: Padding(padding: EdgeInsets.only(left: 8, top: 4), child: _glazed),
      ),
    ),
  ),
  'a layer of a faded frame taking a background blur': (
    _overStripes(_holding(_blurring(blurs: false), opacity: 60)),
    _overStripes(_holding(_blurring(blurs: true), opacity: 60)),
  ),
  'a layer of a faded frame losing its background blur': (
    _overStripes(_holding(_blurring(blurs: true), opacity: 60)),
    _overStripes(_holding(_blurring(blurs: false), opacity: 60)),
  ),
  'a faded frame holding a background blur fading further': (
    _overStripes(_holding(_blurring(blurs: true), opacity: 60)),
    _overStripes(_holding(_blurring(blurs: true), opacity: 30)),
  ),
  'a frame holding a background blur starting to fade': (
    _overStripes(_holding(_blurring(blurs: true))),
    _overStripes(_holding(_blurring(blurs: true), opacity: 60)),
  ),
  'a faded frame holding a background blur no longer fading': (
    _overStripes(_holding(_blurring(blurs: true), opacity: 60)),
    _overStripes(_holding(_blurring(blurs: true))),
  ),
  'a frame holding a background blur blending by Multiply': (
    _overStripes(_holding(_blurring(blurs: true))),
    _overStripes(_holding(_blurring(blurs: true), blendMode: .multiply)),
  ),
  'a frame holding a glass taking a drop shadow': (
    _overStripes(_shadowing(shadows: false)),
    _overStripes(_shadowing(shadows: true)),
  ),
  'the stripes under a faded frame holding a glass': (
    _overStripes(_holding(_glazed, opacity: 60)),
    _overStripes(_holding(_glazed, opacity: 60), second: _black),
  ),
  'the stripes under a frame holding a glass and casting a drop shadow': (
    _overStripes(_shadowing(shadows: true)),
    _overStripes(_shadowing(shadows: true), second: _black),
  ),
  'a layer under a glass': (_under(_rectangle(_red, 60, 40)), _under(_rectangle(_blue, 60, 40))),
  'a layer under a glass moving': (_under(_rectangle(_red, 60, 40)), _under(_rectangle(_red, 60, 40), x: 24)),
  'a layer under a glass, in a group': (
    _under(_holding(_rectangle(_red, 60, 40))),
    _under(_holding(_rectangle(_blue, 60, 40))),
  ),
  'a layer under a glass, in a group that fades': (
    _under(_holding(_rectangle(_red, 60, 40), opacity: 60)),
    _under(_holding(_rectangle(_blue, 60, 40), opacity: 60)),
  ),
  'a group that fades under a glass fading further': (
    _under(_holding(_rectangle(_red, 60, 40), opacity: 60)),
    _under(_holding(_rectangle(_red, 60, 40), opacity: 30)),
  ),
  'a layer under a glass, behind a repaint boundary': (
    _under(RepaintBoundary(child: _rectangle(_red, 60, 40))),
    _under(RepaintBoundary(child: _rectangle(_blue, 60, 40))),
  ),
  'a layer under a glass, in a frame that mixes its own layers': (
    _under(_stacked(<Widget>[_rectangle(_red, 30, 30), _mixed(.softLight)])),
    _under(_stacked(<Widget>[_rectangle(_blue, 30, 30), _mixed(.softLight)])),
  ),
  'a text under a glass': (_under(_text('Under the glass')), _under(_text('Below the glass'))),
  'the corners of a frame that clips a layer under a glass': (
    _under(_rectangle(_red, 60, 40), x: -10),
    _under(_rectangle(_red, 60, 40), x: -10, radius: 24),
  ),
  'whether a frame clips a layer under a glass': (
    _under(_rectangle(_red, 60, 90)),
    _under(_rectangle(_red, 60, 90), clipContent: false),
  ),
  'a layer under a Soft light layer': (
    _under(_rectangle(_red, 60, 40), reader: _mixed(.softLight)),
    _under(_rectangle(_blue, 60, 40), reader: _mixed(.softLight)),
  ),
  'a layer under a background blur, in a group that fades': (
    _under(_holding(_rectangle(_red, 60, 40), opacity: 60), reader: _blurring(blurs: true)),
    _under(_holding(_rectangle(_blue, 60, 40), opacity: 60), reader: _blurring(blurs: true)),
  ),
  "a frame's layers changing places": (
    _overStripes(_stacked(<Widget>[_rectangle(_black, 30, 30), _mixed(.softLight)])),
    _overStripes(_stacked(<Widget>[_mixed(.softLight), _rectangle(_black, 30, 30)])),
  ),
  'a frame taking one more Soft light layer': (
    _overStripes(_stacked(<Widget>[_mixed(.softLight)])),
    _overStripes(_stacked(<Widget>[_mixed(.softLight), _mixed(.softLight)])),
  ),
  'a frame losing its Soft light layer': (
    _overStripes(_stacked(<Widget>[_rectangle(_black, 30, 30), _mixed(.softLight)])),
    _overStripes(_stacked(<Widget>[_rectangle(_black, 30, 30)])),
  ),
  "a frame's first layer coming on top": (
    _overStripes(_overlapping(firstOnTop: false)),
    _overStripes(_overlapping(firstOnTop: true)),
  ),
  'a layer beside a turned frame that passes through': (_turnedThrough(_black, 12), _turnedThrough(_blue, 12)),
  'a turned frame that passes through turning further': (_turnedThrough(_black, 12), _turnedThrough(_black, 30)),
  'a turned frame that passes through no longer turned': (_turnedThrough(_black, 12), _turnedThrough(_black, 0)),
  'a turned frame ceasing to pass through': (_turnedThrough(_black, 12), _turnedThrough(_black, 12, opacity: 60)),
  "a blend's mode": (
    DesignBlend(blendMode: .softLight, backdrop: _rectangle(_red, 80, 60), child: _rectangle(_blue, 50, 40)),
    DesignBlend(blendMode: .plusDarker, backdrop: _rectangle(_red, 80, 60), child: _rectangle(_blue, 50, 40)),
  ),
  "a blend's area": (
    DesignBlend(blendMode: .softLight, backdrop: _rectangle(_red, 80, 60), child: _rectangle(_blue, 50, 40)),
    DesignBlend(
      blendMode: .softLight,
      backdrop: _rectangle(_red, 80, 60),
      area: const Rect.fromLTWH(0, 0, 25, 40),
      child: _rectangle(_blue, 50, 40),
    ),
  ),
  "whether a backdrop draws what is below": (
    DesignBackdrop(
      below: _rectangle(_red, 80, 60),
      child: const DesignRectangle(
        width: 50,
        height: 40,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(6))],
      ),
    ),
    DesignBackdrop(
      below: _rectangle(_red, 80, 60),
      drawsBelow: false,
      child: const DesignRectangle(
        width: 50,
        height: 40,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 30))],
        effects: <ShapeEffect>[.backgroundBlur(UniformBlur(6))],
      ),
    ),
  ),
};

void main() {
  setUpAll(() async {
    await DesignShaders.load();
    await addTestFont('Roboto-Regular.ttf');
  });

  for (final MapEntry<String, (Widget, Widget)>(key: name, value: (first, second)) in _cases.entries) {
    testWidgets('$name, changed, draws as a new widget with it does', (WidgetTester tester) async {
      // At its own size in the box captured, so that a change of its size shows.
      Widget placed(Widget widget) => Align(alignment: .topLeft, child: widget);
      final Pixels before = await captureWidget(tester, placed(first), size: _size);
      final Pixels updated = await captureWidget(tester, placed(second), size: _size);
      await tester.pumpWidget(const SizedBox.shrink());
      final Pixels fresh = await captureWidget(tester, placed(second), size: _size);

      if (_glassInAppWidgetCases[name]?.changesPixels ?? true) {
        expect(before.rgba, isNot(orderedEquals(fresh.rgba)), reason: 'the change must show');
      }
      expect(updated.rgba, orderedEquals(fresh.rgba));
    });
  }

  testWidgets('a painter beside a glass behind a repaint boundary schedules a frame', (WidgetTester tester) async {
    final ValueNotifier<Color> color = ValueNotifier<Color>(_red.toColor());
    addTearDown(color.dispose);
    final Widget scene = _overStripes(
      RepaintBoundary(
        child: CustomPaint(painter: _ChangingPainter(color), child: _glazed),
      ),
    );
    final Pixels before = await captureWidget(tester, scene, size: _size);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    color.value = _black.toColor();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    final Pixels updated = await capturePixels(tester, find.byKey(captureKey));

    await tester.pumpWidget(const SizedBox.shrink());
    final Pixels fresh = await captureWidget(tester, scene, size: _size);
    expect(before.rgba, isNot(orderedEquals(fresh.rgba)), reason: 'the change must show');
    expect(updated.rgba, orderedEquals(fresh.rgba));
  });

  testWidgets('a glass scrolls by part of a pixel while its frame changes stroke', (WidgetTester tester) async {
    final ScrollController first = ScrollController();
    addTearDown(first.dispose);
    await captureWidget(tester, _scrollingStripes(first, _black), size: _flowSize);
    first.jumpTo(5.37);
    final Pixels updated = await captureWidget(tester, _scrollingStripes(first, _red), size: _flowSize);

    await tester.pumpWidget(const SizedBox.shrink());
    final ScrollController second = ScrollController(initialScrollOffset: 5.37);
    addTearDown(second.dispose);
    final Pixels fresh = await captureWidget(tester, _scrollingStripes(second, _red), size: _flowSize);
    expect(updated.rgba, orderedEquals(fresh.rgba));
  });

  testWidgets('a glass turns repeatedly while its frame alternates stroke colours', (WidgetTester tester) async {
    Widget at(double angle, HexColor color) => Padding(
      padding: const EdgeInsets.all(20),
      child: Transform.rotate(angle: angle, child: _strokedOverStripes(color)),
    );
    await captureWidget(tester, at(0, _black), size: _flowSize);
    for (int i = 1; i <= 5; i++) {
      await captureWidget(tester, at(i * 0.07, i.isEven ? _black : _red), size: _flowSize);
    }
    final Pixels updated = await capturePixels(tester, find.byKey(captureKey));
    await tester.pumpWidget(const SizedBox.shrink());
    final Pixels fresh = await captureWidget(tester, at(5 * 0.07, _red), size: _flowSize);
    expect(updated.rgba, orderedEquals(fresh.rgba));
  });

  for (final (String name, Widget reader, double x) in <(String, Widget, double)>[
    (
      'Soft light',
      const DesignRectangle(
        width: 40,
        height: 40,
        appearance: ShapeAppearance(blendMode: .softLight),
        fill: <Fill>[.solid(HexColor(0xE0B080))],
      ),
      20.1,
    ),
    ('glass', _glazed, 60.1 - 50 - 2 - 1 / 3),
  ]) {
    testWidgets('a changed layer touches the edge of what $name reads at 3×', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<Pixels> shot(HexColor color) => captureWidget(
        tester,
        Align(alignment: .topLeft, child: _touchingReader(color, reader, x)),
        size: _flowSize,
        pixelRatio: 3,
      );
      final Pixels before = await shot(_red);
      final Pixels updated = await shot(_blue);
      await tester.pumpWidget(const SizedBox.shrink());
      final Pixels fresh = await shot(_blue);
      expect(before.rgba, isNot(orderedEquals(fresh.rgba)), reason: 'the change must show');
      expect(updated.rgba, orderedEquals(fresh.rgba));
    });
  }

  testWidgets('whether a frame scales its layers, changed, draws as it did before the change', (tester) async {
    // A group drawn wider than its own width scales its layers; a frame keeps them by their constraints.
    final Widget group = SizedBox(
      width: 120,
      height: 45,
      child: DesignGroup(width: 60, height: 45, children: <Widget>[FrameChild(x: 10, child: _rectangle(_red, 20, 20))]),
    );
    final Pixels scaled = await captureWidget(tester, group, size: _size);
    final RenderDesignFrame frame = tester.allRenderObjects.whereType<RenderDesignFrame>().single;

    frame.scalesLayers = false;
    await tester.pump();
    final Pixels kept = await capturePixels(tester, find.byKey(captureKey));
    expect(kept.rgba, isNot(orderedEquals(scaled.rgba)));

    frame.scalesLayers = true;
    await tester.pump();
    expect((await capturePixels(tester, find.byKey(captureKey))).rgba, orderedEquals(scaled.rgba));
  });
}
