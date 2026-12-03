import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'awaited_resource.dart';
import 'backdrop_handoff.dart';
import 'backdrop_paint_scope.dart';
import 'backdrop_painter.dart';
import 'blend_drawing.dart' show designBlendOf;
import 'blur_quality.dart';
import 'box_content.dart';
import 'design_fonts.dart';
import 'drawn_text.dart';
import 'effect.dart';
import 'effect_plan.dart';
import 'fill.dart';
import 'font_registry.dart';
import 'glass_drawing.dart';
import 'image_resources.dart';
import 'layer_wrapper.dart';
import 'paint_version.dart';
import 'paints.dart';
import 'paragraph.dart';
import 'paragraph_breaks.dart';
import 'pattern_resources.dart';
import 'pixel_grid.dart' show DrawsAtViewPixels, screenPixelOf;
import 'render_work_counts.dart';
import 'stroke.dart';
import 'stroke_painting.dart' show strokeReach;
import 'stroke_rendering.dart';
import 'styled_text_segment.dart';
import 'text_glyphs.dart';
import 'text_lines.dart';
import 'text_paint_plan.dart';
import 'text_paragraphs.dart';
import 'text_resizing.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_typeset.dart';
import 'text_work_counts.dart';
import 'texture_drawing.dart' show textureOriginOf;
import 'typography.dart';

final class _TextPatternParentData extends ContainerBoxParentData<RenderBox> {}

/// Lays out a text in its box and paints its fill, stroke and effects.
final class RenderDesignText extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ContainerBoxParentData<RenderBox>>,
        AwaitsDesignResources,
        DrawsDesignBackdrop,
        DrawsAtViewPixels,
        KeepsPaintVersion
    implements RenderDesignBlended, BoxContent, ReflowsAtWidth, HasKnownPaintBounds {
  /// Lays [text] out by its typography and resizing, and draws its letters with [fill], [stroke] and [effects].
  RenderDesignText({
    required this._text,
    FontRegistry? fonts,
    this._segments = const <StyledTextSegment>[],
    this._typography = const DesignTypography(),
    this._paragraph = const DesignParagraph(),
    this._alignment = const TextAlignment(),
    this._resizing = TextResizing.autoWidth,
    this._verticalTrim = .standard,
    this._truncateText = false,
    this._maxLines,
    this._wrapStyle = .auto,
    this._hangingPunctuation = false,
    this._hangingLists = false,
    this._textScaler,
    this._semanticsLabel,
    this._onLinkTap,
    this._appearance = const TextAppearance(),
    this._fill = const <Fill>[],
    this._stroke,
    this._effects = const <TextEffect>[],
  }) : _fonts = fonts ?? DesignFonts.registry;

  /// The registry whose fonts and fallbacks this text draws with.
  FontRegistry get fonts => _fonts;
  FontRegistry _fonts;
  set fonts(FontRegistry value) {
    if (identical(_fonts, value)) return;
    _fonts = value;
    _retypeset();
  }

  /// The text shaped in its font; kept while only its paints change.
  TextTypeset? _typeset;

  /// The work its typeset has done so far, for tests to read; null while it has none.
  @visibleForTesting
  TextWorkCounts? get debugWorkCounts => _typeset?.workCounts;

  /// The layers painted over [_typeset]'s letters.
  TextPaintPlan? _plan;
  LaidOutText? _planLayout;
  final GlassHeightMapCache _glassMaps = GlassHeightMapCache();

  /// A text of mixed fills' plans: one for each fill its runs take, each drawing only those runs' letters.
  List<(TextPaintPlan, TextGlyphs)>? _groupPlans;

  late final ImagePaints _images = ImagePaints(forgetAwaitedResource);
  final PatternPaints _patterns = PatternPaints();

  Iterable<RenderPatternSource> get _patternChildren => patternRenderChildren(firstChild, childAfter);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TextPatternParentData) child.parentData = _TextPatternParentData();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}

  /// Supplies the widget's local image configuration.
  @internal
  set imageConfiguration(ImageConfiguration value) {
    if (_images.configure(value)) _replan();
  }

  void _keepImages() {
    if (!_images.holdsPictures) return;
    _images.keep(_paints());
  }

  List<Fill> _paints() => <Fill>[
    ..._fill,
    ...?_stroke?.fill,
    for (final StyledTextSegment segment in _segments) ...?segment.fill,
  ];

  /// The text; lines break at `\n` and U+2028.
  String get text => _text;
  String _text;
  set text(String value) {
    if (_text == value) return;
    _text = value;
    _retypeset();
    markNeedsSemanticsUpdate();
  }

  /// The text's runs styled apart, in order; empty for a text of one style.
  List<StyledTextSegment> get segments => _segments;
  List<StyledTextSegment> _segments;
  set segments(List<StyledTextSegment> value) {
    if (listEquals(_segments, value) &&
        value.indexed.every((entry) => drawingFillsEqual(_segments[entry.$1].fill, entry.$2.fill))) {
      return;
    }
    _segments = value;
    _keepImages();
    _retypeset();
    markNeedsSemanticsUpdate();
  }

  /// How its font sizes and their pixel lengths are scaled.
  TextScaler? get textScaler => _textScaler;
  TextScaler? _textScaler;
  set textScaler(TextScaler? value) {
    if (_textScaler == value) return;
    _textScaler = value;
    _retypeset();
  }

  /// What assistive technology reads in place of the characters.
  String? get semanticsLabel => _semanticsLabel;
  String? _semanticsLabel;
  set semanticsLabel(String? value) {
    if (_semanticsLabel == value) return;
    _semanticsLabel = value;
    markNeedsSemanticsUpdate();
  }

  /// Called with the URL of a segment whose link is activated.
  ValueChanged<String>? get onLinkTap => _onLinkTap;
  ValueChanged<String>? _onLinkTap;
  set onLinkTap(ValueChanged<String>? value) {
    if (_onLinkTap == value) return;
    _onLinkTap = value;
    markNeedsSemanticsUpdate();
  }

  /// How its letters are set.
  DesignTypography get typography => _typography;
  DesignTypography _typography;
  set typography(DesignTypography value) {
    if (_typography == value) return;
    _typography = value;
    _retypeset();
  }

  /// How its paragraphs are set.
  DesignParagraph get paragraph => _paragraph;
  DesignParagraph _paragraph;
  set paragraph(DesignParagraph value) {
    if (_paragraph == value) return;
    _paragraph = value;
    _retypeset();
    markNeedsSemanticsUpdate();
  }

  /// Where its lines sit in the box.
  TextAlignment get alignment => _alignment;
  TextAlignment _alignment;
  set alignment(TextAlignment value) {
    if (_alignment == value) return;
    final bool across = _alignment.horizontal != value.horizontal;
    _alignment = value;
    if (across) {
      _retypeset();
    } else {
      _glassMaps.forget();
      _plan = null;
      _groupPlans = null;
      _segmentBoxes = null;
      if (_hasLinks) markNeedsSemanticsUpdate();
      // A fixed box's first baseline moves with its lines, and what lines it up by baseline must lay out again.
      if (_resizing is TextFixedSize) {
        markNeedsLayout();
      } else {
        markNeedsPaint();
      }
    }
  }

  /// Which sides of the box follow the text.
  TextResizing get resizing => _resizing;
  TextResizing _resizing;
  set resizing(TextResizing value) {
    if (_resizing == value) return;
    _resizing = value;
    _plan = null;
    _groupPlans = null;
    markNeedsLayout();
  }

  /// How far the box reaches above the first line and below the last.
  VerticalTrim get verticalTrim => _verticalTrim;
  VerticalTrim _verticalTrim;
  set verticalTrim(VerticalTrim value) {
    if (_verticalTrim == value) return;
    _verticalTrim = value;
    _plan = null;
    _groupPlans = null;
    markNeedsLayout();
  }

  /// Whether lines past the box or [maxLines] are cut off.
  bool get truncateText => _truncateText;
  bool _truncateText;
  set truncateText(bool value) {
    if (_truncateText == value) return;
    _truncateText = value;
    _plan = null;
    _groupPlans = null;
    markNeedsLayout();
  }

  /// The lines shown while [truncateText] cuts them off, in a box that follows the text; null for all.
  int? get maxLines => _maxLines;
  int? _maxLines;
  set maxLines(int? value) {
    if (_maxLines == value) return;
    _maxLines = value;
    _plan = null;
    _groupPlans = null;
    markNeedsLayout();
  }

  /// How each paragraph's words are shared between its lines.
  TextWrapStyle get wrapStyle => _wrapStyle;
  TextWrapStyle _wrapStyle;
  set wrapStyle(TextWrapStyle value) {
    if (_wrapStyle == value) return;
    _wrapStyle = value;
    _retypeset();
  }

  /// Whether a quote or bracket starting or, right-aligned, ending a paragraph hangs outside the box.
  bool get hangingPunctuation => _hangingPunctuation;
  bool _hangingPunctuation;
  set hangingPunctuation(bool value) {
    if (_hangingPunctuation == value) return;
    _hangingPunctuation = value;
    _retypeset();
  }

  /// Whether a list's markers hang outside the box.
  bool get hangingLists => _hangingLists;
  bool _hangingLists;
  set hangingLists(bool value) {
    if (_hangingLists == value) return;
    _hangingLists = value;
    _retypeset();
  }

  /// How the text looks as a whole: its opacity and blend mode.
  TextAppearance get appearance => _appearance;
  TextAppearance _appearance;
  set appearance(TextAppearance value) {
    if (_appearance == value) return;
    _appearance = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// The fill layers, topmost first.
  List<Fill> get fill => _fill;
  List<Fill> _fill;
  set fill(List<Fill> value) {
    if (drawingFillsEqual(_fill, value)) return;
    _fill = value;
    _keepImages();
    _replan();
  }

  @override
  LayerBlendMode? get designBlendMode =>
      designBlendOf(_appearance.blendMode, fill: _fill, stroke: _stroke, effects: _effects.isNotEmpty);

  /// Its box, and its letters past it, as overflowing lines or tall marks reach; its stroke and effects past them.
  @override
  Rect get paintBounds {
    final LaidOutText? typeset = _layout?.text;
    final Size? box = _box;
    final double lines = typeset == null ? 0 : math.max(0, typeset.contentHeight(_verticalTrim) - size.height);
    final double fontSize = _typography.fontSize ?? DesignTypography.defaultFontSize;
    Rect bounds = (Offset.zero & size).inflate(lines + (_textScaler?.scale(fontSize) ?? fontSize));
    if (box != null && typeset != null && (typeset.mixed || _hangingLists)) {
      bounds = bounds.expandToInclude(typeset.ink(typeset.origin(box, _verticalTrim, _verticalAlign)));
    }
    return bounds.inflate(strokeReach(_stroke) + _effectPlan.reach());
  }

  /// The stroke, or `null` for none.
  Stroke? get stroke => _stroke;
  Stroke? _stroke;
  set stroke(Stroke? value) {
    if (_stroke == value && drawingFillsEqual(_stroke?.fill, value?.fill)) return;
    _stroke = value;
    _glassMaps.forget();
    _keepImages();
    _replan();
  }

  /// The shadows, blurs, noises, textures and glass, topmost first.
  List<TextEffect> get effects => _effects;
  List<TextEffect> _effects;
  set effects(List<TextEffect> value) {
    if (listEquals(_effects, value)) return;
    _effects = value;
    _effectPlan = EffectPlan(value, layer: .text);
    if (backdropGlass == null) _glassMaps.forget();
    _replan();
  }

  /// What [effects] draw, sorted.
  late EffectPlan<TextEffect> _effectPlan = EffectPlan(_effects, layer: .text);

  void _retypeset() {
    forgetAwaitedLayout();
    _forgetTypeset();
    markNeedsLayout();
    if (backdropGlass != null) mixingMayHaveChanged();
  }

  void _forgetTypeset() {
    _glassMaps.forget();
    _typeset?.dispose();
    _typeset = null;
    _layout = null;
    _planLayout = null;
    _plan = null;
    _groupPlans = null;
  }

  @override
  void arrivedForLayout() {
    forgetAwaitedLayout();
    _forgetTypeset();
    super.arrivedForLayout();
  }

  /// A hot reload may have changed how any of it is made: its typeset, its plans and its sorted effects are made
  /// again.
  @override
  void reassemble() {
    _effectPlan = EffectPlan(_effects, layer: .text);
    forgetAwaitedLayout();
    _forgetTypeset();
    super.reassemble();
  }

  void _replan() {
    _plan = null;
    _groupPlans = null;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    mixingMayHaveChanged();
  }

  /// Whether the paragraph holding the character at [offset] runs right to left: as it's set to, or, set to
  /// [ParagraphDirection.auto], as its first letter that has a direction does. The keys that move a caret across go
  /// by it.
  bool rightToLeftAt(int offset) {
    final List<TextParagraphStyle> styles = _currentTypeset().paragraphStyles;
    final int paragraph = _sourceParagraphEnds.takeWhile((int end) => end <= offset).length;
    return styles.isNotEmpty && styles[math.min(paragraph, styles.length - 1)].rightToLeft;
  }

  List<int> _sourceParagraphEnds = const <int>[];

  TextTypeset _currentTypeset() {
    if (_typeset case final TextTypeset typeset) return typeset;
    assert(countRenderWork((RenderWorkCounts counts) => counts.textTypesets++));
    final TypesetStyle style = TypesetStyle.of(_typography, textScaler: _textScaler);
    final String source = _segments.isEmpty ? _text : _segments.map((StyledTextSegment s) => s.characters).join();
    _sourceParagraphEnds = <int>[for (final TextRange ending in textParagraphBreaks(source)) ending.end];
    return _typeset = readAwaiting<TextTypeset>(
      () => TextTypeset(
        fonts: _fonts,
        text: TypesetText.cased(_text, _segments, style.textCase),
        style: style,
        layout: TypesetLayout(
          paragraphs: paragraphStylesOf(
            source,
            _segments,
            _paragraph,
            lengthScale: _textScaler == null
                ? null
                : (StyledTextSegment? segment) => style.scale(segment?.typography?.fontSize ?? style.fontSize).factor,
          ),
          align: _alignment.horizontal,
          hangingPunctuation: _hangingPunctuation,
          hangingLists: _hangingLists,
          wrapStyle: _wrapStyle,
        ),
        // Measured with the paint of the bottom fill when it's solid, so plain text shapes only once.
        measuredWith: switch (_fill) {
          [..., final Fill bottom] when !placesPaint(bottom) => textFillPaint(bottom, Size.zero),
          _ => textMaskPaint,
        },
      ),
    );
  }

  /// The box its layout gives it, before the parent's constraints.
  _TextBoxLayout _boxFor(TextResizing resizing) => readAwaiting(() {
    assert(countRenderWork((RenderWorkCounts counts) => counts.textBoxes++));
    final TextTypeset typeset = _currentTypeset();
    final int? maxLines = _truncateText ? _maxLines : null;
    switch (resizing) {
      case TextAutoWidth():
        final LaidOutText text = typeset.layoutAt(null, maxLines: maxLines, trim: _verticalTrim, keep: _layout?.text);
        return _TextBoxLayout(text, Size(wholePixelsUp(text.width), text.boxHeight(_verticalTrim)));
      case TextAutoHeight(:final width):
        final LaidOutText text = typeset.layoutAt(width, maxLines: maxLines, trim: _verticalTrim, keep: _layout?.text);
        return _TextBoxLayout(text, Size(width, text.boxHeight(_verticalTrim)));
      case TextFixedSize(:final width, :final height):
        final LaidOutText text = typeset.layoutAt(
          width,
          maxHeight: _truncateText ? height : null,
          trim: _verticalTrim,
          keep: _layout?.text,
        );
        return _TextBoxLayout(text, Size(width, height), fixed: true);
    }
  });

  _TextBoxLayout? _layout;
  Size? get _box => _layout?.box;

  /// Where the lines sit up and down: by the text's alignment in a fixed size, its own or the one a frame stretches it
  /// to; at the top in a box that follows the text.
  VerticalTextAlign get _verticalAlign => _layout?.fixed == true ? _alignment.vertical : .top;

  /// The geometry of the current layout. Lay out this render box before reading it.
  DrawnText get drawn => drawnTextOf(_layout!.text, _text, _verticalTrim, _verticalAlign);

  /// Reflows a box at a different tight width when its parent data requests it. A fixed box keeps its height
  /// unless the same constraints assign a height.
  _TextBoxLayout _layoutFor(BoxConstraints constraints) {
    final _TextBoxLayout natural = _boxFor(_resizing);
    if (!constraints.hasTightWidth ||
        parentData is! UsesAssignedContentWidth ||
        constraints.maxWidth == natural.box.width) {
      return natural;
    }
    return _boxFor(switch (_resizing) {
      TextFixedSize(:final height) => TextFixedSize(
        width: constraints.maxWidth,
        height: constraints.hasTightHeight ? constraints.maxHeight : height,
      ),
      _ => TextAutoHeight(width: constraints.maxWidth),
    });
  }

  @override
  @internal
  double contentHeightAt(double width) {
    if (parentData is UsesAssignedContentWidth &&
        (_resizing is TextAutoHeight || _resizing is TextAutoWidth && width != getMaxIntrinsicWidth(double.infinity))) {
      return getDryLayout(BoxConstraints.tightFor(width: width)).height;
    }
    return _keptContentHeights[width] ??= _boxFor(TextAutoHeight(width: width)).box.height;
  }

  @override
  @internal
  double get contentWidth => switch (_resizing) {
    TextAutoWidth() => getMaxIntrinsicWidth(double.infinity),
    _ => _keptContentWidth ??= _unwrappedWidth,
  };

  double get _unwrappedWidth => _boxFor(TextResizing.autoWidth).box.width;

  /// The content measurements the box protocol keeps no answer for, kept until this is to be laid out anew: a parent
  /// asks them of every text it holds each time one of them changes.
  double? _keptContentWidth;
  final Map<double, double> _keptContentHeights = <double, double>{};

  @override
  void markNeedsLayout() {
    _keptContentWidth = null;
    _keptContentHeights.clear();
    super.markNeedsLayout();
  }

  @override
  @internal
  bool get reflowsAtWidth => _resizing is! TextFixedSize;

  /// Its first line's baseline from its top, as an auto layout lines texts up by.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baselineOf(_layout!, size, baseline);

  double? _baselineOf(_TextBoxLayout layout, Size box, TextBaseline baseline) {
    final VerticalTextAlign align = layout.fixed ? _alignment.vertical : .top;
    final double? alphabetic = drawnTextOf(layout.text, _text, _verticalTrim, align).linesIn(box).firstOrNull?.baseline;
    if (alphabetic == null || baseline == .alphabetic) return alphabetic;
    final ui.Paragraph measure = layout.text.measure;
    return alphabetic + (measure.ideographicBaseline - measure.alphabeticBaseline);
  }

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final _TextBoxLayout layout = _layoutFor(constraints);
    return _baselineOf(layout, constraints.constrain(layout.box), baseline);
  }

  @override
  double computeMinIntrinsicWidth(double height) => _intrinsicWidth();

  @override
  double computeMaxIntrinsicWidth(double height) => _intrinsicWidth();

  double _intrinsicWidth() => switch (_resizing) {
    TextAutoWidth() => _unwrappedWidth,
    TextAutoHeight(:final width) || TextFixedSize(:final width) => width,
  };

  @override
  double computeMinIntrinsicHeight(double width) => _boxFor(_resizing).box.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _boxFor(_resizing).box.height;

  /// Its size by [constraints].
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(_layoutFor(constraints).box);

  @override
  void performLayout() {
    assert(countRenderWork((RenderWorkCounts counts) => counts.textLayouts++));
    for (final RenderPatternSource child in _patternChildren) {
      child.layout(const BoxConstraints());
    }
    final _TextBoxLayout layout = _layoutFor(constraints);
    if (!identical(layout.text, _layout?.text) || layout.box != _box) _glassMaps.forget();
    if (layout.box != _box) {
      _images.forgetGeometry();
      _plan = null;
      _groupPlans = null;
    }
    _layout = layout;
    size = constraints.constrain(layout.box);
    _segmentBoxes = null;
    if (_hasLinks) markNeedsSemanticsUpdate();
    assert(_reportFontProblem('laying out'));
  }

  bool _reportFontProblem(String operation) {
    final String? problem = _typeset!.problem;
    if (problem != null && problem != _reported) {
      _reported = problem;
      _reportFontError(problem, operation);
    }
    for (final String segment in _typeset!.missingSegments) {
      if (segment != problem && _reportedSegments.add(segment)) _reportFontError(segment, operation);
    }
    return true;
  }

  void _reportFontError(String problem, String operation) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: FlutterError(problem),
      library: 'design_widgets',
      context: ErrorDescription('while $operation DesignText “$_text”'),
    ),
  );

  String? _reported;
  final Set<String> _reportedSegments = <String>{};

  @override
  bool hitTestSelf(Offset position) => true;

  bool get _hasLinks =>
      _onLinkTap != null && _segments.any((StyledTextSegment s) => s.hyperlink != null && s.characters.isNotEmpty);

  List<List<Rect>>? _segmentBoxes;

  List<List<Rect>> _boxesBySegment() {
    if (_segmentBoxes case final List<List<Rect>> boxes) return boxes;
    final LaidOutText typeset = _layout!.text;
    final Offset origin = typeset.origin(_box!, _verticalTrim, _verticalAlign);
    final Rect hitArea = Offset.zero & size;
    final List<List<Rect>> boxes = <List<Rect>>[];
    int offset = 0;
    for (final StyledTextSegment segment in _segments) {
      final int end = offset + segment.characters.length;
      boxes.add(<Rect>[
        for (final Rect box in typeset.shownBoxesOf(offset, end))
          if (box.shift(origin).intersect(hitArea) case final Rect clipped when !clipped.isEmpty) clipped,
      ]);
      offset = end;
    }
    return _segmentBoxes = boxes;
  }

  int? _linkAt(Offset position) {
    if (!_hasLinks) return null;
    final List<List<Rect>> boxes = _boxesBySegment();
    for (final (int index, StyledTextSegment segment) in _segments.indexed) {
      if (segment.hyperlink != null && boxes[index].any((Rect box) => box.contains(position))) return index;
    }
    return null;
  }

  TapGestureRecognizer? _linkRecognizer;
  int? _pressedLink;

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is! PointerDownEvent || _linkAt(event.localPosition) == null) return;
    final TapGestureRecognizer recognizer = _linkRecognizer ??= TapGestureRecognizer(debugOwner: this)
      ..onTapDown = (TapDownDetails details) {
        _pressedLink = _linkAt(details.localPosition);
      }
      ..onTapUp = (TapUpDetails details) {
        final int? pressed = _pressedLink;
        _pressedLink = null;
        if (pressed != null && pressed == _linkAt(details.localPosition)) {
          _onLinkTap?.call(_segments[pressed].hyperlink!);
        }
      }
      ..onTapCancel = () {
        _pressedLink = null;
      };
    recognizer.addPointer(event);
  }

  TextPaintPlan _currentPlan() {
    final LaidOutText typeset = _layout!.text;
    if (_plan case final TextPaintPlan plan when identical(_planLayout, typeset)) return plan;
    _planLayout = typeset;
    _groupPlans = null;
    final Size box = _box!;
    final Offset at = typeset.origin(box, _verticalTrim, _verticalAlign);
    typeset.sweep();
    return _plan = readAwaiting<TextPaintPlan>(() => _planFor(typeset, at));
  }

  TextPaintPlan _planFor(LaidOutText typeset, Offset at, {List<Fill>? fill, Set<int>? runs}) {
    final List<Fill> fills = fill ?? _fill;
    late final LaidOutTextGlyphs all = typeset.drawingAt(at.dy);
    late final LaidOutTextGlyphs range = runs == null ? all : typeset.only(runs, top: at.dy);
    Rect? bounds(LaidOutTextGlyphs glyphs, {Stroke? uncutStroke}) {
      final Rect bounds = glyphs.patternBounds(uncutStroke: uncutStroke);
      return bounds.isEmpty ? null : bounds;
    }

    final Stroke? stroke = _stroke;
    return _patterns.withTextInk(
      () => TextPaintPlan(
        box: _box!,
        at: at,
        ink: typeset.ink(at),
        decorationColors: typeset.decorationColors(runs),
        fill: fills,
        stroke: _stroke,
        effects: _effects,
        pixel: _pixel,
      ),
      fill: fills.any((Fill paint) => paint is PatternFill) ? bounds(range) : null,
      stroke: stroke != null && stroke.fill.any((Fill paint) => paint is PatternFill)
          ? bounds(
              all,
              uncutStroke: stroke.copyWith(
                position: .center,
                weight: stroke.position == .center ? stroke.weight : 2 * stroke.weight,
                clear: const <StrokeField>{.sides},
              ),
            )
          : null,
    );
  }

  @override
  void arrivedForPaint() {
    _images.discardReplaced();
    _plan = null;
    _groupPlans = null;
    super.arrivedForPaint();
  }

  /// How long a screen pixel is here when a paint, dash pattern or effect uses it.
  double _pixel = 1;

  /// How the shadows and blurs are drawn.
  BlurQuality get blurDrawing => _blurDrawing;
  BlurQuality _blurDrawing = .screen;
  set blurDrawing(BlurQuality value) {
    if (_blurDrawing == value) return;
    _blurDrawing = value;
    markNeedsPaint();
  }

  @override
  @internal
  bool get drawsBackgroundBlur => _appearance.opacity > 0 && _effectPlan.backgroundBlur != null;

  @override
  @protected
  Glass? get backdropGlass => _effectPlan.glass;

  @override
  @internal
  bool get drawsGlass =>
      _appearance.opacity > 0 &&
      backdropGlass != null &&
      _text.trim().isNotEmpty &&
      textRunsDrawGlass(_segments, _typography.fontSize ?? DesignTypography.defaultFontSize, _fill, _stroke);

  @override
  double get backdropReach =>
      drawsGlass && _box != null ? heightMapGlassReach(backdropGlass!, screenPixelOf(this), _box!) : 0;

  @override
  void paint(PaintingContext context, Offset offset) =>
      _images.within(() => _patterns.within(() => paintAwaiting(context, offset, _paint), mounted: firstChild != null));

  void _paint(PaintingContext context, Offset offset) {
    mixingPainted();
    final bool samplesPictures =
        _fill.any(isVisibleImage) ||
        _stroke?.fill.any(isVisibleImage) == true ||
        _segments.any((StyledTextSegment segment) => segment.fill?.any(isVisibleImage) == true);
    if (samplesPictures && _images.sampleAt(this)) {
      _plan = null;
      _groupPlans = null;
    }
    final BlurPass pass = BlurPass.at(this, _blurDrawing);
    final bool pixelBound =
        firstChild != null ||
        seamed(_fill) ||
        seamed(_stroke?.fill ?? const <Fill>[]) ||
        (_stroke?.drawnSettings.dashes.isNotEmpty ?? false) ||
        _effectPlan.samplesScreenPixels ||
        drawsGlass;
    final double pixel = pixelBound ? screenPixelOf(this) : 1;
    final bool patternChanged = firstChild != null && _patterns.prepare(context, pixel, _paints(), _patternChildren);
    if (pixel != _pixel || patternChanged) {
      _pixel = pixel;
      _plan = null;
      _groupPlans = null;
    }
    final LaidOutText typeset = _layout!.text;
    _paintText(context, offset, _currentPlan(), typeset, pass);
    typeset.swept();
    assert(_reportFontProblem('painting'));
    assert(() {
      if (_typeset!.problem != null) {
        context.canvas.drawRect(offset & size, ui.Paint()..color = const ui.Color(0x99FF0000));
      }
      return true;
    }());
  }

  void _paintText(PaintingContext context, Offset offset, TextPaintPlan plan, LaidOutText typeset, BlurPass pass) {
    final List<TextFillGroup>? groups = typeset.fillGroups();
    final BackdropEffects omitted = omittedBackdropEffectsIn(context);
    final BackdropPainter? below = omitted.keeping(.backgroundBlur) == .none
        ? handedBackdrops?.omitting(.backgroundBlur)
        : null;
    final BackdropPainter? glassBelow = drawsGlass && omitted.keeping(.glass) == .none
        ? handedBackdrops?.omitting(.glass)
        : null;
    final Matrix4? transform = glassBelow == null ? null : getTransformTo(null);
    ui.Offset? shadowOrigin;
    ui.Offset readTextureOrigin() => shadowOrigin ??= textureOriginOf(this, offset);
    if (groups == null) {
      plan.paint(
        context.canvas,
        typeset.drawingAt(plan.at.dy),
        offset,
        opacity: _appearance.opacity / 100,
        blendMode: _appearance.blendMode,
        pass: pass,
        below: below,
        glassBelow: glassBelow,
        glassTransform: transform,
        glassHeightMaps: _glassMaps,
        textureOrigin: readTextureOrigin,
      );
    } else {
      final Set<int> filledRuns = <int>{
        if (glassBelow != null && below != null && _effectPlan.backgroundBlur != null)
          for (final TextFillGroup(:runs, :fill) in groups)
            if ((fill ?? _fill).any(showsForPaint)) ...runs,
      };
      bool first = true;
      for (final (TextPaintPlan group, TextGlyphs glyphs) in _groupPlans ??= <(TextPaintPlan, TextGlyphs)>[
        for (final TextFillGroup(:Set<int> runs, :List<Fill>? fill) in groups)
          (_planFor(typeset, plan.at, fill: fill, runs: runs), typeset.only(runs, top: plan.at.dy)),
      ]) {
        group.paint(
          context.canvas,
          glyphs,
          offset,
          opacity: _appearance.opacity / 100,
          blendMode: _appearance.blendMode,
          pass: pass,
          below: first || glassBelow == null ? below : null,
          glassBelow: first ? glassBelow : null,
          glassTransform: transform,
          glassHeightMaps: _glassMaps,
          glassGlyphs: first && glassBelow != null
              ? (
                  coverage: typeset.drawingAt(plan.at.dy),
                  filled: filledRuns.isEmpty ? null : typeset.only(filledRuns, top: plan.at.dy),
                )
              : null,
          textureOrigin: readTextureOrigin,
        );
        first = false;
      }
    }
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_hasLinks) {
      config
        ..isSemanticBoundary = true
        ..explicitChildNodes = true;
    }
    config
      ..label = _semanticsLabel ?? (_hasLinks ? '' : _text)
      ..textDirection = rightToLeftAt(0) ? TextDirection.rtl : TextDirection.ltr;
  }

  Map<int, SemanticsNode> _segmentNodes = <int, SemanticsNode>{};

  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    if (!_hasLinks) {
      _segmentNodes.clear();
      super.assembleSemanticsNode(node, config, children);
      return;
    }
    final List<List<Rect>> boxes = _boxesBySegment();
    final Map<int, SemanticsNode> updated = <int, SemanticsNode>{};
    int offset = 0;
    for (final (int index, StyledTextSegment segment) in _segments.indexed) {
      final int start = offset;
      offset += segment.characters.length;
      final String? url = segment.hyperlink;
      if (boxes[index].isEmpty || url == null && _semanticsLabel != null) continue;
      final SemanticsConfiguration segmentConfig = SemanticsConfiguration()
        ..label = segment.characters
        ..textDirection = rightToLeftAt(start) ? TextDirection.rtl : TextDirection.ltr
        ..sortKey = OrdinalSortKey(index.toDouble());
      if (url != null) {
        segmentConfig
          ..isLink = true
          ..linkUrl = Uri.tryParse(url)
          ..onTap = () => _onLinkTap?.call(url);
      }
      updated[index] = (_segmentNodes[index] ?? SemanticsNode())
        ..rect = boxes[index].reduce((Rect a, Rect b) => a.expandToInclude(b))
        ..updateWith(config: segmentConfig);
    }
    _segmentNodes = updated;
    node.updateWith(config: config, childrenInInversePaintOrder: updated.values.toList());
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _segmentNodes.clear();
  }

  @override
  void detach() {
    _glassMaps.forget();
    if (_images.holdsPictures) {
      _plan = null;
      _groupPlans = null;
      _images.clear();
    }
    super.detach();
  }

  @override
  void dispose() {
    _glassMaps.forget();
    _linkRecognizer?.dispose();
    _typeset?.dispose();
    _typeset = null;
    _images.clear();
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('text', _text));
    properties.add(IterableProperty<StyledTextSegment>('segments', _segments));
    properties.add(DiagnosticsProperty<FontRegistry>('fonts', _fonts));
    properties.add(DiagnosticsProperty<DesignTypography>('typography', _typography));
    properties.add(DiagnosticsProperty<DesignParagraph>('paragraph', _paragraph));
    properties.add(DiagnosticsProperty<TextAlignment>('alignment', _alignment));
    properties.add(DiagnosticsProperty<TextResizing>('resizing', _resizing));
    properties.add(EnumProperty<VerticalTrim>('verticalTrim', _verticalTrim));
    properties.add(FlagProperty('truncateText', value: _truncateText, ifTrue: 'truncating text'));
    properties.add(IntProperty('maxLines', _maxLines));
    properties.add(EnumProperty<TextWrapStyle>('wrapStyle', _wrapStyle));
    properties.add(FlagProperty('hangingPunctuation', value: _hangingPunctuation, ifTrue: 'hanging punctuation'));
    properties.add(FlagProperty('hangingLists', value: _hangingLists, ifTrue: 'hanging lists'));
    properties.add(EnumProperty<BlurQuality>('blurDrawing', _blurDrawing));
    properties.add(DiagnosticsProperty<TextScaler>('textScaler', _textScaler, defaultValue: null));
    properties.add(StringProperty('semanticsLabel', _semanticsLabel, defaultValue: null));
    properties.add(ObjectFlagProperty<ValueChanged<String>?>.has('onLinkTap', _onLinkTap));
    properties.add(DiagnosticsProperty<TextAppearance>('appearance', _appearance));
    properties.add(IterableProperty<Fill>('fill', _fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', _stroke, defaultValue: null));
    properties.add(IterableProperty<TextEffect>('effects', _effects));
  }
}

final class _TextBoxLayout {
  const _TextBoxLayout(this.text, this.box, {this.fixed = false});

  final LaidOutText text;
  final Size box;
  final bool fixed;
}
