import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'appearance.dart';
import 'blur_quality.dart';
import 'design_font_scope.dart';
import 'design_fonts.dart';
import 'effect.dart';
import 'fill.dart';
import 'font_registry.dart';
import 'paragraph.dart';
import 'pattern_resources.dart';
import 'render_design_text.dart';
import 'stroke.dart';
import 'styled_text_segment.dart';
import 'text_resizing.dart';
import 'typography.dart';

/// A text with layered fill, stroke and effects, in a box that follows its letters as [resizing] says. [typography]
/// sets its letters, [paragraph] its paragraphs; [alignment], [resizing], [verticalTrim], [truncateText], [maxLines],
/// [wrapStyle], [hangingPunctuation] and [hangingLists] the whole text; [appearance], [fill], [stroke] and [effects]
/// paint it. Its font must be loaded by `DesignFonts.load` first. Text scaling and link interaction are opt-in.
final class DesignText extends MultiChildRenderObjectWidget {
  /// Creates a text of [text], set by [typography] and painted from [fill], [stroke] and [effects].
  const DesignText(
    String text, {
    super.key,
    this.typography = const DesignTypography(),
    this.paragraph = const DesignParagraph(),
    this.alignment = const TextAlignment(),
    this.resizing = TextResizing.autoWidth,
    this.verticalTrim = .standard,
    this.truncateText = false,
    this.maxLines,
    this.wrapStyle = .auto,
    this.hangingPunctuation = false,
    this.hangingLists = false,
    this.textScaler,
    this.semanticsLabel,
    this.onLinkTap,
    this.appearance = const TextAppearance(),
    this.fill = const <Fill>[],
    this.stroke,
    this.effects = const <TextEffect>[],
  }) : _text = text,
       segments = const <StyledTextSegment>[],
       assert(maxLines == null || maxLines >= 1, 'maxLines must be >= 1');

  /// Creates a text of [segments] in order, each styled as it says over the text's own [typography] and [paragraph]: a
  /// text of mixed styles.
  const DesignText.segments(
    this.segments, {
    super.key,
    this.typography = const DesignTypography(),
    this.paragraph = const DesignParagraph(),
    this.alignment = const TextAlignment(),
    this.resizing = TextResizing.autoWidth,
    this.verticalTrim = .standard,
    this.truncateText = false,
    this.maxLines,
    this.wrapStyle = .auto,
    this.hangingPunctuation = false,
    this.hangingLists = false,
    this.textScaler,
    this.semanticsLabel,
    this.onLinkTap,
    this.appearance = const TextAppearance(),
    this.fill = const <Fill>[],
    this.stroke,
    this.effects = const <TextEffect>[],
  }) : _text = null,
       assert(maxLines == null || maxLines >= 1, 'maxLines must be >= 1');

  /// The text; lines break at `\n` and U+2028.
  String get text => _text ?? segments.map((StyledTextSegment s) => s.characters).join();
  final String? _text;

  /// Its runs styled apart, in order, holding all of [text]; empty for a text of one style.
  final List<StyledTextSegment> segments;

  /// How its letters are set: font, size, line height, letter spacing, case, decoration, Details' features and variable
  /// font axes; each property left null is a new text's default.
  final DesignTypography typography;

  /// How its paragraphs are set: lists, spacing, indent, direction.
  final DesignParagraph paragraph;

  /// Where its lines sit in the box, across and, in a fixed size, up and down.
  final TextAlignment alignment;

  /// Which sides of the box follow the text, and the sizes of those that don't: auto width, auto height or fixed size.
  final TextResizing resizing;

  /// How far the box reaches above the first line and below the last.
  final VerticalTrim verticalTrim;

  /// Whether to cut lines past a fixed box's height or past [maxLines] in a box that follows the text.
  ///
  /// The last visible line ends with the font's ellipsis where its ink still fits the box.
  final bool truncateText;

  /// The lines shown while [truncateText] cuts them off, in a box that follows the text; null for all. A fixed size
  /// shows the lines its height holds instead, at least one.
  final int? maxLines;

  /// How each paragraph's words are shared between its lines, in a box of a set width.
  final TextWrapStyle wrapStyle;

  /// Whether a quote or bracket starting a paragraph hangs before the box's left edge, and one ending it past the right
  /// edge when the lines are right-aligned.
  final bool hangingPunctuation;

  /// Whether first-level list markers hang outside the text's measure on its first paragraph's starting side.
  final bool hangingLists;

  /// Scales each run's font size and its pixel lengths by the same factor. Fixed box dimensions stay as given.
  ///
  /// Leave null to draw at the given size. To follow the user's text scale, pass [MediaQuery.textScalerOf].
  final TextScaler? textScaler;

  /// What assistive technology reads in place of [text]. Null reads the characters themselves.
  final String? semanticsLabel;

  /// Called with a segment's [StyledTextSegment.hyperlink] when its letters are tapped or its link is activated.
  ///
  /// With a callback, linked segments also have accessibility nodes. Null leaves links inactive.
  final ValueChanged<String>? onLinkTap;

  /// How the text looks as a whole: its opacity and blend mode.
  final TextAppearance appearance;

  /// The fill layers, topmost first.
  final List<Fill> fill;

  /// The stroke around the letters, or `null` for none.
  final Stroke? stroke;

  @override
  List<Widget> get children => patternChildren(<Fill>[
    ...fill,
    ...?stroke?.fill,
    for (final StyledTextSegment segment in segments) ...?segment.fill,
  ]);

  /// The effects, topmost first like [fill]: shadows, blurs, noises and textures. Inner shadows fall on the fill; the
  /// stroke paints over them.
  final List<TextEffect> effects;

  /// Builds a new render object from this widget's values.
  ///
  /// Pass [fonts] to use a specific registry. If omitted, the render object uses [DesignFonts.registry].
  RenderDesignText toRenderObject({FontRegistry? fonts}) => RenderDesignText(
    text: text,
    fonts: fonts,
    segments: segments,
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
    semanticsLabel: semanticsLabel,
    onLinkTap: onLinkTap,
    appearance: appearance,
    fill: fill,
    stroke: stroke,
    effects: effects,
  );

  @override
  RenderDesignText createRenderObject(BuildContext context) => toRenderObject(fonts: DesignFontScope.maybeOf(context))
    ..blurDrawing = DesignBlurQuality.blursOf(context)
    ..imageConfiguration = createLocalImageConfiguration(context)
    ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, RenderDesignText renderObject) {
    renderObject
      ..fonts = DesignFontScope.maybeOf(context) ?? DesignFonts.registry
      ..blurDrawing = DesignBlurQuality.blursOf(context)
      ..imageConfiguration = createLocalImageConfiguration(context)
      ..reportedPixelRatio = MediaQuery.maybeDevicePixelRatioOf(context)
      ..text = text
      ..segments = segments
      ..typography = typography
      ..paragraph = paragraph
      ..alignment = alignment
      ..resizing = resizing
      ..verticalTrim = verticalTrim
      ..truncateText = truncateText
      ..maxLines = maxLines
      ..wrapStyle = wrapStyle
      ..hangingPunctuation = hangingPunctuation
      ..hangingLists = hangingLists
      ..textScaler = textScaler
      ..semanticsLabel = semanticsLabel
      ..onLinkTap = onLinkTap
      ..appearance = appearance
      ..fill = fill
      ..stroke = stroke
      ..effects = effects;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Key>('key', key, defaultValue: null));
    properties.add(StringProperty('text', text));
    properties.add(
      IterableProperty<StyledTextSegment>('segments', segments, defaultValue: const <StyledTextSegment>[]),
    );
    properties.add(
      DiagnosticsProperty<DesignTypography>('typography', typography, defaultValue: const DesignTypography()),
    );
    properties.add(DiagnosticsProperty<DesignParagraph>('paragraph', paragraph, defaultValue: const DesignParagraph()));
    properties.add(DiagnosticsProperty<TextAlignment>('alignment', alignment, defaultValue: const TextAlignment()));
    properties.add(DiagnosticsProperty<TextResizing>('resizing', resizing, defaultValue: TextResizing.autoWidth));
    properties.add(EnumProperty<VerticalTrim>('verticalTrim', verticalTrim, defaultValue: VerticalTrim.standard));
    properties.add(FlagProperty('truncateText', value: truncateText, ifTrue: 'truncating text'));
    properties.add(IntProperty('maxLines', maxLines, defaultValue: null));
    properties.add(EnumProperty<TextWrapStyle>('wrapStyle', wrapStyle, defaultValue: TextWrapStyle.auto));
    properties.add(FlagProperty('hangingPunctuation', value: hangingPunctuation, ifTrue: 'hanging punctuation'));
    properties.add(FlagProperty('hangingLists', value: hangingLists, ifTrue: 'hanging lists'));
    properties.add(DiagnosticsProperty<TextScaler>('textScaler', textScaler, defaultValue: null));
    properties.add(StringProperty('semanticsLabel', semanticsLabel, defaultValue: null));
    properties.add(ObjectFlagProperty<ValueChanged<String>?>.has('onLinkTap', onLinkTap));
    properties.add(DiagnosticsProperty<TextAppearance>('appearance', appearance, defaultValue: const TextAppearance()));
    properties.add(IterableProperty<Fill>('fill', fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', stroke, defaultValue: null));
    properties.add(IterableProperty<TextEffect>('effects', effects));
  }
}
