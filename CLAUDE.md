# design_widgets

A public Flutter package for drawing design layers with `DesignRectangle`, `DesignEllipse`, `DesignText`,
`DesignFrame` and `DesignGroup`. Its parameters use the Design panel's names and units so a developer can copy
the values into a Flutter application.

## Keep it pure

- **Never the name Figma in the source**: not in code, API or property names, comments, test names, test data or
  file names, in `lib/`, `test/`, `example/` or `shaders/`. Only `README.md` and `CHANGELOG.md` say which Figma
  thing a widget or argument corresponds to.
- **No rule numbers** (`AL-06`, `EFF-13` and the like) and nothing about how or when a behaviour was measured. A
  comment says what the code does, in plain words.
- **Every property a user can set on a layer that changes the picture is public here**, even one the package doesn't
  draw yet (a brush's preset values): a developer writing the same values must get the same picture.
- **What describes no property of a layer leaves**: helpers, accessors and extra entry points that only an editor
  would call belong to the app that needs them, built on this package's public API. The exception is what needs the
  typesetter's own work: the `DrawnText` readers reached through `RenderDesignText.drawn` (glyph places,
  decorations, caret, selection boxes) and `FontShaper.shape` stay, reachable only through `rendering.dart`, so
  there is one typesetter.
- **Nothing of the Design Studio**: no mention of it, no code that exists only for it, no clipboard formats, parsers
  or code generators. Those live in the studio (`../../design_studio`, its own repository and `CLAUDE.md`).
- **Data read from Figma, and tests that compare with it, live in the studio** (`packages/studio_rendering/test`
  there and its Figma cases). This package keeps plain unit tests of its own behaviour.

## What goes here

- How a layer is painted or laid out: shapes, corners, fills, strokes, effects, text typesetting, auto layout, grids.
- A new argument for something the Design panel lets a user set. Its name is the panel's label and its unit the
  panel's (percent 0–100, degrees as shown, pixels, hex colors), never a stored or plugin name, so a value can be
  copied straight from the panel. Options are enums, sealed classes or value classes, never strings or maps; an
  extension type where values must be keys in a `const` map. A number is a `double` where the panel's values are
  decimals.
- The API's shape follows the panel's: a stroke's settings are one of `.basic`, `.dynamic` and `.brush`, as the
  Stroke settings popover's tabs are, each with that tab's property names; a short constructor covers what the panel
  sets without opening a popover (`Stroke.color` with its weight and position).
- A class whose name would clash with Flutter's takes a `Design` prefix, as `DesignTypography` and `DesignParagraph`
  do. Its parameter keeps the panel's name, as in `typography:` and `paragraph:`.
- Both library entry points export by `show`. `rendering.dart` holds the render objects, the drawing extensions and
  the font readers they use. `test/public_api_test.dart` records both export lists.

## What doesn't

- Anything only an editor needs (listing a font's styles for a picker, feature coverage): the studio's
  `design_studio_kit`.
- A document model, selection, panels, a clipboard or file format, code generation: the studio's `studio_*` packages.
- A deprecated alias or an old name kept for compatibility. `DesignText.textScaler`, `semanticsLabel`, and
  `onLinkTap` are the opt-in exceptions to using the Design panel's arguments.

## Shapes

New shape widgets extend the package's `DesignShape` and supply a geometry. `RenderDesignShape` owns layout,
paints and appearance updates. The rectangle's corners, side weights and width-profile start live in its
geometry files. `EllipseGeometry` builds the ellipse's curves, arc ends and ring, and uses coverage for glass.
It also supplies the resized shadow outline and the contour used for stroke coverage.
The line draws its band and caps through `LineGeometry`. Its stroke coverage supplies the mask for effects
and extends the background blur capture past its zero-height layout box. Blur exports use a separate
sampling rectangle and resolve four shifted grids. The paint plan shares edge coverage with the stroke.
Frames use rectangular geometry for their own fill, stroke and clip.

The public outline and paint contracts are documented in [Rendering notes](doc/rendering.md#shapes).

## `DesignFrame`

- A frame is always a frame, even with no layers; it is never drawn as a rectangle.
- It lays its layers out in its own render object, `RenderDesignFrame`, by the design tool's rules
  (`layOutAutoLayout`, `layOutGrid`), never with `Row`, `Column` or `Stack`. Hugging lays the layers out, then sizes
  the frame around them. Layout uses Flutter's dry measurements on direct children, including wrappers, and reads
  additional content metrics for boxes whose authored size differs from what their lines need.
- Drawing a frame (its clip, the effects cast from its content, compositing its layers) lives here, as all of the
  layer's drawing does.
- Backdrops cross app wrappers that use `RenderObjectWithChildMixin`, such as `Padding`. A multi-child box such as
  `Column` stops the handoff even when it holds one child.
- `AutoLayout`, `GridLayout`, `FrameChild` and `DesignFrame` take the panel's labels as rectangles and texts do:
  Direction, Gap, Auto spacing, Alignment, Horizontal and Vertical resizing (`Resizing`),
  Clip content, Ignore auto layout, Column span.

## Where things are (`lib/src`)

Read only the area the change is in.

| Area              | Files                                                                                                 |
|-------------------|-------------------------------------------------------------------------------------------------------|
| The widgets       | `design_rectangle`, `design_text`, `design_frame`, `design_widgets_loading` (`DesignWidgets.load`)    |
| Their values      | `text_resizing`, `appearance`, `fill`, `image_fill`, `stroke`, `stroke_width_profile`, `dart_literal` |
|                   | `effect`, `effect_texture`, `corner_radius`, `typography`, `paragraph`, `type_details`                |
|                   | `styled_text_segment`, `open_type_feature`, `hex_color`                                               |
| Shapes            | `design_shape`, `shape_geometry`, `render_design_shape`, `shape_paint_plan`, `sided_outline`          |
| Ellipses          | `design_ellipse`, `ellipse_geometry`, `ellipse_arc`, `VectorAppearance`                               |
| Lines             | `design_line`, `line_geometry`, `line_stroke`, `line_cap`                                             |
| Rectangles        | `render_design_rectangle`, `rectangle_geometry`, `rectangle_corner_path`, `rectangle_width_band`      |
|                   | `rectangle_stroke_sides`, `corner_path` (exports `cornerPath`)                                        |
| Fills and strokes | `paints`, `stroke_rendering`, `stroke_painting`, `stroke_dashes`, `stroke_profile_band`               |
| Pattern fills     | `pattern_fill`, `pattern_resources`, `pattern_tiles`, `shaders/pattern_paint.frag`                    |
| Image painting    | `image_placement`, `image_resources`, `image_sampling`, `image_thumbnail`, `shaders/image_paint.frag` |
| Effects and blend | `effect_plan`, `effect_reach`, `shadow_painting`, `blur_quality`, `pixel_grid`, `effect_drawing`      |
|                   | `glass_drawing`, `glass_height_map_drawing`, `noise_drawing`, `texture_drawing`, `shader_uniforms`    |
|                   | `backdrop_handoff`, `backdrop_painter`, `backdrop_effects`, `design_backdrop`, `design_blend`         |
|                   | `blend_drawing`, `captured_paint`, `content_effects`, `layer_composite`, `layer_wrapper`              |
|                   | `draw_commands`, `offscreen_picture`, `design_shaders`, `noise_coefficients`, `awaited_resource`      |
|                   | `render_work_counts`, `paint_version`, `kept_step_paintings`, `backdrop_paint_scope`                  |
| Frames and layout | `design_frame`, `frame_child`, `render_design_frame`, `frame_measuring`, `frame_mixing`               |
|                   | `frame_parent_data`, `frame_backdrop`, `box_content`, `auto_layout_axes`, `grid_layout`               |
|                   | `frame_given_size`                                                                                    |
| Layout values     | `auto_layout`, `layout_constraints`, `layout_sizing`                                                  |
| Text              | `render_design_text`, `drawn_text`, the typesetter in `text_*.dart`, `decoration_shapes`              |
|                   | `paragraph_breaks`, `list_markers`, `placed_glyph`, `emoji_sequence`, `synthesized_position`          |
| Fonts             | `design_fonts`, `font_registry`, `design_font_scope`, `loaded_font`, `font_*.dart`                    |
|                   | `open_type_tables`, `opentype_layout`                                                                 |
|                   | `character_map`, `item_variation_store`, `glyph_variations`, `variable_font_axes`                     |
|                   | `glyph_outline_source`, `outline_sink`, `glyf_outlines`, `cff_outlines`                               |
| Indic shaping     | `font_indic_data`, `font_indic_normalization`, `font_indic_syllables`, `font_indic_reordering`        |
|                   | `font_indic_shaping`, `font_khmer_shaping`, `font_shaping_glyph`                                      |
| Text values       | `letter_case`, `number_style`, `code_point_at`                                                        |

Image placement and capture readiness are public through `ImageFillRendering.placementIn` and
`paintAwaitingImages` in `rendering.dart`. They use the geometry and image resources of the regular paint path.
`ImagePaints` owns providers and placement shaders for the paint plans. `PaintedSilhouette` in `shadow_painting`
casts shadows from the alpha of the picture. Inner shadow exports include the blur's sampling area around the
clipped output.

`RenderWorkCounts` counts work in debug builds for tests to read: a frame's layouts, dry layouts, builds of steps
and transform layers made, a shape's plans, stroke commands and fill paints, a text's layouts, boxes, typesets and
paint plans, provider resolutions, worker image inspections, image paints and shaders, offscreen pictures and walks
to the root. Glass has separate counters for backdrop captures, frost passes and height maps.
`TextWorkCounts` counts a typeset's own work, which
`RenderDesignText.debugWorkCounts` shows. `test/benchmark/work_counts_test.dart` asserts exact counts for its
scenes: a change that lowers one lowers its number there, and none may rise.

A frame keeps what a glass, a background blur or a mixed layer painted while all it read stays the same
(`KeptStepPaintings`, the key in `FrameMixing._paintedFrom`). A render object that uses `KeepsPaintVersion`
must mark itself for painting whenever its drawing changes. The frame keys placement, clipping and its whole
transform to the view. See
[what is kept between paints](doc/rendering.md#what-is-kept-between-paints-and-what-throws-it-away).
Each property of a render object has a case in `test/src/render_object_updates_test.dart`, with one under a glass
where it changes what the glass reads.

`LayerBackdrops` carries the painters that leave out glass, background blur, or both. A glass inside a frame
reads the frame's fill and background blur with lower glasses left out. A background blur inside reads the frame's
fill and glass with lower background blurs left out, including the frame's own. An unfilled frame masks its
blur to its layers' coverage.
Text glass uses a packed height map, a separate bevel and the glyph coverage. The renderer reuses these maps
when a backdrop changes. Outside strokes expand the composite mask and emoji artwork supplies its alpha.
The capture, sampling and blending stay in the effect helpers shared by the two text paint routes.

To learn where one glyph starts, ask `GlyphPositions.startOf`, not `boxes`: the engine goes through every line of
the paragraph for a range's boxes, so a loop of `boxes` over glyphs takes a long text a time that grows with the
square of its length. `TextAdvances` finds the glyph boundaries of a line through `_RoundedClusters`, without a
walk through the whole text.

`DesignText.toRenderObject` creates a render object from the widget for layout outside the widget tree.
Use the RenderBox dry-layout and dry-baseline methods for the detached render object's box and baseline.

`rendering.dart` exports the text readers and their values. `DrawnText`, `DrawnTextLine`, and `DrawnLetterStyle`
live in `drawn_text`, `DrawnTextGlyph` in `placed_glyph`, and `MarkerGlyph` in `list_markers`.
`TextGlyphs` in `text_glyphs` takes a `TextGlyphDraw` from `text_parts`.

`FontFace` in `open_type_tables.dart` reads one table directory for each loaded face. Its variants share that
directory, and `rendering.dart` exposes it for custom renderers.
`FontShaper` takes OpenType tags. `TypeDetails.featureTags` converts widget typography settings, and
`ShapingPlan` keeps the substitution stages and the script-specific engine decisions.
The parts `font_arabic_joining.dart` and `font_positioning.dart` hold the Arabic joining forms and OpenType
positioning. `font_mark_normalization.dart` uses `font_unicode_marks.dart` for decomposition and combining classes.
`font_fallback_mark_positions.dart` uses the glyph bounds when the required positioning table is missing.
`font_indic_normalization.dart` provides the syllabic shapers' decomposition and ordering.
`font_indic_syllables.dart`, `font_indic_reordering.dart` and `font_indic_shaping.dart` implement the
version-two Indic stages. `font_khmer_shaping.dart` has Khmer's grammar, reordering and features. The
shapers share `font_indic_data.dart` and the buffer state in `font_shaping_glyph.dart`.
`TextShapeCache` shares a run's shape and its pairs' default kernings across line layouts and adds its
lookup work to `TextWorkCounts`.
`FontRegistry` owns font registration, fallback lookup and emoji images. `DesignFonts.registry` is the default,
and `DesignFontScope` supplies a different registry to its descendant texts.
`FontRegistry.emojiFamily` selects a platform or registered font for that registry's image glyphs.
`DesignFonts.emojiFamily` forwards to the default registry. A change clears the registry's images and
invalidates its emoji layouts.

`layOutAutoLayout` in `auto_layout_axes.dart` and `layOutGrid` in `grid_layout.dart` are pure layout functions.
`RenderDesignFrame` takes `designWidth` and `designHeight`. A null dimension uses the hugged size as the baseline.

## Rules of the code

- A class nothing extends is a `final class`; closed sets are `sealed` or enums with exhaustive switches.
- Value classes are immutable, with `==`, `hashCode` and plain named arguments on `copyWith`. An omitted field
  keeps its value. Fields in the class's `clear:` set return to their default or inherited value.
- Comments only where the code is hard to follow. No skipped tests.
- Keep each function in `lib/src` at 80 lines or fewer. Name the steps when splitting a calculation, and preserve
  the operations and their order.
- Every package it uses at its newest version; Dart `^3.13.7`; `package:material_ui`, never
  `package:flutter/material.dart`.
- Notes for users go under `## Unreleased` in `CHANGELOG.md`: short, one line for each notable change, with
  migrations under **Breaking**. A released version's section stays exactly as released, and `version:` in
  `pubspec.yaml` changes only at a release. The `README.md` documents every public argument.
- The web is supported through WebAssembly (`flutter build web --wasm`) only. The JavaScript build's engine bugs
  get no workarounds here.
- Tests store no images: no reference pictures, nothing exported from a design tool. They check values, and pixels
  computed in the test itself.

## Tests: run only what the change needs

- **While working**: the test files of the area, by path: `flutter test -j 2 test/src/stroke_test.dart`.
  A file's tests are named after it (`stroke.dart` → `stroke_test.dart`, `stroke_dashes_test.dart`).
- Shaping tests read their reference numbers with `tool/reference_shape.sh <font file> <text> [hb-shape options]`.
  The outline tests keep their source-character indices and 1,024-unit positions in
  `test/reference/indic_text_grid.json`. The fixture records the options and both rounding adjustments.
  The glyphs, clusters, advances and offsets are typed into the tests by hand.
- Regenerate an equality fixture with `dart tool/indic_reference.dart <script>` from this package. The script
  is one of `devanagari`, `bengali`, `gujarati`, `tamil`, `telugu`, `kannada`, `malayalam` or `khmer`. The tool
  uses the installed HarfBuzz CLI and records its version, the font's SHA-1 and the shaping options.
- Regenerate the mark-order reference with `dart tool/marks_reference.dart`. To reproduce the data part
  `lib/src/font_unicode_marks.dart`, run `perl tool/marks_unicode.pl <HarfBuzz 14.3.1 source directory>/src`.
  It reads the source table's Unicode 17 combining classes and the local Perl's canonical decompositions.
- **When the change is done**: `flutter test -j 2` here. The proof that it still draws as the design tool does is in
  the studio: there `dart tool/affected_tests.dart` runs, for a change here, this package's tests, `studio_rendering`
  and the layer cases, not every studio package.
- `test/flutter_test_config.dart` enables leak tracking for the package's tests.
- `make check` runs format, analysis, tests, Dartdoc and the publish dry run before pushing.
