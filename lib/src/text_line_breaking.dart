import 'dart:math' as math;
import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;

import 'font_outlines.dart';
import 'font_shaping.dart' show joinsAcrossText;
import 'loaded_font.dart' show LoadedFontReading;
import 'paragraph_breaks.dart';
import 'text_hanging.dart';
import 'text_line_layout.dart';
import 'text_lines.dart';
import 'text_paragraph_pool.dart';
import 'text_paragraphs.dart';
import 'text_pieces.dart';
import 'text_runs.dart';
import 'text_style.dart';
import 'text_tolerances.dart';
import 'text_work_counts.dart';
import 'text_wrap_rules.dart';
import 'typography.dart';

/// Width measurements for one pass of the line breaker.
final class TextLineWidths {
  /// The rounded line adjustments, fitting clusters and their widths.
  const TextLineWidths({
    this.roundedLines,
    this.clusters = const <int>[],
    this.fit = _noFit,
    this.syllableBreaks = const <int, (int, int)>{},
    this.syllabicTracking = false,
  });

  /// The adjustments to the engine's line widths, by line index.
  final Map<int, double>? roundedLines;

  /// The engine offsets at which a break does not split a glyph, from the first.
  final List<int> clusters;

  /// Source offsets inside a native syllable, with that syllable's bounds.
  final Map<int, (int, int)> syllableBreaks;

  /// Whether any native syllable uses nonzero tracking.
  final bool syllabicTracking;

  /// The [clusters] after [first] and before [last], from the last of them.
  Iterable<int> clustersBetween(int first, int last) sync* {
    int low = 0, high = clusters.length;
    while (low < high) {
      final int middle = (low + high) >> 1;
      if (clusters[middle] < last) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    for (int i = low - 1; i >= 0 && clusters[i] > first; i--) {
      yield clusters[i];
    }
  }

  /// The width between two offsets in the measuring paragraph.
  final double? Function(int from, int to) fit;

  static double? _noFit(int from, int to) => null;
}

/// Supplies width measurements for the current pieces and measuring paragraph.
typedef MeasureTextLineWidths = TextLineWidths Function(
  TextPieces pieces,
  TextParagraphPool pool,
  double? justifyTo, {
  required bool unbounded,
});

/// Breaks a text's lines in a box.
final class TextLineBreaker {
  /// The inputs for each layout and the source of its line widths.
  const TextLineBreaker({
    required this._runs,
    required this._paragraphs,
    required this._hanging,
    required this._pieces,
    required this._layout,
    required this._measuredWith,
    required this._measureWidths,
    this._counts,
  });

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  final TextPieces _pieces;
  final TypesetLayout _layout;
  final KeyedPaint _measuredWith;
  final MeasureTextLineWidths _measureWidths;
  final TextWorkCounts? _counts;

  /// Returns the layout for [boxWidth] and the requested truncation limits.
  TextLineLayout layoutAt(double? boxWidth, {int? maxLines, double? maxHeight, VerticalTrim trim = .standard}) {
    final (:layout, :pool) = measureAt(boxWidth, maxLines: maxLines, maxHeight: maxHeight, trim: trim);
    pool.dispose();
    return layout;
  }

  /// Returns the layout and its measuring paragraph pool, which the caller owns.
  ({TextLineLayout layout, TextParagraphPool pool}) measureAt(
    double? boxWidth, {
    int? maxLines,
    double? maxHeight,
    VerticalTrim trim = .standard,
  }) {
    final TextParagraphPool pool = TextParagraphPool(
      runs: _runs,
      paragraphs: _paragraphs,
      pieces: _pieces,
      layout: _layout,
      measuredWith: _measuredWith,
      counts: _counts,
    );
    try {
      final TextLineLayout layout = _LinePass(
        _runs,
        _paragraphs,
        _hanging,
        _pieces,
        pool,
        _measureWidths,
        _layout,
      ).layoutAt(boxWidth, maxLines: maxLines, maxHeight: maxHeight, trim: trim);
      return (layout: layout, pool: pool);
    } catch (_) {
      pool.dispose();
      rethrow;
    }
  }
}

final class _LinePass {
  _LinePass(this._runs, this._paragraphs, this._hanging, this._pieces, this._pool, this._measureWidths, this._layout)
    : _lines = _LineDraft(runs: _runs, paragraphs: _paragraphs, hanging: _hanging, layout: _layout);

  /// The most passes that can move breaks as words shift between lines.
  static const int _breakPassLimit = 8;

  final TextRuns _runs;
  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  TextPieces _pieces;
  final _LineDraft _lines;
  final TextParagraphPool _pool;
  final MeasureTextLineWidths _measureWidths;
  final TypesetLayout _layout;

  /// How far across the room a line leaves it sits: 0 at the left, 0.5 centred, 1 at the right.
  double get _alignment => _layout.alignmentShare;

  /// Whether its lines are justified: laid out left-aligned, then each stretched to the box by its spaces.
  bool get _justified => _layout.justified;

  /// How each paragraph's words are shared between its lines, in a box of a set width.
  TextWrapStyle get _wrap => _layout.wrapStyle;

  String get _text => _paragraphs.text;

  /// Whether the box takes its width from the widest line.
  bool _unbounded = false;

  /// The widest line, its advances on the layout grid; null for a font without outlines.
  double? _gridWidest;

  /// The rounded fitting widths for the current measuring paragraph.
  TextLineWidths? _fittingWidths;

  TextLineWidths get _fitting => _fittingWidths ??= _measureWidths(_pieces, _pool, _lines.justifyTo, unbounded: false);

  /// Where a truncated last line broken inside a word ends, and the kerning between the letters either side, which
  /// counts in the line's width as it's aligned; null when none is.
  ({int at, double kerning})? _brokenKerning;

  /// Where each line of the measuring paragraph starts in the text.
  List<int> startsOfLines() {
    final List<int> starts = <int>[0];
    int line = 0;
    for (int i = 0; i < _text.length; i++) {
      final int? at = _pool.measure.engine.getLineNumberAt(_pieces.index(i));
      if (at != null && at > line) {
        // A line an indent too wide for the box is alone on starts where the next does, holding none of the text.
        for (; line < at; line++) {
          starts.add(i);
        }
      }
    }
    return starts;
  }

  /// As TextPainter does: unbounded to find the widest line, then at it, so alignment has a width to work in.
  double _widestLine() {
    _pool.measure.engine.layout(const ui.ParagraphConstraints(width: double.infinity));
    _lines.layoutWidth = double.infinity;
    _measured();
    final Map<int, double>? roundings = _measureWidths(_pieces, _pool, null, unbounded: true).roundedLines;
    // A paragraph set in further than the rest is as wide as its letters and its indent.
    final List<int> starts = _paragraphs.indentsDiffer ? startsOfLines() : const <int>[];
    final List<int> ofRuns = _runs.mixed ? startsOfLines() : const <int>[];
    _gridWidest = roundings == null && starts.isEmpty
        ? null
        : <double>[
            // Laid out unbounded, a centered or right-aligned text has no line metrics to give: one line, the widest.
            for (int line = 0; line < _lines.count; line++)
              switch (_pool.measure.engine.getLineMetricsAt(line)?.width) {
                    final double width when width.isFinite => width,
                    _ => _pool.measure.engine.maxIntrinsicWidth,
                  } +
                  (roundings?[line] ?? 0) +
                  _hanging.widthChangeOf(line) +
                  (line < starts.length ? _paragraphs.extraIndentOf(starts[line]) : 0) -
                  (_runs.mixed ? _lastRunSpacing(ofRuns, line) : 0),
          ].fold<double>(0, math.max);
    return _pool.measure.engine.maxIntrinsicWidth;
  }

  /// How much more than the text's own the letter spacing after [line]'s last letter is: no line's width has it.
  double _lastRunSpacing(List<int> starts, int line) {
    if (_text.isEmpty) return 0;
    final int end = line + 1 < starts.length ? starts[line + 1] : _text.length;
    final int last = withoutTextLineBreaks(_text, 0, end) - 1;
    return _runs.runAt(last).letterSpacing - _runs.base.letterSpacing;
  }

  /// Lays every paragraph out in a box [boxWidth] wide, or at its widest line when `null`; with lines past [maxLines],
  /// or past what a box [maxHeight] tall holds, cut off.
  TextLineLayout layoutAt(double? boxWidth, {int? maxLines, double? maxHeight, VerticalTrim trim = .standard}) {
    _unbounded = boxWidth == null;
    // A list's lines are laid out in the box less their indent, and set in by it.
    final double? fixedWidth = boxWidth == null ? null : math.max(0, boxWidth - _paragraphs.indent);
    _lines.justifyTo = _justified ? fixedWidth : null;
    final ({int? lines, double? height, VerticalTrim trim})? limits = maxLines == null && maxHeight == null
        ? null
        : (lines: maxLines, height: maxHeight, trim: trim);
    final double layoutWidth = _measureAt(boxWidth, fixedWidth);
    if (fixedWidth != null) {
      _fitLines(boxWidth!, fixedWidth);
      if (_lines.count > 1 && _fitting.syllabicTracking) _fitTrackedSyllables(fixedWidth);
      if (_wrap != .auto) _applyWrapStyle(fixedWidth, layoutWidth);
      _keepSyllablesWhole();
    }
    _lines.shown = _lines.count;
    if (limits != null) _applyLimits(limits, layoutWidth);
    return TextLineLayout(
      runs: _runs,
      paragraphs: _paragraphs,
      hanging: _hanging,
      layout: _layout,
      pieces: _pieces,
      lineStarts: startsOfLines(),
      textLength: _text.length,
      starts: _lines.starts,
      shifts: _lines.shifts,
      tops: _lines.tops,
      count: _lines.count,
      firstBaseline: _lines.firstBaseline,
      shown: _lines.shown,
      truncated: _lines.truncated,
      justifyTo: _lines.justifyTo,
      boxWidth: _lines.boxWidth,
      layoutWidth: _lines.layoutWidth,
      width: _lines.width,
    );
  }

  double _measureAt(double? boxWidth, double? fixedWidth) {
    final double widest = fixedWidth ?? _widestLine();
    // An empty text has no letter to carry the spacing the widest line counts after it.
    _lines.width =
        boxWidth ?? (_gridWidest ?? widest) - (_text.isEmpty ? 0 : _runs.base.letterSpacing) + _paragraphs.indent;
    // Left-aligned lines need no width (unbounded, as TextPainter). A fixed width adds back the trailing spacing the
    // engine counts in, plus a hair, so a line that just fits neither breaks nor fills it; [origin] aligns the lines.
    final double layoutWidth = switch (fixedWidth) {
      null when _alignment == 0 => double.infinity,
      null => widest + (_runs.base.letterSpacing != 0 ? 1 : 0),
      _ => math.max(
        0,
        fixedWidth + _runs.base.letterSpacing + (_runs.base.letterSpacing != 0 ? trailingSpacingAllowance : 0),
      ),
    };
    _lines.layoutWidth = layoutWidth;
    _lines.boxWidth = boxWidth ?? wholePixelsUp(_lines.width);
    _pool.measure.engine.layout(ui.ParagraphConstraints(width: layoutWidth));
    _measured();
    return layoutWidth;
  }

  void _fitLines(double boxWidth, double fixedWidth) {
    if (_paragraphs.indentsDiffer) {
      final List<int> narrower = _narrowerBreaks(fixedWidth);
      if (narrower.isNotEmpty) {
        _force(<int>{..._pieces.forced, ...narrower}.toList()..sort());
        _measured();
      }
    }
    // The engine stores a box width as a float. Compare the rounded advances against that same width.
    final double fits =
        math.max(0, Float32List.fromList(<double>[boxWidth])[0] - _paragraphs.indent) + _runs.base.letterSpacing;
    // Each move can carry a word onto a line where another needs one.
    // A letter wider than the box stands alone on its line, and a word too long for a line starts one.
    for (int pass = 0; pass < _breakPassLimit; pass++) {
      final List<int> starts = startsOfLines();
      final List<int> own = <int>[
        ..._gridBreaks(fits, starts),
        ..._widerThan(fixedWidth, starts),
        ...longWordStarts(_text, starts, _pieces.forced),
      ].where((int at) => !_fitting.syllableBreaks.containsKey(at)).toList();
      if (own.isEmpty) break;
      _force(<int>{..._pieces.forced, ...own}.toList()..sort());
      _measured();
    }
    for (int pass = 0; pass < _breakPassLimit; pass++) {
      final moved = longWordBreaks(
        _text,
        startsOfLines(),
        _pieces.forced,
      ).where((move) => !_fitting.syllableBreaks.containsKey(move.after)).toList();
      if (moved.isEmpty) break;
      // A break the narrower room forced inside the word goes with it, or the word would break twice.
      final Set<int> replaced = <int>{for (final move in moved) move.before};
      _force(
        <int>{..._pieces.forced.where((int b) => !replaced.contains(b)), for (final move in moved) move.after}.toList()
          ..sort(),
      );
      _measured();
    }
  }

  /// Repairs emergency breaks made inside a native syllable. An oversized syllable gets its own line.
  void _keepSyllablesWhole() {
    final Map<int, (int, int)> protected = _fitting.syllableBreaks;
    if (protected.isEmpty) return;
    final List<int> starts = startsOfLines();
    if (!starts.any(protected.containsKey)) return;
    final List<int> whole = <int>[0];
    for (final int at in starts.skip(1)) {
      final int before = switch (protected[at]) {
        (final int start, final int end) => start > whole.last ? start : end,
        null => at,
      };
      if (before > whole.last && before < _text.length) whole.add(before);
    }
    // With the intended breaks fixed, the measuring and placing paragraphs can accommodate an oversized syllable.
    _lines.layoutWidth = math.max(
      _lines.layoutWidth,
      _pool.measure.engine.maxIntrinsicWidth + trailingSpacingAllowance,
    );
    _force(<int>[
      for (final int at in whole.skip(1))
        if (!textLineBreaks.contains(_text.codeUnitAt(at - 1))) at,
    ]);
    _measured();
  }

  /// Finds line breaks using the tracking of the shaped clusters.
  void _fitTrackedSyllables(double width) {
    _force(const <int>[]);
    _lines.layoutWidth = math.max(
      _lines.layoutWidth,
      _pool.measure.engine.maxIntrinsicWidth + trailingSpacingAllowance,
    );
    _pool.measure.engine.layout(ui.ParagraphConstraints(width: _lines.layoutWidth));
    final TextLineWidths measured = _fitting;
    final List<int> ends = <int>[
      for (int i = 0; i < _text.length; i++)
        if (textLineBreaks.contains(_text.codeUnitAt(i)) && !isPairedCarriageReturn(_text, i)) i + 1,
      if (_text.isNotEmpty && !textLineBreaks.contains(_text.codeUnitAt(_text.length - 1))) _text.length,
    ];
    final Set<int> boundaries = <int>{
      ...ends,
      for (final int cluster in measured.clusters)
        if (_pieces.textIndex(cluster) case final int at when at > 0 && !measured.syllableBreaks.containsKey(at)) at,
    };
    final List<int> candidates = boundaries.toList()..sort();
    final List<int> breaks = <int>[];
    int start = 0, index = 0;
    for (final int end in ends) {
      int beyond = index;
      while (candidates[beyond] < end) {
        beyond++;
      }
      final double available = width + _runs.base.letterSpacing - _paragraphs.extraIndentOf(start);
      while (start < end) {
        final int next = _fitTrackedLine(measured, candidates, start, index, beyond, available);
        start = candidates[next];
        if (start < end) breaks.add(start);
        index = next + 1;
      }
    }
    _force(breaks);
    _measured();
  }

  int _fitTrackedLine(TextLineWidths measured, List<int> candidates, int start, int first, int last, double width) {
    final int from = _pieces.index(start);
    int low = first, high = last;
    while (low <= high) {
      final int middle = (low + high) >> 1;
      int to = candidates[middle];
      while (to > start &&
          (isWrapSpace(_text.codeUnitAt(to - 1)) || textLineBreaks.contains(_text.codeUnitAt(to - 1)))) {
        to--;
      }
      final double? fits = to == start ? 0 : measured.fit(from, _pieces.index(to));
      if (fits != null && fits <= width + lineFitTolerance) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    if (high == last) return last;
    for (int i = high; i >= first; i--) {
      if (!breaksTextWord(_text, candidates[i])) return i;
    }
    return math.max(first, high);
  }

  void _applyWrapStyle(double fixedWidth, double layoutWidth) {
    final List<int> breaks = _wrapBreaks(fixedWidth, layoutWidth);
    if (breaks.isNotEmpty) {
      _force(<int>{..._pieces.forced, ...breaks}.toList()..sort());
      _measured();
    }
  }

  void _applyLimits(({int? lines, double? height, VerticalTrim trim}) limits, double layoutWidth) {
    final int shown = _linesWithin(limits);
    if (shown < _lines.count) {
      _lines.shown = shown;
      _lines.truncated = true;
      // Lines a wrap style breaks keep their breaks.
      final broken = _wrap == .auto ? _brokenAnywhere(shown - 1, layoutWidth) : null;
      _brokenKerning = broken;
      if (broken != null) {
        final int? joiningBreak = _paragraphs.rightToLeftAt(broken.at - 1) && joinsAcrossText(_text, broken.at)
            ? broken.at
            : null;
        final int oldEnd = startsOfLines()[shown];
        final bool native = _fitting.syllableBreaks.isNotEmpty;
        _force(
          <int>[
            for (final int at in _pieces.forced)
              if (!native || at != oldEnd) at,
            broken.at,
          ]..sort(),
          joiningBreak: joiningBreak,
        );
      }
      _measured();
    }
  }

  /// Where the lines of each paragraph set in further than the rest break in the narrower room it has in a box
  /// [fixedWidth] wide, less the least indent: each laid out alone in its own style at that width.
  List<int> _narrowerBreaks(double fixedWidth) {
    final List<int> breaks = <int>[];
    for (int p = 0; p < _paragraphs.starts.length; p++) {
      final double extra = _paragraphs.indentOf(p) - _paragraphs.indent;
      if (extra <= 0) continue;
      final int start = _paragraphs.starts[p];
      final int end = _paragraphs.endOf(p);
      if (end <= start) continue;
      final double width = math.max(
        0,
        fixedWidth - extra + _runs.base.letterSpacing + (_runs.base.letterSpacing != 0 ? trailingSpacingAllowance : 0),
      );
      final ui.Paragraph paragraph = _pool.build(start, end, _pool.measurePaint, layoutWidth: width, forced: false);
      int line = 0;
      for (int i = start; i < end; i++) {
        final int? at = paragraph.getLineNumberAt(_pieces.unforcedIndexFrom(start, i));
        if (at != null && at > line) {
          line = at;
          if (i == start || !textLineBreaks.contains(_text.codeUnitAt(i - 1))) breaks.add(i);
        }
      }
      paragraph.dispose();
    }
    return breaks;
  }

  /// Moves a glyph that the engine fits beyond the line's rounded advance onto the next line.
  List<int> _gridBreaks(double width, List<int> starts) {
    final List<int> breaks = <int>[];
    final TextLineWidths measured = _fitting;
    for (int line = 0; line < starts.length; line++) {
      final int start = starts[line];
      int end = line + 1 < starts.length ? starts[line + 1] : _text.length;
      while (end > start &&
          (isWrapSpace(_text.codeUnitAt(end - 1)) || textLineBreaks.contains(_text.codeUnitAt(end - 1)))) {
        end--;
      }
      if (end <= start) continue;
      final int first = _pieces.index(start), last = _pieces.index(end);
      final double? advance = measured.fit(first, last);
      if (advance == null || advance <= width + lineFitTolerance) continue;
      for (final int cluster in measured.clustersBetween(first, last)) {
        final int at = _pieces.textIndex(cluster);
        if (_pieces.forced.contains(at) || measured.syllableBreaks.containsKey(at)) continue;
        final double? prefix = measured.fit(first, cluster);
        if (prefix != null && prefix <= width + lineFitTolerance) {
          breaks.add(at);
          break;
        }
      }
    }
    return breaks;
  }

  /// Where a line starting at one of [starts] goes on to a letter wider than [width], which the engine leaves on the
  /// line of the letters before it: each such letter, not yet a line's first.
  List<int> _widerThan(double width, List<int> starts) {
    if (_pool.measure.engine.longestLine <= width) return const <int>[];
    final List<int> wide = <int>[];
    for (int line = 0; line < starts.length; line++) {
      final int end = line + 1 < starts.length ? starts[line + 1] : _text.length;
      for (int i = starts[line] + 1; i < end; i++) {
        if (_pieces.forced.contains(i)) continue;
        final List<ui.TextBox> boxes = _pool.measure.engine.getBoxesForRange(_pieces.index(i), _pieces.index(i) + 1);
        if (boxes.isNotEmpty && boxes.first.right - boxes.first.left > width) wide.add(i);
      }
    }
    return wide;
  }

  /// Makes the measuring paragraph break before each of [breaks] too, and forgets what was drawn.
  void _force(List<int> breaks, {int? joiningBreak}) {
    _pieces = _pieces.withBreaks(breaks, joiningBreak: joiningBreak);
    _pool.rebuildMeasure(_pieces, _lines.layoutWidth);
    _fittingWidths = null;
  }

  /// How many lines [limits] leave shown: its lines, or as many as fit a box its height tall before paragraph
  /// spacing. Allows a pixel beyond the box, and always shows at least one line.
  int _linesWithin(({int? lines, double? height, VerticalTrim trim}) limits) {
    if (limits.lines case final int lines) return math.max(1, lines);
    // Trimmed to its cap height, the box counts what's trimmed off its top too: how far its first baseline moved up,
    // from one whole pixel to the other.
    final double trimmed = limits.trim == .capHeightToBaseline
        ? _runs.baselineInLine(.standard).roundToDouble() - _runs.capHeight.roundToDouble()
        : 0;
    final List<StackedLine>? mixed = _runs.mixed ? _lines.stackLines(includeParagraphSpacing: false) : null;
    double reach(int shown) {
      if (mixed == null) return shown * _runs.base.lineHeight - trimmed;
      final StackedLine last = mixed[math.min(shown, mixed.length) - 1];
      final double topTrim = limits.trim == .capHeightToBaseline ? mixed.first.above - _runs.capHeight : 0;
      return (last.baseline + last.height - last.above - topTrim).floorToDouble();
    }

    final double height = limits.height ?? double.infinity;
    int shown = 1;
    while (shown < _lines.count && reach(shown + 1) <= height + 1 + heightFitAllowance) {
      shown++;
    }
    return shown;
  }

  /// Where [line], the last shown, ends broken at any letter, as a truncated text's last line breaks: as far into its
  /// paragraph as fits [width]; and the kerning between the letters either side. Null when that's where the engine
  /// wraps it, or its paragraph ends there.
  ({int at, double kerning})? _brokenAnywhere(int line, double width) {
    final List<int> starts = startsOfLines();
    if (line + 1 >= starts.length) return null;
    final int start = starts[line], end = starts[line + 1];
    if (textLineBreaks.contains(_text.codeUnitAt(end - 1))) return null;
    int stop = end;
    while (stop < _text.length && !textLineBreaks.contains(_text.codeUnitAt(stop))) {
      stop++;
    }
    final ui.Paragraph rest = _pool.build(
      start,
      stop,
      _pool.measurePaint,
      layoutWidth: _lines.layoutWidth,
      forced: false,
      paragraphStyle: TextParagraphPool.engineStyle(.left, direction: _paragraphs.directionAt(start)),
    )..layout(const ui.ParagraphConstraints(width: double.infinity));
    int at(int i) => _pieces.unforcedIndexFrom(start, i);
    final bool rtl = _paragraphs.rightToLeftAt(start);
    final TextLineWidths measured = _fitting;
    final bool syllabic = measured.syllableBreaks.keys.any((int at) => at > start && at < stop);
    final Set<int> boundaries = syllabic
        ? measured.clustersBetween(_pieces.index(end), _pieces.index(stop)).map(_pieces.textIndex).toSet()
        : const <int>{};
    final double left = rtl ? 0 : rest.getBoxesForRange(0, 1).firstOrNull?.left ?? 0;
    double? widthThrough(int last) {
      if (rtl || syllabic) {
        // The logical prefix can occupy several visual ranges when it contains a left-to-right span.
        final List<ui.TextBox> boxes = rest.getBoxesForRange(0, at(last + 1));
        if (boxes.isEmpty) return null;
        return boxes.fold<double>(0, (double sum, ui.TextBox box) => sum + box.right - box.left);
      }
      final ui.TextBox? box = rest.getBoxesForRange(at(last), at(last) + 1).lastOrNull;
      return box == null ? null : box.right - left;
    }

    int broken = end;
    for (int i = end + 1; i <= stop; i++) {
      if (syllabic && (i != stop && !boundaries.contains(i) || measured.syllableBreaks.containsKey(i))) continue;
      int inked = i;
      while (inked > start && isWrapSpace(_text.codeUnitAt(inked - 1))) {
        inked--;
      }
      final double? reach = widthThrough(inked - 1);
      if (reach == null || reach > width) break;
      broken = i;
    }
    // A left-to-right box includes the leading glyph's kerning with the next one.
    // Right-to-left prefixes already use their contextual advances for fitting and alignment.
    double kerning = 0;
    final FontOutlines? outlines = _runs.base.font?.outlines;
    if (!rtl && !syllabic && outlines != null && broken < stop && !isWrapSpace(_text.codeUnitAt(broken - 1))) {
      final ui.TextBox? before = rest.getBoxesForRange(at(broken - 1), at(broken - 1) + 1).lastOrNull;
      final int glyph = outlines.glyphOf(_text.codeUnitAt(broken - 1));
      if (before != null && glyph != 0) {
        kerning =
            before.right -
            before.left -
            outlines.advance(glyph) * _runs.base.fontSize / outlines.unitsPerEm -
            _runs.base.letterSpacing;
      }
    }
    rest.dispose();
    return broken > end ? (at: broken, kerning: kerning) : null;
  }

  /// Where [_wrap] starts each line of a paragraph the engine wrapped at a [width] of [fits], as the wrap styles break
  /// them; empty when every paragraph keeps the engine's lines.
  List<int> _wrapBreaks(double width, double fits) {
    final List<int> starts = startsOfLines();
    final List<int> breaks = <int>[];
    int first = 0;
    while (first < starts.length) {
      int last = first;
      while (last + 1 < starts.length && !textLineBreaks.contains(_text.codeUnitAt(starts[last + 1] - 1))) {
        last++;
      }
      if (last > first) breaks.addAll(_rewrapped(starts.sublist(first, last + 1), width, fits));
      first = last + 1;
    }
    return breaks;
  }

  /// Where a paragraph's lines start as [_wrap] breaks them ([rewrappedBreaks]), from where the engine starts them,
  /// [starts], each word as wide as its letters' boxes in the measuring paragraph; none wider than [fits].
  List<int> _rewrapped(List<int> starts, double width, double fits) {
    final List<ui.TextRange> words = wrapWords(_text, starts.first, _wrap);
    if (words.isEmpty) return const <int>[];
    ui.TextBox? box(int i) => _pool.measure.engine.getBoxesForRange(_pieces.index(i), _pieces.index(i) + 1).firstOrNull;
    // Each letter's own box, so that a word the engine broke over two lines measures whole.
    double across(int from, int to) => <double>[
      for (int i = from; i < to; i++)
        if (box(i) case final ui.TextBox b) b.right - b.left,
    ].fold<double>(0, (double a, double b) => a + b);
    return rewrappedBreaks(
      words: words,
      widths: <double>[for (final ui.TextRange word in words) across(word.start, word.end)],
      gaps: <double>[for (int w = 0; w + 1 < words.length; w++) across(words[w].end, words[w + 1].start)],
      starts: starts,
      width: width,
      fits: fits,
      style: _wrap,
    );
  }

  /// Reads the measuring paragraph's lines.
  void _measured() {
    final int lines = _pool.measure.engine.numberOfLines;
    _lines.count = lines < 1 ? 1 : lines;
    // The engine draws the first baseline at the alphabetic one rounded to whole pixels; the canvas rounds the
    // paragraph's position too, so drawing this far above lands on the baseline rounded once.
    _lines.firstBaseline = _pool.measure.engine.alphabeticBaseline.roundToDouble();
    final bool fractional =
        (_runs.base.lineHeight - _runs.base.lineHeight.roundToDouble()).abs() > fractionalHeightTolerance;
    final bool spaced = _alignment != 0 && _runs.base.letterSpacing != 0;
    final bool paragraphs =
        _lines.count > 1 && _paragraphs.styles.take(_paragraphs.styles.length - 1).any((p) => p.spacing != 0);
    // A list's lines are drawn one by one, each item's first with its marker; a truncated text's, up to its last shown.
    // A paragraph running right to left is drawn without its line break, which the engine sets at the line's left.
    final bool apart =
        paragraphs ||
        _paragraphs.anyList ||
        _paragraphs.indentsDiffer ||
        _lines.truncated ||
        _runs.mixed ||
        _paragraphs.rightToLeft ||
        _paragraphs.directionsDiffer;
    final bool hung =
        _hanging.starts.isNotEmpty ||
        _hanging.ends.isNotEmpty ||
        _paragraphs.indented.isNotEmpty && _runs.base.letterSpacing != 0;
    final List<int>? lineStarts = _lines.count > 1 && (fractional || spaced) || apart || _runs.joined.isNotEmpty || hung
        ? startsOfLines()
        : null;
    final List<double>? shifts = lineStarts == null ? null : _shiftsOf(lineStarts);
    final List<int>? starts = _lines.count > 1 && fractional || apart || shifts != null ? lineStarts : null;
    _lines.tops = paragraphs ? _lines.topsOf(lineStarts!) : null;
    _lines.starts = starts;
    _lines.shifts = shifts;
  }

  /// Each line's [TextLines.shifts]. A line that wraps at a space moves back by its share of the letter spacing.
  /// A left-aligned line starting with a ligature moves half a spacing forward. The engine already supplies that
  /// offset when the first letter is spaced. Null when no line moves.
  List<double>? _shiftsOf(List<int> starts) {
    final List<double> shifts = <double>[
      for (int i = 0; i < starts.length; i++)
        (i + 1 < starts.length && _wrapsAtSpace(_text.substring(starts[i], starts[i + 1]))
                ? -_alignment * _runs.base.letterSpacing
                : 0) +
            (_lines.truncated && i + 1 < starts.length && _brokenKerning?.at == starts[i + 1]
                ? -_alignment * _brokenKerning!.kerning
                : 0) +
            _hangShift(starts[i], i + 1 < starts.length ? starts[i + 1] : _text.length) +
            _lines.indentShiftOf(starts[i]) +
            _lineAlignment(i, starts[i], i + 1 < starts.length ? starts[i + 1] : _text.length),
    ];
    return shifts.every((double shift) => shift == 0) ? null : shifts;
  }

  /// Aligns an unstretched line to the paragraph's start, or a left-aligned right-to-left line to its measured edge.
  double _lineAlignment(int line, int start, int end) {
    final double? unstretched = _unstretchedShift(start, end);
    if (_alignment == 0 &&
        _paragraphs.rightToLeftAt(start) &&
        !_paragraphs.indented.contains(start) &&
        !_hanging.starts.containsKey(start) &&
        (_runs.base.letterSpacing != 0 || _ownSpacingAt(start) != 0)) {
      final ui.LineMetrics? metrics = _pool.measure.engine.getLineMetricsAt(line);
      if (metrics != null) return unstretched ?? _runs.base.letterSpacing / 2 - metrics.left;
    }
    return (unstretched ?? 0) + _startShift(start);
  }

  /// How far a justified line from [start] to [end] that justification leaves as it is moves: running right to left, to
  /// the box's right, where its paragraph starts. Its visible width ends at the last advance, without tracking.
  double? _unstretchedShift(int start, int end) {
    final double? width = _lines.justifyTo;
    if (width == null || !_paragraphs.rightToLeftAt(start)) return null;
    final String line = _text.substring(start, end);
    final int ink = line.trimRight().length;
    final bool lastOfParagraph = end >= _text.length || _paragraphs.starts.contains(end);
    if (ink == 0 || !lastOfParagraph && line.substring(0, ink).codeUnits.any(isWrapSpace)) return null;
    final int from = _pieces.index(start), to = _pieces.index(start + ink);
    final List<ui.TextBox> boxes = _pool.measure.engine.getBoxesForRange(from, to);
    if (boxes.isEmpty) return null;
    final double right = boxes.map((ui.TextBox b) => b.right).reduce(math.max);
    final double origin = _runs.base.letterSpacing / 2;
    if (!boxes.any((box) => box.direction == ui.TextDirection.rtl)) return width + origin - right;
    final double left = boxes.map((ui.TextBox b) => b.left).reduce(math.min);
    final double? rounded = _fitting.fit(from, to);
    final double visible = rounded == null ? right - left : rounded - _runs.runOf(start + ink - 1).letterSpacing;
    return width + origin - left - visible;
  }

  /// How far a left-aligned line starting at [start] moves for its first glyph. The engine includes half the
  /// first letter's spacing, which [TextLines.originX] takes back. An unspaced ligature starts without that spacing.
  /// A hanging quote or bracket moves the line by half its advance, including after a [TextPieces.indentSpace].
  double _startShift(int start) {
    // Laid out to its widest line, the engine moves a right-aligned line a hanging quote starts half its advance out.
    if (_alignment == 1) return _unbounded ? (_hanging.starts[start] ?? 0) / 2 : 0;
    if (_alignment != 0) return 0;
    if (_runs.joined.any((ui.TextRange r) => r.start == start)) return _runs.base.letterSpacing / 2;
    return switch (_hanging.starts[start]) {
      final double advance => advance / 2 + (_paragraphs.indented.contains(start) ? 0 : _runs.base.letterSpacing / 2),
      null => -_ownSpacingAt(start) / 2,
    };
  }

  /// How much more than the text's own the letter spacing of the run character [index] is in: the engine starts a
  /// line half its first letter's own spacing in, where [TextLines.originX] takes back half the text's.
  double _ownSpacingAt(int index) =>
      _runs.mixed && index < _text.length ? _runs.runAt(index).letterSpacing - _runs.base.letterSpacing : 0;

  /// How far a line from [start] to [end] moves for its hanging punctuation: left-aligned, back by the kerning its
  /// hanging quote or bracket put before the letter after it, which then starts the line; right-aligned, on by the
  /// advance of the one ending its paragraph, which then lies past the line.
  double _hangShift(int start, int end) {
    double shift = 0;
    if (_alignment == 0 && _hanging.starts.containsKey(start) && start + 1 < _text.length) {
      final ui.TextBox? hung = _pool.measure.engine
          .getBoxesForRange(_pieces.index(start), _pieces.index(start) + 1)
          .firstOrNull;
      final ui.TextBox? next = _pool.measure.engine
          .getBoxesForRange(_pieces.index(start + 1), _pieces.index(start + 1) + 1)
          .firstOrNull;
      if (hung != null && next != null) shift -= next.left - hung.left;
    }
    for (final MapEntry<int, double>(key: int p, value: double advance) in _hanging.ends.entries) {
      if (p >= start && p < end) shift += advance;
    }
    return shift;
  }

  /// A line the engine wrapped, not one a line break ends, whose last character is a space.
  static bool _wrapsAtSpace(String line) => line.isNotEmpty && isWrapSpace(line.codeUnitAt(line.length - 1));
}

final class _LineDraft extends TextLines {
  _LineDraft({required super.runs, required super.paragraphs, required super.hanging, required super.layout});

  @override
  List<int>? starts;
  @override
  List<double>? shifts;
  @override
  List<double>? tops;
  @override
  int count = 1;
  @override
  double firstBaseline = 0;
  @override
  int shown = 1;
  @override
  bool truncated = false;
  @override
  double? justifyTo;
  @override
  double boxWidth = 0;
  @override
  double layoutWidth = double.infinity;
  @override
  double width = 0;
}
