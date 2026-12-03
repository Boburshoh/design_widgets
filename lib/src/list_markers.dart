import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart' show immutable;

import 'text_style.dart';
import 'typography.dart';

/// Draws numeric list markers with tabular digits.
const Map<String, bool> listFigureFeatures = <String, bool>{'tnum': true};

/// A list marker's glyph and where its baseline starts.
@immutable
final class MarkerGlyph {
  /// The font's [glyph] and its baseline start [at].
  const MarkerGlyph({required this.glyph, required this.at});

  /// The glyph ID in the list marker's font.
  final int glyph;

  /// Where the glyph's baseline starts.
  final Offset at;

  @override
  bool operator ==(Object other) => other is MarkerGlyph && glyph == other.glyph && at == other.at;

  @override
  int get hashCode => Object.hash(glyph, at);
}

/// The marker that begins a list item.
sealed class ListMarker {
  /// A marker at the start of a list item.
  const ListMarker();

  /// The characters used to draw the marker.
  String get text;
}

/// The marker of a bulleted list item.
final class BulletMarker extends ListMarker {
  /// A bullet.
  const BulletMarker();

  @override
  String get text => '\u2022';
}

/// The marker of a numbered list item.
final class NumberMarker extends ListMarker {
  /// The ordinal [count] and its formatted [text].
  const NumberMarker({required this.count, required this.text});

  /// The ordinal within its list and level.
  final int count;

  @override
  final String text;
}

/// Each list item's marker among paragraphs of [styles]: a bullet, or its number in its list at its level and a full
/// stop ([listCount]); null for a plain paragraph. An item counts on from the last at its level unless a shallower
/// one, a plain paragraph or one of the other list came between.
List<ListMarker?> listMarkers(List<TextParagraphStyle> styles) {
  final List<ListMarker?> out = <ListMarker?>[];
  final Map<int, ({TextListStyle list, int count})> counts = <int, ({TextListStyle list, int count})>{};
  for (final TextParagraphStyle style in styles) {
    if (style.list == .none) {
      counts.clear();
      out.add(null);
      continue;
    }
    counts.removeWhere((int level, _) => level > style.level);
    final last = counts[style.level];
    final int count = last != null && last.list == style.list ? last.count + 1 : 1;
    counts[style.level] = (list: style.list, count: count);
    out.add(
      style.list == .bulleted
          ? const BulletMarker()
          : NumberMarker(count: count, text: '${listCount(count, style.level)}.'),
    );
  }
  return out;
}

/// [count] as a numbered list at [level] counts: 1, 2, 3; a, b, c; i, ii, iii; again from the fourth level.
String listCount(int count, int level) => switch ((level - 1) % 3) {
  0 => '$count',
  1 => _alphabetic(count),
  _ => _roman(count),
};

String _alphabetic(int count) {
  String out = '';
  for (int n = count; n > 0; n = (n - 1) ~/ 26) {
    out = String.fromCharCode(0x61 + (n - 1) % 26) + out;
  }
  return out;
}

String _roman(int count) {
  const List<(int, String)> numerals = <(int, String)>[
    (1000, 'm'),
    (900, 'cm'),
    (500, 'd'),
    (400, 'cd'),
    (100, 'c'),
    (90, 'xc'),
    (50, 'l'),
    (40, 'xl'),
    (10, 'x'),
    (9, 'ix'),
    (5, 'v'),
    (4, 'iv'),
    (1, 'i'),
  ];
  final StringBuffer out = StringBuffer();
  int n = count;
  for (final (int value, String numeral) in numerals) {
    while (n >= value) {
      out.write(numeral);
      n -= value;
    }
  }
  return out.toString();
}
