/// The render objects behind the design widgets, for an app's own render objects that must draw as they do.
///
/// @docImport 'src/design_rectangle.dart';
/// @docImport 'src/design_text.dart';
library;

export 'src/appearance.dart' show LayerBlendModeRendering, PaintBlendModeRendering;
export 'src/auto_layout_axes.dart'
    show
        AutoLayoutAcrossAlignment,
        AutoLayoutAlongAlignment,
        AutoLayoutAxes,
        AutoLayoutItem,
        AutoLayoutPlace,
        AutoLayoutRewrapped,
        AutoLayoutTurn,
        SizeLimits,
        layOutAutoLayout;
export 'src/awaited_resource.dart' show AwaitsDesignResources;
export 'src/backdrop_handoff.dart'
    show DrawsDesignBackdrop, RenderDesignBackdropped, RenderDesignBlended, RenderDesignGlazed;
export 'src/backdrop_paint_scope.dart' show omittedBackdropEffectsIn;
export 'src/backdrop_painter.dart' show BackdropPainter;
export 'src/blur_quality.dart' show BlurPass;
export 'src/corner_path.dart' show cornerPath;
export 'src/corner_radius.dart' show CornerRadiusRendering;
export 'src/decoration_shapes.dart' show textDecorationHalfWaves, textDecorationShapes;
export 'src/design_backdrop.dart' show RenderDesignBackdrop;
export 'src/design_blend.dart' show RenderDesignBlend;
export 'src/design_shape.dart' show ShapeWidget;
export 'src/drawn_text.dart' show DrawnLetterStyle, DrawnText, DrawnTextLine;
export 'src/effect.dart' show BlurRendering;
export 'src/effect_plan.dart' show EffectLayer;
export 'src/emoji_sequence.dart' show emojiAscent, emojiDescent;
export 'src/font_file.dart' show FontFile;
export 'src/font_ligatures.dart' show FontLigatures;
export 'src/font_outlines.dart' show FontOutlines;
export 'src/font_shaping.dart' show FontShaper, ShapedGlyph;
export 'src/frame_given_size.dart' show DesignFrameRendering;
export 'src/frame_parent_data.dart' show FrameParentData;
export 'src/glass_drawing.dart' show GlassHeightMapCache, heightMapGlassReach;
export 'src/grid_layout.dart' show GridItem, GridPlace, layOutGrid;
export 'src/image_placement.dart' show ImageFillRendering;
export 'src/image_resources.dart' show paintAwaitingImages;
export 'src/list_markers.dart' show MarkerGlyph;
export 'src/loaded_font.dart' show LoadedFontReading;
export 'src/open_type_tables.dart' show FontFace, FontFileBytes;
export 'src/outline_sink.dart' show OutlineSink;
export 'src/paints.dart' show FillRendering, paintFor;
export 'src/pixel_grid.dart' show screenPixelOf;
export 'src/placed_glyph.dart' show DrawnTextGlyph;
export 'src/render_design_frame.dart' show RenderDesignFrame;
export 'src/render_design_rectangle.dart' show RenderDesignRectangle;
export 'src/render_design_shape.dart' show RenderDesignShape, shapePaintsNothing;
export 'src/render_design_text.dart' show RenderDesignText;
export 'src/shape_geometry.dart' show RoundedBoxGeometry, ShapeContour, ShapeGeometry;
export 'src/sided_outline.dart' show SideOffsets, SidedOutline;
export 'src/stroke.dart' show BasicStrokeSettingsRendering, StrokePositionRendering, StrokeSidesRendering;
export 'src/stroke_dashes.dart' show ProfileContour, dashedOutline;
export 'src/stroke_painting.dart' show StrokeBand;
export 'src/stroke_rendering.dart' show StrokeRendering;
export 'src/stroke_width_profile.dart' show StrokeWidthCurve;
export 'src/styled_text_segment.dart' show StyledTextSegmentRendering;
export 'src/text_glyphs.dart' show ImageGlyphMode, TextGlyphDraw, TextGlyphs, TextParts;
export 'src/text_outline_pieces.dart' show OutlinePieces;
export 'src/text_paint_plan.dart' show TextPaintPlan, textRunsDrawGlass;
export 'src/text_paragraphs.dart' show strongTextDirection;
export 'src/text_stroke_profile.dart' show profiledGlyphs;
export 'src/typography.dart'
    show
        DesignTypographyRendering,
        HorizontalTextAlignRendering,
        LetterSpacingRendering,
        TextCaseRendering,
        UnderlineLengthRendering;
export 'src/variable_font_axes.dart' show FontAxis, FontInstance;
