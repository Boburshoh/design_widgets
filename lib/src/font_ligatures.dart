import 'dart:math' as math;
import 'dart:ui' show TextRange;

import 'font_bytes.dart';
import 'open_type_tables.dart';
import 'opentype_layout.dart';

/// The letters a font joins into one glyph by default (its `liga`, `clig` and `rlig` ligatures), as `fi` or `ffi`.
///
/// The text engine turns ligatures off for spaced letters; DesignText keeps them, one glyph and one spacing each.
/// Knowing them lets it lay each out on its own, unspaced.
final class FontLigatures {
  const FontLigatures._(this._sequences, this._longest);

  /// A font without ligatures.
  static const FontLigatures none = FontLigatures._(<String>{}, 0);

  /// The ligatures of [face], or [none] when its ligatures are absent or unreadable.
  static FontLigatures read(FontFace face) {
    try {
      final LayoutTable? gsub = face.substitutions;
      if (gsub == null || !face.tables.containsKey('cmap')) return none;
      final List<_Ligature> ligatures = _ligaturesIn(gsub);
      if (ligatures.isEmpty) return none;
      final Set<int> parts = <int>{for (final _Ligature l in ligatures) ...l.parts};
      final Map<int, List<String>> letters = face.characterMap?.lettersOf(parts) ?? <int, List<String>>{};
      // A ligature can join another's glyph, as `ffi` from `ff` and `i`: each made glyph spells what it joined.
      for (final _Ligature l in ligatures) {
        List<String> spelled = const <String>[''];
        for (final int part in l.parts) {
          final List<String>? options = letters[part];
          if (options == null) {
            spelled = const <String>[];
            break;
          }
          spelled = <String>[
            for (final String head in spelled)
              for (final String tail in options) head + tail,
          ];
          if (spelled.length > _mostSpellings) spelled = spelled.sublist(0, _mostSpellings);
        }
        if (spelled.isNotEmpty) (letters[l.glyph] ??= <String>[]).addAll(spelled);
        l.spelled = spelled;
      }
      final Set<String> sequences = <String>{
        for (final _Ligature l in ligatures) ...l.spelled.where((String s) => s.length > 1),
      };
      if (sequences.isEmpty) return none;
      return FontLigatures._(sequences, sequences.map((String s) => s.length).reduce(math.max));
    } on RangeError {
      return none;
    } on FormatException {
      return none;
    }
  }

  final Set<String> _sequences;
  final int _longest;

  /// Whether the font joins no letters.
  bool get isEmpty => _sequences.isEmpty;

  /// The ligatures in [text], from [start] to [end], left to right: where each starts and ends. The longest one
  /// starting at a letter wins, as `ffi` over `ff`.
  List<TextRange> rangesIn(String text, [int start = 0, int? end]) {
    final int last = end ?? text.length;
    final List<TextRange> ranges = <TextRange>[];
    if (isEmpty) return ranges;
    int i = start;
    while (i < last - 1) {
      int found = 0;
      for (int length = math.min(_longest, last - i); length > 1; length--) {
        if (_sequences.contains(text.substring(i, i + length))) {
          found = length;
          break;
        }
      }
      if (found > 0) {
        ranges.add(TextRange(start: i, end: i + found));
        i += found;
      } else {
        i++;
      }
    }
    return ranges;
  }

  /// How many letter sequences one ligature may spell, for glyphs many characters share.
  static const int _mostSpellings = 16;

  static const Set<String> _features = <String>{'liga', 'clig', 'rlig'};

  /// Every ligature of the default features' lookups, in lookup order.
  static List<_Ligature> _ligaturesIn(LayoutTable gsub) {
    final Set<int> used = <int>{};
    for (int i = 0; i < gsub.featureCount; i++) {
      if (!_features.contains(gsub.featureTag(i))) continue;
      used.addAll(gsub.featureLookups(gsub.feature(i)));
    }
    final List<_Ligature> ligatures = <_Ligature>[];
    for (final int index in used.toList()..sort()) {
      final LayoutLookup lookup = gsub.lookup(index);
      int type = lookup.type;
      for (int k = 0; k < lookup.subtableCount; k++) {
        FontBytes subtable = lookup.subtable(k);
        // An extension points further on, to a subtable of the type it names.
        if (type == 7) {
          type = LayoutLookup.extensionType(subtable);
          subtable = LayoutLookup.extensionData(subtable);
        }
        if (type == 4) ligatures.addAll(_ligatureSubstitution(subtable));
      }
    }
    return ligatures;
  }

  static List<_Ligature> _ligatureSubstitution(FontBytes subtable) {
    final List<int> firsts = Coverage(subtable.sub(subtable.u16(2))).glyphs.toList();
    final List<_Ligature> ligatures = <_Ligature>[];
    for (int s = 0; s < math.min(firsts.length, subtable.u16(4)); s++) {
      final FontBytes set = subtable.sub(subtable.u16(6 + 2 * s));
      for (int l = 0; l < set.u16(0); l++) {
        final FontBytes ligature = set.sub(set.u16(2 + 2 * l));
        final int count = ligature.u16(2);
        ligatures.add(
          _Ligature(ligature.u16(0), <int>[firsts[s], for (int c = 1; c < count; c++) ligature.u16(2 + 2 * c)]),
        );
      }
    }
    return ligatures;
  }
}

/// A glyph a font draws in place of [parts].
final class _Ligature {
  _Ligature(this.glyph, this.parts);

  final int glyph;
  final List<int> parts;

  /// The letter sequences it stands for.
  List<String> spelled = const <String>[];
}
