import 'dart:io';

import 'package:design_widgets/design_widgets.dart' show DesignFonts, DesignText, FontRegistry;
import 'package:design_widgets/rendering.dart' show RenderDesignText, ShapedGlyph;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('design_widgets.dart explicitly exports the widget API', () {
    expect(_exports('design_widgets.dart'), _widgets);
  });

  test('rendering.dart explicitly exports the rendering API', () {
    expect(_exports('rendering.dart'), _rendering);
  });

  test('DesignFonts.emojiFamily sets the default registry independently of scopes', () {
    final FontRegistry scoped = FontRegistry();
    addTearDown(scoped.dispose);
    final String oldFamily = DesignFonts.emojiFamily;
    addTearDown(() => DesignFonts.emojiFamily = oldFamily);
    expect(oldFamily, 'Apple Color Emoji');
    DesignFonts.emojiFamily = 'Noto Color Emoji';
    expect(DesignFonts.registry.emojiFamily, 'Noto Color Emoji');
    expect(scoped.emojiFamily, 'Apple Color Emoji');
    scoped.emojiFamily = 'Segoe UI Emoji';
    expect(DesignFonts.emojiFamily, 'Noto Color Emoji');
  });

  test('DesignText.toRenderObject creates a new render object with the supplied font registry', () {
    const DesignText widget = DesignText('Sample');
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    final RenderDesignText render = widget.toRenderObject(fonts: fonts);
    final RenderDesignText second = widget.toRenderObject(fonts: fonts);
    addTearDown(render.dispose);
    addTearDown(second.dispose);

    expect(render.fonts, same(fonts));
    expect(render.text, widget.text);
    expect(second, isNot(same(render)));
  });

  test('ShapedGlyph exposes its cluster and positioning as an immutable value', () {
    const ShapedGlyph glyph = ShapedGlyph(glyph: 37, cluster: 2, xAdvance: 520.5, xOffset: 1.25, yOffset: -2.5);
    final ShapedGlyph equal = ShapedGlyph(
      glyph: glyph.glyph,
      cluster: glyph.cluster,
      xAdvance: glyph.xAdvance,
      xOffset: glyph.xOffset,
      yOffset: glyph.yOffset,
    );
    expect((glyph.glyph, glyph.cluster, glyph.xAdvance, glyph.xOffset, glyph.yOffset), (37, 2, 520.5, 1.25, -2.5));
    expect(glyph, equal);
    expect(glyph.hashCode, equal.hashCode);
    expect(glyph, isNot(const ShapedGlyph(glyph: 37, cluster: 2, xAdvance: 520.5, xOffset: 1.25, yOffset: 2.5)));
  });
}

// The entry points consist of documentation, a library directive and explicit exports.
// The analyzer checks that each name in a show clause exists in its source library.
List<String> _exports(String library) {
  final String source = File('lib/$library').readAsStringSync();
  final String directives = source.replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
  final RegExp explicitExport = RegExp(r"^export 'src/[^']+\.dart'\s+show\s+([\w\s,]+)$");
  final List<String> names = <String>[];
  for (final String item in directives.split(';')) {
    final String directive = item.trim();
    if (directive.isEmpty || directive == 'library') continue;
    final RegExpMatch? match = explicitExport.firstMatch(directive);
    expect(match, isNotNull, reason: '$library must export by name: $directive');
    names.addAll(match!.group(1)!.split(',').map((String name) => name.trim()));
  }
  return names..sort();
}

const List<String> _widgets = <String>[
  'AngularGradientFill',
  'Appearance',
  'AutoLayout',
  'AutoLayoutAlignment',
  'AutoLayoutDirection',
  'AutoLayoutField',
  'AutoLineHeight',
  'AutoSpacing',
  'AutoUnderlineColor',
  'AutoUnderlineLength',
  'BackgroundBlur',
  'BasicStrokeSettings',
  'Blur',
  'BlurQuality',
  'BrushDirection',
  'BrushStrokeSettings',
  'BrushStrokeSettingsField',
  'CanvasStacking',
  'CenteredGradientFill',
  'CornerRadius',
  'CustomStrokeStyle',
  'DashCap',
  'DashedStrokeStyle',
  'DesignBackdrop',
  'DesignBlend',
  'DesignBlurQuality',
  'DesignEllipse',
  'DesignFontScope',
  'DesignFonts',
  'DesignFrame',
  'DesignGroup',
  'DesignLine',
  'DesignParagraph',
  'DesignParagraphField',
  'DesignRectangle',
  'DesignShaders',
  'DesignText',
  'DesignTexture',
  'DesignTextureField',
  'DesignTypography',
  'DesignTypographyField',
  'DesignWidgets',
  'DiamondGradientFill',
  'DropShadow',
  'DuoNoise',
  'DynamicStrokeSettings',
  'Effect',
  'EllipseArc',
  'Fill',
  'FillContainerGridTrack',
  'FixedGridTrack',
  'FontAxisTag',
  'FontName',
  'FontRegistry',
  'FrameChild',
  'Glass',
  'GlassLight',
  'GradientFill',
  'GradientHandle',
  'GradientStop',
  'GridLayout',
  'GridPlacement',
  'GridPlacementField',
  'GridTrack',
  'GroupAppearance',
  'HexColor',
  'HorizontalConstraint',
  'HorizontalGridAlign',
  'HorizontalTextAlign',
  'HugContentsGridTrack',
  'ImageFill',
  'ImageFilters',
  'ImageScaleMode',
  'ImageTransform',
  'InnerShadow',
  'InsideStroke',
  'LayerBlendMode',
  'LayerBlur',
  'LayoutConstraints',
  'LetterSpacing',
  'LineCap',
  'LineHeight',
  'LineJoin',
  'LinearGradientFill',
  'LinearGradientFillField',
  'LoadedFont',
  'MonoNoise',
  'MultiNoise',
  'Noise',
  'NoiseEffect',
  'NoiseField',
  'NoiseSize',
  'NoiseType',
  'NumberPosition',
  'NumberStyle',
  'OpenTypeFeature',
  'PaintBlendMode',
  'ParagraphDirection',
  'PatternFill',
  'PatternTileType',
  'PercentLetterSpacing',
  'PercentLineHeight',
  'PercentUnderlineLength',
  'PixelLetterSpacing',
  'PixelLineHeight',
  'PixelUnderlineLength',
  'ProgressiveBlur',
  'RadialGradientFill',
  'Resizing',
  'ShadowEffect',
  'ShapeAppearance',
  'ShapeEffect',
  'ShapeShadow',
  'SolidFill',
  'SolidStrokeStyle',
  'SolidUnderlineColor',
  'Stroke',
  'StrokeBrush',
  'StrokeBrushType',
  'StrokeField',
  'StrokePosition',
  'StrokeSettings',
  'StrokeSides',
  'StrokeStyle',
  'StrokeWidthPoint',
  'StrokeWidthProfile',
  'StyledTextSegment',
  'StyledTextSegmentField',
  'TextAlignment',
  'TextAppearance',
  'TextAutoHeight',
  'TextAutoWidth',
  'TextCase',
  'TextDecorationLine',
  'TextDropShadow',
  'TextEffect',
  'TextFixedSize',
  'TextInnerShadow',
  'TextListStyle',
  'TextResizing',
  'TextShadow',
  'TextWrapStyle',
  'TypeDetails',
  'TypeDetailsField',
  'UnderlineColor',
  'UnderlineDetails',
  'UnderlineDetailsField',
  'UnderlineLength',
  'UnderlineStyle',
  'UniformBlur',
  'VariableFontAxes',
  'VariableFontAxesField',
  'VectorAppearance',
  'VerticalConstraint',
  'VerticalGridAlign',
  'VerticalTextAlign',
  'VerticalTrim',
];

const List<String> _rendering = <String>[
  'AutoLayoutAcrossAlignment',
  'AutoLayoutAlongAlignment',
  'AutoLayoutAxes',
  'AutoLayoutItem',
  'AutoLayoutPlace',
  'AutoLayoutRewrapped',
  'AutoLayoutTurn',
  'AwaitsDesignResources',
  'BackdropPainter',
  'BasicStrokeSettingsRendering',
  'BlurPass',
  'BlurRendering',
  'CornerRadiusRendering',
  'DesignFrameRendering',
  'DesignTypographyRendering',
  'DrawnLetterStyle',
  'DrawnText',
  'DrawnTextGlyph',
  'DrawnTextLine',
  'DrawsDesignBackdrop',
  'EffectLayer',
  'FillRendering',
  'FontAxis',
  'FontFace',
  'FontFile',
  'FontFileBytes',
  'FontInstance',
  'FontLigatures',
  'FontOutlines',
  'FontShaper',
  'FrameParentData',
  'GlassHeightMapCache',
  'GridItem',
  'GridPlace',
  'HorizontalTextAlignRendering',
  'ImageFillRendering',
  'ImageGlyphMode',
  'LayerBlendModeRendering',
  'LetterSpacingRendering',
  'LoadedFontReading',
  'MarkerGlyph',
  'OutlinePieces',
  'OutlineSink',
  'PaintBlendModeRendering',
  'ProfileContour',
  'RenderDesignBackdrop',
  'RenderDesignBackdropped',
  'RenderDesignBlend',
  'RenderDesignBlended',
  'RenderDesignFrame',
  'RenderDesignGlazed',
  'RenderDesignRectangle',
  'RenderDesignShape',
  'RenderDesignText',
  'RoundedBoxGeometry',
  'ShapeContour',
  'ShapeGeometry',
  'ShapeWidget',
  'ShapedGlyph',
  'SideOffsets',
  'SidedOutline',
  'SizeLimits',
  'StrokeBand',
  'StrokePositionRendering',
  'StrokeRendering',
  'StrokeSidesRendering',
  'StrokeWidthCurve',
  'StyledTextSegmentRendering',
  'TextCaseRendering',
  'TextGlyphDraw',
  'TextGlyphs',
  'TextPaintPlan',
  'TextParts',
  'UnderlineLengthRendering',
  'cornerPath',
  'dashedOutline',
  'emojiAscent',
  'emojiDescent',
  'heightMapGlassReach',
  'layOutAutoLayout',
  'layOutGrid',
  'omittedBackdropEffectsIn',
  'paintAwaitingImages',
  'paintFor',
  'profiledGlyphs',
  'screenPixelOf',
  'shapePaintsNothing',
  'strongTextDirection',
  'textDecorationHalfWaves',
  'textDecorationShapes',
  'textRunsDrawGlass',
];
