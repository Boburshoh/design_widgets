import 'font_bytes.dart';
import 'opentype_layout.dart';

/// Which glyphs each of a font's OpenType features can start at: the coverage of its substitution (`GSUB`) and
/// positioning (`GPOS`) lookups, so whether a font has a form of its own without shaping a text.
final class FontFeatureCoverage {
  FontFeatureCoverage._(this._lookups);

  /// Reads feature coverage from [tables], each marked with whether it positions glyphs.
  static FontFeatureCoverage read(Iterable<(LayoutTable, bool)> tables) {
    final Map<String, List<(LayoutLookup, bool)>> lookups = <String, List<(LayoutLookup, bool)>>{};
    try {
      for (final (LayoutTable table, bool positions) in tables) {
        _read(table, positions, lookups);
      }
    } on FontFormatException {
      return FontFeatureCoverage._(const <String, List<(LayoutLookup, bool)>>{});
    }
    return FontFeatureCoverage._(lookups);
  }

  /// Each feature's lookups, by its tag in capitals, each with whether it positions glyphs rather than substitutes
  /// them.
  final Map<String, List<(LayoutLookup, bool)>> _lookups;

  final Map<String, Set<int>> _covered = <String, Set<int>>{};

  /// Whether the feature [tag] has a lookup that starts at [glyph].
  bool covers(String tag, int glyph) {
    final String key = tag.toUpperCase();
    return _lookups.containsKey(key) && _coverageOf(key).contains(glyph);
  }

  Set<int> _coverageOf(String tag) => _covered[tag] ??= () {
    final Set<int> glyphs = <int>{};
    try {
      for (final (LayoutLookup lookup, bool positions) in _lookups[tag]!) {
        for (int s = 0; s < lookup.subtableCount; s++) {
          _subtable(lookup.subtable(s), lookup.type, positions, glyphs);
        }
      }
    } on FontFormatException {
      // A broken lookup reaches what was read before it.
    }
    return glyphs;
  }();

  static void _read(LayoutTable table, bool positions, Map<String, List<(LayoutLookup, bool)>> lookups) {
    for (int i = 0; i < table.featureCount; i++) {
      final String tag = table.featureTag(i).toUpperCase();
      for (final int index in table.featureLookups(table.feature(i))) {
        (lookups[tag] ??= <(LayoutLookup, bool)>[]).add((table.lookup(index), positions));
      }
    }
  }

  /// Adds the glyphs a subtable of a lookup of [type] starts at to [glyphs].
  static void _subtable(FontBytes t, int type, bool positions, Set<int> glyphs) {
    final int format = t.u16(0);
    void coverageAt(int offset) => glyphs.addAll(Coverage(t.sub(t.u16(offset))).glyphs);
    final int extension = positions ? 9 : 7, context = positions ? 7 : 5, chained = positions ? 8 : 6;
    if (type == extension) {
      _subtable(LayoutLookup.extensionData(t), LayoutLookup.extensionType(t), positions, glyphs);
    } else if (type == context && format == 3) {
      coverageAt(6);
    } else if (type == chained && format == 3) {
      coverageAt(6 + 2 * t.u16(2));
    } else if (positions && type >= 4 && type <= 6) {
      // A mark attaches to a base, ligature or mark: either starts it.
      coverageAt(2);
      coverageAt(4);
    } else {
      coverageAt(2);
    }
  }
}
