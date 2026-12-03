import 'dart:math' as math;
import 'dart:ui' show TextRange;

import 'emoji_sequence.dart';
import 'paragraph_breaks.dart';
import 'text_hanging.dart';
import 'text_paragraphs.dart';

/// A piece of the engine's text and its location in the original string.
final class EngineTextPiece {
  /// The [text] at the original offset [at], with optional [spacing].
  const EngineTextPiece({required this.text, required this.spacing, required this.at, this.paragraphBoundary = false});

  /// The characters sent to the engine.
  final String text;

  /// The letter spacing override for this piece.
  final double? spacing;

  /// The offset in the original string.
  final int at;

  /// Whether this separator belongs to its own shaping span.
  final bool paragraphBoundary;
}

final class _PieceSpan {
  const _PieceSpan({
    required this.start,
    required this.end,
    this.spacing,
    this.ligature = false,
    this.replacement,
    this.paragraphBoundary = false,
  });

  final int start;
  final int end;
  final double? spacing;
  final bool ligature;
  final String? replacement;
  final bool paragraphBoundary;
}

/// What a text's engine paragraphs hold that the text doesn't, and where each of the text's characters is in them:
/// each ligature unspaced with a [joiner] after it, a hanging quote or bracket spaced back by its advance, an
/// [indentSpace] starting each paragraph set in, the isolates around each paragraph running the other way, and a
/// [forcedBreak] before each break the line breaking forces.
final class TextPieces {
  /// The pieces of [paragraphs]' text, its ligatures [joined] and its quotes and brackets [hanging] as they say.
  TextPieces({
    required TextParagraphs paragraphs,
    required this._hanging,
    required List<TextRange> joined,
    List<TextEmoji> emojis = const <TextEmoji>[],
  }) : _paragraphs = paragraphs,
       _joined = List<TextRange>.unmodifiable(joined),
       _emojis = List<TextEmoji>.unmodifiable(emojis),
       _blocked = _blockedIn(paragraphs.text),
       forced = const <int>[],
       _joiningBreak = null;

  TextPieces._({
    required this._paragraphs,
    required this._hanging,
    required this._joined,
    required this._emojis,
    required this._blocked,
    required this.forced,
    required this._joiningBreak,
  });

  final TextParagraphs _paragraphs;
  final TextHanging _hanging;
  final List<TextRange> _joined;
  final List<TextEmoji> _emojis;

  String get _text => _paragraphs.text;

  /// An invisible character that holds the spacing after a ligature without letting a line break there.
  static const String joiner = '\u2060';

  /// A break the engine must make, which the text doesn't hold and no glyph draws.
  static const String forcedBreak = '\u2029';

  /// The invisible join control that keeps the contextual forms on either side of a truncation break.
  static const String _joinControl = '\u200D';

  /// Where the paragraph holds a placeholder as wide as its paragraph's indent, which sets its first line in.
  static const String indentSpace = '\uFFFC';

  // A slash before a digit belongs to the same word. A joiner suppresses the engine's natural break there;
  // a word too long for its line can still break between its glyphs.
  final List<int> _blocked;

  static List<int> _blockedIn(String text) => <int>[
    for (int i = 1; i < text.length; i++)
      if (text.codeUnitAt(i - 1) == 0x2F && text.codeUnitAt(i) >= 0x30 && text.codeUnitAt(i) <= 0x39) i,
  ];

  /// Where the engine paragraphs break lines the text doesn't, each before the text's character there, with a
  /// [forcedBreak]: where the wrap style breaks them, and where a truncated last line ends, broken at any letter.
  /// Sorted.
  final List<int> forced;

  final int? _joiningBreak;

  /// The text with [breaks] inserted, keeping joins at [joiningBreak] and moving breaks inside ligatures
  /// to their starts.
  TextPieces withBreaks(List<int> breaks, {int? joiningBreak}) {
    final List<TextRange> joined = joiningBreak == null
        ? _joined
        : List<TextRange>.unmodifiable(_joined.where((r) => joiningBreak <= r.start || joiningBreak >= r.end));
    return TextPieces._(
      paragraphs: _paragraphs,
      hanging: _hanging,
      joined: joined,
      emojis: _emojis,
      blocked: _blocked,
      forced: List<int>.unmodifiable(<int>[
        for (final int p in breaks) joined.where((TextRange r) => r.start < p && p < r.end).firstOrNull?.start ?? p,
      ]),
      joiningBreak: joiningBreak,
    );
  }

  /// Where the engine paragraphs hold characters the text doesn't, a [joiner], a [forcedBreak], an [indentSpace] or an
  /// isolate, each by the text's character it comes before. Sorted.
  late final List<int> _added = _addedOf();

  List<int> _addedOf() => <int>[
    for (final TextRange range in _joined) range.end,
    ...forced,
    if (_joiningBreak case final int at) ...<int>[at, at],
    ..._blocked,
    ..._paragraphs.indented,
    for (final isolate in _paragraphs.isolates) isolate.at,
  ]..sort();

  /// The text from [start] to [end] as a paragraph holds it, each piece with the letter spacing it's laid out with
  /// when not the text's, and the text's character it starts at (a mark the paragraph adds, the character it's added
  /// for); unless [forced] is false, without the [forcedBreak]s.
  Iterable<EngineTextPiece> of(int start, int end, {bool forced = true}) sync* {
    final List<EngineTextPiece> marks = <EngineTextPiece>[
      for (final int p in _paragraphs.indented)
        if (p >= start && (p < end || p == _text.length))
          EngineTextPiece(at: p, text: indentSpace, spacing: _paragraphs.styleOf(_paragraphs.paragraphOf(p)).indent),
      if (forced) ..._breakMarks(start, end),
      for (final int p in _blocked)
        if (p > start && p < end) EngineTextPiece(at: p, text: joiner, spacing: 0),
      for (final (at: int p, :String mark) in _paragraphs.isolates)
        if (mark == TextParagraphs.closeIsolate ? p > start && p <= end : p >= start && p < end)
          EngineTextPiece(at: p, text: mark, spacing: null),
    ];
    // An indent is inside the isolate opening its paragraph, on the side the paragraph runs from.
    int rank(EngineTextPiece m) => m.text == indentSpace ? 1 : 0;
    marks.sort(
      (EngineTextPiece a, EngineTextPiece b) => a.at != b.at ? a.at.compareTo(b.at) : rank(a).compareTo(rank(b)),
    );
    final bool rtl = _paragraphs.rightToLeft;
    final List<_PieceSpan> spans = <_PieceSpan>[
      for (final TextRange range in _joined)
        if (range.start >= start && range.end <= end)
          _PieceSpan(start: range.start, end: range.end, spacing: 0, ligature: true),
      for (final MapEntry<int, double>(key: int p, value: double advance) in _hanging.starts.entries)
        if (p >= start && p < end && !_joined.any((TextRange r) => r.start <= p && p < r.end))
          _PieceSpan(start: p, end: p + 1, spacing: -advance),
      for (final TextEmoji image in _emojis)
        if (image.start >= start && image.end <= end)
          _PieceSpan(
            start: image.start,
            end: image.end,
            spacing: 0,
            replacement: '\uFFFC${joiner * (image.end - image.start - 1)}',
          ),
      for (int i = start; i < end; i++)
        if (isPairedCarriageReturn(_text, i))
          _PieceSpan(start: i, end: i + 1, spacing: 0, replacement: '\r')
        else if (rtl && i + 1 < end && paragraphBreakUnits.contains(_text.codeUnitAt(i)))
          _PieceSpan(start: i, end: i + 1, paragraphBoundary: true),
    ]..sort((_PieceSpan a, _PieceSpan b) => a.start.compareTo(b.start));
    int at = start, next = 0;
    Iterable<EngineTextPiece> marksUpTo(int limit) sync* {
      for (; next < marks.length && marks[next].at <= limit; next++) {
        final EngineTextPiece mark = marks[next];
        if (mark.at > at) yield EngineTextPiece(text: _text.substring(at, mark.at), spacing: null, at: at);
        yield mark;
        at = math.max(at, mark.at);
      }
    }

    for (final _PieceSpan(
          start: int from,
          end: int to,
          :double? spacing,
          :bool ligature,
          :String? replacement,
          :bool paragraphBoundary,
        )
        in spans) {
      yield* marksUpTo(from);
      if (from > at) yield EngineTextPiece(text: _text.substring(at, from), spacing: null, at: at);
      yield EngineTextPiece(
        text: replacement ?? _text.substring(from, to),
        spacing: spacing,
        at: from,
        paragraphBoundary: paragraphBoundary,
      );
      if (ligature) yield EngineTextPiece(text: joiner, spacing: null, at: to - 1);
      at = to;
    }
    yield* marksUpTo(end);
    if (end > at) yield EngineTextPiece(text: _text.substring(at, end), spacing: null, at: at);
  }

  /// The artificial breaks in this range, with join controls even when the range ends alongside a broken join.
  Iterable<EngineTextPiece> _breakMarks(int start, int end) sync* {
    for (final int at in forced) {
      final bool inside = at > start && at < end;
      if (at != _joiningBreak) {
        if (inside) yield EngineTextPiece(at: at, text: forcedBreak, spacing: null);
        continue;
      }
      final String marks =
          (at > start && at <= end ? _joinControl : '') +
          (inside ? forcedBreak : '') +
          (at >= start && at < end ? _joinControl : '');
      if (marks.isNotEmpty) yield EngineTextPiece(at: at, text: marks, spacing: null);
    }
  }

  /// The text from [start] to [end] as a paragraph holds it.
  String engineText(int start, int end) => of(start, end).map((EngineTextPiece p) => p.text).join();

  /// Where in the text the measuring paragraph's character [index] is, before the characters it adds.
  int textIndex(int index) => index - _addedWhile((int at, int before) => index > at + before);

  /// Where the character at [i] of the text is in the measuring paragraph, past the characters it adds before it.
  int index(int i) => i + _addedWhile((int at, int before) => at <= i);

  /// How many of [_added] there are before the first for which [holds] doesn't, given where it is and how many come
  /// before it; [holds] is to hold for none after that one.
  int _addedWhile(bool Function(int at, int before) holds) {
    int low = 0, high = _added.length;
    while (low < high) {
      final int middle = (low + high) >> 1;
      if (holds(_added[middle], middle)) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// The character [i] in an engine paragraph built from [start] without the forced line breaks.
  int unforcedIndexFrom(int start, int i) {
    final int joinControls = switch (_joiningBreak) {
      final int at when at == start => 1,
      final int at when at > start && at <= i => 2,
      _ => 0,
    };
    return index(i) - firstIndexOf(start) - forced.where((int at) => at > start && at <= i).length - joinControls;
  }

  /// Where a paragraph built from the text's character [start] on starts in the measuring one: an [indentSpace] or an
  /// isolate opening a paragraph there is in both.
  int firstIndexOf(int start) =>
      index(start) -
      (_paragraphs.indented.contains(start) ? 1 : 0) -
      (start == _joiningBreak ? 1 : 0) -
      _paragraphs.isolates.where((m) => m.at == start && m.mark != TextParagraphs.closeIsolate).length;
}
