import 'dart:math' as math;
import 'dart:ui' show TextRange;

import 'package:flutter/foundation.dart' show listEquals;

import 'code_point_at.dart';
import 'paragraph_breaks.dart';
import 'text_tolerances.dart';
import 'typography.dart';

/// The fewest characters of a word too long for its line either side of where it breaks.
const int leastBrokenWord = 3;

/// The most lines [TextWrapStyle.balance] evens out.
const int balancedLines = 6;

/// The last lines [TextWrapStyle.pretty] breaks again.
const int prettyLines = 4;

/// The space and tab both separate words and can end a wrapped line.
bool isWrapSpace(int unit) => unit == 0x20 || unit == 0x09;

/// Whether [text]'s character at [i] is a space, a tab or a line break, which ends a word.
bool _spaceAt(String text, int i) {
  final int c = text.codeUnitAt(i);
  return isWrapSpace(c) || textLineBreaks.contains(c);
}

/// Whether a line may end after [text]'s character at [i] though the word goes on: a hyphen (soft or not), an en or em
/// dash, a slash, a question or exclamation mark, a closing brace, a bar or an ellipsis; a hyphen-minus or a slash
/// not before a digit.
bool _breaksAfter(String text, int i) {
  final int c = text.codeUnitAt(i);
  if (c == 0x2D || c == 0x2F) {
    final int next = i + 1 < text.length ? text.codeUnitAt(i + 1) : 0;
    return next < 0x30 || next > 0x39;
  }
  return _lineEnders.contains(c);
}

const Set<int> _lineEnders = <int>{0x21, 0x3F, 0x7C, 0x7D, 0xAD, 0x2010, 0x2013, 0x2014, 0x2026};

/// Whether a break in [text] at [at] lies inside a word.
bool breaksTextWord(String text, int at) =>
    at > 0 && at < text.length && !_spaceAt(text, at - 1) && !_spaceAt(text, at) && !_breaksAfter(text, at - 1);

/// Where the part of a word broken at [at] starts, no further back than [lineStart]: after the last space, or the
/// last character a line may end after, before it.
int _wordPartStart(String text, int at, int lineStart) {
  int from = at;
  while (from > lineStart && !_spaceAt(text, from - 1) && !_breaksAfter(text, from - 1)) {
    from--;
  }
  return from;
}

/// Where each word too long for its line breaks, of [text] laid out in lines starting at [starts], where the engine
/// (or a narrower room) broke it elsewhere: as far into it as fits, but leaving [leastBrokenWord] of its characters or
/// more for the next line while as many stay on this one. What it leaves counts every character up to the next space,
/// a hyphen and what follows it too. Each is the break it replaces and the one it moves to; none moves to a break
/// [forced] already holds.
List<({int before, int after})> longWordBreaks(String text, List<int> starts, List<int> forced) {
  final List<({int before, int after})> moved = <({int before, int after})>[];
  for (int i = 1; i < starts.length; i++) {
    final int at = starts[i];
    if (at <= starts[i - 1] || !breaksTextWord(text, at)) continue;
    final int from = _wordPartStart(text, at, starts[i - 1]);
    int to = at;
    while (to < text.length && !_spaceAt(text, to)) {
      to++;
    }
    final int left = text.substring(from, at).runes.length, right = text.substring(at, to).runes.length;
    if (right >= leastBrokenWord || left - (leastBrokenWord - right) < leastBrokenWord) continue;
    int back = at;
    for (int k = 0; k < leastBrokenWord - right; k++) {
      back -= back > 1 && codePointAt(text, back - 2) > 0xFFFF ? 2 : 1;
    }
    if (!forced.contains(back)) moved.add((before: at, after: back));
  }
  return moved;
}

/// Where a word too long for a line starts a line of its own, of [text] laid out in lines starting at [starts]: the
/// start of each word or word part that the line breaks inside. A word part starts after a character that can end
/// a line. Includes words begun after other text and words the engine already wrapped to a line's start.
/// Those starts stay put as the word's breaks move. Text starts, line breaks and [forced] breaks are excluded.
List<int> longWordStarts(String text, List<int> starts, List<int> forced) {
  final List<int> own = <int>[];
  for (int i = 1; i < starts.length; i++) {
    final int at = starts[i];
    if (at <= starts[i - 1] || !breaksTextWord(text, at)) continue;
    final int from = _wordPartStart(text, at, starts[i - 1]);
    if (from == 0 || textLineBreaks.contains(text.codeUnitAt(from - 1))) continue;
    // A line the word's earlier break started is no start of the word.
    if (from == starts[i - 1] && breaksTextWord(text, from)) continue;
    if (!forced.contains(from) && !own.contains(from)) own.add(from);
  }
  return own;
}

/// The words of [text]'s paragraph starting at [start] as [style] shares them between lines, each from its first
/// character to after its last: Balance's lie between spaces; Pretty's end after a hyphen too, so it may break there.
List<TextRange> wrapWords(String text, int start, TextWrapStyle style) {
  int stop = start;
  while (stop < text.length && !textLineBreaks.contains(text.codeUnitAt(stop))) {
    stop++;
  }
  final List<TextRange> words = <TextRange>[];
  for (int i = start; i < stop;) {
    if (isWrapSpace(text.codeUnitAt(i))) {
      i++;
      continue;
    }
    final int from = i;
    while (i < stop && !isWrapSpace(text.codeUnitAt(i))) {
      i++;
      if (style == .pretty && text.codeUnitAt(i - 1) == 0x2D) break;
    }
    words.add(TextRange(start: from, end: i));
  }
  return words;
}

/// Where a paragraph's lines start as [style] breaks them, other than its first: its [words] ([wrapWords]), [widths]
/// wide with [gaps] between them, shared between as many lines as the engine broke it into, starting at [starts], as
/// evenly as [style] shares them, none wider than [fits]; Balance up to [balancedLines] lines, Pretty its last
/// [prettyLines] only when its last line would hold a single word narrower than a third of [width]. Empty when it
/// keeps the engine's lines; Pretty keeps them too when the engine broke a line inside a word.
List<int> rewrappedBreaks({
  required List<TextRange> words,
  required List<double> widths,
  required List<double> gaps,
  required List<int> starts,
  required double width,
  required double fits,
  required TextWrapStyle style,
}) {
  if (words.isEmpty) return const <int>[];
  final List<int> greedy = <int>[for (final int s in starts) words.indexWhere((TextRange w) => w.start == s)];
  final bool brokeInWord = greedy.contains(-1);
  final int n = starts.length;
  final List<int>? chosen = switch (style) {
    .balance when n <= balancedLines => evenestLines(widths, gaps, 0, n, width, fits, lastCounts: true),
    .pretty when !brokeInWord && greedy.last == words.length - 1 && widths.last < width / 3 => switch (evenestLines(
      widths,
      gaps,
      greedy[n - math.min(prettyLines, n)],
      math.min(prettyLines, n),
      width,
      fits,
      lastCounts: false,
    )) {
      final List<int> tail => <int>[...greedy.take(n - tail.length), ...tail],
      null => null,
    },
    _ => null,
  };
  if (chosen == null || listEquals(chosen, greedy)) return const <int>[];
  return <int>[for (final int w in chosen.skip(1)) words[w].start];
}

/// The first word of each of [lines] lines the words from [from] on are shared between, words [widths] wide with
/// [gaps] between them, each line no wider than [fits], with the least sum of each line's room left of [width],
/// squared: the last line's too when [lastCounts], and otherwise it holds two words or more. Null when they can't be.
List<int>? evenestLines(
  List<double> widths,
  List<double> gaps,
  int from,
  int lines,
  double width,
  double fits, {
  required bool lastCounts,
}) {
  final int n = widths.length;
  double lineWidth(int a, int b) {
    double w = widths[a];
    for (int i = a + 1; i < b; i++) {
      w += gaps[i - 1] + widths[i];
    }
    return w;
  }

  // The least cost of the words before each word in so many lines, and where the last of those lines starts.
  final Map<(int, int), ({double cost, int start})> best = <(int, int), ({double cost, int start})>{
    (0, from): (cost: 0, start: -1),
  };
  for (int line = 1; line <= lines; line++) {
    final bool last = line == lines;
    for (int end = from + 1; end <= n; end++) {
      if (last && end != n) continue;
      ({double cost, int start})? pick;
      for (int s = from; s < end; s++) {
        final before = best[(line - 1, s)];
        if (before == null) continue;
        if (last && !lastCounts && end - s < 2) continue;
        final double w = lineWidth(s, end);
        if (w > fits) continue;
        final double cost = before.cost + (last && !lastCounts ? 0 : (width - w) * (width - w));
        if (pick == null || cost < pick.cost - wrapCostTolerance) pick = (cost: cost, start: s);
      }
      if (pick != null) best[(line, end)] = pick;
    }
  }
  if (best[(lines, n)] == null) return null;
  final List<int> firsts = <int>[];
  int end = n;
  for (int line = lines; line > 0; line--) {
    final int s = best[(line, end)]!.start;
    firsts.add(s);
    end = s;
  }
  return firsts.reversed.toList();
}
