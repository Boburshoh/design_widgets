import 'font_bytes.dart';
import 'item_variation_store.dart';

/// The ordered glyphs of an OpenType coverage table.
final class Coverage {
  /// Uses the coverage table in [data].
  const Coverage(this._data);

  final FontBytes _data;

  /// The index of [glyph] in the coverage, or -1 when it is absent.
  int indexOf(int glyph) {
    final int format = _data.u16(0), count = _data.u16(2);
    int low = 0, high = count - 1;
    while (low <= high) {
      final int mid = (low + high) >> 1;
      if (format == 1) {
        final int g = _data.u16(4 + 2 * mid);
        if (g == glyph) return mid;
        if (g < glyph) {
          low = mid + 1;
        } else {
          high = mid - 1;
        }
      } else {
        final int at = 4 + 6 * mid;
        final int start = _data.u16(at), end = _data.u16(at + 2);
        if (glyph < start) {
          high = mid - 1;
        } else if (glyph > end) {
          low = mid + 1;
        } else {
          return _data.u16(at + 4) + glyph - start;
        }
      }
    }
    return -1;
  }

  /// The glyphs in coverage order.
  Iterable<int> get glyphs sync* {
    final int count = _data.u16(2);
    switch (_data.u16(0)) {
      case 1:
        for (int i = 0; i < count; i++) {
          yield _data.u16(4 + 2 * i);
        }
      case 2:
        for (int i = 0; i < count; i++) {
          final int first = _data.u16(4 + 6 * i), last = _data.u16(6 + 6 * i);
          for (int g = first; g <= last; g++) {
            yield g;
          }
        }
    }
  }
}

/// The glyph classes of an OpenType class definition.
final class ClassDef {
  /// Uses the class definition in [data].
  const ClassDef(this._data);

  final FontBytes _data;

  /// The class of [glyph], or 0 for a glyph without a class.
  int classOf(int glyph) {
    if (_data.u16(0) == 1) {
      final int start = _data.u16(2), count = _data.u16(4);
      return glyph >= start && glyph < start + count ? _data.u16(6 + 2 * (glyph - start)) : 0;
    }
    int low = 0, high = _data.u16(2) - 1;
    while (low <= high) {
      final int mid = (low + high) >> 1;
      final int at = 4 + 6 * mid;
      if (glyph < _data.u16(at)) {
        high = mid - 1;
      } else if (glyph > _data.u16(at + 2)) {
        low = mid + 1;
      } else {
        return _data.u16(at + 4);
      }
    }
    return 0;
  }
}

/// The glyph classes and mark filtering sets shared by all variants of a face.
final class GlyphDefinitions {
  const GlyphDefinitions._(this.glyphClasses, this.markClasses, this.markSets, this._data);

  /// Definitions for a face without GDEF.
  static const GlyphDefinitions empty = GlyphDefinitions._(null, null, <Coverage>[], null);

  final FontBytes? _data;

  /// The variation deltas for positioning anchors and value records.
  ItemVariationStore? get positioningVariations {
    final FontBytes? data = _data;
    if (data == null || data.u16(2) < 3) return null;
    final int offset = data.u32(14);
    return offset == 0 ? null : ItemVariationStore(data.sub(offset));
  }

  /// Reads the definitions in [gdef], or uses the empty definitions when the table is absent.
  static GlyphDefinitions read(FontBytes? gdef) {
    if (gdef == null) return empty;
    final ClassDef? classes = gdef.u16(4) == 0 ? null : ClassDef(gdef.sub(gdef.u16(4)));
    final ClassDef? marks = gdef.u16(10) == 0 ? null : ClassDef(gdef.sub(gdef.u16(10)));
    final List<Coverage> markSets = <Coverage>[];
    if (gdef.u16(2) >= 2 && gdef.u16(12) != 0) {
      final FontBytes sets = gdef.sub(gdef.u16(12));
      for (int i = 0; i < sets.u16(2); i++) {
        markSets.add(Coverage(sets.sub(sets.u32(4 + 4 * i))));
      }
    }
    return GlyphDefinitions._(classes, marks, markSets, gdef);
  }

  /// The classes for base glyphs, ligatures and marks.
  final ClassDef? glyphClasses;

  /// The attachment classes of marks.
  final ClassDef? markClasses;

  /// The sets used by lookup mark filtering flags.
  final List<Coverage> markSets;
}

/// The script, feature and lookup lists of a substitution or positioning table.
final class LayoutTable {
  /// Uses the OpenType layout table in [data].
  LayoutTable(this._data);

  final FontBytes _data;
  late final FontBytes _scripts = _data.sub(_data.u16(4));
  late final FontBytes _features = _data.sub(_data.u16(6));
  late final FontBytes _lookups = _data.sub(_data.u16(8));
  final Map<int, LayoutLookup> _lookupViews = <int, LayoutLookup>{};

  /// Whether the table declares [tag], even without a default language system.
  bool hasScript(String tag) => _scriptRecord(tag) != null;

  FontBytes? _scriptRecord(String tag) {
    for (int i = 0; i < _scripts.u16(0); i++) {
      if (_scripts.tag(2 + 6 * i) == tag) return _scripts.sub(_scripts.u16(6 + 6 * i));
    }
    return null;
  }

  /// The requested [language] or default language system of the first script in [tags] the font has.
  FontBytes? languageSystem(List<String> tags, String? language) {
    FontBytes? script;
    for (final String tag in tags) {
      script = _scriptRecord(tag);
      if (script != null) break;
    }
    if (script == null) return null;
    if (language != null) {
      for (int i = 0; i < script.u16(2); i++) {
        if (script.tag(4 + 6 * i) == language) return script.sub(script.u16(8 + 6 * i));
      }
    }
    return script.u16(0) == 0 ? null : script.sub(script.u16(0));
  }

  /// The feature a language system requires, or null when it has none.
  int? requiredFeature(FontBytes language) {
    final int required = language.u16(2);
    return required == 0xFFFF ? null : required;
  }

  /// The feature indices a language system lists.
  Iterable<int> languageFeatures(FontBytes language) sync* {
    for (int i = 0; i < language.u16(4); i++) {
      yield language.u16(6 + 2 * i);
    }
  }

  /// The number of features in the table.
  int get featureCount => _features.u16(0);

  /// The OpenType tag of the feature at [index].
  String featureTag(int index) => _features.tag(2 + 6 * index);

  /// The feature at [index].
  FontBytes feature(int index) => _features.sub(_features.u16(6 + 6 * index));

  /// The lookup indices in [feature], in the order it lists them.
  Iterable<int> featureLookups(FontBytes feature) sync* {
    for (int i = 0; i < feature.u16(2); i++) {
      yield feature.u16(4 + 2 * i);
    }
  }

  /// The lookup at [index].
  LayoutLookup lookup(int index) {
    if (index < 0 || index >= lookupCount) throw const FormatException('invalid layout lookup index');
    return _lookupViews[index] ??= LayoutLookup._(_lookups.sub(_lookups.u16(2 + 2 * index)));
  }

  /// The number of lookups in the table.
  int get lookupCount => _lookups.u16(0);

  /// The features a font replaces at [coords], by feature index. An omitted axis sits at its default.
  Map<int, FontBytes> featureVariations(List<double> coords) {
    if (_data.u16(2) < 1 || _data.lengthInBytes < 14 || _data.u32(10) == 0) return const <int, FontBytes>{};
    final FontBytes variations = _data.sub(_data.u32(10));
    for (int i = 0; i < variations.u32(4); i++) {
      final int conditionsAt = variations.u32(8 + 8 * i), substitutionAt = variations.u32(12 + 8 * i);
      bool holds = true;
      if (conditionsAt != 0) {
        final FontBytes conditions = variations.sub(conditionsAt);
        for (int c = 0; c < conditions.u16(0) && holds; c++) {
          final FontBytes condition = conditions.sub(conditions.u32(2 + 4 * c));
          final int axis = condition.u16(2);
          final double at = axis < coords.length ? coords[axis] : 0;
          holds = condition.u16(0) == 1 && condition.f2dot14(4) <= at && at <= condition.f2dot14(6);
        }
      }
      if (!holds || substitutionAt == 0) continue;
      final FontBytes substitution = variations.sub(substitutionAt);
      return <int, FontBytes>{
        for (int s = 0; s < substitution.u16(4); s++)
          substitution.u16(6 + 6 * s): substitution.sub(substitution.u32(8 + 6 * s)),
      };
    }
    return const <int, FontBytes>{};
  }
}

/// The header and subtables of one layout lookup.
final class LayoutLookup {
  LayoutLookup._(this._data);

  final FontBytes _data;

  /// The lookup's type as stored in the table.
  int get type => _data.u16(0);

  /// How many subtables the lookup contains.
  int get subtableCount => _data.u16(4);

  /// The lookup flag, with its mark filtering set above bit 16.
  int get flags {
    final int flag = _data.u16(2);
    final int markSet = flag & 0x10 != 0 ? _data.u16(6 + 2 * subtableCount) : 0;
    return flag | markSet << 16;
  }

  /// The stored subtable at [index].
  FontBytes subtable(int index) => _data.sub(_data.u16(6 + 2 * index));

  /// The substitution lookup seen by the shaper, with extension offsets followed.
  late final SubstitutionLookup substitution = _substitution();

  SubstitutionLookup _substitution() {
    final int flag = flags;
    final int count = subtableCount;
    int kind = type;
    List<FontBytes> subtables = <FontBytes>[for (int i = 0; i < count; i++) subtable(i)];
    if (kind == 7 && subtables.isNotEmpty) {
      kind = extensionType(subtables.first);
      subtables = <FontBytes>[for (final FontBytes s in subtables) extensionData(s)];
    }
    return SubstitutionLookup(kind, flag, subtables);
  }

  /// The positioning lookup seen by the shaper, with extension offsets followed.
  late final PositioningLookup positioning = _positioning();

  PositioningLookup _positioning() {
    final int count = subtableCount;
    final List<FontBytes> subtables = <FontBytes>[for (int i = 0; i < count; i++) subtable(i)];
    if (type != 9 || subtables.isEmpty) return PositioningLookup(type, flags, subtables);
    final int kind = extensionType(subtables.first);
    for (final FontBytes subtable in subtables) {
      if (subtable.u16(0) != 1 || extensionType(subtable) != kind || kind == 9) {
        throw const FormatException('invalid positioning extension');
      }
    }
    return PositioningLookup(kind, flags, <FontBytes>[
      for (final FontBytes subtable in subtables) extensionData(subtable),
    ]);
  }

  /// The type stored in an extension subtable.
  static int extensionType(FontBytes subtable) => subtable.u16(2);

  /// The table an extension subtable points to.
  static FontBytes extensionData(FontBytes subtable) => subtable.sub(subtable.u32(4));
}

/// A substitution lookup with its extension subtables resolved.
final class SubstitutionLookup {
  /// Uses the given lookup type, flag, and resolved subtables.
  SubstitutionLookup(this.type, this.flag, this.subtables);

  /// The type of the resolved lookup.
  final int type;

  /// The lookup flag with its mark filtering set above bit 16.
  final int flag;

  /// The resolved subtables in lookup order.
  final List<FontBytes> subtables;

  late final _LookupCoverage _coverage = _LookupCoverage(subtables, context: type == 5, chained: type == 6);

  /// The subtables whose first input can match [glyph], in lookup order.
  List<FontBytes> subtablesFor(int glyph) => _coverage.subtablesFor(glyph);
}

/// A positioning lookup with its extension subtables resolved.
final class PositioningLookup {
  /// Uses the given lookup type, flag, and resolved subtables.
  PositioningLookup(this.type, this.flag, this.subtables);

  /// The type of the resolved lookup.
  final int type;

  /// The lookup flag with its mark filtering set above bit 16.
  final int flag;

  /// The resolved subtables in lookup order.
  final List<FontBytes> subtables;

  late final _LookupCoverage _coverage = _LookupCoverage(subtables, context: type == 7, chained: type == 8);

  /// The subtables whose first input can match [glyph], in lookup order.
  List<FontBytes> subtablesFor(int glyph) => _coverage.subtablesFor(glyph);
}

/// Filters a lookup before interpreting its contextual rules at every glyph.
final class _LookupCoverage {
  _LookupCoverage(List<FontBytes> subtables, {required bool context, required bool chained})
    : _subtables = <(FontBytes, Coverage?)>[
        for (final FontBytes table in subtables) (table, _firstCoverage(table, context: context, chained: chained)),
      ];

  final List<(FontBytes, Coverage?)> _subtables;
  final Map<int, List<FontBytes>> _byGlyph = <int, List<FontBytes>>{};

  /// Bounds the memo even when a font is used to draw thousands of distinct glyphs.
  static const int _memoLimit = 256;

  List<FontBytes> subtablesFor(int glyph) {
    if (_byGlyph[glyph] case final List<FontBytes> found) return found;
    final List<FontBytes> matches = <FontBytes>[
      for (final (FontBytes table, Coverage? first) in _subtables)
        if (first != null && first.indexOf(glyph) >= 0) table,
    ];
    if (_byGlyph.length < _memoLimit) _byGlyph[glyph] = matches;
    return matches;
  }

  static Coverage? _firstCoverage(FontBytes table, {required bool context, required bool chained}) {
    if ((!context && !chained) || table.u16(0) != 3) return Coverage(table.sub(table.u16(2)));
    if (chained) {
      final int input = 4 + 2 * table.u16(2);
      return table.u16(input) == 0 ? null : Coverage(table.sub(table.u16(input + 2)));
    }
    return table.u16(2) == 0 ? null : Coverage(table.sub(table.u16(6)));
  }
}
