import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'appearance.dart';
import 'design_fonts.dart';
import 'design_text.dart';
import 'effect.dart';
import 'fill.dart';
import 'font_name.dart';
import 'layout.dart';
import 'stroke.dart';
import 'text_paint_plan.dart';
import 'typography.dart';

/// Lays out a text in its box and paints its fill, stroke and effects.
class RenderDesignText extends RenderBox {
  /// Creates a render object with the given configuration.
  RenderDesignText({
    required this._text,
    required this._fontName,
    required this._fontSize,
    required this._lineHeight,
    required this._letterSpacing,
    required this._textAlignHorizontal,
    required this._textLayout,
    required this._verticalTrim,
    required this._appearance,
    required this._fill,
    required this._stroke,
    required this._effects,
  });

  /// Creates the render object [widget] draws with.
  factory RenderDesignText.fromWidget(DesignText widget) => RenderDesignText(
    text: widget.text,
    fontName: widget.fontName,
    fontSize: widget.fontSize,
    lineHeight: widget.lineHeight,
    letterSpacing: widget.letterSpacing,
    textAlignHorizontal: widget.textAlignHorizontal,
    textLayout: widget.layout,
    verticalTrim: widget.verticalTrim,
    appearance: widget.appearance,
    fill: widget.fill,
    stroke: widget.stroke,
    effects: widget.effects,
  );

  /// The text shaped in its font; kept while only its paints change.
  _Typeset? _typeset;

  /// The layers painted over [_typeset]'s letters.
  TextPaintPlan? _plan;

  /// The text; lines break at `\n` and U+2028.
  String get text => _text;
  String _text;
  set text(String value) {
    if (_text == value) return;
    _text = value;
    _retypeset();
    markNeedsSemanticsUpdate();
  }

  /// The font, by the names inside its file.
  FontName get fontName => _fontName;
  FontName _fontName;
  set fontName(FontName value) {
    if (sameFont(_fontName, value)) return;
    _fontName = value;
    _retypeset();
  }

  /// The font size, in logical pixels.
  double get fontSize => _fontSize;
  double _fontSize;
  set fontSize(double value) {
    if (_fontSize == value) return;
    _fontSize = value;
    _retypeset();
  }

  /// The distance from one baseline to the next.
  LineHeight get lineHeight => _lineHeight;
  LineHeight _lineHeight;
  set lineHeight(LineHeight value) {
    if (_lineHeight == value) return;
    _lineHeight = value;
    _retypeset();
  }

  /// The space added between letters, not after a line's last one.
  LetterSpacing get letterSpacing => _letterSpacing;
  LetterSpacing _letterSpacing;
  set letterSpacing(LetterSpacing value) {
    if (_letterSpacing == value) return;
    _letterSpacing = value;
    _retypeset();
  }

  /// Where each line sits across the box.
  HorizontalTextAlign get textAlignHorizontal => _textAlignHorizontal;
  HorizontalTextAlign _textAlignHorizontal;
  set textAlignHorizontal(HorizontalTextAlign value) {
    if (_textAlignHorizontal == value) return;
    _textAlignHorizontal = value;
    _retypeset();
  }

  /// The widget's `layout`: which sides of the box follow the text, and the sizes of the others.
  TextLayout get textLayout => _textLayout;
  TextLayout _textLayout;
  set textLayout(TextLayout value) {
    if (_textLayout == value) return;
    _textLayout = value;
    _plan = null;
    markNeedsLayout();
  }

  /// How far the box reaches above the first line and below the last.
  VerticalTrim get verticalTrim => _verticalTrim;
  VerticalTrim _verticalTrim;
  set verticalTrim(VerticalTrim value) {
    if (_verticalTrim == value) return;
    _verticalTrim = value;
    _plan = null;
    markNeedsLayout();
  }

  /// How the text looks as a whole: its opacity.
  TextAppearance get appearance => _appearance;
  TextAppearance _appearance;
  set appearance(TextAppearance value) {
    if (_appearance == value) return;
    _appearance = value;
    markNeedsPaint();
  }

  /// The fill layers, topmost first.
  List<Fill> get fill => _fill;
  List<Fill> _fill;
  set fill(List<Fill> value) {
    if (listEquals(_fill, value)) return;
    _fill = value;
    _replan();
  }

  /// The stroke, or `null` for none.
  Stroke? get stroke => _stroke;
  Stroke? _stroke;
  set stroke(Stroke? value) {
    if (_stroke == value) return;
    _stroke = value;
    _replan();
  }

  /// The drop and inner shadows, topmost first.
  List<TextEffect> get effects => _effects;
  List<TextEffect> _effects;
  set effects(List<TextEffect> value) {
    if (listEquals(_effects, value)) return;
    _effects = value;
    _replan();
  }

  void _retypeset() {
    _typeset?.dispose();
    _typeset = null;
    _plan = null;
    markNeedsLayout();
  }

  void _replan() {
    _plan = null;
    markNeedsPaint();
  }

  _Typeset _currentTypeset() => _typeset ??= _Typeset(
    text: _text,
    fontName: _fontName,
    fontSize: _fontSize,
    lineHeight: _lineHeight,
    letterSpacing: _letterSpacing,
    align: _textAlignHorizontal,
    // Measured with the paint of the bottom fill when it's solid, so plain text shapes only once.
    first: switch (_fill) {
      [..., final SolidFill bottom] => TextPaintPlan.fillPaint(bottom, Size.zero),
      _ => TextPaintPlan.maskPaint,
    },
  );

  /// The box its layout gives it, before the parent's constraints.
  Size _ownBox() {
    final _Typeset typeset = _currentTypeset();
    switch (_textLayout) {
      case AutoWidth():
        typeset.layoutAt(null);
        return Size(_wholeUp(typeset.width), typeset.contentHeight(_verticalTrim).roundToDouble());
      case AutoHeight(:final width):
        typeset.layoutAt(width);
        return Size(width, typeset.contentHeight(_verticalTrim).roundToDouble());
      case FixedSize(:final width, :final height):
        typeset.layoutAt(width);
        return Size(width, height);
    }
  }

  /// An auto-width text's width: the widest line, rounded up to whole pixels.
  static double _wholeUp(double width) => (width - 1e-4).ceilToDouble().clamp(0, double.infinity);

  Size? _box;

  @override
  double computeMinIntrinsicWidth(double height) => _intrinsicWidth();

  @override
  double computeMaxIntrinsicWidth(double height) => _intrinsicWidth();

  double _intrinsicWidth() => switch (_textLayout) {
    AutoWidth() => _ownBox().width,
    AutoHeight(:final width) || FixedSize(:final width) => width,
  };

  @override
  double computeMinIntrinsicHeight(double width) => _ownBox().height;

  @override
  double computeMaxIntrinsicHeight(double width) => _ownBox().height;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(_ownBox());

  @override
  void performLayout() {
    final Size box = _ownBox();
    if (box != _box) _plan = null;
    _box = box;
    size = constraints.constrain(box);
    assert(() {
      final String? problem = _typeset!.problem;
      if (problem != null && problem != _reported) {
        _reported = problem;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError(problem),
            library: 'design_widgets',
            context: ErrorDescription('while laying out DesignText “$_text”'),
          ),
        );
      }
      return true;
    }());
  }

  String? _reported;

  /// Where the letters go in [box], with the style and width they're laid out at (infinite for left-aligned
  /// auto-width lines) and the first baseline's depth, so other text laid out with it lies exactly over them.
  ({Offset origin, TextStyle style, double width, double baseline}) placementIn(Size box) {
    final _Typeset typeset = _currentTypeset();
    final Offset origin = typeset.origin(box, _verticalTrim, _textLayout);
    return (
      origin: origin,
      style: typeset.textStyle,
      width: typeset._layoutWidth!,
      baseline: origin.dy + typeset._firstBaseline,
    );
  }

  /// Where the letters are drawn in the box, once painted.
  @visibleForTesting
  Offset? get debugTextOrigin => _plan?.at;

  /// How far below the box's top the first baseline is laid out, once painted; drawn, it snaps to whole pixels.
  @visibleForTesting
  double? get debugTextBaseline => _plan == null ? null : _plan!.at.dy + _typeset!._firstBaseline;

  /// A paragraph of the letters as they are laid out, once laid out.
  @visibleForTesting
  ui.Paragraph? get debugParagraph => _typeset?._measure;

  /// The distance between baselines, in logical pixels, once laid out.
  @visibleForTesting
  double? get debugLineHeight => _typeset?.lineHeight;

  @override
  bool hitTestSelf(Offset position) => true;

  TextPaintPlan _currentPlan() {
    final TextPaintPlan? plan = _plan;
    if (plan != null) return plan;
    final _Typeset typeset = _typeset!;
    final Size box = _box!;
    final Offset at = typeset.origin(box, _verticalTrim, _textLayout);
    typeset.sweep();
    return _plan = TextPaintPlan(
      box: box,
      at: at,
      ink: typeset.ink(at),
      fill: _fill,
      stroke: _stroke,
      effects: _effects,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final TextPaintPlan plan = _currentPlan();
    final _Typeset typeset = _typeset!;
    plan.paint(context.canvas, typeset, offset, opacity: _appearance.opacity / 100);
    typeset.swept();
    assert(() {
      if (typeset.problem != null) {
        context.canvas.drawRect(offset & size, ui.Paint()..color = const ui.Color(0x99FF0000));
      }
      return true;
    }());
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _text
      ..textDirection = TextDirection.ltr;
  }

  @override
  void dispose() {
    _typeset?.dispose();
    _typeset = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('text', _text));
    properties.add(DiagnosticsProperty<FontName>('fontName', _fontName));
    properties.add(DoubleProperty('fontSize', _fontSize));
    properties.add(DiagnosticsProperty<LineHeight>('lineHeight', _lineHeight));
    properties.add(DiagnosticsProperty<LetterSpacing>('letterSpacing', _letterSpacing));
    properties.add(EnumProperty<HorizontalTextAlign>('textAlignHorizontal', _textAlignHorizontal));
    properties.add(DiagnosticsProperty<TextLayout>('layout', _textLayout));
    properties.add(EnumProperty<VerticalTrim>('verticalTrim', _verticalTrim));
    properties.add(DiagnosticsProperty<TextAppearance>('appearance', _appearance));
    properties.add(IterableProperty<Fill>('fill', _fill));
    properties.add(DiagnosticsProperty<Stroke>('stroke', _stroke, defaultValue: null));
    properties.add(IterableProperty<TextEffect>('effects', _effects));
  }
}

/// A text shaped in its font: one paragraph per paint, all laid out alike, and the measures of their lines.
final class _Typeset implements TextGlyphs {
  factory _Typeset({
    required String text,
    required FontName fontName,
    required double fontSize,
    required LineHeight lineHeight,
    required LetterSpacing letterSpacing,
    required HorizontalTextAlign align,
    required (Object, ui.Paint) first,
  }) {
    final LoadedFont? font = DesignFonts.of(fontName);
    final String? problem = font == null || !font.isPickable ? DesignFonts.problemWith(fontName) : null;
    final _Measures measures = font == null ? _missing(fontName, fontSize) : _measures(font, fontSize);
    return _Typeset._(
      text,
      fontSize,
      problem,
      measures.ascent,
      measures.descent,
      measures.capHeight,
      switch (lineHeight) {
        AutoLineHeight() => measures.auto,
        PixelLineHeight(:final value) => value,
        // Rounded to whole pixels, as Auto is.
        PercentLineHeight(:final value) => (fontSize * value / 100).roundToDouble(),
      },
      letterSpacing.at(fontSize),
      measures.family,
      measures.weight,
      measures.style,
      align,
      first,
    );
  }

  _Typeset._(
    this._text,
    this._fontSize,
    this.problem,
    this._ascent,
    this._descent,
    this._capHeight,
    this.lineHeight,
    this._letterSpacing,
    this._family,
    this._weight,
    this._style,
    HorizontalTextAlign align,
    (Object, ui.Paint) first,
  ) : _paragraphStyle = _styles[align.index],
      _alignment = switch (align) {
        .left => 0,
        .center => 0.5,
        .right => 1,
      },
      _measureKey = first.$1 {
    _measure = _build(_text, first.$2);
    _drawn[_measureKey] = <ui.Paragraph>[_measure];
  }

  final String _text;
  final double _fontSize;

  /// Why the font can't be drawn as named, or `null` when it can.
  final String? problem;

  final double _ascent;
  final double _descent;
  final double _capHeight;
  final String _family;
  final FontWeight _weight;
  final FontStyle _style;
  final double _alignment;
  final ui.ParagraphStyle _paragraphStyle;

  /// The distance between baselines, in logical pixels.
  final double lineHeight;

  /// The letter spacing, in logical pixels. The engine adds it after a line's last letter too; [layoutAt] and
  /// [origin] take that out.
  final double _letterSpacing;

  /// One paragraph style per alignment, shared by every text.
  static final List<ui.ParagraphStyle> _styles = <ui.ParagraphStyle>[
    for (final HorizontalTextAlign align in HorizontalTextAlign.values)
      ui.ParagraphStyle(textAlign: align.textAlign, textDirection: TextDirection.ltr),
  ];

  /// The line breaks that end a line's own text.
  static final RegExp _lineEnd = RegExp('[\n\r\u2028]+\$');

  /// What a style's name may put between its words, as `Semi Bold`, `Semi_Bold` or `Semi-Bold`.
  static final RegExp _wordBreaks = RegExp('[ _-]');

  /// [font]'s measures at [fontSize]; Auto is its own line height, rounded to whole pixels.
  static _Measures _measures(LoadedFont font, double fontSize) {
    final double em = fontSize / font.file.unitsPerEm;
    return (
      ascent: font.file.ascender * em,
      descent: font.file.descender * em,
      capHeight: font.file.capHeight * em,
      auto: ((font.file.ascender + font.file.descender + font.file.lineGap) * em).roundToDouble(),
      family: font.flutterFamily,
      weight: font.weight,
      style: font.style,
    );
  }

  /// A missing font's likely measures: the named family, if Flutter has one, with the weight its style suggests.
  static _Measures _missing(FontName name, double fontSize) {
    final (FontWeight weight, FontStyle style) = _guess(name.style);
    return (
      ascent: fontSize * 0.8,
      descent: fontSize * 0.2,
      capHeight: fontSize * 0.7,
      auto: (fontSize * 1.2).roundToDouble(),
      family: name.family,
      weight: weight,
      style: style,
    );
  }

  /// Each paint's letters: the whole text in one paragraph, or line by line when [_lineStarts] is set.
  Map<Object, List<ui.Paragraph>> _drawn = <Object, List<ui.Paragraph>>{};
  Object _measureKey;

  /// The whole text laid out, measured, and drawn as well while lines aren't drawn apart.
  late ui.Paragraph _measure;

  /// The paragraphs the new plan draws, while its first paint sorts out the old ones.
  Map<Object, List<ui.Paragraph>>? _kept;

  /// Where each line starts when lines are drawn apart: the text engine spaces lines by whole pixels, the line height
  /// may not be whole.
  List<int>? _lineStarts;

  /// The width every paragraph is laid out at; `null` until the first layout.
  double? _layoutWidth;

  /// The widest line's letters, without the spacing after the last one, or the fixed width.
  double get width => _width!;
  double? _width;

  /// The widest line as the engine measures it, with the spacing after its last letter.
  double? _widest;

  /// The lines, and the first one's baseline, of the measuring paragraph's layout.
  int _lines = 1;
  double _firstBaseline = 0;

  /// As TextPainter does: unbounded to find the widest line, then at it, so alignment has a width to work in.
  double _widestLine() {
    _measure.layout(const ui.ParagraphConstraints(width: double.infinity));
    _layoutWidth = double.infinity;
    _measured();
    return _measure.maxIntrinsicWidth;
  }

  ui.Paragraph _build(String text, ui.Paint paint) {
    final ui.ParagraphBuilder builder = ui.ParagraphBuilder(_paragraphStyle)
      ..pushStyle(
        ui.TextStyle(
          foreground: paint,
          fontFamily: _family,
          fontSize: _fontSize,
          fontWeight: _weight,
          fontStyle: _style,
          height: _fontSize == 0 ? null : lineHeight / _fontSize,
          letterSpacing: _letterSpacing,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      )
      ..addText(text);
    final ui.Paragraph paragraph = builder.build();
    final double? width = _layoutWidth;
    if (width != null) paragraph.layout(ui.ParagraphConstraints(width: width));
    return paragraph;
  }

  List<ui.Paragraph> _letters(ui.Paint paint) {
    final List<int>? starts = _lineStarts;
    if (starts == null) return <ui.Paragraph>[_build(_text, paint)];
    return <ui.Paragraph>[
      for (int i = 0; i < starts.length; i++)
        _build(
          _text.substring(starts[i], i + 1 < starts.length ? starts[i + 1] : _text.length).replaceFirst(_lineEnd, ''),
          paint,
        ),
    ];
  }

  /// Lays every paragraph out at [fixedWidth], or at its widest line when `null`.
  void layoutAt(double? fixedWidth) {
    final double widest = fixedWidth ?? (_widest ??= _widestLine());
    _width = fixedWidth ?? widest - _letterSpacing;
    // Left-aligned lines need no width (unbounded, as TextPainter). A fixed width adds back the trailing spacing the
    // engine counts in, plus a hair, so a line that just fits neither breaks nor fills it; [origin] aligns the lines.
    final double layoutWidth = switch (fixedWidth) {
      null when _alignment == 0 => double.infinity,
      null => widest + (_letterSpacing != 0 ? 1 : 0),
      _ => math.max(0, fixedWidth + _letterSpacing + (_letterSpacing != 0 ? 1e-3 : 0)),
    };
    if (layoutWidth == _layoutWidth) return;
    _layoutWidth = layoutWidth;
    _measure.layout(ui.ParagraphConstraints(width: layoutWidth));
    if (_measured()) return;
    for (final List<ui.Paragraph> letters in _drawn.values) {
      for (final ui.Paragraph paragraph in letters) {
        if (!identical(paragraph, _measure)) paragraph.layout(ui.ParagraphConstraints(width: layoutWidth));
      }
    }
  }

  /// Reads the measuring paragraph's lines, and forgets what was drawn when they broke elsewhere; returns whether
  /// it forgot.
  bool _measured() {
    final int lines = _measure.numberOfLines;
    _lines = lines < 1 ? 1 : lines;
    // The engine draws the first baseline at the alphabetic one rounded to whole pixels; the canvas rounds the
    // paragraph's position too, so drawing this far above lands on the baseline rounded once.
    _firstBaseline = _measure.alphabeticBaseline.roundToDouble();
    final List<int>? starts = _lines > 1 && (lineHeight - lineHeight.roundToDouble()).abs() > 1e-3
        ? _startsOfLines()
        : null;
    if (listEquals(starts, _lineStarts)) return false;
    _forgetDrawn();
    _lineStarts = starts;
    return true;
  }

  List<int> _startsOfLines() {
    final List<int> starts = <int>[0];
    int line = 0;
    for (int i = 0; i < _text.length; i++) {
      final int? at = _measure.getLineNumberAt(i);
      if (at != null && at > line) {
        line = at;
        starts.add(i);
      }
    }
    return starts;
  }

  /// From the box's top to the last line's end: its baseline when trimmed to cap height.
  double contentHeight(VerticalTrim trim) => switch (trim) {
    .standard => _lines * lineHeight,
    .capHeightToBaseline => (_lines - 1) * lineHeight + _capHeight,
  };

  /// Where the paragraphs are drawn in a [box] so the first baseline sits where the line height and trim put it.
  Offset origin(Size box, VerticalTrim trim, TextLayout layout) {
    final double content = contentHeight(trim);
    final double top = switch (layout) {
      FixedSize(verticalAlign: .center) => (box.height - content) / 2,
      FixedSize(verticalAlign: .bottom) => box.height - content,
      _ => 0,
    };
    // Each line's leading splits evenly around the font's ascent and descent.
    final double baseline = switch (trim) {
      .standard => lineHeight / 2 + (_ascent - _descent) / 2,
      .capHeightToBaseline => _capHeight,
    };
    // Each line aligns by its letters, without the spacing after the last one, which the engine counts in. It starts
    // left-aligned lines half a spacing in.
    final double x = _alignment == 0 ? -_letterSpacing / 2 : _alignment * (box.width - _layoutWidth! + _letterSpacing);
    return Offset(x, top + baseline - _firstBaseline);
  }

  /// The style that lays the letters out as this does.
  TextStyle get textStyle => TextStyle(
    fontFamily: _family,
    fontSize: _fontSize,
    fontWeight: _weight,
    fontStyle: _style,
    height: _fontSize == 0 ? null : lineHeight / _fontSize,
    letterSpacing: _letterSpacing,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Where the letters' ink can reach when drawn at [at].
  Rect ink(Offset at) => (at & Size(width, _lines * lineHeight)).inflate(_fontSize / 2);

  @override
  void draw(ui.Canvas canvas, Object key, ui.Paint paint, ui.Offset at) {
    final List<ui.Paragraph> letters = _drawn[key] ??= _letters(paint);
    _kept?[key] = letters;
    if (_lineStarts == null) {
      canvas.drawParagraph(letters.single, at);
      return;
    }
    // Each line's paragraph has the first line's baseline; one line height apart.
    for (int i = 0; i < letters.length; i++) {
      canvas.drawParagraph(letters[i], at.translate(0, i * lineHeight));
    }
  }

  /// Whether a plan has painted with these paragraphs; until then there is nothing old to let go of.
  bool _painted = false;

  /// Starts keeping only the paragraphs the next paint draws.
  void sweep() {
    if (_painted) _kept = <Object, List<ui.Paragraph>>{};
    _painted = true;
  }

  /// Lets go of the paragraphs the last paint didn't draw.
  void swept() {
    final Map<Object, List<ui.Paragraph>>? kept = _kept;
    if (kept == null) return;
    _kept = null;
    for (final MapEntry<Object, List<ui.Paragraph>> e in _drawn.entries) {
      if (!kept.containsKey(e.key)) _dispose(e.value);
    }
    _drawn = kept;
    if (_lineStarts == null && !kept.containsKey(_measureKey) && kept.isNotEmpty) {
      // Every paragraph is laid out alike, so any drawn one measures as well.
      _measure.dispose();
      _measureKey = kept.keys.first;
      _measure = kept.values.first.single;
    }
  }

  void _forgetDrawn() {
    for (final List<ui.Paragraph> letters in _drawn.values) {
      _dispose(letters);
    }
    _drawn = <Object, List<ui.Paragraph>>{};
  }

  /// Disposes [letters], all but the measuring paragraph.
  void _dispose(List<ui.Paragraph> letters) {
    for (final ui.Paragraph paragraph in letters) {
      if (!identical(paragraph, _measure)) paragraph.dispose();
    }
  }

  void dispose() {
    final Set<ui.Paragraph> all = Set<ui.Paragraph>.identity()
      ..add(_measure)
      ..addAll(_drawn.values.expand((List<ui.Paragraph> letters) => letters))
      ..addAll(_kept?.values.expand((List<ui.Paragraph> letters) => letters) ?? const <ui.Paragraph>[]);
    for (final ui.Paragraph paragraph in all) {
      paragraph.dispose();
    }
    _drawn = <Object, List<ui.Paragraph>>{};
    _kept = null;
  }

  /// The weight and slant a style's name suggests, as `Semi Bold Italic`.
  static (FontWeight, FontStyle) _guess(String style) {
    final String name = style.toLowerCase().replaceAll(_wordBreaks, '');
    final int weight = switch (name) {
      _ when name.contains('thin') || name.contains('hairline') => 100,
      _ when name.contains('extralight') || name.contains('ultralight') => 200,
      _ when name.contains('light') => 300,
      _ when name.contains('medium') => 500,
      _ when name.contains('semibold') || name.contains('demibold') => 600,
      _ when name.contains('extrabold') || name.contains('ultrabold') => 800,
      _ when name.contains('bold') => 700,
      _ when name.contains('black') || name.contains('heavy') => 900,
      _ => 400,
    };
    final bool italic = name.contains('italic') || name.contains('oblique');
    return (FontWeight(weight), italic ? FontStyle.italic : FontStyle.normal);
  }
}

/// A font's vertical measures at a size, in logical pixels, and how Flutter picks it.
typedef _Measures = ({
  double ascent,
  double descent,
  double capHeight,
  double auto,
  String family,
  FontWeight weight,
  FontStyle style,
});
