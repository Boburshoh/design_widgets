import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'effect.dart';
import 'fill.dart';
import 'font_name.dart';
import 'layout.dart';
import 'render_design_text.dart';
import 'stroke.dart';
import 'typography.dart';

/// A text with layered fill, stroke and effects, in a box that follows its letters as [layout] says.
/// Its font must be loaded by [DesignFonts.load] first; its size ignores the system text scale.
class DesignText extends LeafRenderObjectWidget {
  /// Creates a text of [text] in [fontName], painted from [fill], [stroke] and [effects].
  const DesignText(
    this.text, {
    super.key,
    required this.fontName,
    required this.fontSize,
    this.lineHeight = LineHeight.auto,
    this.letterSpacing = LetterSpacing.none,
    this.textAlignHorizontal = .left,
    this.layout = TextLayout.autoWidth,
    this.verticalTrim = .standard,
    this.appearance = const TextAppearance(),
    this.fill = const <Fill>[],
    this.stroke,
    this.effects = const <TextEffect>[],
  }) : assert(fontSize >= 0, 'fontSize must be >= 0');

  /// The text; lines break at `\n` and U+2028.
  final String text;

  /// The font, by the names inside its file.
  final FontName fontName;

  /// The font size, in logical pixels.
  final double fontSize;

  /// The distance from one baseline to the next.
  final LineHeight lineHeight;

  /// The space added between letters, not after a line's last one.
  final LetterSpacing letterSpacing;

  /// Where each line sits across the box.
  final HorizontalTextAlign textAlignHorizontal;

  /// Which sides of the box follow the text, and the sizes of those that don't.
  final TextLayout layout;

  /// How far the box reaches above the first line and below the last.
  final VerticalTrim verticalTrim;

  /// How the text looks as a whole: its opacity.
  final TextAppearance appearance;

  /// The fill layers, topmost first.
  final List<Fill> fill;

  /// The stroke around the letters, or `null` for none.
  final Stroke? stroke;

  /// The drop and inner shadows, topmost first like [fill]. Inner shadows fall on the fill; the stroke paints over
  /// them.
  final List<TextEffect> effects;

  @override
  RenderDesignText createRenderObject(BuildContext context) => .fromWidget(this);

  @override
  void updateRenderObject(BuildContext context, RenderDesignText renderObject) {
    renderObject
      ..text = text
      ..fontName = fontName
      ..fontSize = fontSize
      ..lineHeight = lineHeight
      ..letterSpacing = letterSpacing
      ..textAlignHorizontal = textAlignHorizontal
      ..textLayout = layout
      ..verticalTrim = verticalTrim
      ..appearance = appearance
      ..fill = fill
      ..stroke = stroke
      ..effects = effects;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('text', text));
    properties.add(DiagnosticsProperty<FontName>('fontName', fontName));
    properties.add(DoubleProperty('fontSize', fontSize));
    properties.add(DiagnosticsProperty<LineHeight>('lineHeight', lineHeight, defaultValue: LineHeight.auto));
    properties.add(
      DiagnosticsProperty<LetterSpacing>('letterSpacing', letterSpacing, defaultValue: LetterSpacing.none),
    );
    properties.add(
      EnumProperty<HorizontalTextAlign>(
        'textAlignHorizontal',
        textAlignHorizontal,
        defaultValue: HorizontalTextAlign.left,
      ),
    );
    properties.add(DiagnosticsProperty<TextLayout>('layout', layout, defaultValue: TextLayout.autoWidth));
    properties.add(EnumProperty<VerticalTrim>('verticalTrim', verticalTrim, defaultValue: VerticalTrim.standard));
    properties.add(DiagnosticsProperty<TextAppearance>('appearance', appearance, defaultValue: const TextAppearance()));
    properties.add(IterableProperty<Fill>('fill', fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', stroke, defaultValue: null));
    properties.add(IterableProperty<TextEffect>('effects', effects));
  }
}
