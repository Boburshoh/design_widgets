// Follows HarfBuzz's Khmer syllable machine and shaping stages. See NOTICE.

part of 'font_shaping.dart';

extension _ShapeKhmer on FontShaper {
  void _shapeKhmer(List<ShapingGlyph> glyphs, String? language, String key, Map<String, bool> features, int sourceEnd) {
    final _KhmerPlan plan = _khmerPlans.putIfAbsent((
      key,
      language,
    ), () => _KhmerPlan.read(_gsub!, _coords, language, features));
    assignGlyphSyllables(glyphs, _khmerSyllables(glyphs), sourceEnd);
    insertIndicDottedCircles(glyphs, _outlines.glyphOf(0x25CC));
    for (final (int start, int end) in indicSyllableRanges(glyphs)) {
      if (glyphs[start].reorders) _reorderKhmer(glyphs, start, end);
    }
    plan.apply(this, glyphs);
  }
}

const String _khmerBase = '[CRV]';
const String _khmerConsonant = '$_khmerBase(?:[Jj]?B)?';
const String _khmerSigns = '(?:[Jj]*X)*';
const String _khmerMatras = 'L?${_khmerSigns}U?$_khmerSigns(?:[Jj]?A)?${_khmerSigns}P?';
const String _khmerTail = '$_khmerSigns$_khmerMatras$_khmerSigns(?:H$_khmerBase)?Y*';
const String _khmerBroken = 'B?(?:H$_khmerConsonant)*(?:H(?!$_khmerBase)|$_khmerTail)';
final RegExp _khmerBrokenPattern = RegExp(_khmerBroken);
final RegExp _khmerSyllablePattern = RegExp('(?:$_khmerConsonant|[SD])$_khmerBroken');

Iterable<(int, int, IndicSyllableKind)> _khmerSyllables(List<ShapingGlyph> glyphs) sync* {
  final String categories = glyphs.map(_khmerCategory).join();
  for (int start = 0; start < categories.length;) {
    final int? consonant = _khmerSyllablePattern.matchAsPrefix(categories, start)?.end;
    final int broken = _khmerBrokenPattern.matchAsPrefix(categories, start)?.end ?? start;
    final (int, IndicSyllableKind) syllable = switch (consonant) {
      final int end => (end, .consonant),
      null when broken > start => (broken, .broken),
      _ => (start + 1, .other),
    };
    yield (start, syllable.$1, syllable.$2);
    start = syllable.$1;
  }
}

String _khmerCategory(ShapingGlyph glyph) => switch (glyph.category) {
  .consonant => 'C',
  .ra => 'R',
  .vowelIndependent => 'V',
  .virama => 'H',
  .joiner => 'J',
  .nonJoiner => 'j',
  .robatic => 'B',
  .consonantPlaceholder => 'S',
  .dottedCircle => 'D',
  .khmerVowelSign => 'X',
  .khmerTailSign => 'Y',
  .vowelDependent => switch (glyph.position) {
    .preConsonant => 'L',
    .below => 'U',
    .above => 'A',
    .postConsonant => 'P',
    _ => '-',
  },
  _ => '-',
};

void _reorderKhmer(List<ShapingGlyph> glyphs, int start, int end) {
  final int following = IndicFeature.blwf.mask | IndicFeature.abvf.mask | IndicFeature.pstf.mask;
  for (int i = start + 1; i < end; i++) {
    glyphs[i].mask |= following;
  }
  int coengs = 0;
  for (int i = start + 1; i < end; i++) {
    final ShapingGlyph glyph = glyphs[i];
    if (glyph.category == .virama && coengs <= 2 && i + 1 < end) {
      coengs++;
      if (glyphs[i + 1].category != .ra) continue;
      glyph.mask |= IndicFeature.pref.mask;
      glyphs[i + 1].mask |= IndicFeature.pref.mask;
      _moveKhmerPart(glyphs, start, i, 2);
      for (int j = i + 2; j < end; j++) {
        glyphs[j].mask |= IndicFeature.cfar.mask;
      }
      coengs = 2;
    } else if (glyph.position == .preConsonant) {
      _moveKhmerPart(glyphs, start, i, 1);
    }
  }
}

void _moveKhmerPart(List<ShapingGlyph> glyphs, int start, int at, int count) {
  mergeGlyphClusters(glyphs, start, at + count);
  final List<ShapingGlyph> moved = glyphs.sublist(at, at + count);
  glyphs.setRange(start + count, at + count, glyphs, start);
  glyphs.setRange(start, start + count, moved);
}

final class _KhmerPlan {
  const _KhmerPlan(this._basic, this._late);

  static const List<IndicFeature> _selective = <IndicFeature>[.pref, .blwf, .abvf, .pstf, .cfar];
  static const Set<String> _contextual = <String>{'pres', 'abvs', 'blws', 'psts'};

  final List<_IndicLookup> _basic, _late;

  static _KhmerPlan read(LayoutTable table, List<double> coords, String? language, Map<String, bool> features) {
    final Map<String, int> selective = <String, int>{for (final IndicFeature form in _selective) form.name: form.mask};
    final Map<String, Set<int>> byTag = _enabledFeatureLookups(
      table,
      coords,
      const <String>['khmr'],
      language,
      features,
      (String tag) =>
          selective.containsKey(tag) ||
          _contextual.contains(tag) ||
          tag != 'liga' && FontShaper._features.contains(tag),
    );
    final Map<int, int> masks = <int, int>{};
    for (final MapEntry<String, int> form in selective.entries) {
      for (final int index in byTag.remove(form.key) ?? const <int>{}) {
        masks.update(index, (int mask) => mask | form.value, ifAbsent: () => form.value);
      }
    }
    final Set<int> manual = masks.keys.toSet();
    for (final String tag in <String>['ccmp', 'locl']) {
      for (final int index in byTag.remove(tag) ?? const <int>{}) {
        masks[index] = 0;
      }
    }
    final Set<int> late = <int>{for (final Set<int> lookups in byTag.values) ...lookups};
    final Set<int> lateManual = <int>{for (final String tag in _contextual) ...?byTag[tag]};
    return _KhmerPlan(
      <_IndicLookup>[
        for (final int index in masks.keys.toList()..sort()) (index, masks[index]!, manual.contains(index)),
      ],
      <_IndicLookup>[for (final int index in late.toList()..sort()) (index, 0, lateManual.contains(index))],
    );
  }

  void apply(FontShaper shaper, List<ShapingGlyph> glyphs) {
    void applyStage(List<_IndicLookup> steps, {required bool perSyllable}) {
      for (final (int index, int mask, bool manual) in steps) {
        shaper._apply(
          shaper._gsub!.lookup(index).substitution,
          glyphs,
          _LookupMatch(mask: mask, maskInput: true, perSyllable: perSyllable, automaticJoiners: !manual),
        );
      }
    }

    applyStage(_basic, perSyllable: true);
    applyStage(_late, perSyllable: false);
  }
}
