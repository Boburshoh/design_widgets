import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DesignWidgets.load();
  runApp(const ExampleApp());
}

enum ExampleFont implements FontName {
  regular('Roboto', 'Regular'),
  bold('Roboto', 'Bold');

  const ExampleFont(this.family, this.style);

  @override
  final String family;

  @override
  final String style;
}

const HexColor _ink = HexColor(0x17203C);
const HexColor _blue = HexColor(0x3B5BDB);
const HexColor _lilac = HexColor(0xAA9DF1);
const HexColor _mint = HexColor(0x7DE0BC);
const HexColor _coral = HexColor(0xFF9A82);
const List<Fill> _blueFill = <Fill>[.solid(_blue)];
const List<Fill> _inkFill = <Fill>[.solid(_ink)];
const List<Fill> _whiteFill = <Fill>[.solid(HexColor(0xFFFFFF))];

final class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'design_widgets',
      color: const Color(0xFF3B5BDB),
      debugShowCheckedModeBanner: false,
      textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, color: Color(0xFF17203C)),
      builder: (BuildContext context, Widget? child) => const _Gallery(),
    );
  }
}

final class _Gallery extends StatefulWidget {
  const _Gallery();

  @override
  State<_Gallery> createState() => _GalleryState();
}

final class _GalleryState extends State<_Gallery> {
  static const List<String> _labels = <String>['Shapes', 'Text', 'Frames', 'Effects', 'Images'];
  final PageController _pages = PageController();
  int _selected = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF0F2F8),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: .stretch,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text('design_widgets', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ),
            Row(
              children: <Widget>[
                for (final (int index, String label) in _labels.indexed) Expanded(child: _tab(index, label)),
              ],
            ),
            const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFD9DEEB))),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (int index) => setState(() => _selected = index),
                children: const <Widget>[_shapes, _text, _frames, _effects, _images],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(int index, String label) {
    const Color accent = Color(0xFF3B5BDB);
    final bool selected = _selected == index;
    void open() => _pages.jumpToPage(index);
    return Semantics(
      button: true,
      selected: selected,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              open();
              return null;
            },
          ),
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: open,
            child: SizedBox(
              height: 48,
              child: Stack(
                alignment: .center,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(color: selected ? accent : null, fontWeight: .w600),
                  ),
                  if (selected)
                    const Align(
                      alignment: .bottomCenter,
                      child: SizedBox(width: 64, height: 3, child: ColoredBox(color: accent)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _Specimen extends StatelessWidget {
  const _Specimen(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFD9DEEB)),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: .start,
        children: <Widget>[
          SizedBox(height: 154, child: Center(child: child)),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFE3E7F0))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF17203C), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

final class _GalleryPage extends StatelessWidget {
  const _GalleryPage(this.examples);

  final List<_Specimen> examples;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: .topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 500
                ? 2
                : 1;
            const double inset = 20, gap = 16;
            final double width = (constraints.maxWidth - inset * 2 - (columns - 1) * gap) / columns;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(inset),
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                children: <Widget>[for (final _Specimen specimen in examples) SizedBox(width: width, child: specimen)],
              ),
            );
          },
        ),
      ),
    );
  }
}

const _GalleryPage _shapes = _GalleryPage(<_Specimen>[
  _Specimen(
    'Linear fill · smoothed corners',
    DesignRectangle(
      width: 148,
      height: 100,
      appearance: ShapeAppearance(cornerRadius: .all(32), cornerSmoothing: 100),
      fill: <Fill>[
        .linearGradient(
          begin: GradientHandle(0, 0),
          end: GradientHandle(1, 1),
          stops: <GradientStop>[GradientStop(0, _coral), GradientStop(100, HexColor(0xE55B67))],
        ),
      ],
    ),
  ),
  _Specimen(
    'Radial fill · inside stroke',
    DesignRectangle(
      width: 104,
      height: 104,
      appearance: ShapeAppearance(cornerRadius: .all(52)),
      fill: <Fill>[
        .radialGradient(
          center: GradientHandle(0.3, 0.3),
          end: GradientHandle(1, 1),
          width: GradientHandle(-0.4, 1),
          stops: <GradientStop>[GradientStop(0, _lilac), GradientStop(100, _blue)],
        ),
      ],
      stroke: Stroke.color(HexColor(0x2C3FA8), weight: 3, position: .inside),
    ),
  ),
  _Specimen(
    'Ellipse · rounded arc',
    DesignEllipse(
      width: 148,
      height: 100,
      appearance: VectorAppearance(cornerRadius: 8, cornerSmoothing: 60),
      arc: EllipseArc(start: -45, sweep: 60, ratio: 45),
      fill: <Fill>[.solid(_lilac)],
      stroke: Stroke.color(HexColor(0x2C3FA8), weight: 2, position: .inside),
    ),
  ),
  _Specimen(
    'Line · round and arrow caps',
    DesignLine(
      width: 120,
      stroke: Stroke.color(HexColor(0x2C3FA8), position: .center, weight: 4),
      startPoint: .round,
      endPoint: .lineArrow,
    ),
  ),
  _Specimen(
    'Angular gradient · ring',
    DesignEllipse(
      width: 104,
      height: 104,
      arc: EllipseArc(ratio: 56),
      fill: <Fill>[
        .angularGradient(
          stops: <GradientStop>[
            GradientStop(0, _coral),
            GradientStop(33, _lilac),
            GradientStop(66, _blue),
            GradientStop(100, _coral),
          ],
        ),
      ],
    ),
  ),
  _Specimen(
    'Dashed line · circle and diamond ends',
    DesignLine(
      width: 132,
      stroke: Stroke(
        fill: _inkFill,
        position: .center,
        weight: 3,
        settings: .basic(style: .dashed(dash: 8, gap: 6), dashCap: .round),
      ),
      startPoint: .circleArrow,
      endPoint: .diamondArrow,
    ),
  ),
  _Specimen(
    'Independent corners · outside dashes',
    DesignRectangle(
      width: 148,
      height: 96,
      appearance: ShapeAppearance(cornerRadius: .only(topLeft: 32, bottomRight: 32)),
      fill: <Fill>[.solid(_mint)],
      stroke: Stroke(
        fill: _inkFill,
        position: .outside,
        weight: 2,
        settings: .basic(style: .dashed(dash: 6, gap: 4), dashCap: .round),
      ),
    ),
  ),
  _Specimen(
    'Layer blend · overlapping fills',
    SizedBox(
      width: 164,
      height: 104,
      child: DesignGroup(
        width: 164,
        height: 104,
        children: <Widget>[
          FrameChild(
            y: 8,
            child: DesignRectangle(
              width: 88,
              height: 88,
              fill: <Fill>[.solid(_coral)],
              appearance: ShapeAppearance(cornerRadius: .all(44)),
            ),
          ),
          FrameChild(
            x: 64,
            y: 8,
            child: DesignRectangle(
              width: 88,
              height: 88,
              fill: <Fill>[.solid(_lilac)],
              appearance: ShapeAppearance(cornerRadius: .all(44), blendMode: .multiply),
            ),
          ),
        ],
      ),
    ),
  ),
  _Specimen('Plus darker · separate backdrop', _BlendedShape()),
]);

final class _BlendedShape extends StatelessWidget {
  const _BlendedShape();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      height: 104,
      child: DesignBlend(
        blendMode: .plusDarker,
        backdrop: const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: Align(
            alignment: .centerLeft,
            child: DesignRectangle(
              width: 98,
              height: 76,
              appearance: ShapeAppearance(cornerRadius: .all(12)),
              fill: <Fill>[.solid(_coral)],
            ),
          ),
        ),
        child: const Align(
          alignment: .centerRight,
          child: DesignRectangle(
            width: 98,
            height: 76,
            appearance: ShapeAppearance(cornerRadius: .all(12)),
            fill: <Fill>[.solid(_lilac)],
          ),
        ),
      ),
    );
  }
}

const _GalleryPage _text = _GalleryPage(<_Specimen>[
  _Specimen(
    'Segments · different fills',
    DesignText.segments(
      <StyledTextSegment>[
        StyledTextSegment('Make it '),
        StyledTextSegment(
          'bold',
          typography: DesignTypography(fontName: ExampleFont.bold),
          fill: _blueFill,
        ),
      ],
      typography: DesignTypography(fontName: ExampleFont.regular, fontSize: 27),
      fill: _inkFill,
    ),
  ),
  _Specimen(
    'Numbered list · mixed levels',
    DesignText.segments(
      <StyledTextSegment>[
        StyledTextSegment('Sketch\n'),
        StyledTextSegment('Outline\n', paragraph: DesignParagraph(indentation: 2)),
        StyledTextSegment('Refine'),
      ],
      paragraph: DesignParagraph(listStyle: .numbered, listSpacing: 4),
      typography: DesignTypography(fontName: ExampleFont.regular, fontSize: 18),
      resizing: .autoHeight(width: 184),
      fill: _inkFill,
    ),
  ),
  _Specimen(
    'Underline · waves and skip ink',
    DesignText(
      'Type on a line',
      typography: DesignTypography(
        fontName: ExampleFont.bold,
        fontSize: 28,
        decoration: .underline,
        underlineDetails: UnderlineDetails(style: .wavy, color: .solid(_blue), thickness: .pixels(2)),
      ),
      fill: _inkFill,
    ),
  ),
  _Specimen(
    'OpenType · lined figures and fractions',
    DesignText(
      '012   3/4',
      typography: DesignTypography(
        fontName: ExampleFont.regular,
        fontSize: 34,
        details: TypeDetails(numberStyle: .monospaceLining, fractions: true),
      ),
      fill: _inkFill,
    ),
  ),
  _Specimen(
    'Image fill · in letters',
    DesignText(
      'Valley',
      typography: DesignTypography(fontName: ExampleFont.bold, fontSize: 64),
      fill: <Fill>[.image(_landscape)],
    ),
  ),
  _Specimen(
    'Gradient stroke · outlined letters',
    DesignText(
      'Outline',
      typography: DesignTypography(fontName: ExampleFont.bold, fontSize: 50),
      stroke: Stroke(
        fill: <Fill>[
          .linearGradient(stops: <GradientStop>[GradientStop(0, _blue), GradientStop(100, _coral)]),
        ],
        position: .center,
        weight: 1.5,
      ),
    ),
  ),
  _Specimen(
    'Truncation · two lines and an ellipsis',
    DesignText(
      'Layers keep their fills, strokes and effects as the design panel sets them, in every size.',
      typography: DesignTypography(fontName: ExampleFont.regular, fontSize: 18),
      resizing: .autoHeight(width: 200),
      truncateText: true,
      maxLines: 2,
      fill: _inkFill,
    ),
  ),
]);

const DesignFrame _button = DesignFrame(
  appearance: ShapeAppearance(cornerRadius: .all(12)),
  fill: _blueFill,
  autoLayout: AutoLayout(
    direction: .horizontal,
    alignment: .center,
    leftPadding: 24,
    rightPadding: 24,
    topPadding: 12,
    bottomPadding: 12,
  ),
  children: <Widget>[
    FrameChild(
      child: DesignText(
        'Get started',
        typography: DesignTypography(fontName: ExampleFont.bold, fontSize: 22),
        fill: _whiteFill,
      ),
    ),
  ],
);

const _GalleryPage _frames = _GalleryPage(<_Specimen>[
  _Specimen('Auto layout · hugging button', _button),
  _Specimen(
    'Auto layout · wrap',
    DesignFrame(
      width: 180,
      appearance: ShapeAppearance(cornerRadius: .all(10)),
      fill: <Fill>[.solid(HexColor(0xEFF1FE))],
      autoLayout: AutoLayout(
        direction: .horizontal,
        wrap: true,
        gap: 8,
        gapBetweenRows: 8,
        horizontalResizing: .fixed,
        leftPadding: 10,
        topPadding: 10,
        rightPadding: 10,
        bottomPadding: 10,
      ),
      children: <Widget>[
        _Tile(_blue, width: 52),
        _Tile(_lilac, width: 72),
        _Tile(_mint, width: 64),
        _Tile(_coral, width: 38),
      ],
    ),
  ),
  _Specimen(
    'Grid · two columns and two rows',
    DesignFrame(
      width: 176,
      height: 116,
      gridLayout: GridLayout(gapBetweenColumns: 8, gapBetweenRows: 8, automaticPositioning: true),
      children: <Widget>[
        _Tile(_blue, fillCell: true),
        _Tile(_lilac, fillCell: true),
        _Tile(_mint, fillCell: true),
        _Tile(_coral, fillCell: true),
      ],
    ),
  ),
  _Specimen(
    'Auto layout · text baselines',
    DesignFrame(
      autoLayout: AutoLayout(direction: .horizontal, gap: 6, alignTextBaseline: true),
      children: <Widget>[
        FrameChild(
          child: DesignText(
            '42',
            typography: DesignTypography(fontName: ExampleFont.bold, fontSize: 56),
            fill: _blueFill,
          ),
        ),
        FrameChild(
          child: DesignText(
            'layers',
            typography: DesignTypography(fontName: ExampleFont.regular, fontSize: 20),
            fill: _inkFill,
          ),
        ),
      ],
    ),
  ),
  _Specimen(
    'Constraints · horizontal stretch',
    SizedBox(
      width: 176,
      height: 108,
      child: DesignFrame(
        width: 144,
        height: 108,
        fill: <Fill>[.solid(HexColor(0xEFF1FE))],
        appearance: ShapeAppearance(cornerRadius: .all(10)),
        children: <Widget>[
          FrameChild(
            x: 12,
            y: 14,
            constraints: LayoutConstraints(horizontal: .leftAndRight),
            child: DesignRectangle(width: 120, height: 12, fill: _blueFill),
          ),
          FrameChild(
            x: 102,
            y: 62,
            constraints: LayoutConstraints(horizontal: .right, vertical: .bottom),
            child: DesignRectangle(width: 30, height: 32, fill: <Fill>[.solid(_lilac)]),
          ),
        ],
      ),
    ),
  ),
]);

final class _Tile extends StatelessWidget {
  const _Tile(this.color, {this.width = 32, this.fillCell = false});

  final HexColor color;
  final double width;
  final bool fillCell;

  @override
  Widget build(BuildContext context) {
    return FrameChild(
      horizontalResizing: fillCell ? .fillContainer : .fixed,
      verticalResizing: fillCell ? .fillContainer : .fixed,
      child: DesignRectangle(
        width: width,
        height: 30,
        appearance: const ShapeAppearance(cornerRadius: .all(6)),
        fill: <Fill>[.solid(color)],
      ),
    );
  }
}

const _GalleryPage _effects = _GalleryPage(<_Specimen>[
  _Specimen(
    'Shadows · drop and inner',
    DesignRectangle(
      width: 142,
      height: 84,
      appearance: ShapeAppearance(cornerRadius: .all(16)),
      fill: <Fill>[.solid(_blue)],
      effects: <ShapeEffect>[
        .dropShadow(y: 10, blur: 18, color: HexColor(0x213C93, opacity: 48)),
        .innerShadow(y: 3, blur: 5, color: HexColor(0xCDD8FF, opacity: 70)),
      ],
    ),
  ),
  _Specimen(
    'Blur · progressive layer blur',
    DesignBlurQuality(
      blurs: .export,
      child: DesignRectangle(
        width: 132,
        height: 86,
        appearance: ShapeAppearance(cornerRadius: .all(22)),
        fill: <Fill>[.solid(_lilac)],
        effects: <ShapeEffect>[.layerBlur(.progressive(end: 18))],
      ),
    ),
  ),
  _Specimen(
    'Noise · monochrome grain',
    DesignRectangle(
      width: 146,
      height: 90,
      appearance: ShapeAppearance(cornerRadius: .all(16)),
      fill: <Fill>[.solid(_mint)],
      effects: <ShapeEffect>[.noise(.mono(size: NoiseSize(1, 1), density: 80, seed: 81))],
    ),
  ),
  _Specimen(
    'Noise · two colors',
    DesignRectangle(
      width: 146,
      height: 90,
      appearance: ShapeAppearance(cornerRadius: .all(16)),
      fill: <Fill>[.solid(HexColor(0xFFFFFF))],
      effects: <ShapeEffect>[
        .noise(.duo(size: NoiseSize(1.5, 1.5), density: 70, color: _lilac, secondaryColor: _blue, seed: 7)),
      ],
    ),
  ),
  _Specimen(
    'Texture · displaced edges',
    DesignRectangle(
      width: 146,
      height: 90,
      appearance: ShapeAppearance(cornerRadius: .all(16)),
      fill: <Fill>[.solid(_coral)],
      effects: <ShapeEffect>[.texture(size: NoiseSize(8, 8), radius: 10, seed: 19)],
    ),
  ),
  _Specimen('Blur · backdrop', _GlassSpecimen(effect: .backgroundBlur(.uniform(12)))),
  _Specimen('Blur · progressive backdrop', _GlassSpecimen(effect: .backgroundBlur(.progressive(end: 16)))),
  _Specimen('Glass · refraction and rim', _GlassSpecimen(effect: .glass(depth: 12))),
  _Specimen('Glass · text', _GlassSpecimen(effect: .glass(depth: 12), text: true)),
]);

final class _GlassSpecimen extends StatelessWidget {
  const _GlassSpecimen({required this.effect, this.text = false});

  final ShapeEffect effect;
  final bool text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      height: 104,
      child: DesignBackdrop(
        below: const DesignFrame(
          width: 160,
          height: 104,
          appearance: ShapeAppearance(cornerRadius: .all(14)),
          fill: <Fill>[.solid(_blue)],
          children: <Widget>[
            FrameChild(
              x: 44,
              y: -20,
              rotation: 38,
              child: DesignRectangle(width: 36, height: 148, fill: <Fill>[.solid(_mint)]),
            ),
            FrameChild(
              x: 102,
              y: -18,
              rotation: 38,
              child: DesignRectangle(width: 28, height: 148, fill: <Fill>[.solid(_coral)]),
            ),
          ],
        ),
        child: Center(
          child: text
              ? const DesignText(
                  'Glass',
                  typography: DesignTypography(fontName: ExampleFont.bold, fontSize: 38),
                  fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 20))],
                  effects: <TextEffect>[.glass(depth: 12)],
                )
              : DesignRectangle(
                  width: 100,
                  height: 62,
                  appearance: const ShapeAppearance(cornerRadius: .all(18)),
                  fill: const <Fill>[.solid(HexColor(0xFFFFFF, opacity: 20))],
                  effects: <ShapeEffect>[effect],
                ),
        ),
      ),
    );
  }
}

const AssetImage _landscape = AssetImage('assets/image_fill.png');
const _GalleryPage _images = _GalleryPage(<_Specimen>[
  _Specimen('Fill', _ImageSample(.image(_landscape))),
  _Specimen('Fit', _ImageSample(.image(_landscape, scaleMode: .fit))),
  _Specimen(
    'Crop',
    _ImageSample(
      .image(_landscape, scaleMode: .crop, imageTransform: ImageTransform(m00: 0.48, m02: 0.52, m11: 0.675, m12: 0.04)),
    ),
  ),
  _Specimen('Tile', _ImageSample(.image(_landscape, scaleMode: .tile, scalingFactor: 25))),
  _Specimen(
    'Adjustments · warm and vivid',
    _ImageSample(.image(_landscape, filters: ImageFilters(saturation: 0.6, temperature: 0.5, contrast: 0.2))),
  ),
  _Specimen(
    'Image stroke',
    DesignRectangle(
      width: 128,
      height: 108,
      appearance: ShapeAppearance(cornerRadius: .all(12)),
      fill: _whiteFill,
      stroke: Stroke(fill: <Fill>[.image(_landscape)], position: .inside, weight: 14),
    ),
  ),
  _Specimen('Pattern · hexagonal', _PatternSample()),
]);

final class _PatternSample extends StatelessWidget {
  const _PatternSample();

  @override
  Widget build(BuildContext context) => _ImageSample(
    Fill.pattern(
      source: const SizedBox(
        width: 24,
        height: 16,
        child: Row(
          children: <Widget>[
            DesignRectangle(width: 8, height: 16, fill: <Fill>[.solid(_mint)]),
            DesignRectangle(width: 16, height: 16, fill: <Fill>[.solid(_lilac)]),
          ],
        ),
      ),
      tileType: .horizontalHexagonal,
      spacing: const Offset(25, 25),
      alignment: Alignment.center,
    ),
  );
}

final class _ImageSample extends StatelessWidget {
  const _ImageSample(this.picture);

  final Fill picture;

  @override
  Widget build(BuildContext context) {
    return DesignRectangle(
      width: 128,
      height: 108,
      appearance: const ShapeAppearance(cornerRadius: .all(12)),
      fill: <Fill>[picture, const .solid(HexColor(0xE7EAF3))],
    );
  }
}
