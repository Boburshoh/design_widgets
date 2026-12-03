# Rendering notes

[Back to the design_widgets README](../README.md)

## Public rendering API

`package:design_widgets/rendering.dart` exposes the render objects, drawing helpers and font readers.
`RenderDesignText` uses `TextPaintPlan`. A custom render object can use that plan to paint text from outlines.
A render object that draws with the shaders mixes in `AwaitsDesignResources` and paints through
`paintAwaiting`, so the framework draws it again once the shaders load. `layOutAutoLayout` and `layOutGrid`
are the pure layout functions `RenderDesignFrame` uses. A custom layout can call them without creating widgets.

Auto layout settings, constraints and shared sizing modes live in value files independent of the frame widget.
`AutoLayoutPlace.widthSet` and `heightSet` report which dimensions auto layout set. The grid result exposes
`columnSizes`, `rowSizes` and `turnedOver` for callers that need the resolved tracks and orientation.
Set `RenderDesignFrame.designWidth` and `designHeight` to the frame's own dimensions. On a side it hugs, a
dimension is the frame's size where its layers give it none and the size its layers outside the flow were placed
against; a null one is 0 for the first and the laid-out size for the second.
Auto layout keeps each item's room, sizing and rewrap result together while it settles the lines.
Frame measurement adapts render-box sizes and baselines to the layout engines. Frame mixing traverses the drawing
order, including children of pass-through frames. The render object places the measured children, keeps their
clip and transform layers, and manages hit testing: a frame that doesn't clip passes a tap to a layer drawn past
its box, and one that clips takes none for its layers where its corners cut them off.
`RenderDesignFrame` answers `getDistanceToBaseline` and `getDryBaseline` with its auto layout's first baseline, a
text's where its letters are drawn; without an auto layout it has no baseline.
Effects, shapes and text share one path for backdrop painting and one filter pipeline for canvas drawings and
composited child layers. Content effects filter the child's drawing, layer composites apply its opacity and blend
mode, and the frame supplies backdrops to its layers. Backdrop and blend captures use the render view's device
pixel ratio, and so do the grids of a noise, a texture and a blur. A render object that draws at those pixels takes
`reportedPixelRatio`: its widget hands it `MediaQuery.maybeDevicePixelRatioOf(context)` when it creates and updates
it. The value is only a signal. When it changes, the render object draws again at its view's own ratio, as when a
window moves to another screen. A widget of an app's own does the same for a `RenderDesignShape` it creates.
Glass-free draws carry that setting into nested captures, and a frame reached by one is painted there without its
glasses, apart from the layer it keeps for the screen. Text paint plans take the current blur quality and
backdrop as arguments. The optional `TextPaintPlan.paint` callback `textureOrigin` supplies the outer frame's
origin in paint coordinates when a textured drop shadow is drawn separately.
After layout, `RenderDesignText.drawn` returns a `DrawnText` for the current layout. Its `linesIn` returns
`DrawnTextLine` values. `glyphsIn` and `ellipsisIn` return `DrawnTextGlyph` values with the glyph ID, its
character offset and its baseline start. `markersIn` returns `MarkerGlyph` values with a glyph ID and baseline
start. `letterStyleAt(character)` returns the run's `DrawnLetterStyle`, and `letterStyleAt()` gives the base style.
`emojiPointsAt(character)` returns the normalized Unicode sequence for an image glyph when present.
Characters, carets and selections use UTF-16 code-unit offsets. A dry layout leaves the drawn text unchanged.
`RenderDesignText` answers box and baseline queries through Flutter's `getDryLayout` and `getDryBaseline`.
A frame reads those queries on its immediate child so Flutter can invalidate the frame's layout when the child's
content changes.

`FontLigatures.rangesIn` returns UTF-16 ranges as `TextRange` values from `dart:ui`.
`FontAxis` and `FontInstance` compare by value.

`DesignShaders.load()` loads the drawing resources. `LoadedFontReading` gives a renderer the loaded file,
its bytes, glyph outlines, shaping and ligatures, and lets it select a position on a variable face's axes.
`RenderDesignText.fonts` selects the font registry for layout, fallback faces and emoji images. It defaults to
`DesignFonts.registry`, and `DesignText` supplies the nearest `DesignFontScope` when there is one.
For detached layout, create the render object with `text.toRenderObject(fonts: registry)`. Omit the registry to
use `DesignFonts.registry`.
`LoadedFontReading.face` is the table directory shared by all variants of a loaded face. To read an unregistered
file, open a `FontFace` with `FontFace.read(bytes, index:)` and pass it to `FontFile.read`, `FontOutlines.read`,
`FontLigatures.read`, or `FontShaper.read`. `FontFile.readFrom` reads the metadata for every face from a ranged
source, and `FontFace.readFrom` opens the directories without loading the tables.
`FontShaper.shape(text, features: {'frac': true})` enables the font's fraction substitution. Set a tag to
`false` to turn off a default feature. Pass OpenType `script` and `language` tags to select their lookup lists.
`TypeDetails.featureTags(letterCase:)` converts widget typography settings to the map the shaper takes.

`TextGlyphs` reports `hasIntrinsicColors`, its `outlineGlyphs`, and its `imageGlyphs` (null when there are none).
`draw(canvas, drawing)` takes a `TextGlyphDraw` with `key`, `paint`, and `at` for the origin. Its optional
`dashes` and `stroke` set the stroke geometry. `decorationColor` restricts a decoration draw to that color.
`images` chooses the original image (`.artwork`), artwork with hardened alpha (`.hardAlpha`), or a square
box in the supplied paint (`.boxes`). The draw's `key` identifies cached work.
`boundsOf(stroke:, parts:)` returns the selected geometry's local bounds, including the stroke's outer band.
`TextParts.letterOutlines` selects letters, list markers and ellipses without decoration; `.decoration` selects
decorations alone, `.letters` includes decorations using the letters' fill, and `.all` selects both.
`emojiAscent` and `emojiDescent`, also exported here, give the image glyph's shares above and below its baseline.

`OutlinePieces.fromGlyph(outlines, glyph, scale:, at:)` collects a font glyph's exact segments in drawing coordinates.
Its `contours` feed dashes; `profileContours` gives `ProfileContour` records with `points`, curve-chord flags
`curved`, and `closed`, retaining the original starts and directions.

`profiledGlyphs(glyphs, stroke, decorations: polygons)` takes each glyph's contour records, profiles its first
contour and keeps its later contours uniform. Its optional decoration polygons run clockwise from their first point.
A `TextGlyphs.draw` implementation receives the `stroke` geometry with a stroking paint. It fills the
computed profile band with that paint's color, shader and blend mode. `TextPaintPlan` cuts Inside and
Outside bands to the corresponding side of the letters.

## Shapes

`RenderDesignRectangle` builds on `RenderDesignShape<ShapeAppearance>`. The base takes the kind's typed
`appearance` at construction. Changes to opacity or blend mode keep its geometry and paint plan.
Call `shapeChanged()` when a geometry setting outside the appearance changes.

`ShapeWidget.geometryIn(box)` supplies the geometry directly from a widget, along with its `appearance`,
`fill`, `stroke` and `effects`. Include `ShapeGeometry.outlineVertices` when measuring a sampled path
after transforming it, so sharp corners count at their exact positions.

`ShapeGeometry.fillRegions` supplies the paths a fill covers, each with its own winding rule. Their union
is `closedOutline`. `strokeContours` supplies the paths the stroke follows, joined as `closedStrokeOutline`
and `openOutline`. The geometry supplies the ordered pieces a dash pattern fits and the direction used for
its width profile.

The ellipse builds both outlines from its cubic arcs. A full ring reverses its inner contour to preserve the
hole. For an arc, the tangent turns at the straight ends determine how much of each adjoining edge the corner
uses. Dash fitting follows the outline pieces in reverse. A width profile runs from the start of the outer
contour, with the full ring's inner contour at uniform width.

A `ShapeContour` carries `path`, `closed`, `startPoint` and `endPoint`. The line provides a zero-height
layout box. Its open band uses the measured distance before each cap as the dash fitting length, and the
band's coverage gives the effect mask. The line's background blur uses a sampling rectangle based on
its segment and weight. A frame supplies source layers overlapping the painted bounds. When matching
inset caps meet at the half-weight insets, the band is empty.

`ShapeGeometry.outlineAt` supplies a shadow's spread outline. Ellipses build it in the resized box with
the adjusted corner radius. The paint plan uses the original contour's offset for a fill under an opaque
stroke and for the stroke's silhouette at zero spread.
`OutlineShadows` keeps the same inner-shadow list for the outline and picture-coverage paths. It leaves
out a shadow at zero offset and blur when spread is zero or negative.

A `ShapeGeometry` can supply a `RoundedBoxGeometry` through `roundedBox`. Its `cornerRadius` gives the
specified radii. Its fitted corners and optional clip draw analytic glass, including smoothed corners.
`roundedBoxAt(distance)` gives an exact rounded box where strokes and shadow bounds can use it.
Other closed shapes paint glass using the outline as coverage for the height map shared with text.
When a shape offers `sidedOutline`, its `SidedOutline` moves each edge by its own `SideOffsets`. The paint
plan asks it how smoothed corners meet an uneven stroke.

`shapePaintsNothing` describes what the shape's fills, stroke, glass and opacity allow it to draw. The render
object also checks picture availability while painting.

## Frames and effects

### The files, and what each may import

`test/import_graph_test.dart` lists every file of `lib/src` in a layer; a file imports only its own layer and
those before it, with no exception. In order: values and common utilities; the layout engines and a frame child's
data (`auto_layout_axes`, `grid_layout`, `frame_parent_data`, `box_content`); painting helpers and geometry
(`pixel_grid`, `blend_drawing`, `backdrop_paint_scope`, `layer_wrapper`, `paint_version`, `kept_step_paintings`);
effects and compositing (`backdrop_handoff`, `content_effects`, `frame_backdrop`, `layer_composite`,
`glass_drawing`, `shadow_painting`); shapes; the text branch, from fonts up to `render_design_text`; frames
(`frame_measuring`, `frame_mixing`, `render_design_frame`); the widgets. Frames and text are two branches that
never import each other: a frame knows a text only as a `BoxContent`, and `frame_given_size`, which names both,
is a widget-layer file.

### How a frame measures a child

`FrameMeasuring` turns render boxes into the items `layOutAutoLayout` and `layOutGrid` take. A child is measured
at its own size with `getDryLayout`, a text at another width through `ReflowsAtWidth`, and a text's content
through `BoxContent` (`contentWidth`, `contentHeightAt`). A frame inside a frame is asked two more questions, as
`FrameMeasurementSource`: its size hugging its layers across (`sizeHuggingAcross`) and its first baseline
(`firstBaselineAt`). It keeps each answer by what was asked until it is marked for layout, since the frame above
asks the same in every pass of its own layout; a text keeps its content's width and heights the same way.

A width or height given on a side a frame hugs is read for two things only: the frame's size where its layers
give it none, and the size its layers outside the flow were placed against. `hugTakesGivenLength` and
`gridHugTakesGivenLength` are that rule for the engines, and `DesignFrame.readsSize` answers it for a widget.

### How what is below a layer is handed to it

A frame draws its fills, its layers and its strokes as a list of steps (`FrameMixing.steps`), a frame or group
that passes through taken apart into its own. The list is kept until a layer is added, removed or moved, or one
says it mixes otherwise (`BackdropsOwnChildren.mixingChanged`). When a step reads what is below it, the frame
paints all its steps into a drawing away from the screen (`DrawingSoFar`): a layer that draws what is below it
(`RenderDesignBackdropped`: a background blur, a glass) is handed a picture of that drawing over its box and its
reach while it paints. A Plus darker or Soft light layer is mixed with it by a shader. A glass reads a drawing
with lower glasses left out, and a background blur reads one with lower background blurs left out. When a lower
effect has to be omitted, the frame replays the necessary steps with the omission in their painting context.
A replay can leave out both effects when a reader in it needs the other omitted too.

A shape paints its fills over its glass at their own opacity. A frame's background slot paints the
same fills at the same opacity, both over the frame's glass and in the backdrop read by its children.
For background blur exports, rectangular shapes, frames and stroke surfaces use `background_blur_sampling.dart`.
It limits taps to the layer's sampling rectangle and weights them by distance in two local directions.
Four shifted samples resolve at output pixels. The effect coverage clips the sampled result. The screen
path uses the canvas blur. A frame feeding Glass retains the Gaussian pass for that composite.
A line without other content filters shares one coverage mask between the blur and its stroke.

Text draws background blur, glass and fills in the same order as a shape. Its mask follows the glyphs, emoji
alpha and visible stroke. Its height and bevel use the letter outlines and the emoji layout boxes. The depth
profile uses a packed two-pass blur. The separate bevel and mask captures place four positions in four tiles,
with a downsampled blur for the bevel. The rim uses the frame's rotation and the covered samples. The renderer
passes its `glassHeightMaps` cache into the plan so a changed backdrop can reuse these maps while coverage and
the grid stay the same. An app's own render object does the same with what `rendering.dart` exports: it mixes in
`DrawsDesignBackdrop`, keeps a `GlassHeightMapCache`, answers its reach with `heightMapGlassReach`, asks
`omittedBackdropEffectsIn` which effects the current drawing leaves out, and asks `textRunsDrawGlass` whether
its runs draw a glass at all.

A frame or group kept together by a fade, a blend or an effect on its layers is one step of the frame above.
When one of its own layers draws what is below it, the frame above hands the kept frame its drawing so far, and
the kept frame hands each such layer its own drawing over the appropriate version of what lies below.
`LayerBackdrops` carries the requested versions through wrappers. `RenderFrameBackdrop` records the frame's
background blur for an inner glass and its glass for an inner background blur. Both readers still get the
frame's fill. An unfilled frame clips its blur by the coverage of its layers.

A frame handed its backdrop this way and the fade holding it paint whenever the frame above does. A frame that
casts a drop shadow from its layers captures them, casts the shadow, and captures them again over it, so a glass
draws its frame's own shadow. The framework services pending paints of an app's `RepaintBoundary` into the
boundary's own layer. The preparation scope tells a frame inside it to draw its layers directly when it takes a
backdrop from above. The frame above supplies the backdrop when it paints through the boundary for the screen.

An unfilled frame passes its corners to the content effects. The cutout of its shadows is the frame's box as it
is laid out, whatever size it was given.

### What is kept between paints, and what throws it away

| Kept | By | Until |
|---|---|---|
| a shape's geometry | the shape | its shape or its size changes |
| a shape's paint plan | the shape | its geometry, stroke settings, effects, pixel sampling or picture resources change |
| glass height, bevel and coverage maps | shapes and text using coverage | the coverage or sampling grid changes, the glass is removed, or the renderer detaches |
| a text's typeset, and its layouts by width | the text | its string, typography or fonts change |
| a text's content width and heights | the text | it is marked for layout |
| a picture's stream | layers sharing a provider and image configuration | the last layer releases it, or an animated stream delivers its first frame |
| a decoded picture and its reduced texture | the same layers | the last layer releases it, or the stream delivers a replacement frame |
| a picture's placement shader | the render object that paints it | its picture, placement, filters, box or output pixel axes change, or the paint is removed |
| a frame's steps | the frame | a layout, or a layer says it mixes otherwise |
| a frame's hugging sizes and baselines | the frame | it is marked for layout |
| a turned layer's transform layer | the frame | the layer is removed, or the steps are made again |
| what a glass, a background blur or a mixed layer painted | the frame | anything it was painted from changes |

The frame keeps the layers a reader painted into, along with its local capture bounds, the frame's placement
and clipping, and the whole transform from the frame to the view. A repaint boundary records in its own
coordinates. The render tree gives it the coming position, including turns and fractional scroll offsets,
before ancestors paint their layers.

The key tracks the reader and earlier layers by the number of times they were marked for painting
(`KeepsPaintVersion`). The frame checks lower layers in reverse paint order. When a layer draws into
an area being read and itself reads what's below it, the frame adds that layer's read area. The read areas
are tracked separately, and both read areas and paint bounds round outward to whole screen pixels. A
known drawing can be left out when it misses every read area. A text's bounds include overflowing glyphs,
stroke and effects. A frame's known bounds include its fills, strokes, effects and unclipped layers,
including any drawing that extends past a wrapper's box. Drawings of unknown reach stay in the dependency
check. If a read area's screen pixels are unknown, the frame includes every remaining lower layer.
When every input stays the same, the frame puts back the kept layers without taking a picture. The frame
draws anew when it cannot track a dependency's paints, when a glass lies over another glass, or when the
frame above hands it a backdrop.

A frame that captures its own backdrop is a repaint boundary. A frame that receives a backdrop is painted with
the frame supplying it. The handoff from a frame or a `DesignBackdrop` through app widgets follows render objects
that use `RenderObjectWithChildMixin`. A multi-child render object, such as a `Column`'s, stops the handoff even
when it holds one child.

A repaint boundary of the package's (a fading group or a frame mixing its own layers) tells the frame when
it paints again. An app's boundary under a reader makes the frame repaint on every scheduled frame. The same
applies to a reader painted through an app's boundary in a group that passes through. Flutter services pending
paints of that boundary in its own layer, so changes can schedule another frame. The visible drawing is made
with the backdrop handed over by the frame.

### Image fills

The widgets use Flutter's `createLocalImageConfiguration` to resolve pictures from the local asset bundle,
locale and device pixel ratio. Layers share one `ImageStream` for equal providers and configurations. An
`AwaitsDesignResources` paint subscribes to arrivals and leaves the image fill transparent while it waits.
Arrival or replacement marks the layer for paint, and the next paint refreshes the shader and any commands
that used the old picture. Animated streams are released after the first delivered frame. The last layer
using a picture releases the stream listener and decoded textures. A load error is reported through Flutter.
Once Flutter reads back the decoded pixels, a single `compute` job scans their alpha and builds the reduced
bytes when either side exceeds 512 pixels. The job runs in a worker isolate at every picture size on native
platforms and on the current isolate on the web. The render isolate creates the reduced texture from those bytes.

`FillRendering.shows` reads the fill value, so a picture fill shows at opacity above zero regardless of its load
state. The paint path separately checks whether the picture is available.
An offscreen capture can call `paintAwaitingImages` from `rendering.dart` with its synchronous paint callback.
It waits for the pending pictures used by the paint and reports whether to paint again. A caller that knows
which providers can finish supplies `canLoad`, which can return a bool or a future of one. Normal paint
invalidations refresh the drawing as those resources arrive.
`ImageFillRendering.placementIn` returns the same picture-to-layer geometry for a source at one unit per pixel.
`ImagePaints` supplies the resolved picture when the render objects call the shared `paintFor`; the standalone
helper needs that paint scope to draw images. A picture's shader samples sixteen nearest texels for each
output pixel. A sufficiently small placement of a large picture uses the reduced texture. Zero-valued
adjustments skip the color operations, and a change to nonzero paint opacity reuses the shader.

When a shape's fill leaves part of its outline clear, `PaintedSilhouette` keeps the painted picture's alpha for
drop and inner shadows. Before blurring an inner shadow in an export, the capture includes pixels of its shifted
mask beyond the output bounds. The result is clipped back to the original coverage after the blur.

### Pattern fills

A pattern mounts a source widget in a paint-only child slot. The source lays out independently to its own box.
The recorder keeps the source's painted reach, including the part beyond that box. The nominal source box sets
the period. A transformed source uses the projected box. The recorded source becomes a tile at the receiving
layer's pixel grid. Enlarged tiles raise the source capture density, within the snapshot's size budget.
Fractional periods use a finer cell and sample an output pixel's footprint. A shape's fill uses its layer box
and constrains samples at its edges to that box. A stroke uses its band before it is cut to the stroke's side.
Text uses its unsnapped vector outlines and decorations for placement. Its stroke uses the actual reach of
the uncut band, including joins. Patterned outlines resolve sixteen coverage samples per pixel. Image glyphs
draw their own artwork at the output resolution. Independent text runs keep their own source slots and align
their fills to their own outlines. Shadow and backdrop masks use the coverage from the repeated tile.

The source snapshot is replaced when its drawing or pixel grid changes. A separately repainted boundary in the
source tree can update its retained offscreen layers, and a changed recording invalidates the tile. Changes to
scale, tile type or spacing rebuild the repeat cell. The snapshot is reused when those settings use the same
capture grid. Alignment moves the cell origin.
Moving a shape keeps its snapshot and its repeat cell. The pattern tile counter counts source snapshots.

### What the counts count

In debug builds `debugRenderWorkCounts` (`RenderWorkCounts`) counts: a frame's layouts, its dry layouts, the lists
of steps it builds and the transform layers it makes; a shape's plans, geometries, stroke commands and fill
paints; a text's layouts, boxes, typesets and paint plans; offscreen pictures; walks to the root for the screen's
pixel and a texture's origin. The image counters track provider resolutions, worker inspections, paints made,
placement shaders made and released, and shaders that perform color adjustments. Neutral images add zero to the
adjustment count.
`RenderDesignText.debugWorkCounts` (`TextWorkCounts`) counts one typeset's engine
paragraphs, shaped runs, lookups, rounding passes, paths, layouts, glyph boundaries walked fitting lines, and the
questions asked of the engine for a range's boxes and for one glyph. `test/benchmark/work_counts_test.dart` holds
each to an exact number for its scenes: a glass drawn anew takes 14 offscreen pictures (what is below it, four
samples each captured and frosted twice, the glass), a mixed layer 3, and either none while what it reads stays.
Glass also counts its captures, frost passes and height maps separately. A text glass takes four captures and
eight frost passes when the backdrop changes, and builds a new height map when its coverage or pixel grid changes.

## Text layout and painting

1. `TextRuns` resolves the base style and segments into runs with fonts, OpenType features, casing, and
   metrics. Each run's scaled font size supplies an unset optical-size axis before synthesizing a superscript
   or subscript. `TextParagraphs` resolves paragraph styles, direction, indents, and list markers.
   Auto takes the first character for which `strongTextDirection` returns a direction, including the
   left-to-right and right-to-left marks.
   `TextHanging` resolves list markers' side and punctuation that extends past the line edges.
2. `TextPieces` describes the text the engine gets and maps its offsets back to the original text. The
   breaker measures that text and creates a new pieces value when it forces breaks. It returns an immutable
   `TextLineLayout` with line ranges, geometry, and truncation. Paragraph separators end right-to-left shaping
   runs in the measuring paragraph so advance errors cannot accumulate across paragraphs. Line fitting and
   alignment of unstretched right-to-left lines share rounded widths until the measuring paragraph changes.
   A left-aligned tracked right-to-left line uses its measured edge, including when the engine omits the
   leading half-spacing.
   Unstretched justified lines align their visible advances to the right edge. An artificial truncation
   break inside a joined word keeps the joining context in the measuring and placing paragraphs. The contextual
   advances determine the fitted and aligned width of the right-to-left prefix.
   `TextTypeset` keeps four recent layouts keyed by width, line limit, height limit, and vertical trim.
3. `FontShaper` decomposes graphemes where the font supplies their parts, stably sorts the marks by modified
   combining class and merges source clusters across each move. An available composite can join a mark with
   its starter across an intervening mark of lower class. Uncomposed marks of the same class block composition.
   Class zero breaks the ordering sequence. A combining grapheme joiner stays available through substitutions
   and positioning so it can constrain the lookups.
   In Arabic, the letter's joining type and its neighbors select the OpenType form. Transparent marks leave its
   joining state intact. Positioning applies the script's lookups and yields full advances and offsets in font
   units. If the required positioning table is missing, fallback positioning measures the outlines and stacks
   marks around their base. Compatible Arabic runs share their shape across fill changes. A fill change splits
   native Indic and Khmer shaping. Other ligatures spanning two fills give each side its own glyphs and advances.
   Auto width measures a split syllable from the advances of its drawn glyphs.
   `TextTypeset` caches shapes across widths. Line fitting keeps native syllables whole and reshapes other
   ligatures when a line break divides them.
   `TextAdvances` compares the rounded advances to the measuring paragraph's `GlyphPositions`. Justification
   shares extra room among spaces in visual order. A tracked right-to-left line keeps its trailing spaces
   outside the visible advances. `FontGlyphPositions` supplies each glyph's pen and places
   its outline using the font's offsets. Shaped clusters, advances and measured box directions determine
   when a glyph occupies the boxes of multiple letters. A neutral character or joining extender can share
   a right-to-left box direction while keeping its measuring advance.
   The caret and selection use the layout advance at each source character. The characters that compose a
   glyph divide its advance evenly, and a mark with no advance has both edges at the same pen.
   A caret before a letter follows that letter's direction, including inside a paragraph of the opposite
   direction. The ellipsis takes the place of the first hidden letter and moves toward the line's start until
   its ink fits. `TextGeometry` keeps placements, markers, ellipsis, decorations and outline paths for reuse
   across paints.
4. `TextPaintPlan` draws fills, strokes, shadows, and masks through `TextGlyphs`. The line geometry records
   whether to use outlines or the engine. Draw paragraphs are built on demand for engine lines and kept by
   paint, with each run retaining its own fill. Image glyphs use their cached bitmaps.
5. `RenderDesignText` retains its completed layout for paint, semantics, and `drawn`. Dry measurements
   use the same layout cache without changing the layout those readers see.

## Text outlines and image glyphs

- Flutter's text engine measures the letters. The renderer fills the font's own glyph outlines with ligatures,
  contextual alternates, Arabic joining forms and mark attachment. It reads TrueType, CFF and CFF2 outlines.
  Devanagari, Bengali, Gujarati, Tamil, Telugu, Kannada and Malayalam use their version-two Indic tags.
  Khmer uses its own syllable grammar and `khmr` lookups. The outlines advance from the line's measured pen
  in glyph order, with tracking after each glyph. Carets share rounded cluster advances.
  Flutter draws fonts without readable outlines, CFF `seac` glyphs, and TrueType composites positioned by
  matching points. Its shaper handles joining for Syriac, N'Ko, Mandaic, Mongolian, Adlam and Hanifi Rohingya
  and handles Gurmukhi, Odia, Sinhala and faces with only version-one Indic script tags.
  Each segment keeps its own fill when the engine draws it.
- Missing glyphs have the named face's missing-glyph advance rounded to the layout grid. A placeholder reserves
  that advance during measurement. The drawing retains its outline pipeline, leaving the missing glyphs blank.
- Tracking is applied between output glyphs, including positioned marks. A positioned zero-advance mark's paint
  origin rounds to a whole pixel while its layout keeps the fractional offset.
- Emoji absent from the text's own font are square image glyphs: one em wide, with a 0.93 em ascent and 0.07 em
  descent. Flags, joined emoji and skin tones stay one glyph. The own font's symbols retain their outlines even
  with a presentation selector. Set `FontRegistry.emojiFamily` or `DesignFonts.emojiFamily` to a platform
  family or the family of a font the app declares or adds. The default is Apple Color Emoji. The package
  bundles no emoji font. Other families use the glyph advance and line ascent and descent to fit the
  image in a 160 px square. Apple Color Emoji keeps its original crop. Images use mipmap sampling.
  They retain their own colors and accept Noise and shadows. Text strokes follow the surrounding outlines,
  which may reach into the image box. Each registry keeps up to 64 bitmaps, including hardened-alpha variants.
  It releases them on disposal, when the family changes or when a face of that family arrives.
- An inside stroke covers the fill to the letters' edge.
- A stroke and each shadow add one more draw of the same outlines.

## Noise and texture

Shapes and text pass their screen pixel size to the texture drawing grid, which samples displaced
color and coverage at that resolution.

The bundled `assets/noise_seed_coefficients.bin` stores the numbers that give Noise and Texture their grain
patterns for seeds 0–9999. Other seeds keep their value and use a single-precision sine calculation outside the
recorded range, so their patterns can vary between renderers.

Per-effect blends apply inside the layer unless its appearance passes them through to the backdrop.

## Handles from an SVG gradient

Divide the numbers below by the shape's width (x) and height (y).

**Linear**: `<linearGradient x1="…" y1="…" x2="…" y2="…">`

- `begin` = (`x1`, `y1`), `end` = (`x2`, `y2`)

**Radial**: `<radialGradient … gradientTransform="translate(cx cy) rotate(a) scale(rx ry)">`
(a single `scale(r)` means `rx = ry = r`)

- `center` = (`cx`, `cy`)
- `end` = (`cx + rx·cos a`, `cy + rx·sin a`)
- `width` = (`cx − ry·sin a`, `cy + ry·cos a`)

With `gradientTransform="matrix(a b c d e f)"` instead:

- `center` = (`e`, `f`), `end` = (`e + a`, `f + b`), `width` = (`e + c`, `f + d`)

For example, on a 300×100 shape, `translate(0 0) rotate(0) scale(300 100)`
gives `center (0, 0)`, `end (300, 0)` → `(1, 0)` and `width (0, 100)` →
`(0, 1)`.
