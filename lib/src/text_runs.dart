import 'dart:ui' show TextRange;

import 'code_point_at.dart';
import 'emoji_sequence.dart';
import 'fill.dart';
import 'font_measures.dart';
import 'font_name.dart';
import 'font_outlines.dart';
import 'font_registry.dart';
import 'font_shaping.dart' show isInvisibleToShaping;
import 'letter_case.dart';
import 'loaded_font.dart';
import 'pattern_resources.dart' show drawingFillsEqual;
import 'styled_text_segment.dart';
import 'synthesized_position.dart';
import 'text_run.dart';
import 'text_style.dart';
import 'text_underline.dart';
import 'type_details.dart';
import 'typography.dart';
import 'variable_font_axes.dart';

/// The starts of the runs that take the same fill, which is null for the text's own fill.
final class TextFillGroup {
  /// The run starts [runs] and their shared [fill].
  const TextFillGroup({required this.runs, required this.fill});

  /// The start offsets of the runs using [fill].
  final Set<int> runs;

  /// The shared fill or null to use the text's own fill.
  final List<Fill>? fill;
}

/// A text's fonts and runs: the text as one run in its own style, and, for a text of mixed styles or of letters its
/// font lacks, its runs styled apart, each in the font that draws it.
final class TextRuns {
  /// [text]'s runs, of [segments] when it has them, in [style]: each segment's own style over the text's, split where
  /// its font lacks a letter; a superscript or subscript the font has no forms for synthesized.
  factory TextRuns.resolve({
    required FontRegistry fonts,
    required String text,
    required List<StyledTextSegment> segments,
    required TypesetStyle style,
  }) {
    final bool plain = segments.every((StyledTextSegment s) => s.isPlainCharacters);
    final _ResolvedRun base = _resolveRun(fonts, TextRange(start: 0, end: text.length), text, style, synthesize: plain);
    final Set<String> missingSegments = <String>{};
    return TextRuns._(
      fonts: fonts,
      missingSegments: missingSegments,
      base: base.run,
      problem: base.problem,
      capHeight: base.full.capHeight,
      autoLineHeight: base.full.auto,
      rise: base.rise,
      text: text,
      runs: plain && !TextEmoji.hasAny(text, base.drawn?.outlines) && !_lacksAny(base.drawn, text)
          ? const <TextRun>[]
          : _runsOf(
              fonts,
              text,
              plain ? <StyledTextSegment>[StyledTextSegment(text)] : segments,
              style,
              missingSegments,
            ),
    );
  }

  TextRuns._({
    required this._fonts,
    required this.missingSegments,
    required this.base,
    required this._problem,
    required this.capHeight,
    required this.autoLineHeight,
    required this.rise,
    required String text,
    required this.runs,
  }) : joined = <TextRange>[
         for (final TextRun run in runs.isEmpty ? <TextRun>[base] : runs)
           if (run.font case final LoadedFont font
               when !run.missing &&
                   run.emoji == null &&
                   run.letterSpacing != 0 &&
                   !run.featuresOff.any(_ligatureFeatures.contains))
             ...font.ligatures.rangesIn(text, run.start, run.end),
       ];

  static const Set<String> _ligatureFeatures = <String>{'liga', 'clig', 'rlig'};

  /// The text as one run, in its own style: what every glyph of a text of one style is in. Its font is null when it
  /// can't be drawn as named.
  final TextRun base;

  final FontRegistry _fonts;

  /// Missing explicit segment fonts whose fallback remains drawable.
  final Set<String> missingSegments;

  /// Why the font can't be drawn as named, or `null` when it can.
  String? get problem {
    if (_problem != null) return _problem;
    for (final TextRun run in <TextRun>[base, ...runs]) {
      if (run.font case final LoadedFont font) {
        final String? problem = _fonts.problemWith(FontName(font.file.family, font.styleName));
        if (problem != null) return problem;
      }
    }
    return null;
  }

  final String? _problem;

  /// How tall the font's capitals are at the text's own size.
  final double capHeight;

  /// What Auto line height is for the text's font and size, however its lines are spaced: the caret's height.
  final double autoLineHeight;

  /// How far above its line's baseline each glyph's baseline is: a synthesized superscript's, or below, a subscript's.
  final double rise;

  /// Where each ligature in a spaced run starts and ends, from the run's font and features. The engine doesn't join
  /// spaced letters; enabled ligatures are joined here, one glyph and one spacing each.
  final List<TextRange> joined;

  /// The text's runs styled apart, in order, covering it; empty for a text of one style, which [base] describes.
  final List<TextRun> runs;

  /// Whether the text is drawn by its [runs].
  bool get mixed => runs.isNotEmpty;

  /// Whether a line is drawn along any of the letters.
  bool get hasDecoration => mixed ? runs.any((TextRun r) => r.decoration != .none) : base.decoration != .none;

  /// The run the text's character [index] is in; the last for one past the end.
  TextRun runAt(int index) {
    for (final TextRun r in runs) {
      if (index < r.end) return r;
    }
    return runs.last;
  }

  /// The run the text's character [index] is in.
  TextRun runOf(int index) => mixed ? runAt(index) : base;

  /// Whether every glyph's font has outlines to draw it with.
  bool get drawable => mixed
      ? runs.every((TextRun r) => r.font?.outlines != null && r.font?.shaper != null)
      : base.font?.outlines != null && base.font?.shaper != null;

  /// How far below a line's top its baseline is.
  double baselineInLine(VerticalTrim trim) => switch (trim) {
    .standard => base.lineHeight / 2 + (base.ascent - base.descent) / 2,
    .capHeightToBaseline => capHeight,
  };

  /// The runs grouped by the fill they take, each group by its runs' starts, with its fill (null for the text's); null
  /// for a text of one fill.
  List<TextFillGroup>? fillGroups() {
    if (!mixed || runs.every((TextRun r) => r.fill == null)) return null;
    final List<TextFillGroup> groups = <TextFillGroup>[];
    for (final TextRun r in runs) {
      final int at = groups.indexWhere((TextFillGroup g) => drawingFillsEqual(g.fill, r.fill));
      if (at < 0) {
        groups.add(TextFillGroup(runs: <int>{r.start}, fill: r.fill));
      } else {
        groups[at].runs.add(r.start);
      }
    }
    return <TextFillGroup>[
      for (final TextFillGroup group in groups)
        TextFillGroup(runs: Set<int>.unmodifiable(group.runs), fill: group.fill),
    ];
  }

  /// Whether [font] lacks a glyph for a letter of [text] that a fallback font draws.
  static bool _lacksAny(LoadedFont? font, String text) {
    final FontOutlines? outlines = font?.outlines;
    if (outlines == null) return false;
    for (final int c in text.runes) {
      if (!isInvisibleToShaping(c) && outlines.glyphOf(c) == 0) return true;
    }
    return false;
  }

  static final RegExp _mark = RegExp(r'\p{M}', unicode: true);

  static double _letterSpacing(LetterSpacing spacing, double size, double factor) =>
      spacing is PixelLetterSpacing ? spacing.value * factor : spacing.at(size);

  /// Applies the run's axes, using its scaled font size for automatic optical size.
  static LoadedFont? _variedFont(LoadedFont? font, VariableFontAxes axes, double size) {
    if (font == null) return null;
    final VariableFontAxes settings =
        axes.opticalSize == null && font.file.axes.any((FontAxis axis) => axis.tag == FontAxisTag.opticalSize)
        ? axes.copyWith(opticalSize: size)
        : axes;
    return settings.isEmpty ? font : font.varied(settings);
  }

  static _ResolvedRun _resolveRun(
    FontRegistry fonts,
    TextRange range,
    String text,
    TypesetStyle style, {
    StyledTextSegment? segment,
    bool synthesize = true,
  }) {
    final DesignTypography? own = segment?.typography;
    final FontName name = own?.fontName ?? style.fontName;
    final VariableFontAxes axes =
        own?.variableFontAxes ?? (own?.fontName == null ? style.variations : VariableFontAxes.none);
    final LoadedFont? named = fonts.of(name);
    final (:double size, :double factor) = style.scale(own?.fontSize ?? style.fontSize);
    final LoadedFont? font = _variedFont(named, axes, size);
    final bool base = segment == null;
    final String? problem = (base ? font == null || !font.isPickable : named == null && own?.fontName != null)
        ? fonts.problemWith(name)
        : null;
    final FontMeasures full = font == null ? FontMeasures.missing(name, size) : FontMeasures.of(font, size);
    final double height = switch (own?.lineHeight ?? style.lineHeight) {
      AutoLineHeight() => full.auto,
      PixelLineHeight(:final value) => value * factor,
      PercentLineHeight(:final value) => (size * value / 100).roundToDouble(),
    };
    final TypeDetails details = mergeDetails(style.details, own?.details);
    final TextCase letterCase = own?.letterCase ?? style.textCase;
    final Map<String, bool> features = details.featureTags(letterCase: letterCase);
    final String? tag = switch (details.position ?? TypeDetails.defaultPosition) {
      .superscript => 'sups',
      .subscript => 'subs',
      .normal => null,
    };
    // The drawn letters can be smaller and heavier while their lines keep the original metrics.
    final bool synthesized =
        font != null &&
        tag != null &&
        synthesize &&
        SynthesizedPosition.lacksForms(font, base ? text : letterCase.apply(segment.characters), tag);
    final LoadedFont? drawn = synthesized ? heavierFont(font, SynthesizedPosition.weight) : font;
    final double drawnSize = synthesized ? size * SynthesizedPosition.scale : size;
    final FontMeasures measures = drawn == null || !synthesized ? full : FontMeasures.of(drawn, drawnSize);
    final double rise = synthesized ? SynthesizedPosition.rise(tag, size) : 0;
    final TextUnderline underline = TextUnderline.of(style.underline);
    return _ResolvedRun(
      run: TextRun(
        start: range.start,
        end: range.end,
        font: base && drawn?.isPickable != true ? null : drawn,
        fontSize: drawnSize,
        lineHeight: height,
        letterSpacing:
            _letterSpacing(own?.letterSpacing ?? style.letterSpacing, size, factor) +
            (synthesized ? SynthesizedPosition.spacing * drawnSize : 0),
        ascent: full.ascent,
        descent: full.descent,
        family: measures.family,
        weight: measures.weight,
        style: measures.style,
        variations: measures.variations,
        featuresOn: <String>{
          for (final MapEntry<String, bool>(:String key, :bool value) in features.entries)
            if (value && !(synthesized && key == tag)) key,
        },
        featuresOff: <String>{
          for (final MapEntry<String, bool>(:String key, :bool value) in features.entries)
            if (!value) key,
        },
        decoration: own?.decoration ?? style.decoration,
        underline: (base ? underline : underline.under(own?.underlineDetails)).scaledBy(factor),
        fill: segment?.fill,
        rise: base ? 0 : rise,
      ),
      problem: problem,
      full: full,
      drawn: drawn,
      rise: rise,
    );
  }

  /// [run] split where its font lacks a letter, each such stretch drawn in the fallback font for it, at the run's
  /// weight; the run's own lines kept.
  static Iterable<TextRun> _withFallbacks(
    FontRegistry fonts,
    TextRun run,
    String text, {
    required bool autoHeight,
  }) sync* {
    final LoadedFont? font = run.font;
    final FontOutlines? outlines = font?.outlines;
    if (font == null || outlines == null) {
      yield run;
      return;
    }
    LoadedFont current = font;
    int start = run.start;
    int at = run.start;
    while (at < run.end) {
      final TextEmoji? image = TextEmoji.at(text, at, run.end, outlines);
      if (image != null) {
        fonts.observeEmojiFamily();
        if (at > start) yield run.inFont(start, at, current);
        yield run.asEmoji(image, autoHeight: autoHeight);
        at = image.end;
        start = at;
        current = font;
        continue;
      }
      final int c = at + 1 == run.end ? text.codeUnitAt(at) : codePointAt(text, at);
      final int length = c > 0xFFFF ? 2 : 1;
      final LoadedFont drawn = _fontOf(fonts, c, font, at > run.start ? current : font);
      if (!isInvisibleToShaping(c) && drawn.outlines?.glyphOf(c) == 0) {
        if (at > start) yield run.inFont(start, at, current);
        yield run.copyWith(start: at, end: at + length, missing: true);
        at += length;
        start = at;
        current = font;
        continue;
      }
      if (!identical(drawn, current)) {
        if (at > start) yield run.inFont(start, at, current);
        start = at;
        current = drawn;
      }
      at += length;
    }
    if (start < run.end) yield run.inFont(start, run.end, current);
  }

  static LoadedFont _fontOf(FontRegistry fonts, int code, LoadedFont named, LoadedFont previous) {
    if (isInvisibleToShaping(code)) return previous;
    // A mark stays in the base's font when it has an outline there.
    if (code > 0x7F && code != 0x20E3 && _mark.hasMatch(String.fromCharCode(code))) {
      final LoadedFont drawn = fonts.fallbacks.drawing(code, previous);
      if (drawn.outlines?.glyphOf(code) != 0) return drawn;
    }
    return fonts.fallbacks.drawing(code, named);
  }

  /// Each of [segments] as a run of [text], its own style over [style], split where its font lacks a letter.
  static List<TextRun> _runsOf(
    FontRegistry fonts,
    String text,
    List<StyledTextSegment> segments,
    TypesetStyle style,
    Set<String> missingSegments,
  ) {
    final List<TextRun> runs = <TextRun>[];
    int at = 0;
    for (final StyledTextSegment s in segments) {
      final int end = at + s.characters.length;
      if (end == at) continue;
      final _ResolvedRun resolved = _resolveRun(
        fonts,
        TextRange(start: at, end: end),
        text,
        style,
        segment: s,
      );
      if (resolved.problem case final String problem) missingSegments.add(problem);
      final TextRun run = resolved.run;
      runs.addAll(
        _withFallbacks(fonts, run, text, autoHeight: (s.typography?.lineHeight ?? style.lineHeight) is AutoLineHeight),
      );
      at = end;
    }
    return runs;
  }
}

final class _ResolvedRun {
  const _ResolvedRun({
    required this.run,
    required this.problem,
    required this.full,
    required this.drawn,
    required this.rise,
  });

  final TextRun run;
  final String? problem;
  final FontMeasures full;
  final LoadedFont? drawn;
  final double rise;
}
