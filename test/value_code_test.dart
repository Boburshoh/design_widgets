import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show BlurPass, FontAxis, FontInstance;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide TextAlign;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const HexColor blue = HexColor(0x3B5BDB);
  const List<GradientStop> stops = <GradientStop>[GradientStop(0, blue)];
  const List<(Object, String)> values = <(Object, String)>[
    (ShapeAppearance(blendMode: .multiply), 'ShapeAppearance(blendMode: .multiply)'),
    (TextAppearance(opacity: 60), 'TextAppearance(opacity: 60)'),
    (GroupAppearance(opacity: 60), 'GroupAppearance(opacity: 60)'),
    (CornerRadius.only(topLeft: 6), 'CornerRadius.only(topLeft: 6)'),
    (HexColor(0x3B5BDB, opacity: 60), 'HexColor(0x3B5BDB, opacity: 60)'),
    (LayoutConstraints(vertical: .bottom), 'LayoutConstraints(vertical: .bottom)'),
    (AutoLayout(direction: .horizontal, gap: 8), 'AutoLayout(direction: .horizontal, gap: 8)'),
    (GridLayout(gapBetweenRows: 6), 'GridLayout(gapBetweenRows: 6)'),
    (GridPlacement(columnSpan: 2), 'GridPlacement(columnSpan: 2)'),
    (GridTrack.fixed(40), 'GridTrack.fixed(40)'),
    (GridTrack.hugContents(), 'GridTrack.hugContents()'),
    (GridTrack.fillContainer(2), 'GridTrack.fillContainer(2)'),
    (SolidFill(blue, blendMode: .multiply), 'SolidFill(HexColor(0x3B5BDB), blendMode: .multiply)'),
    (Fill.image(AssetImage('name')), 'Fill.image(AssetImage("name"))'),
    (
      Fill.image(AssetImage('with "quotes".png', package: 'art'), scaleMode: .fit),
      r'Fill.image(AssetImage("with \"quotes\".png", package: "art"), scaleMode: .fit)',
    ),
    (Fill.image(NetworkImage('https://example.com/p.png')), 'Fill.image(NetworkImage("https://example.com/p.png"))'),
    (
      Fill.image(
        NetworkImage(
          'https://example.com/p.png',
          scale: 2,
          headers: <String, String>{'Accept': 'image/png'},
          webHtmlElementStrategy: .fallback,
        ),
        scaleMode: .tile,
        rotation: 270,
        scalingFactor: 55.5,
      ),
      'Fill.image(NetworkImage("https://example.com/p.png", scale: 2, headers: {"Accept": "image/png"}, '
          'webHtmlElementStrategy: .fallback), scaleMode: .tile, rotation: 270, scalingFactor: 55.5)',
    ),
    (
      Fill.image(
        ExactAssetImage('detail.png', package: 'art', scale: 2.5),
        scaleMode: .crop,
        imageTransform: ImageTransform(m02: -0.125, m11: 1.5),
        filters: ImageFilters(contrast: -0.1, tint: 0.2),
        opacity: 80,
        blendMode: .multiply,
      ),
      'Fill.image(ExactAssetImage("detail.png", scale: 2.5, package: "art"), scaleMode: .crop, '
          'imageTransform: ImageTransform(m02: -0.125, m11: 1.5), filters: ImageFilters(contrast: -0.1, tint: 0.2), '
          'opacity: 80, blendMode: .multiply)',
    ),
    (Fill.image(_Provider()), 'Fill.image(_Provider())'),
    (GradientStop(0, blue), 'GradientStop(0, HexColor(0x3B5BDB))'),
    (GradientHandle(0.25, 1), 'GradientHandle(0.25, 1)'),
    (
      LinearGradientFill(stops: stops, opacity: 70),
      'LinearGradientFill(stops: [GradientStop(0, HexColor(0x3B5BDB))], opacity: 70)',
    ),
    (
      RadialGradientFill(stops: stops, opacity: 70),
      'RadialGradientFill(stops: [GradientStop(0, HexColor(0x3B5BDB))], opacity: 70)',
    ),
    (
      AngularGradientFill(stops: stops, opacity: 70),
      'AngularGradientFill(stops: [GradientStop(0, HexColor(0x3B5BDB))], opacity: 70)',
    ),
    (
      DiamondGradientFill(stops: stops, opacity: 70),
      'DiamondGradientFill(stops: [GradientStop(0, HexColor(0x3B5BDB))], opacity: 70)',
    ),
    (
      Stroke.color(blue, position: .center, weight: 4),
      'Stroke(fill: [SolidFill(HexColor(0x3B5BDB))], position: .center, weight: 4)',
    ),
    (StrokeSides(bottom: 4), 'StrokeSides(bottom: 4)'),
    (StrokeSettings.basic(join: .round), 'StrokeSettings.basic(join: .round)'),
    (StrokeSettings.dynamic(frequency: 60), 'StrokeSettings.dynamic(frequency: 60)'),
    (
      StrokeSettings.brush(brush: .heist, direction: .backward),
      'StrokeSettings.brush(brush: .heist, direction: .backward)',
    ),
    (StrokeStyle.solid(), 'StrokeStyle.solid()'),
    (StrokeStyle.dashed(dash: 3), 'StrokeStyle.dashed(dash: 3)'),
    (StrokeStyle.custom(<double>[3, 4]), 'StrokeStyle.custom([3, 4])'),
    (StrokeWidthPoint(0.5, 0.75), 'StrokeWidthPoint(0.5, 0.75)'),
    (
      StrokeWidthProfile(<StrokeWidthPoint>[StrokeWidthPoint(0.5, 0.75)]),
      'StrokeWidthProfile([StrokeWidthPoint(0.5, 0.75)])',
    ),
    (DropShadow(showBehind: true), 'DropShadow(showBehind: true)'),
    (InnerShadow(spread: -2), 'InnerShadow(spread: -2)'),
    (TextDropShadow(showBehind: true), 'TextDropShadow(showBehind: true)'),
    (TextInnerShadow(x: 2), 'TextInnerShadow(x: 2)'),
    (UniformBlur(2.5), 'UniformBlur(2.5)'),
    (BlurPass(.export, pixel: 0.5), 'BlurPass(.export, pixel: 0.5)'),
    (ProgressiveBlur(start: 2, end: 8), 'ProgressiveBlur(start: 2, end: 8)'),
    (LayerBlur(Blur.uniform(8)), 'LayerBlur(UniformBlur(8))'),
    (BackgroundBlur(Blur.uniform(8)), 'BackgroundBlur(UniformBlur(8))'),
    (NoiseEffect(Noise.mono(seed: 1)), 'NoiseEffect(Noise.mono(seed: 1))'),
    (Noise.mono(color: blue), 'Noise.mono(color: HexColor(0x3B5BDB))'),
    (
      Noise.duo(color: blue, secondaryColor: blue, seed: 0),
      'Noise.duo(seed: 0, color: HexColor(0x3B5BDB), secondaryColor: HexColor(0x3B5BDB))',
    ),
    (Noise.multi(opacity: 50, density: 75), 'Noise.multi(density: 75, opacity: 50)'),
    (NoiseSize(2, 3), 'NoiseSize(2, 3)'),
    (Glass(frost: 0), 'Glass(frost: 0)'),
    (GlassLight(angle: 90), 'GlassLight(angle: 90)'),
    (DesignTexture(seed: 0), 'DesignTexture(seed: 0)'),
    (FontName(r'Font $name', 'Italic'), r'FontName("Font \$name", "Italic")'),
    (DesignTypography(fontSize: 24), 'DesignTypography(fontSize: 24)'),
    (TypeDetails(ligatures: false), 'TypeDetails(ligatures: false)'),
    (VariableFontAxes(italic: 0), 'VariableFontAxes(italic: 0)'),
    (FontAxis(FontAxisTag('GRAD'), 0, 10, 20), 'FontAxis(FontAxisTag("GRAD"), 0, 10, 20)'),
    (FontInstance('Italic', VariableFontAxes(italic: 1)), 'FontInstance("Italic", VariableFontAxes(italic: 1))'),
    (DesignParagraph(listSpacing: 0), 'DesignParagraph(listSpacing: 0)'),
    (
      StyledTextSegment('x\n', hyperlink: 'https://example.com'),
      r'StyledTextSegment("x\n", hyperlink: "https://example.com")',
    ),
    (TextAlignment(horizontal: .center), 'TextAlignment(horizontal: .center)'),
    (TextResizing.autoWidth, 'TextResizing.autoWidth'),
    (TextResizing.autoHeight(width: 40), 'TextResizing.autoHeight(width: 40)'),
    (TextResizing.fixedSize(width: 40, height: 20), 'TextResizing.fixedSize(width: 40, height: 20)'),
    (LineHeight.auto, 'LineHeight.auto'),
    (LineHeight.pixels(24), 'LineHeight.pixels(24)'),
    (LineHeight.percent(125), 'LineHeight.percent(125)'),
    (LetterSpacing.pixels(-0.5), 'LetterSpacing.pixels(-0.5)'),
    (LetterSpacing.percent(2), 'LetterSpacing.percent(2)'),
    (UnderlineDetails(skipInk: false), 'UnderlineDetails(skipInk: false)'),
    (UnderlineLength.auto, 'UnderlineLength.auto'),
    (UnderlineLength.pixels(2), 'UnderlineLength.pixels(2)'),
    (UnderlineLength.percent(20), 'UnderlineLength.percent(20)'),
    (UnderlineColor.auto, 'UnderlineColor.auto'),
    (UnderlineColor.solid(blue), 'UnderlineColor.solid(HexColor(0x3B5BDB))'),
  ];

  for (final (Object value, String expected) in values) {
    test(expected, () => expect(value.toString(), expected));
  }

  test('a custom font axis prints its typed tag', () {
    const VariableFontAxes axes = VariableFontAxes(custom: <FontAxisTag, double>{FontAxisTag("GRAD"): 30});
    expect(axes.toString(), 'VariableFontAxes(custom: {FontAxisTag("GRAD"): 30})');
  });

  test('non-finite lengths print as named double constants', () {
    expect(const LineHeight.pixels(double.infinity).toString(), 'LineHeight.pixels(double.infinity)');
  });

  const SizedBox empty = SizedBox();
  final List<(Widget, List<String>)> widgets = <(Widget, List<String>)>[
    (const DesignRectangle(), <String>['width', 'height', 'appearance', 'fill', 'stroke', 'effects']),
    (
      const DesignText('text'),
      <String>[
        'text',
        'segments',
        'typography',
        'paragraph',
        'alignment',
        'resizing',
        'verticalTrim',
        'truncateText',
        'maxLines',
        'wrapStyle',
        'hangingPunctuation',
        'hangingLists',
        'textScaler',
        'semanticsLabel',
        'onLinkTap',
        'appearance',
        'fill',
        'stroke',
        'effects',
      ],
    ),
    (
      const DesignFrame(width: 0, height: 0),
      <String>[
        'width',
        'height',
        'appearance',
        'fill',
        'stroke',
        'effects',
        'clipContent',
        'autoLayout',
        'gridLayout',
        'children',
      ],
    ),
    (const DesignGroup(width: 0, height: 0), <String>['width', 'height', 'appearance', 'effects', 'children']),
    (DesignBackdrop(below: empty, child: empty), <String>['below', 'child', 'drawsBelow']),
    (
      DesignBlend(blendMode: .multiply, backdrop: empty, child: empty),
      <String>['blendMode', 'backdrop', 'child', 'area'],
    ),
    (const DesignBlurQuality(blurs: .screen, child: empty), <String>['blurs', 'child']),
  ];
  for (final (Widget widget, List<String> arguments) in widgets) {
    test('${widget.toStringShort()} exposes every argument', () {
      final DiagnosticPropertiesBuilder diagnostics = DiagnosticPropertiesBuilder();
      widget.debugFillProperties(diagnostics);
      expect(
        diagnostics.properties.map((DiagnosticsNode property) => property.name),
        containsAll(<String>['key', ...arguments]),
      );
    });
  }

  test('a FrameChild exposes its limits and every other argument', () {
    const FrameChild child = FrameChild(
      key: ValueKey<String>('slot'),
      minWidth: 8,
      maxWidth: 80,
      minHeight: 4,
      maxHeight: 40,
      child: SizedBox(),
    );
    final DiagnosticPropertiesBuilder diagnostics = DiagnosticPropertiesBuilder();
    child.debugFillProperties(diagnostics);
    expect(
      diagnostics.properties.map((DiagnosticsNode property) => property.name),
      containsAll(<String>[
        'key',
        'x',
        'y',
        'constraints',
        'ignoreAutoLayout',
        'horizontalResizing',
        'verticalResizing',
        'minWidth',
        'maxWidth',
        'minHeight',
        'maxHeight',
        'rotation',
        'mirrored',
        'gridPlacement',
        'child',
      ]),
    );
    final Iterable<DoubleProperty> lengths = diagnostics.properties.whereType<DoubleProperty>();
    expect(<String?, double?>{
      for (final DoubleProperty property in lengths) property.name: property.value,
    }, containsPair('minWidth', 8.0));
    expect(<String?, double?>{
      for (final DoubleProperty property in lengths) property.name: property.value,
    }, containsPair('maxWidth', 80.0));
    expect(<String?, double?>{
      for (final DoubleProperty property in lengths) property.name: property.value,
    }, containsPair('minHeight', 4.0));
    expect(<String?, double?>{
      for (final DoubleProperty property in lengths) property.name: property.value,
    }, containsPair('maxHeight', 40.0));
  });
}

final class _Provider extends ImageProvider<_Provider> {
  const _Provider();

  @override
  Future<_Provider> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_Provider>(this);

  @override
  String toString() => '_Provider()';
}
