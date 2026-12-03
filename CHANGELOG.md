## 0.2.0

* `DesignEllipse`: ellipses, arcs and rings, set by Start, Sweep and Ratio.
* `DesignLine`: a line with its own end caps: round, square, and line, triangle, circle and diamond arrows.
* `DesignFrame` and `DesignGroup`: frames with fills, strokes, effects and clipping; auto layout with wrap, hugging
  and baseline alignment; grids; constraints.
* Fills: angular and diamond gradients, images (Fill, Fit, Crop, Tile, rotation and adjustments) and patterns, in
  shapes, frames, text and strokes.
* Strokes: dashes, joins, per-side weights and width profiles.
* Effects: background blur, glass, noise and texture; uniform or progressive layer and background blurs.
* Blend modes on layers and paints, including Plus darker and Soft light.
* Text: styled segments, lists, paragraph spacing and indents, underline styles, OpenType features, variable fonts,
  truncation with a line limit, emoji, and shaping for Arabic, Indic scripts, Khmer and Thai.
* `DesignText`: `textScaler`, `semanticsLabel` and `onLinkTap` for accessibility and links.
* `DesignWidgets.load()` loads the fonts and shaders in one call; `FontRegistry` with `DesignFontScope` gives a
  subtree its own fonts.
* Web through WebAssembly (`flutter build web --wasm`).
* `rendering.dart` exposes the render objects, shape geometry, glyph drawing and paint plans for custom renderers.

### Breaking

* Widgets take `width` and `height` directly. `Layout`, `ShapeLayout` and `FrameLayout` are gone; `DesignText` sizes
  through `resizing` (`TextResizing`).
* Arguments and values take the design panel's names, such as `AutoLayout.gap`, `leftPadding`, `TextCase.uppercase`,
  `VerticalTextAlign.middle` and `UnderlineDetails`.
* Shadows take `x` and `y` and default to Y 4, blur 4 and black at 25%.
* Blurs are `Blur.uniform` or `Blur.progressive`. Glass and noise amounts are percentages.
* Helpers for custom renderers moved from `design_widgets.dart` to `rendering.dart`.
* `DesignFonts.reset()` gives way to a `FontRegistry` with `DesignFontScope`.

## 0.1.0

* Initial release.
* `DesignRectangle`: a rectangle with a size, corner radius and smoothing, stacked fills, a stroke inside, centered
  on or outside its edge, and effects.
* `DesignText`: text in a font named by the names inside its file, with line height, letter spacing, alignment,
  auto width, auto height or fixed size, and vertical trim; the same fills, stroke and effects as a rectangle.
* Fills: solid colors, and linear and radial gradients placed by handles.
* Effects: drop and inner shadows, and layer blurs, uniform or progressive from one handle to another.
* Appearance: layer opacity for rectangles and texts, and a rectangle's blend mode: pass through, normal or
  multiply.
* `DesignFonts`: reads the app's fonts once, so `FontName('Inter', 'Black')` finds its file. A file that isn't a
  font is skipped, and `problemWith` names it when a font can't be found.
* `package:design_widgets/rendering.dart`: the render objects, plans and paints, for render objects of an app's own
  that must draw as these widgets do.
