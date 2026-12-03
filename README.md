# design_widgets

[![pub package](https://img.shields.io/pub/v/design_widgets.svg)](https://pub.dev/packages/design_widgets)
[![CI][ci-badge]][ci]
[![License: Apache 2.0][license-badge]][license]

Flutter widgets for rectangles, ellipses, lines, text, frames and groups. Use the Figma design panel's labels
and units for corner smoothing, stacked fills, strokes, effects, text settings, constraints, auto layout and grid.

| Shapes | Text | Effects |
| --- | --- | --- |
| ![Shapes][shapes-image] | ![Text][text-image] | ![Effects][effects-image] |

| Frames | Images |
| --- | --- |
| ![Frames][frames-image] | ![Images][images-image] |

[ci-badge]: https://github.com/Boburshoh/design_widgets/actions/workflows/ci.yaml/badge.svg
[ci]: https://github.com/Boburshoh/design_widgets/actions/workflows/ci.yaml
[license-badge]: https://img.shields.io/badge/license-Apache%202.0-blue.svg
[license]: https://github.com/Boburshoh/design_widgets/blob/main/LICENSE
[shapes-image]: https://raw.githubusercontent.com/Boburshoh/design_widgets/main/screenshots/shapes.png
[text-image]: https://raw.githubusercontent.com/Boburshoh/design_widgets/main/screenshots/text.png
[frames-image]: https://raw.githubusercontent.com/Boburshoh/design_widgets/main/screenshots/frames.png
[effects-image]: https://raw.githubusercontent.com/Boburshoh/design_widgets/main/screenshots/effects.png
[images-image]: https://raw.githubusercontent.com/Boburshoh/design_widgets/main/screenshots/images.png

## Install

Run `flutter pub add design_widgets`. Declare the fonts your app uses in its pubspec. Call `DesignWidgets.load()`
once after binding initialization to load the fonts and fragment shaders.

The [example app](example/) bundles Roboto. This button uses a frame's padding and auto layout to hug its label.

```dart
import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DesignWidgets.load();
  runApp(
    const Directionality(
      textDirection: .ltr,
      child: Center(child: GetStartedButton()),
    ),
  );
}

class GetStartedButton extends StatelessWidget {
  const GetStartedButton({super.key});

  @override
  Widget build(BuildContext context) {
    return const DesignFrame(
      appearance: ShapeAppearance(cornerRadius: .all(12)),
      fill: <Fill>[.solid(HexColor(0x3B5BDB))],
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
            typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 22),
            fill: <Fill>[.solid(HexColor(0xFFFFFF))],
          ),
        ),
      ],
    );
  }
}
```

## DesignRectangle

An omitted `width` or `height` takes the parent's bound on that side. It is 0 wide or tall if that side is
unbounded, as along a `Row` or `ListView`. A rectangle receives taps within its rounded outline when it paints.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Layout › W | `width` | px | Parent width, or 0 if unbounded |
| Layout › H | `height` | px | Parent height, or 0 if unbounded |
| Appearance | `appearance` | `ShapeAppearance` | `ShapeAppearance()` |
| Opacity | `appearance.opacity` | % | 100 |
| Layer blend mode | `appearance.blendMode` | `LayerBlendMode` | `.passThrough` |
| Corner radius | `appearance.cornerRadius` | px, uniform or per corner | `CornerRadius.zero` |
| Corner smoothing | `appearance.cornerSmoothing` | % | 0 |
| Fill | `fill` | Fill list | Empty |
| Stroke | `stroke` | `Stroke` | None |
| Effects | `effects` | Shape effect list | Empty |
| — | `key` | Flutter `Key` | None |

Use `CornerRadius.all(radius)` for one radius or `CornerRadius.only(topLeft:, topRight:, bottomRight:, bottomLeft:)`
for independent corners, each 0 when omitted.

```dart
const DesignRectangle outlinedRectangle = DesignRectangle(
  width: 160,
  height: 100,
  appearance: ShapeAppearance(cornerRadius: .all(24), cornerSmoothing: 60),
  fill: <Fill>[.solid(HexColor(0xFFFFFF))],
  stroke: Stroke.color(HexColor(0x3B5BDB), weight: 2, position: .outside),
  effects: <ShapeEffect>[.dropShadow(blur: 12, color: HexColor(0x000000, opacity: 15))],
);
```

## DesignEllipse

An ellipse uses the same sizing as a rectangle. Its arc fits inside the full ellipse box and takes taps within
its painted outline. A ring's opening passes taps through.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Layout › W | `width` | px | Parent width, or 0 if unbounded |
| Layout › H | `height` | px | Parent height, or 0 if unbounded |
| Appearance | `appearance` | `VectorAppearance` | `VectorAppearance()` |
| Opacity | `appearance.opacity` | % | 100 |
| Layer blend mode | `appearance.blendMode` | `LayerBlendMode` | `.passThrough` |
| Corner radius | `appearance.cornerRadius` | px shared by the arc's ends | 0 |
| Corner smoothing | `appearance.cornerSmoothing` | Whole % | 0 |
| Arc | `arc` | `EllipseArc` | Full ellipse |
| Start | `arc.start` | Degrees clockwise from the rightmost point | 0 |
| Sweep | `arc.sweep` | Signed % of a turn | 100 |
| Ratio | `arc.ratio` | % of each radius | 0 |
| Fill | `fill` | Fill list | Empty |
| Stroke | `stroke` | `Stroke` | None |
| Effects | `effects` | Shape effect list | Empty |
| — | `key` | Flutter `Key` | None |

A negative sweep runs counterclockwise. A sweep with magnitude 100 or greater closes a full turn.
A positive Ratio opens the center. Zero sweep and a Ratio of 100 give empty coverage.

Shadow spread resizes the ellipse and adjusts the arc's corner radius while keeping the arc settings.
A ring's opening scales with its resized box. The outward part of a stroke adds to a nonzero drop spread.

```dart
const DesignEllipse arc = DesignEllipse(
  width: 148,
  height: 100,
  appearance: VectorAppearance(cornerRadius: 8, cornerSmoothing: 60),
  arc: EllipseArc(start: -45, sweep: 60, ratio: 45),
  fill: <Fill>[.solid(HexColor(0x8E7FEF))],
  stroke: Stroke.color(HexColor(0x2C3FA8), weight: 2, position: .inside),
);
```

## DesignLine

The line's width is the distance between its nominal endpoints. Its layout height is zero. For an
upright local coordinate system with y increasing down, the stroke extends above y = 0.

| Panel | Dart |
| --- | --- |
| W | `width` in logical pixels, or omit it to use the parent's available width. |
| Stroke | `stroke`, including its paints, weight, dashes and width profile. |
| Endpoint selectors | `startPoint` and `endPoint`, both `LineCap.none` by default. |
| Fill | `fill`, retained as paint data. A line's contour encloses no area. |
| Effects | `effects` from the stroke's ink. Background blur reads the backdrop through the stroke and its caps. Shadow spread has no visual effect. |
| Opacity and blend mode | `opacity` from 0 through 100, and `blendMode`. |

The endpoint choices are None, Round, Square, Line arrow, Triangle arrow, Reversed triangle, Circle arrow
and Diamond arrow. Matching inset caps collapse to an empty stroke when width equals weight. None and
Triangle arrow still draw. Below that width, the matching inset caps follow the reversed stroke axis.

```dart
const DesignLine line = DesignLine(
  width: 100,
  stroke: Stroke.color(HexColor(0x334AB1), position: .center, weight: 4),
  startPoint: .round,
  endPoint: .lineArrow,
);
```

## DesignText

A text is hit on its whole box. `DesignText.segments` takes `StyledTextSegment` values in order. Each segment
provides its `characters` and may override `typography`, `paragraph`, `fill` or `hyperlink`. A paragraph takes the
settings of the segment containing its first character. Null style fields on a segment inherit the text's setting.
See [Beyond the panel](#beyond-the-panel) for scaling, accessible labels and links.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Characters | Positional `text` or `segments` | String or segment list | Required |
| Typography | `typography` | `DesignTypography` | `DesignTypography()` |
| Font family and style | `typography.fontName` | `FontName(family, style)` | Inter Regular |
| Font size | `typography.fontSize` | px | 12 |
| Line height | `typography.lineHeight` | Auto, px or % of font size | `.auto` |
| Letter spacing | `typography.letterSpacing` | px or % of font size | 0 |
| Case | `typography.letterCase` | Typed, upper, lower, title or small caps | `.asTyped` |
| Decoration | `typography.decoration` | None, underline or strikethrough | `.none` |
| Underline details | `typography.underlineDetails` | `UnderlineDetails` | Font defaults |
| Details | `typography.details` | `TypeDetails` | Font defaults |
| Variable | `typography.variableFontAxes` | `VariableFontAxes` | Optical size follows the run's size. Other axes use the face's coordinates. |
| Paragraph | `paragraph` | `DesignParagraph` | `DesignParagraph()` |
| List style | `paragraph.listStyle` | None, bulleted or numbered | `.none` |
| List spacing | `paragraph.listSpacing` | px between list items | 0 |
| List level | `paragraph.indentation` | 1 to 5 | 1 |
| Paragraph spacing | `paragraph.paragraphSpacing` | px | 0 |
| Paragraph indent | `paragraph.paragraphIndent` | px | 0 |
| Text direction | `paragraph.textDirection` | Auto, left to right or right to left | `.auto` |
| Alignment | `alignment` | `TextAlignment` | `TextAlignment()` |
| Horizontal alignment | `alignment.horizontal` | Left, centre, right or justified | `.left` |
| Vertical alignment | `alignment.vertical` | Top, middle or bottom | `.top` |
| Resizing and W, H | `resizing` | Auto width, auto height or fixed size, in px | `.autoWidth` |
| Vertical trim | `verticalTrim` | Standard or cap height to baseline | `.standard` |
| Truncate text | `truncateText` | Boolean | `false` |
| Max lines | `maxLines` | Count when truncating an auto-sized text | None |
| Wrap style | `wrapStyle` | `TextWrapStyle` | `.auto` |
| Hanging punctuation | `hangingPunctuation` | Boolean | `false` |
| Hanging lists | `hangingLists` | Boolean | `false` |
| Appearance | `appearance` | `TextAppearance` | `TextAppearance()` |
| Opacity | `appearance.opacity` | % | 100 |
| Layer blend mode | `appearance.blendMode` | `LayerBlendMode` | `.passThrough` |
| Fill | `fill` | Fill list | Empty |
| Stroke | `stroke` | `Stroke` | None |
| Effects | `effects` | Text effect list | Empty |
| Link | `StyledTextSegment.hyperlink` | URL | None |
| — | `key` | Flutter `Key` | None |

Auto width wraps at explicit line breaks. Auto height takes `width`, and fixed size takes `width` and `height`.
Vertical alignment applies to fixed boxes. CR LF ends one paragraph. U+2028 starts a new line within the current
paragraph or list item. Truncation uses the box height for fixed size and `maxLines` for auto width or auto height.
Fixed-size mixed text uses the height of each line to determine what fits, with cap-height trim applied above the
first baseline. Paragraph spacing changes the drawn positions only.
Auto direction follows the first strong letter or directional mark in each paragraph. Use
`strongTextDirection(codePoint)` from `rendering.dart` to classify an individual Unicode code point.
With `hangingLists`, the first paragraph's direction sets the side for every marker. First-level markers are
excluded from the auto width, and each deeper level still adds its indent.

| Underline details | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Style | `style` | `.solid`, `.dotted`, `.wavy` | `.solid` |
| Thickness | `thickness` | Auto, px or % of font size | `.auto` |
| Offset | `offset` | Auto, px or % of font size | `.auto` |
| Skip ink | `skipInk` | Boolean | `true` |
| Color | `color` | `UnderlineColor` | `.auto` uses the letters' fill |

`TypeDetails` controls OpenType features. Null keeps the font's behavior or inherits from the whole text on a
segment. `numberStyle` defaults to `.fontDefault`, `position` to `.normal` when resolved, and `fractions` to false.
`VariableFontAxes` accepts `weight`, `width`, `slant`, `italic`, `opticalSize` and `custom` in the face's own axis
units. When `opticalSize` is null and the font has that axis, each run uses its own font size after `textScaler`,
within the axis's range. This uses the size before synthetic superscript or subscript shrinks the glyphs. Pass an
explicit `opticalSize` to hold it at that value. Other null axes keep the face's coordinates. Custom axes use
`FontAxisTag` keys.

| Details panel | `TypeDetails` argument | Unit or values | Default |
| --- | --- | --- | --- |
| Petite capitals (`PCAP`) | `petiteCapitals` | Boolean | Font default |
| Case-sensitive forms (`CASE`) | `caseSensitiveForms` | Boolean | Font default |
| Capital spacing (`CPSP`) | `capitalSpacing` | Boolean | Font default |
| Titling (`TITL`) | `titling` | Boolean | Font default |
| Style (`LNUM`, `ONUM`, `PNUM`, `TNUM`) | `numberStyle` | `NumberStyle` | `.fontDefault` |
| Position (`SUPS`, `SUBS`) | `position` | `NumberPosition` | `.normal` |
| Fractions (`FRAC`) | `fractions` | Boolean | `false` |
| Alternative fractions (`AFRC`) | `alternativeFractions` | Boolean | Font default |
| Slashed zero (`ZERO`) | `slashedZero` | Boolean | Font default |
| Ligatures (`LIGA`) | `ligatures` | Boolean | Font default |
| Rare ligatures (`DLIG`) | `rareLigatures` | Boolean | Font default |
| Historical ligatures (`HLIG`) | `historicalLigatures` | Boolean | Font default |
| Contextual alternates (`CALT`) | `contextualAlternates` | Boolean | Font default |
| Required contextual alternates (`RCLT`) | `requiredContextualAlternates` | Boolean | Font default |
| Ordinals (`ORDN`) | `ordinals` | Boolean | Font default |
| Swash (`SWSH`) | `swash` | Boolean | Font default |
| Required variation alternates (`RVRN`) | `requiredVariationAlternates` | Boolean | Font default |
| Historical forms (`HIST`) | `historicalForms` | Boolean | Font default |
| Ornaments (`ORNM`) | `ornaments` | Boolean | Font default |
| Stylistic alternates (`SALT`) | `stylisticAlternates` | Boolean | Font default |
| Stylistic set 1–20 (`SS01`–`SS20`) | `stylisticSets` | Map from indices 1–20 to Boolean | Empty |
| Character variant 1–99 (`CV01`–) | `characterVariants` | Map from indices 1–99 to Boolean | Empty |
| Mathematical Greek (`MGRK`) | `mathematicalGreek` | Boolean | Font default |
| Kerning pairs (`KERN`) | `kerningPairs` | Boolean | Font default |
| Fraction denominators (`DNOM`) | `fractionDenominators` | Boolean | Font default |
| Fraction numerators (`NUMR`) | `fractionNumerators` | Boolean | Font default |
| Scientific inferiors (`SINF`) | `scientificInferiors` | Boolean | Font default |
| Cursive positioning (`CURS`) | `cursivePositioning` | Boolean | Font default |
| Terminal forms (`FINA`) | `terminalForms` | Boolean | Font default |
| Initial forms (`INIT`) | `initialForms` | Boolean | Font default |
| Isolated forms (`ISOL`) | `isolatedForms` | Boolean | Font default |
| Medial forms (`MEDI`) | `medialForms` | Boolean | Font default |
| the rest; features Figma doesn't list | `moreFeatures` | Map from `OpenTypeFeature` to Boolean | Empty |

```dart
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
```

## DesignFrame

A frame layers its children bottom first, using their positions and constraints, auto layout or grid.
A fixed side needs its `width` or `height`. On a side the frame hugs, the one given is two things and nothing
else: the frame's size where its layers give it none (no layer in the flow, a layer other than a text filling
along, every layer stretched across with no size of its own, a grid track that isn't fixed and holds no layer),
0 when left out; and the size its layers outside the flow were placed against, the size it hugs to when left out.
A frame is drawn at the size it's laid out at, whatever was given. `readsSize` from `rendering.dart` tells a tool
that writes frames out whether a side's size can be left out.
When every fill is transparent, the frame's shadows come from what its children draw.
An auto layout frame has a baseline, its first layer's, so a `Row` that aligns by baselines lines it up with texts.
With `clipContent: false` a layer drawn past the frame's box takes taps where it's drawn; a clipping frame's layers
take none where its rounded corners cut them off.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Layout › W, H | `width`, `height` | px | From layout on a hugging side |
| Appearance | `appearance` | `ShapeAppearance` | `ShapeAppearance()` |
| Opacity, blend mode, corners | `appearance` fields | As for `DesignRectangle` | As for `DesignRectangle` |
| Fill, Stroke, Effects | `fill`, `stroke`, `effects` | Fill list, stroke, shape effect list | Empty, none, empty |
| Clip content | `clipContent` | Boolean | `true` |
| Auto layout | `autoLayout` | `AutoLayout` | None |
| Grid | `gridLayout` | `GridLayout` | None |
| Layers | `children` | Widget list, bottom first | Empty |
| — | `key` | Flutter `Key` | None |

Choose one layout. The auto layout alignment uses the position in the panel's alignment grid in either direction.
In a grid, a track can be `GridTrack.fixed(px)`, `.hugContents()` or `.fillContainer(fraction)`. Fill defaults to 1fr.

| Figma panel | `AutoLayout` argument | Unit or values | Default |
| --- | --- | --- | --- |
| Direction | `direction` | Horizontal or vertical | Required |
| Wrap | `wrap` | Boolean | `false` |
| W, H mode | `horizontalResizing`, `verticalResizing` | Fixed or Hug contents | `.hugContents` |
| Alignment | `alignment` | `AutoLayoutAlignment` | `.topLeft` |
| Gap | `gap` | px, may overlap | 0 |
| Auto gap | `autoSpacing` | Between, evenly or around | None |
| Gap between rows | `gapBetweenRows` | px | 0 |
| Auto gap between rows | `autoGapBetweenRows` | Boolean | `false` |
| Padding | `leftPadding`, `topPadding`, `rightPadding`, `bottomPadding` | px | 0 each |
| Inside stroke | `insideStroke` | Included or excluded | `.included` |
| Canvas stacking | `canvasStacking` | Last or first on top | `.lastOnTop` |
| Align text baseline | `alignTextBaseline` | Boolean | `false` |

An `AutoLayout` also answers `horizontal`, `hugsAlong`, `hugsAcross`, `firstOnTop` and `strokeIncluded`: what its
settings say, read as a layout of your own needs them.

| Figma panel | `GridLayout` argument | Unit or values | Default |
| --- | --- | --- | --- |
| Number and sizing of columns and rows | `columns`, `rows` | Track lists | Two 1fr tracks each |
| Column and row gaps | `gapBetweenColumns`, `gapBetweenRows` | px | 0 each |
| W, H mode | `horizontalResizing`, `verticalResizing` | Fixed or Hug contents | `.fixed` |
| Padding | `leftPadding`, `topPadding`, `rightPadding`, `bottomPadding` | px | 0 each |
| Inside stroke | `insideStroke` | Included or excluded | `.included` |
| Automatic positioning | `automaticPositioning` | Boolean | `false` |
| Auto rows | `autoRows` | Boolean | `false` |

Wrap a child in `FrameChild` to set its position, constraints, resizing or grid cell. Fill children share the
available space along the flow and take the available cross-axis space.

| Figma panel | `FrameChild` argument | Unit or values | Default |
| --- | --- | --- | --- |
| Layer | `child` | Widget | Required |
| X, Y | `x`, `y` | px | 0 each |
| Constraints | `constraints` | `LayoutConstraints(horizontal:, vertical:)` | Left, top |
| Ignore auto layout | `ignoreAutoLayout` | Boolean | `false` |
| W, H mode | `horizontalResizing`, `verticalResizing` | Fixed or Fill container | `.fixed` |
| Min / Max width | `minWidth`, `maxWidth` | px | None |
| Min / Max height | `minHeight`, `maxHeight` | px | None |
| Rotation | `rotation` | Degrees | 0 |
| Flip | `mirrored` | Boolean | `false` |
| Grid placement | `gridPlacement` | `GridPlacement` | Next free cell |
| Cell | `gridPlacement.row`, `gridPlacement.column` | Zero-based indices | Next free cell |
| Span | `gridPlacement.rowSpan`, `gridPlacement.columnSpan` | Tracks | 1 each |
| Horizontal cell alignment | `gridPlacement.horizontalAlign` | Left, centre or right | `.left` |
| Vertical cell alignment | `gridPlacement.verticalAlign` | Top, centre or bottom | `.top` |
| — | `key` | Flutter `Key` | None |

```dart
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
```

## DesignGroup

A group holds layers by their positions. When laid out at another size, it scales them from its origin.
The group can apply opacity, blending and supported effects to the result.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Layout › W, H | `width`, `height` | px | Required |
| Appearance | `appearance` | `GroupAppearance` | `GroupAppearance()` |
| Opacity | `appearance.opacity` | % | 100 |
| Layer blend mode | `appearance.blendMode` | `LayerBlendMode` | `.passThrough` |
| Effects | `effects` | Shape effect list | Empty |
| Layers | `children` | Widget list, bottom first | Empty |
| — | `key` | Flutter `Key` | None |

```dart
const DesignGroup pair = DesignGroup(
  width: 88,
  height: 40,
  appearance: GroupAppearance(opacity: 80),
  children: <Widget>[
    DesignRectangle(width: 40, height: 40, fill: <Fill>[.solid(HexColor(0x3B5BDB))]),
    FrameChild(x: 48, child: DesignRectangle(width: 40, height: 40, fill: <Fill>[.solid(HexColor(0x5C7CFA))])),
  ],
);
```

## Fills

Fill and effect lists put the topmost paint first. Values keep the lists you pass in, so leave those lists
unmodified after construction. Use `copyWith` to change named fields, and `clear: {.fieldName}` on nullable fields
that provide a clear enum. Import the package as `dw` when another library also defines `Effect` or `Fill`.

`HexColor(hex, opacity:)` takes six hex digits and a percent opacity (100 by default).
`HexColor.fractions(r, g, b, opacity:)` specifies channels from 0 to 1. `copyWith(hex:, opacity:)` changes values
without rounding the existing channels when only opacity changes.

| Figma panel | Fill argument | Unit or values | Default |
| --- | --- | --- | --- |
| Solid color | `Fill.solid(color)` | `HexColor` | Required |
| Blend mode | `blendMode` | `PaintBlendMode` | `.normal` |
| Gradient stops | `stops` | `GradientStop(position, color)` with position in % | Required |
| Gradient opacity | `opacity` | % | 100 |
| Linear handles | `begin`, `end` | Fraction of box | Top- and bottom-centre |
| Linear third handle | `width` | Fraction of box | None |
| Radial, angular, diamond | `center`, `end`, `width` | Fraction of box | Centre, bottom-centre, left-centre |

`GradientHandle(x, y)` uses the box's fractions, from (0, 0) at top-left to (1, 1) at bottom-right.
`Fill.linearGradient` interpolates between two handles. `Fill.radialGradient`, `Fill.angularGradient` and
`Fill.diamondGradient` use axes from their centre to `end` and `width`. A single stop paints one color across the
shape. A gradient with no stops draws nothing. An angular or a diamond gradient of more than 16 stops is drawn
through 16, taken at even steps along it.

```dart
const Fill gradient = Fill.linearGradient(
  begin: GradientHandle(0, 0.5),
  end: GradientHandle(1, 0.5),
  stops: <GradientStop>[GradientStop(0, HexColor(0xFE8469)), GradientStop(100, HexColor(0xF05C3A))],
);
```

### Images

Use `Fill.image` in a shape, frame or text's fill or stroke list, or in a styled text segment's fill list.
Fill covers and clips to the layer's box. Fit centers the full picture and leaves space around it when the aspect
ratios differ. Crop uses an affine mapping. Tile repeats the picture from the layer's top-left corner.

| Figma panel | Image argument | Unit or values | Default |
| --- | --- | --- | --- |
| Upload from computer | `image` (positional) | Flutter `ImageProvider<Object>`, such as `AssetImage` | Required |
| Image scale mode | `scaleMode` | `.fill`, `.fit`, `.crop`, `.tile` | `.fill` |
| Rotate 90º | `rotation` | Clockwise degrees (0, 90, 180, 270) in Fill, Fit and Tile | 0 |
| Scaling Factor | `scalingFactor` | Tile size in % of the picture's logical size, from 1 to 10,000 | 100 |
| Canvas in Crop | `imageTransform` | Six `ImageTransform` coefficients mapping normalized layer to picture coordinates | Identity |
| Exposure, Contrast, Saturation, Temperature, Tint, Highlights, Shadows | `filters` | `ImageFilters` with each slider normalized to −1 through 1 | All 0 |
| Paint opacity | `opacity` | 0–100% | 100 |
| Blend mode | `blendMode` | `PaintBlendMode` | `.normal` |

`ImageTransform` maps `(u, v)` to `(m00*u + m01*v + m02, m10*u + m11*v + m12)` and includes Crop's rotation.
`ImageFilters` names each slider `exposure`, `contrast`, `saturation`, `temperature`, `tint`, `highlights`, and
`shadows`. Divide the Contrast track's value by 0.3 to get its normalized value.

The image fill is transparent while its provider loads or if loading fails. The layer repaints when the
picture is ready. Animated pictures use the first frame delivered by the provider. A rectangle's drop and
inner shadows follow the picture's coverage, including holes. This example uses the asset bundled with
the gallery.

```dart
const Fill picture = Fill.image(AssetImage('assets/image_fill.png'), scaleMode: .fit, rotation: 90, opacity: 80);
```

For custom renderers, import `package:design_widgets/rendering.dart`. The `ImageFillRendering` extension maps
source pixels to the layer with `fill.placementIn(box, picture)`. Pass the layer's `Rect` and the picture's
pixel `Size`. Tile returns the placement of its first tile. Empty placements return `null`.
`paintAwaitingImages(paint, canLoad: …)` runs a synchronous paint callback, waits for the pictures it used,
and returns whether to paint again before capture. The optional `canLoad` callback accepts the provider and
returns a bool or a future of one. Return false for pictures the capture should omit.

### Patterns

`Fill.pattern` uses the drawing of a widget as a tile in shape and frame fills, text and text runs, and strokes.
The source is laid out at its own size and captured offscreen. A shape or frame fill aligns to its layer box.
A text fill aligns to its visible outlines and decorations. A range fill aligns to the outlines it paints.
Image glyphs retain their artwork. A stroke aligns to its uncut band. On a shape the placement extends by the
weight for Inside and Outside and half the weight for Center, using individual weights on a shape with
different sides. A text stroke includes the reach of its outline joins. The paint's geometry clips the tile.
A gap of 0% joins adjacent tiles and a negative gap overlaps them. An enlarged tile captures the source at
the increased drawing resolution.

| Figma panel | Pattern argument | Unit or values | Default |
| --- | --- | --- | --- |
| Select source… | `source` | A widget | Required |
| Tile type and Direction | `tileType` | `.rectangular`, `.horizontalHexagonal`, `.verticalHexagonal` | `.rectangular` |
| Scale | `scale` | 1–2000% of the source size | 100 |
| Spacing | `spacing` | An `Offset` with X and Y in −50–2000% of the scaled tile size | `Offset.zero` |
| Alignment | `alignment` | The nine Flutter `Alignment` positions | `Alignment.topLeft` |
| Paint opacity | `opacity` | 0–100% | 100 |
| Blend mode | `blendMode` | `PaintBlendMode` | `.normal` |

Horizontal hexagonal tiles shift alternate rows. Vertical hexagonal tiles shift alternate columns.

```dart
final Fill pattern = Fill.pattern(
  source: const DesignRectangle(width: 10, height: 10, fill: <Fill>[Fill.solid(HexColor(0x4766C2))]),
  tileType: PatternTileType.horizontalHexagonal,
  spacing: const Offset(25, 25),
  alignment: Alignment.center,
);
```

## Strokes

A stroke takes `fill` (a list) or one color via `Stroke.color`. Its required `position` is `.inside`, `.center`
or `.outside`. `weight` is in px and defaults to 1. `StrokeSides` overrides each rectangle edge in px; any side
omitted from that value has weight 0.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Stroke settings | `settings` | Basic, dynamic or brush | `.basic()` |
| Basic › Style | `style` | Solid, dashed or custom dash list | `.solid()` |
| Basic › Dash, gap | `StrokeStyle.dashed(dash:, gap:)` | px | 8, same as dash |
| Basic › Cap | `dashCap` | None, round or square | `.none` |
| Basic › Join | `join` | Miter, bevel or round | `.miter` |
| Basic › Miter angle | `miterAngle` | Degrees | About 28.96 |
| Width profile | `widthProfile` | Preset or `StrokeWidthProfile(points)` | `.uniform` |
| Dynamic › Frequency, wiggle, smoothen | `frequency`, `wiggle`, `smoothen` | % | 75, 30, 50 |
| Brush | `brush` | `StrokeBrush` | Required |
| Brush › Direction | `direction` | Forward or backward | `.forward` |
| Scatter › Gap, wiggle, size jitter | `gap`, `wiggle`, `sizeJitter` | % | From brush |
| Scatter › Angular jitter, rotation | `angularJitter`, `rotation` | Degrees | From brush |

A `StrokeWidthPoint(position, width)` places a width from 0 to 1 along the outline. Its `width` measures the half
width relative to the base weight, so 0.5 gives the original width. Dynamic and brush settings are retained.
Their drawing currently uses the basic defaults.

```dart
const Stroke dashed = Stroke(
  fill: <Fill>[.solid(HexColor(0x3B5BDB))],
  position: .outside,
  weight: 2,
  settings: .basic(style: .dashed(dash: 6, gap: 3), dashCap: .round, join: .round),
);
```

## Effects

A layer blur blurs the whole layer. A background blur blurs what is drawn underneath it, as supplied by a frame or
`DesignBackdrop`. Either supplies a glass or a background blur its backdrop through `Padding` and other widgets
made for one child. A `Column`, `Row` or `Stack` blocks that backdrop even when it holds just one child.
A glass inside a frame reads the drawing beneath the frame, its fill, and its background blur, with lower glasses
left out. A background blur inside reads the frame's fill and any glass beneath it, with the background blurs of
the frame and lower layers left out. The blur of an unfilled frame follows its layers' coverage.
A line samples beyond either end and both sides of its stroke. Its stroke masks the output, including the caps.
Rectangle exports sample along their local axes with taps limited to the box and clip the output to the outline.
A progressive blur interpolates between its two handles and keeps each handle's amount beyond it.
A text shadow uses the same px offsets and blur but has no spread.
An inner shadow on a shape with X, Y and Blur all at zero draws only when spread is positive.

| Figma panel | Argument | Unit or values | Default |
| --- | --- | --- | --- |
| Drop / inner shadow › X, Y | `x`, `y` | px | 0, 4 |
| Drop / inner shadow › Blur | `blur` | px at half Gaussian peak | 4 |
| Shape drop / inner shadow › Spread | `spread` | px | 0 |
| Shadow › Color, blend mode | `color`, `blendMode` | `HexColor`, `PaintBlendMode` | Black at 25%, `.normal` |
| Drop shadow › Show behind transparent areas | `showBehind` | Boolean | `false` |
| Layer or background blur | `Blur.uniform(blur)` | px | Required |
| Progressive › Start, end | `start`, `end` | px | 0, required |
| Progressive › Handles | `startHandle`, `endHandle` | Box fractions | Top- and bottom-centre |
| Texture › Size | `size` | `NoiseSize(x, y)` | 4 × 4 |
| Texture › Radius | `radius` | px, 0–100 | 4 |
| Texture › Clip to shape | `clipToShape` | Boolean | `false` |
| Noise › Size | `size` | `NoiseSize(x, y)` | 0.5 × 0.5 |
| Noise › Density, blend mode | `density`, `blendMode` | %, `PaintBlendMode` | 100, `.normal` |
| Mono / Duo › Color | `color` | `HexColor` | Mono black at 25%, required for Duo |
| Duo › Secondary color | `secondaryColor` | `HexColor` | Required |
| Multi › Opacity | `opacity` | % | Required |
| Noise and texture seed | `seed` | Any 32-bit seed | Null, seed-zero pattern |
| Glass › Light | `light` | `GlassLight(angle:, intensity:)`, degrees and % | −45, 80 |
| Glass › Refraction, dispersion, splay | `refraction`, `dispersion`, `splay` | % | 80, 50, 0 |
| Glass › Depth, frost | `depth`, `frost` | px | 20, 4 |

Texture displaces the layer's colors and alpha. At radius below 0.5 px or either size side 0, it leaves the
content as it is. With Clip to shape, a shape or text keeps its silhouette while colors inside it move.
Texture samples at the render view's pixel density. Backdrop and blend captures use the same source.
Noise paints over a text's painted letters and decorations, using the text box for its field. Text glass follows
the letters, visible strokes and emoji coverage, including holes in the letters. It draws with an empty or
transparent fill. Text with runs of different sizes needs a visible fill or stroke to draw glass. Text, shapes
and frames paint their fills over the glass at their supplied opacity. A translucent fill lets the glass show.

```dart
const List<ShapeEffect> shapeEffects = <ShapeEffect>[
  .dropShadow(x: 2, y: 6, blur: 12),
  .noise(.mono(seed: 81, density: 40)),
  .layerBlur(.progressive(end: 8)),
];
```

## Fonts

`FontName(family, style)` uses the names from inside the font file. Declare assets in the pubspec, then call
`DesignWidgets.load()`. Use `DesignFonts.load()` or `DesignShaders.load()` to load just one set of resources.
`DesignFonts.add(bytes)` registers every named face in a file and returns its first name.
`DesignFonts.load()` keeps the first file with each name. `DesignFonts.add(bytes)` replaces an earlier file with
the same name.

A missing font is reported in debug builds and displayed as a red box. A release build uses the default face.
A segment whose font is missing reports the same error and keeps drawing with its fallback.
`DesignFonts.problemWith(name)` reports why a face could not load. A font whose glyph data cannot be read can
still use Flutter's text engine. See [Rendering notes](doc/rendering.md) for image glyphs and fallbacks.

Use a `FontRegistry` and `DesignFontScope` when different groups of texts need different font files.
`DesignFonts.registry` supplies the fonts for texts outside a scope.

```dart
final FontRegistry brandFonts = FontRegistry();

Future<Widget> brandHeading(Uint8List fontFile) async {
  final FontName name = await brandFonts.add(fontFile);
  return DesignFontScope(
    fonts: brandFonts,
    child: DesignText('Heading', typography: DesignTypography(fontName: name)),
  );
}
```

Dispose an independent registry when its scope is no longer in use.

Custom renderers can share a `FontFace` from `rendering.dart` between the metadata, outlines, ligatures and shaper
readers.

- The outline renderer reads `cmap` formats 4 and 12, simple and composite `glyf` outlines, CFF and CFF2, and
  the variable-font tables `fvar`, `avar`, `gvar` and `HVAR`. It applies `GSUB` lookup types 1 through 8, including
  the first alternate when an enabled feature selects an alternate lookup.
- `FontShaper.shape` takes the text and optional `features`, `script` and `language` OpenType tags. Each
  `ShapedGlyph` has a glyph ID, its UTF-16 cluster, a horizontal advance, and horizontal and vertical offsets in
  font units with y up. The shaper reads `GPOS` lookups and applies the selected variable-font coordinates.
- A fallback font takes the nearest available weight after the text weight snaps to 300, 400, 500, 600, 700 or 900.
  Both steps choose the heavier weight in a tie. Available weights come from the face's named instances or the
  family's static files. A variable face without named weights clamps the snapped weight to its axis range.
  Italic text uses an italic fallback face when the fallback family supplies one.
- `DesignText` uses Flutter's measuring boxes and draws Arabic joining forms and font-positioned marks from their
  outlines. A mark takes its base's font when that font has it, or its fallback font. The shaper orders combining
  marks by class, preserves input order within a class and composes the forms that the font supplies.
  Arabic joining forms keep their context across fill changes, and
  a zero-width joiner keeps its neighboring letters joined in their fallback font. A truncated right-to-left
  line is aligned by its contextual advances.
- The native syllabic shapers draw Devanagari (`dev2`), Bengali (`bng2`), Gujarati (`gjr2`), Tamil (`tml2`),
  Telugu (`tel2`), Kannada (`knd2`), Malayalam (`mlm2`) and Khmer (`khmr`) from outlines. Changes in fill,
  font or size set shaping boundaries. Tracking follows each output glyph. Lines keep syllables whole,
  and the ellipsis follows the last kept cluster.
- If a letter has no glyph in its font or the registry's fallback fonts, it advances by the named font's missing
  glyph and leaves a blank gap. The surrounding glyphs retain their outlines, strokes and effects. To draw such a
  script, register and select a font that supplies it.
- Flutter shapes Gurmukhi, Odia, Sinhala and Indic faces with only version-one tags when their fonts supply glyphs.
  It handles contextual
  joining for Syriac, N'Ko, Mandaic, Mongolian, Adlam and Hanifi Rohingya. It draws faces without usable
  outlines, including CFF `seac` glyphs and point-matched TrueType composites. `MVAR` and `cmap` format 14
  remain open.

```dart
enum AppFont implements FontName {
  robotoBold('Roboto', 'Bold');

  const AppFont(this.family, this.style);

  @override
  final String family;

  @override
  final String style;
}

const DesignTypography heading = DesignTypography(fontName: AppFont.robotoBold, fontSize: 22);
```

### Emoji

`DesignFonts.emojiFamily = 'Noto Color Emoji'` sets the default registry's emoji family.
`FontRegistry()..emojiFamily = 'Noto Color Emoji'` sets it for that registry, such as one used by a `DesignFontScope`.
Both start with `'Apple Color Emoji'`. Use a platform font's name or the family of a font your app declares or adds.
The package bundles no emoji font.

## Beyond the panel

| `DesignText` argument | What it does | Default |
| --- | --- | --- |
| `textScaler` | Scales each run's font and pixel lengths together | Null, use the specified size |
| `semanticsLabel` | Words assistive technology reads in place of the characters | Null, read the characters |
| `onLinkTap` | Receives a segment's URL on a pointer tap or accessibility activation | Null, links inactive |

Pass `textScaler: MediaQuery.textScalerOf(context)` to follow accessibility settings. The run's pixel line height,
letter spacing, paragraph and list spacing, paragraph indent, and underline thickness and offset scale with its
font size. The fixed box dimensions stay as specified. A segment with a `hyperlink` gets its own accessible
link when `onLinkTap` is set. Set the segment's decoration to draw its underline.

## Speed

- **A frame that captures its own backdrop is a repaint boundary.** A frame holding a background blur, a glass
  or a Plus darker or Soft light layer draws its layers away from the screen first. The boundary isolates that
  work from repaints elsewhere. A frame taking a backdrop from another frame is repainted with that frame.
- **A glass or mixed layer reuses its painting while its inputs stay the same.** Changes above it cost no
  offscreen pictures. The same holds for a layer below whose drawing is known to miss its capture pixels.
  A fresh glass takes 14 offscreen pictures, and a fresh Plus darker or Soft light layer takes 3.
- **An app's `RepaintBoundary` or video can make the frame redraw its glass on every scheduled frame.** This applies
  to a boundary under the glass and to one the frame paints through to supply a backdrop. When the boundary
  changes, it still schedules a frame. A fading group or frame from this package tells the frame when it paints
  again and costs nothing while it is still.
- **To fade a whole design, wrap it in `FadeTransition`.** Nothing of the design is built or painted again. A
  changing `appearance.opacity` on a frame or group builds it again each time, though only its opacity layer is
  drawn anew, unless one of its layers draws what is below it.
- A long text is laid out in a time that grows with its length, and a text whose string stays keeps its typeset
  when its box or its paints change.

## Platforms

Android, iOS, macOS, Windows, Linux, and the web through WebAssembly: build with `flutter build web --wasm`. The
JavaScript web build is not supported. Serve a WebAssembly build with the `Cross-Origin-Opener-Policy: same-origin`
and `Cross-Origin-Embedder-Policy: require-corp` headers so Flutter can draw on several threads.

The package's tests run on macOS, where they are written and its pictures compared, and on Ubuntu in CI
(`.github/workflows/ci.yaml`: format, analyze, the tests, a publishing dry run), with Flutter's stable channel.
They run in Flutter's test host. Image fills, some gradients and effects require Flutter fragment shader
support. Flutter tests use Roboto, whose licence is in `test/fonts`.

## `rendering.dart`

Import `package:design_widgets/rendering.dart` to use the render objects and drawing helpers in a custom renderer.
Read a shape widget's outline and paints through `ShapeWidget`. Its `geometryIn(box)` takes the box to measure.
The exported API and renderer details are in [Rendering notes](doc/rendering.md).
`DesignText.toRenderObject({FontRegistry? fonts})` creates a new render object from the widget's settings.
Before layout, use Flutter's `getDryLayout` and `getDryBaseline` to measure its box and baseline.
To measure the unwrapped width or the wrapped lines of fixed-size text, create a detached text with the
corresponding auto sizing.
After layout, `RenderDesignText.drawn` exposes the text's lines, glyphs, marks, carets, and selections.
Carets and selections can stop between the characters that compose a glyph.
`TextGlyphs.draw` takes a canvas and a `TextGlyphDraw` with the paint, origin, and parts to draw.
`TextPaintPlan.paint` takes the drawing's blur pass and backdrop. For glass, `glassBelow` supplies the backdrop
with lower glasses omitted and `glassTransform` places the glyph mask on the screen's pixel grid.
`glassGlyphs` describes the full effect coverage when the plan paints only one group of runs.
`textureOrigin` supplies the anchor for a separately textured drop shadow.

`DesignBlend` takes `blendMode`, `backdrop` and `child`, plus an optional `area` in local px (default full box).
`DesignBackdrop` takes `below` and `child` and paints both by default (`drawsBelow: true`).
`DesignBlurQuality` takes `blurs` and `child`. Descendants without one use `BlurQuality.screen`.
Each takes an optional Flutter `key`.

## License

Apache 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
