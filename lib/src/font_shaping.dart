import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'code_point_at.dart';
import 'font_bytes.dart';
import 'font_indic_data.dart';
import 'font_indic_reordering.dart';
import 'font_indic_syllables.dart';
import 'font_outlines.dart';
import 'font_read_status.dart';
import 'font_shaping_glyph.dart';
import 'glyph_variations.dart';
import 'item_variation_store.dart';
import 'open_type_tables.dart';
import 'opentype_layout.dart';
import 'variable_font_axes.dart';

part 'font_arabic_joining.dart';
part 'font_canonical_composition.dart';
part 'font_fallback_mark_positions.dart';
part 'font_indic_normalization.dart';
part 'font_indic_shaping.dart';
part 'font_khmer_shaping.dart';
part 'font_mark_composition.dart';
part 'font_mark_normalization.dart';
part 'font_scripts.dart';
part 'font_positioning.dart';
part 'font_unicode_marks.dart';

/// Placement, split ligatures and native Indic advances for a glyph, or the work counted for a shaped list.
final Expando<({double? dx, double? dy, bool? splitLigature, int? lookups, bool indic})> shapeMetrics =
    Expando<({double? dx, double? dy, bool? splitLigature, int? lookups, bool indic})>();

/// The half-open source range of a native syllable, for line fitting.
final Expando<(int, int)> shapeSyllable = Expando<(int, int)>();

final Expando<List<int>> _ligatureClusters = Expando<List<int>>();

/// Shapes a style run with the preceding joining context and splits glyphs whose components use different fills.
List<ShapedGlyph> shapeFontRun(
  FontShaper shaper,
  String text,
  int start,
  int end,
  Map<String, bool> features, {
  required bool continueJoining,
  required List<int> fillBoundaries,
}) {
  List<ShapedGlyph> shape(int from, int to) => shaper._shape(
    text.substring(from, to),
    features,
    null,
    null,
    from != start || continueJoining ? _joiningBefore(text, from) : .none,
    drawing: true,
  );

  final List<ShapedGlyph> whole = shape(start, end);
  if (fillBoundaries.isEmpty) return whole;
  final List<ShapedGlyph> result = <ShapedGlyph>[];
  final Set<int> splitClusters = <int>{};
  final Set<(int, int)> splitSyllables = <(int, int)>{};
  int lookups = 0;
  void add(int from, int to, List<ShapedGlyph> glyphs) {
    lookups += shapeMetrics[glyphs]?.lookups ?? 0;
    final Set<int> splits = <int>{};
    for (final ShapedGlyph glyph in glyphs) {
      if (shapeSyllable[glyph] case (final int first, final int last)) {
        final int left = from + first, right = from + last;
        final List<int> within = fillBoundaries.where((int boundary) => boundary > left && boundary < right).toList();
        if (within.isNotEmpty) {
          splits.addAll(within);
          splitSyllables.add((left - start, right - start));
        }
        continue;
      }
      final List<int>? clusters = _ligatureClusters[glyph];
      if (clusters == null) continue;
      final List<int> within = fillBoundaries
          .where((int boundary) => boundary > from + glyph.cluster && clusters.any((c) => from + c >= boundary))
          .toList();
      if (within.isEmpty) continue;
      splits.addAll(within);
      splitClusters.addAll(clusters.map((c) => from + c - start));
    }
    if (splits.isEmpty) {
      result.addAll(from == start ? glyphs : glyphs.map((g) => _moveCluster(g, from - start)));
      return;
    }
    int at = from;
    for (final int split in <int>[...(splits.toList()..sort()), to]) {
      add(at, split, shape(at, split));
      at = split;
    }
  }

  add(start, end, whole);
  for (final ShapedGlyph glyph in result) {
    final (int, int)? syllable = splitSyllables
        .where((range) => glyph.cluster >= range.$1 && glyph.cluster < range.$2)
        .firstOrNull;
    if (syllable == null && !splitClusters.contains(glyph.cluster)) continue;
    // The measuring engine still treats the whole syllable as one shape.
    if (syllable != null) shapeSyllable[glyph] = syllable;
    final metrics = shapeMetrics[glyph];
    shapeMetrics[glyph] = (
      dx: metrics?.dx,
      dy: metrics?.dy,
      splitLigature: true,
      lookups: null,
      indic: metrics?.indic ?? false,
    );
  }
  if (lookups != 0) shapeMetrics[result] = (dx: null, dy: null, splitLigature: null, lookups: lookups, indic: false);
  return result;
}

ShapedGlyph _moveCluster(ShapedGlyph glyph, int offset) {
  final ShapedGlyph placed = ShapedGlyph(
    glyph: glyph.glyph,
    cluster: glyph.cluster + offset,
    xAdvance: glyph.xAdvance,
    xOffset: glyph.xOffset,
    yOffset: glyph.yOffset,
  );
  if (shapeMetrics[glyph] case final metrics?) shapeMetrics[placed] = metrics;
  if (shapeSyllable[glyph] case (final int first, final int last)) {
    shapeSyllable[placed] = (first + offset, last + offset);
  }
  return placed;
}

/// A glyph and its position in shaped text.
@immutable
final class ShapedGlyph {
  /// Creates a glyph with its source cluster, advance and offsets.
  const ShapedGlyph({
    required this.glyph,
    required this.cluster,
    required this.xAdvance,
    required this.xOffset,
    required this.yOffset,
  });

  /// The glyph ID in the shaping font.
  final int glyph;

  /// The UTF-16 index of the first character this glyph draws.
  final int cluster;

  /// The glyph's full horizontal advance after positioning, in font units.
  final double xAdvance;

  /// The horizontal offset from the glyph's pen position, in font units.
  final double xOffset;

  /// The vertical offset from the glyph's pen position, in font units with y up.
  final double yOffset;

  @override
  bool operator ==(Object other) =>
      other is ShapedGlyph &&
      glyph == other.glyph &&
      cluster == other.cluster &&
      xAdvance == other.xAdvance &&
      xOffset == other.xOffset &&
      yOffset == other.yOffset;

  @override
  int get hashCode => Object.hash(glyph, cluster, xAdvance, xOffset, yOffset);
}

/// The font's composed forms, Arabic joining forms, ligatures, contextual alternates and glyph positioning.
/// The default features depend on the script. A caller can also request OpenType features for the run.
final class FontShaper {
  FontShaper._(
    this._outlines,
    this._gsub,
    this._lookups,
    this._definitions,
    this._status, [
    this._coords = const <double>[],
    this._gpos,
  ]);

  static const Set<String> _features = <String>{'ccmp', 'locl', 'rlig', 'rclt', 'liga', 'clig', 'calt'};

  /// The shaper of [face], whose glyphs [outlines] maps.
  /// A variable font's [coordinates] (by axis tag, in the axes' units) choose the features its variations swap in.
  static FontShaper read(FontFace face, FontOutlines outlines, {VariableFontAxes coordinates = VariableFontAxes.none}) {
    final FontReadStatus status = FontReadStatus();
    return readFontShaper(face, outlines, coordinates, status) ??
        FontShaper._(outlines, null, const <int>[], GlyphDefinitions.empty, FontReadStatus());
  }

  static FontShaper _read(FontFace face, FontOutlines outlines, VariableFontAxes coordinates, FontReadStatus status) {
    final LayoutTable? gsub = face.substitutions;
    final GlyphDefinitions definitions = face.glyphDefinitions;
    final FontBytes? fvar = face.table('fvar');
    final List<double> coords = fvar == null || coordinates.isEmpty
        ? const <double>[]
        : (GlyphVariations.read(
                fvar,
                face.table('avar'),
                face.table('gvar') ?? FontBytes(ByteData(0), 'gvar'),
              )?.normalize(coordinates) ??
              const <double>[]);
    return FontShaper._(
      outlines,
      gsub,
      gsub == null ? const <int>[] : _defaultLookups(gsub, coords),
      definitions,
      status,
      coords,
      face.positions,
    );
  }

  final FontOutlines _outlines;
  final LayoutTable? _gsub;
  final LayoutTable? _gpos;
  final List<int> _lookups;
  final FontReadStatus _status;
  int _lookupDepth = 0;
  int _lookupApplications = 0;

  /// A variable font's place on its axes, normalized, which chooses the features its variations swap in.
  final List<double> _coords;

  /// The lookups of the default features and others, by the others asked for and the default ones left out.
  final Map<(String, String, String?), List<int>> _withFeatures = <(String, String, String?), List<int>>{};
  final Map<(String, String?), List<(int, _ArabicForm?)>> _arabicPlans =
      <(String, String?), List<(int, _ArabicForm?)>>{};
  final Map<_FontScript, bool> _indicGlyphs = <_FontScript, bool>{};
  final Map<(_FontScript, String, String?), _IndicPlan> _indicPlans = <(_FontScript, String, String?), _IndicPlan>{};
  final Map<(String, String?), _KhmerPlan> _khmerPlans = <(String, String?), _KhmerPlan>{};
  late final _FontScript? _syllabicScript = _gsub == null ? null : _FontScript.values.where(_drawsIndic).singleOrNull;
  final GlyphDefinitions _definitions;

  /// The glyphs of [text] in order, omitting line breaks and invisible format characters.
  ///
  /// [features] turns OpenType tags on or off over the font's defaults. [script] and [language] select OpenType
  /// script and language-system tags. Characters absent from the face give glyph 0.
  /// Devanagari, Bengali, Gujarati, Tamil, Telugu, Kannada and Malayalam use their version-two tags,
  /// and Khmer uses `khmr`. Drawing uses the text engine for Gurmukhi, Odia, Sinhala, version-one Indic
  /// faces, other contextual joining scripts and glyphs without drawable outlines.
  List<ShapedGlyph> shape(
    String text, {
    Map<String, bool> features = const <String, bool>{},
    String? script,
    String? language,
  }) => _shape(text, features, script, language, .none);

  List<ShapedGlyph> _shape(
    String text,
    Map<String, bool> features,
    String? script,
    String? language,
    _JoiningType previous, {
    bool drawing = false,
  }) {
    _lookupApplications = 0;
    final List<ShapedGlyph> result =
        _status.read('glyph substitution', () {
          final String? runScript = script ?? _unambiguousSyllabicScript(text)?.tags.first;
          final ShapingPlan plan = ShapingPlan.forText(text, script: runScript, language: language);
          List<ShapingGlyph> glyphs = const <ShapingGlyph>[];
          for (final _ShapingStage stage in plan._stages) {
            glyphs = switch (stage) {
              .compose => _compose(text, runScript, drawing: drawing),
              .substitute => _substitute(text, glyphs, plan, features, runScript, previous),
            };
          }
          final List<ShapedGlyph> positioned = _position(text, glyphs, plan, features, runScript, fontUnits: !drawing);
          if (glyphs.any((glyph) => glyph.graphemeJoinerBlocks != null)) _mergeRtlJoinerClusters(glyphs, runScript);
          _removeDefaultIgnorables(glyphs, positioned);
          for (final (int i, ShapingGlyph glyph) in glyphs.indexed) {
            final ShapedGlyph place = positioned[i];
            final ShapedGlyph result = place.cluster == glyph.cluster
                ? place
                : positioned[i] = _moveCluster(place, glyph.cluster - place.cluster);
            if (glyph.components case final List<int> components) _ligatureClusters[result] = components;
            if (glyph.reorders) {
              if (drawing) shapeSyllable[result] = glyph.syllableSource;
              final metrics = shapeMetrics[result];
              shapeMetrics[result] = (
                dx: metrics?.dx,
                dy: metrics?.dy,
                splitLigature: null,
                lookups: null,
                indic: true,
              );
            }
          }
          return positioned;
        }) ??
        const <ShapedGlyph>[];
    if (result.isNotEmpty && _lookupApplications != 0) {
      shapeMetrics[result] = (dx: null, dy: null, splitLigature: null, lookups: _lookupApplications, indic: false);
    }
    return result;
  }

  List<ShapingGlyph> _compose(String text, String? script, {required bool drawing}) {
    final _FontScript? specified = script == null ? null : _FontScript.withTag(script);
    final List<_ShapingCharacter> characters = _shapingCharacters(
      text,
      _outlines,
      splitIndic: (int code) => _drawsIndic(specified ?? _fontScriptAt(code)),
      mergeGraphemes: !drawing,
    );
    final bool keepFormat =
        specified != null && _drawsIndic(specified) ||
        characters.any((character) => _drawsIndic(_fontScriptAt(character.code)));
    return <ShapingGlyph>[
      for (final (int index, (:int code, :int cluster)) in characters.indexed)
        if (!isInvisibleToShaping(code) ||
            code == 0x200C ||
            code == 0x200D ||
            code == 0x034F ||
            keepFormat && _shapingFormat(code))
          _sourceGlyph(code, cluster, format: code == 0x034F || keepFormat && _shapingFormat(code))
            ..graphemeJoinerBlocks = code == 0x034F && !keepFormat ? _joinerBlocks(characters, index) : null,
    ];
  }

  ShapingGlyph _sourceGlyph(int code, int cluster, {required bool format}) {
    final (IndicCategory category, IndicPosition position) = indicProperties(code);
    return ShapingGlyph(_outlines.glyphOf(code), cluster, code: code, category: category, position: position)
      ..ignorableFormat = format;
  }

  // The syllabic face also shapes the inherited marks and common characters in its run. A supported
  // letter of another script still needs its own script's plan.
  _FontScript? _unambiguousSyllabicScript(String text) {
    final _FontScript? syllabic = _syllabicScript;
    if (syllabic == null) return null;
    for (final int code in text.runes) {
      if (_fontScriptAt(code) != syllabic &&
          !_sharedIndicCharacter(code) &&
          _setsFontScript(code) &&
          _outlines.glyphOf(code) != 0) {
        return null;
      }
    }
    return syllabic;
  }

  static bool _shapingFormat(int code) => code == 0x034F || code == 0x200B || code == 0x2060;

  bool _drawsIndic(_FontScript script) =>
      script.usesIndicGlyphs && _indicGlyphs.putIfAbsent(script, () => _hasSubstitutionScript(script.tags.first));

  bool _hasOldIndicTag(_FontScript script) =>
      script.indicScript != null && !_drawsIndic(script) && _hasSubstitutionScript(script.tags[1]);

  bool _hasSubstitutionScript(String tag) =>
      _status.read('substitution script', () => _gsub?.hasScript(tag) ?? false) ?? false;

  List<ShapingGlyph> _substitute(
    String text,
    List<ShapingGlyph> buffer,
    ShapingPlan plan,
    Map<String, bool> features,
    String? script,
    _JoiningType previous,
  ) {
    final LayoutTable? gsub = _gsub;
    if (gsub == null || buffer.isEmpty) return buffer;
    final String featureKey = (features.keys.toList()..sort()).map((String tag) => '$tag=${features[tag]}').join(',');
    final List<ShapingGlyph> shaped = <ShapingGlyph>[];
    Map<int, _ArabicForm>? forms;
    int from = 0;
    for (int i = 1; i <= buffer.length; i++) {
      if (i < buffer.length && !_breaks(text, buffer, i)) continue;
      final List<ShapingGlyph> paragraph = buffer.sublist(from, i);
      for (final (int start, int end, _FontScript stretch) in _scriptStretches(paragraph, script)) {
        final List<String> tags = script == null ? stretch.tags : plan._scripts;
        final List<ShapingGlyph> outcomes = paragraph.sublist(start, end);
        if (_drawsIndic(stretch)) {
          int sourceEnd = end < paragraph.length
              ? paragraph[end].cluster
              : i < buffer.length
              ? buffer[i].cluster
              : text.length;
          while (sourceEnd > outcomes.last.cluster && _lineBreak(text.codeUnitAt(sourceEnd - 1))) {
            sourceEnd--;
          }
          if (stretch == .khmer) {
            _shapeKhmer(outcomes, plan._language, featureKey, features, sourceEnd);
          } else {
            _shapeIndic(stretch, outcomes, plan._language, featureKey, features, sourceEnd);
          }
          shaped.addAll(outcomes);
          continue;
        }
        outcomes.removeWhere((ShapingGlyph glyph) => glyph.isJoinControl);
        if (stretch == .arabic) {
          final Map<int, _ArabicForm> byCluster = forms ??= _arabicForms(text, previous);
          for (final ShapingGlyph glyph in outcomes) {
            glyph.mask = byCluster[glyph.cluster]?.mask ?? 0;
          }
          final List<(int, _ArabicForm?)> steps = _arabicPlans.putIfAbsent((
            featureKey,
            plan._language,
          ), () => _arabicLookups(gsub, _coords, plan._language, features));
          for (final (int index, _ArabicForm? form) in steps) {
            applyGlyphLookup(this, index, outcomes, mask: form?.mask ?? 0);
          }
          shaped.addAll(outcomes);
          continue;
        }
        final List<int> lookups = features.isEmpty && plan._language == null && identical(tags, ShapingPlan._latin)
            ? _lookups
            : _withFeatures[(featureKey, tags.join(','), plan._language)] ??= _defaultLookups(
                gsub,
                _coords,
                features: features,
                scripts: tags,
                language: plan._language,
              );
        for (final int index in lookups) {
          applyGlyphLookup(this, index, outcomes);
        }
        shaped.addAll(outcomes);
      }
      from = i;
    }
    return shaped;
  }

  /// Whether a line break comes between the glyphs before [buffer]'s glyph [i] and it.
  static bool _breaks(String text, List<ShapingGlyph> buffer, int i) {
    if (i == 0) return false;
    for (int c = buffer[i - 1].cluster + 1; c < buffer[i].cluster; c++) {
      if (_lineBreak(text.codeUnitAt(c))) return true;
    }
    return false;
  }

  static bool _lineBreak(int unit) => unit == 0x0A || unit == 0x0D || unit == 0x2028 || unit == 0x2029;

  void _mergeRtlJoinerClusters(List<ShapingGlyph> glyphs, String? script) {
    for (final (int start, int end, _FontScript direction) in _scriptStretches(glyphs, script)) {
      if (!direction.rightToLeft) continue;
      int? following;
      for (int i = end - 1; i >= start; i--) {
        final ShapingGlyph glyph = glyphs[i];
        if (!glyph.isDefaultIgnorable) {
          following = i;
          continue;
        }
        if (glyph.graphemeJoinerBlocks == null ||
            following == null ||
            i > start && glyphs[i - 1].cluster == glyph.cluster) {
          continue;
        }
        final int old = glyphs[following].cluster;
        if (old <= glyph.cluster) continue;
        for (int j = following; j < end && glyphs[j].cluster == old; j++) {
          glyphs[j].cluster = glyph.cluster;
        }
      }
    }
  }

  void _removeDefaultIgnorables(List<ShapingGlyph> glyphs, List<ShapedGlyph> positioned) {
    int kept = 0;
    for (int i = 0; i < glyphs.length; i++) {
      final ShapingGlyph glyph = glyphs[i];
      if (glyph.isDefaultIgnorable) {
        if (i + 1 < glyphs.length && glyph.cluster == glyphs[i + 1].cluster) continue;
        if (kept == 0) {
          if (i + 1 < glyphs.length) mergeGlyphClusters(glyphs, i, i + 2);
        } else if (glyph.cluster < glyphs[kept - 1].cluster) {
          final int old = glyphs[kept - 1].cluster;
          for (int j = kept - 1; j >= 0 && glyphs[j].cluster == old; j--) {
            glyphs[j].cluster = glyph.cluster;
          }
        }
      } else {
        positioned[kept] = positioned[i];
        glyphs[kept++] = glyph;
      }
    }
    glyphs.removeRange(kept, glyphs.length);
    positioned.removeRange(kept, positioned.length);
  }

  /// The lookups of the default features of the first of [scripts] the font has, in the order they apply.
  static List<int> _defaultLookups(
    LayoutTable table,
    List<double> coords, {
    Map<String, bool> features = const <String, bool>{},
    List<String> scripts = ShapingPlan._latin,
    String? language,
    Set<String> defaults = _features,
  }) {
    final FontBytes? lang = table.languageSystem(scripts, language);
    if (lang == null) return const <int>[];
    final Map<int, FontBytes> substituted = table.featureVariations(coords);
    final Set<int> lookups = <int>{};
    void addFeature(int index) {
      lookups.addAll(table.featureLookups(substituted[index] ?? table.feature(index)));
    }

    if (table.requiredFeature(lang) case final int required) addFeature(required);
    for (final int index in table.languageFeatures(lang)) {
      final String tag = table.featureTag(index);
      if (features[tag] ?? defaults.contains(tag)) addFeature(index);
    }
    return lookups.toList()..sort();
  }

  void _apply(SubstitutionLookup lookup, List<ShapingGlyph> buffer, _LookupMatch match) {
    int? applyAt(int at) {
      final ShapingGlyph glyph = buffer[at];
      if (match.mask != 0 && glyph.mask & match.mask == 0 || _skips(lookup.flag, glyph.glyph)) return null;
      return _applyAt(lookup, buffer, at, match);
    }

    if (lookup.type == 8) {
      for (int i = buffer.length - 1; i >= 0; i--) {
        applyAt(i);
      }
      return;
    }
    for (int i = 0; i < buffer.length;) {
      final int length = buffer.length;
      final int? end = applyAt(i);
      // A match that neither moves on nor takes glyphs out would match again forever.
      i = end == null || end <= i && buffer.length >= length ? i + 1 : end;
    }
  }

  /// Applies [lookup] at [i]; where its next turn starts in [buffer] as it now is, or null when it didn't apply.
  int? _applyAt(SubstitutionLookup lookup, List<ShapingGlyph> buffer, int i, _LookupMatch match) {
    final List<FontBytes> subtables = lookup.subtablesFor(buffer[i].glyph);
    if (subtables.isEmpty) return null;
    if (_lookupDepth == 64) throw const FormatException('lookups nested more than 64 deep');
    _lookupApplications++;
    _lookupDepth++;
    try {
      for (final FontBytes table in subtables) {
        final int? end = _applySubtable(lookup, table, buffer, i, match);
        if (end != null) return end;
      }
      return null;
    } finally {
      _lookupDepth--;
    }
  }

  int? _applySubtable(SubstitutionLookup lookup, FontBytes t, List<ShapingGlyph> buffer, int i, _LookupMatch match) {
    final int glyph = buffer[i].glyph;
    final int format = t.u16(0);
    switch (lookup.type) {
      case 1:
        final int covered = Coverage(t.sub(t.u16(2))).indexOf(glyph);
        if (covered < 0) return null;
        buffer[i]
          ..glyph = format == 1 ? (glyph + t.i16(4)) & 0xFFFF : t.u16(6 + 2 * covered)
          ..substituted = true;
        return i + 1;
      case 2:
        final int covered = Coverage(t.sub(t.u16(2))).indexOf(glyph);
        if (covered < 0) return null;
        final FontBytes sequence = t.sub(t.u16(6 + 2 * covered));
        final int count = sequence.u16(0);
        final ShapingGlyph source = buffer[i];
        buffer
          ..removeAt(i)
          ..insertAll(i, <ShapingGlyph>[for (int k = 0; k < count; k++) source.withGlyph(sequence.u16(2 + 2 * k), k)]);
        return i + count;
      case 3:
        if (format != 1) throw const FormatException('invalid alternate substitution format');
        final int covered = Coverage(t.sub(t.u16(2))).indexOf(glyph);
        if (covered < 0 || covered >= t.u16(4)) return null;
        final FontBytes alternates = t.sub(t.u16(6 + 2 * covered));
        if (alternates.u16(0) == 0) return null;
        buffer[i]
          ..glyph = alternates.u16(2)
          ..substituted = true;
        return i + 1;
      case 4:
        return _applyLigature(lookup.flag, t, buffer, i, match);
      case 5 || 6:
        return _context(
          (
            flag: lookup.flag,
            match: match,
            apply: (int nested, int at) => _applySubstitution(buffer, nested, at, match),
          ),
          t,
          buffer,
          i,
          chained: lookup.type == 6,
        );
      case 8:
        final int covered = Coverage(t.sub(t.u16(2))).indexOf(glyph);
        if (covered < 0) return null;
        final int backtrack = t.u16(4);
        int at = 6;
        if (!_matchCoverages(lookup.flag, buffer, i, t, at, backtrack, match, back: true)) return null;
        at += 2 * backtrack;
        final int lookahead = t.u16(at);
        if (!_matchCoverages(lookup.flag, buffer, i, t, at + 2, lookahead, match, back: false)) return null;
        at += 2 + 2 * lookahead;
        buffer[i]
          ..glyph = t.u16(at + 2 + 2 * covered)
          ..substituted = true;
        return i + 1;
    }
    return null;
  }

  int? _applyLigature(int flag, FontBytes t, List<ShapingGlyph> buffer, int i, _LookupMatch match) {
    final int covered = Coverage(t.sub(t.u16(2))).indexOf(buffer[i].glyph);
    if (covered < 0) return null;
    final FontBytes set = t.sub(t.u16(6 + 2 * covered));
    for (int l = 0; l < set.u16(0); l++) {
      final FontBytes ligature = set.sub(set.u16(2 + 2 * l));
      final int parts = ligature.u16(2);
      final List<int>? matched = _next(
        flag,
        buffer,
        i,
        parts - 1,
        (int k, int g) => g == ligature.u16(4 + 2 * k),
        match: match,
      );
      if (matched == null) continue;
      final List<int> members = <int>[i, ...matched];
      final List<int> components = <int>[
        for (final int item in members) ...(buffer[item].components ?? <int>[buffer[item].cluster]),
      ];
      _trackLigatureMarks(buffer, members);
      if (buffer[i].syllable != null || matched.every((index) => _isMark(buffer[index].code))) {
        mergeGlyphClusters(buffer, i, (matched.lastOrNull ?? i) + 1);
      }
      buffer[i]
        ..glyph = ligature.u16(0)
        ..substituted = true
        ..multiplePart = null
        ..components = components;
      for (final int m in matched.reversed) {
        if (buffer[m].cluster < buffer[i].cluster) buffer[i].cluster = buffer[m].cluster;
        buffer.removeAt(m);
      }
      return i + 1;
    }
    return null;
  }

  void _trackLigatureMarks(List<ShapingGlyph> buffer, List<int> members) {
    final ShapingGlyph base = buffer[members.first];
    final ClassDef? classes = _definitions.glyphClasses;
    final int? baseClass = classes?.classOf(base.glyph);
    if ((baseClass == 1 || baseClass == 3) &&
        members.skip(1).every((int index) => classes?.classOf(buffer[index].glyph) == 3)) {
      return;
    }
    int total = 0;
    for (final (int at, int index) in members.indexed) {
      final ShapingGlyph component = buffer[index];
      final int count = component.ligatureComponents != 0 && (classes == null || classes.classOf(component.glyph) == 2)
          ? component.ligatureComponents
          : 1;
      final int? next = at + 1 < members.length ? members[at + 1] : null;
      for (int j = index + 1; j < (next ?? buffer.length); j++) {
        final ShapingGlyph mark = buffer[j];
        final attachment = mark.ligatureMark;
        if (next == null && !identical(attachment?.base, component)) break;
        final int prior = attachment?.component.clamp(1, count) ?? count;
        mark.ligatureMark = (base: base, component: total + prior);
      }
      total += count;
    }
    base
      ..ligatureComponents = total
      ..ligatureMark = null;
  }

  bool _matchCoverages(
    int flag,
    List<ShapingGlyph> buffer,
    int i,
    FontBytes t,
    int at,
    int count,
    _LookupMatch lookup, {
    required bool back,
  }) {
    bool matches(int k, int glyph) => Coverage(t.sub(t.u16(at + 2 * k))).indexOf(glyph) >= 0;
    return (back
            ? _neighbors(flag, buffer, i, count, matches, lookup, step: -1, context: true)
            : _next(flag, buffer, i, count, matches, match: lookup, context: true)) !=
        null;
  }

  void _applySubstitution(List<ShapingGlyph> buffer, int nested, int at, _LookupMatch match) {
    final SubstitutionLookup inner = _gsub!.lookup(nested).substitution;
    if (at < buffer.length && !_skips(inner.flag, buffer[at].glyph)) _applyAt(inner, buffer, at, match);
  }

  /// A (chained) context lookup at [i]: its rules matched against the glyphs around, the nested lookups applied.
  int? _context(_ContextLookup lookup, FontBytes t, List<ShapingGlyph> buffer, int i, {required bool chained}) {
    final int format = t.u16(0);
    return switch (format) {
      1 => _contextByGlyph(lookup, t, buffer, i, chained: chained),
      2 => _contextByClass(lookup, t, buffer, i, chained: chained),
      3 => _contextByCoverage(lookup, t, buffer, i, chained: chained),
      _ => throw const FormatException('invalid contextual lookup format'),
    };
  }

  int? _contextByGlyph(_ContextLookup lookup, FontBytes t, List<ShapingGlyph> buffer, int i, {required bool chained}) {
    final int covered = Coverage(t.sub(t.u16(2))).indexOf(buffer[i].glyph);
    return covered < 0 ? null : _contextRules(lookup, t, buffer, i, _ContextSet(4, covered), chained: chained);
  }

  int? _contextByCoverage(
    _ContextLookup lookup,
    FontBytes t,
    List<ShapingGlyph> buffer,
    int i, {
    required bool chained,
  }) {
    final int glyph = buffer[i].glyph;
    int at = 2;
    List<int> back = const <int>[];
    if (chained) {
      final int count = t.u16(at);
      back = List<int>.generate(count, (int k) => t.u16(at + 2 + 2 * k));
      at += 2 + 2 * count;
    }
    final int inputCount = t.u16(at);
    int records;
    List<int> input, ahead = const <int>[];
    if (chained) {
      input = List<int>.generate(inputCount, (int k) => t.u16(at + 2 + 2 * k));
      at += 2 + 2 * inputCount;
      final int aheadCount = t.u16(at);
      ahead = List<int>.generate(aheadCount, (int k) => t.u16(at + 2 + 2 * k));
      at += 2 + 2 * aheadCount;
      records = at;
    } else {
      final int recordCount = t.u16(at + 2);
      input = List<int>.generate(inputCount, (int k) => t.u16(at + 4 + 2 * k));
      records = at + 4 + 2 * inputCount;
      return _rule(
        lookup,
        buffer,
        i,
        _ContextRule(
          inputCount: input.length,
          input: (int k, int g) => Coverage(t.sub(input[k])).indexOf(g) >= 0,
          records: t,
          recordsAt: records,
          recordCount: recordCount,
        ),
      );
    }
    if (input.isEmpty || Coverage(t.sub(input.first)).indexOf(glyph) < 0) return null;
    final int recordCount = t.u16(records);
    return _rule(
      lookup,
      buffer,
      i,
      _ContextRule(
        inputCount: input.length,
        input: (int k, int g) => Coverage(t.sub(input[k])).indexOf(g) >= 0,
        backCount: back.length,
        backMatches: (int k, int g) => Coverage(t.sub(back[k])).indexOf(g) >= 0,
        aheadCount: ahead.length,
        aheadMatches: (int k, int g) => Coverage(t.sub(ahead[k])).indexOf(g) >= 0,
        records: t,
        recordsAt: records + 2,
        recordCount: recordCount,
      ),
    );
  }

  int? _contextByClass(_ContextLookup lookup, FontBytes t, List<ShapingGlyph> buffer, int i, {required bool chained}) {
    final int glyph = buffer[i].glyph;
    if (Coverage(t.sub(t.u16(2))).indexOf(glyph) < 0) return null;
    final FontBytes? back = chained ? t.sub(t.u16(4)) : null;
    final FontBytes input = t.sub(t.u16(chained ? 6 : 4));
    final FontBytes? ahead = chained ? t.sub(t.u16(8)) : null;
    final _ContextSet classes = _ContextSet(
      chained ? 10 : 6,
      ClassDef(input).classOf(glyph),
      back: back,
      input: input,
      ahead: ahead,
    );
    return _contextRules(lookup, t, buffer, i, classes, chained: chained);
  }

  int? _contextRules(
    _ContextLookup lookup,
    FontBytes t,
    List<ShapingGlyph> buffer,
    int i,
    _ContextSet context, {
    required bool chained,
  }) {
    final int sets = context.offset;
    final int setIndex = context.index;
    if (setIndex >= t.u16(sets)) return null;
    final int setAt = t.u16(sets + 2 + 2 * setIndex);
    if (setAt == 0) return null;
    final FontBytes set = t.sub(setAt);
    int value(FontBytes? classes, int g) => classes == null ? g : ClassDef(classes).classOf(g);
    for (int r = 0; r < set.u16(0); r++) {
      final FontBytes rule = set.sub(set.u16(2 + 2 * r));
      int at = 0;
      List<int> back = const <int>[], ahead = const <int>[];
      if (chained) {
        final int count = rule.u16(0);
        back = List<int>.generate(count, (int k) => rule.u16(2 + 2 * k));
        at = 2 + 2 * count;
      }
      final int inputCount = rule.u16(at);
      if (inputCount == 0) throw const FormatException('empty contextual input');
      int recordCount;
      final List<int> input;
      if (chained) {
        input = <int>[0, ...List<int>.generate(inputCount - 1, (int k) => rule.u16(at + 2 + 2 * k))];
        at += 2 + 2 * (inputCount - 1);
        final int aheadCount = rule.u16(at);
        ahead = List<int>.generate(aheadCount, (int k) => rule.u16(at + 2 + 2 * k));
        at += 2 + 2 * aheadCount;
        recordCount = rule.u16(at);
        at += 2;
      } else {
        recordCount = rule.u16(at + 2);
        input = <int>[0, ...List<int>.generate(inputCount - 1, (int k) => rule.u16(at + 4 + 2 * k))];
        at += 4 + 2 * (inputCount - 1);
      }
      final int? end = _rule(
        lookup,
        buffer,
        i,
        _ContextRule(
          inputCount: inputCount,
          input: (int k, int g) => k == 0 || value(context.input, g) == input[k],
          backCount: back.length,
          backMatches: (int k, int g) => value(context.back, g) == back[k],
          aheadCount: ahead.length,
          aheadMatches: (int k, int g) => value(context.ahead, g) == ahead[k],
          records: rule,
          recordsAt: at,
          recordCount: recordCount,
        ),
      );
      if (end != null) return end;
    }
    return null;
  }

  /// Matches [rule] at [i] and applies its nested lookups in record order.
  int? _rule(_ContextLookup lookup, List<ShapingGlyph> buffer, int i, _ContextRule rule) {
    if (rule.inputCount == 0) return null;
    final int flag = lookup.flag;
    final input = rule.input;
    if (!input(0, buffer[i].glyph)) return null;
    final _LookupMatch match = lookup.match;
    final List<int>? rest = _next(
      flag,
      buffer,
      i,
      rule.inputCount - 1,
      (int k, int g) => input(k + 1, g),
      match: match,
    );
    if (rest == null) return null;
    final List<int> positions = <int>[i, ...rest];
    if (rule.backCount != 0 &&
        _neighbors(flag, buffer, i, rule.backCount, rule.backMatches, match, step: -1, context: true) == null) {
      return null;
    }
    if (rule.aheadCount != 0) {
      final List<int>? after = _next(
        flag,
        buffer,
        positions.last,
        rule.aheadCount,
        rule.aheadMatches,
        match: match,
        context: true,
      );
      if (after == null) return null;
    }
    int end = positions.last + 1;
    for (int r = 0; r < rule.recordCount; r++) {
      final int sequence = rule.records.u16(rule.recordsAt + 4 * r);
      final int nested = rule.records.u16(rule.recordsAt + 4 * r + 2);
      if (sequence >= positions.length) continue;
      final int at = positions[sequence];
      if (at >= buffer.length) continue;
      final int length = buffer.length;
      lookup.apply(nested, at);
      int delta = buffer.length - length;
      if (delta == 0) continue;
      if (end + delta < at) delta = at - end;
      end += delta;
      if (delta > 0 && positions.length + delta > 64) break;
      _adjustContextPositions(positions, sequence, delta);
    }
    return end;
  }

  // A later lookup's sequence index addresses the input as changed by the preceding lookup.
  static void _adjustContextPositions(List<int> positions, int sequence, int delta) {
    final int first = sequence + 1;
    final int removed = delta < 0 ? (-delta).clamp(0, positions.length - first) : 0;
    positions.removeRange(first, first + removed);
    for (int i = first; i < positions.length; i++) {
      positions[i] += delta < 0 ? -removed : delta;
    }
    if (delta > 0) {
      final int at = positions[sequence];
      positions.insertAll(first, List<int>.generate(delta, (int i) => at + i + 1));
    }
  }

  /// The places of the [count] glyphs after [i] that [flag] doesn't skip, each as [matches] takes it; null when they
  /// run out or one doesn't match.
  List<int>? _next(
    int flag,
    List<ShapingGlyph> buffer,
    int i,
    int count,
    bool Function(int k, int glyph)? matches, {
    _LookupMatch match = const _LookupMatch(),
    bool context = false,
  }) => _neighbors(flag, buffer, i, count, matches, match, step: 1, context: context);

  List<int>? _neighbors(
    int flag,
    List<ShapingGlyph> buffer,
    int i,
    int count,
    bool Function(int k, int glyph)? matches,
    _LookupMatch match, {
    required int step,
    required bool context,
  }) {
    final List<int> found = <int>[];
    final int? syllable = buffer[i].syllable;
    for (int j = i + step; found.length < count; j += step) {
      if (j < 0 || j >= buffer.length) return null;
      final ShapingGlyph glyph = buffer[j];
      if (_skips(flag, glyph.glyph)) continue;
      final bool eligible =
          (!match.perSyllable || glyph.syllable == syllable) &&
          (context || !match.maskInput || glyph.mask & match.mask != 0 || match.mask == 0);
      final bool optional =
          glyph.isDefaultIgnorable &&
          (match.positioning || glyph.graphemeJoinerBlocks != true) &&
          switch (glyph.category) {
            .joiner => context || match.automaticJoiners,
            .nonJoiner => match.positioning || context && match.automaticJoiners,
            _ => true,
          };
      if (eligible && (matches?.call(found.length, glyph.glyph) ?? !optional)) {
        found.add(j);
      } else if (!optional) {
        return null;
      }
    }
    return found;
  }

  /// Whether a lookup with [flag] passes over [glyph]: a base, ligature or mark it ignores, or a mark of another
  /// class or set than it takes.
  bool _skips(int flag, int glyph) {
    if (flag & 0xFF1E == 0) return false;
    final int kind = _definitions.glyphClasses?.classOf(glyph) ?? 0;
    if (kind == 1 && flag & 2 != 0) return true;
    if (kind == 2 && flag & 4 != 0) return true;
    if (kind == 3) {
      if (flag & 8 != 0) return true;
      if (flag & 0x10 != 0) {
        final int set = flag >> 16;
        return set >= _definitions.markSets.length || _definitions.markSets[set].indexOf(glyph) < 0;
      }
      final int type = flag >> 8 & 0xFF;
      final ClassDef? marks = _definitions.markClasses;
      if (type != 0 && (marks?.classOf(glyph) ?? 0) != type) return true;
    }
    return false;
  }
}

typedef _ContextLookup = ({int flag, _LookupMatch match, void Function(int lookup, int at) apply});

final class _LookupMatch {
  const _LookupMatch({
    this.mask = 0,
    this.maskInput = false,
    this.perSyllable = true,
    this.automaticJoiners = true,
    this.positioning = false,
  });

  final int mask;
  final bool maskInput, perSyllable, automaticJoiners, positioning;
}

final class _ContextSet {
  const _ContextSet(this.offset, this.index, {this.back, this.input, this.ahead});

  final int offset, index;
  final FontBytes? back, input, ahead;
}

final class _ContextRule {
  const _ContextRule({
    required this.inputCount,
    required this.input,
    required this.records,
    required this.recordsAt,
    required this.recordCount,
    this.backCount = 0,
    this.backMatches,
    this.aheadCount = 0,
    this.aheadMatches,
  });

  final int inputCount, backCount, aheadCount;
  final bool Function(int k, int glyph) input;
  final bool Function(int k, int glyph)? backMatches, aheadMatches;
  final FontBytes records;
  final int recordsAt, recordCount;
}

/// Applies one substitution lookup at glyphs in [buffer] that carry [mask].
void applyGlyphLookup(FontShaper shaper, int index, List<ShapingGlyph> buffer, {int mask = 0}) =>
    shaper._apply(shaper._gsub!.lookup(index).substitution, buffer, _LookupMatch(mask: mask));

enum _ShapingStage { compose, substitute }

enum _EngineRule { outlines, joining, syllabic }

/// Controls, line breaks and format characters without ink of their own.
bool isInvisibleToShaping(int c) =>
    c < 0x20 ||
    (c >= 0x7F && c < 0xA0) ||
    c == 0xAD ||
    c == 0x034F ||
    (c >= 0x200B && c <= 0x200F) ||
    (c >= 0x2028 && c <= 0x202E) ||
    (c >= 0x2060 && c <= 0x206F) ||
    c == 0xFEFF ||
    c == 0xFFFC ||
    (c >= 0xFE00 && c <= 0xFE0F);

/// The script's outline stages and the conditions under which text drawing uses the engine.
final class ShapingPlan {
  const ShapingPlan._(this._scripts, this._language, this._engine, this._stages);

  static const List<_ShapingStage> _outlineStages = <_ShapingStage>[.compose, .substitute];

  /// Chooses the script for [text], or uses the supplied [script] and [language] tags.
  static ShapingPlan forText(String text, {String? script, String? language}) => ShapingPlan._(
    script == null ? _scriptsOf(text) : <String>[script, if (script != 'DFLT') 'DFLT'],
    language,
    _engineRule(text),
    _outlineStages,
  );

  final List<String> _scripts;
  final String? _language;
  final _EngineRule _engine;
  final List<_ShapingStage> _stages;

  /// Whether the engine needs to shape this run for its script or the face's script tags.
  bool requiresEngine(FontShaper shaper, String text) {
    if (_engine == .joining) return true;
    if (_engine == .outlines) return false;
    _FontScript? previous;
    for (final int code in text.runes) {
      final _FontScript script = _fontScriptAt(code);
      if (script == previous) continue;
      if (script.needsSyllabicEngine || shaper._hasOldIndicTag(script)) return true;
      previous = script;
    }
    return false;
  }

  static _EngineRule _engineRule(String text) {
    if (_joiningLetter.hasMatch(text)) return .joining;
    for (final int c in text.runes) {
      final _FontScript script = _fontScriptAt(c);
      if (script.usesIndicGlyphs || script.needsSyllabicEngine) return .syllabic;
    }
    return .outlines;
  }

  // These scripts need contextual joining forms from the text engine.
  static final RegExp _joiningLetter = RegExp(
    r'(?=\p{L})(?:\p{Script=Syriac}|\p{Script=Nko}|\p{Script=Mandaic}|'
    r'\p{Script=Mongolian}|\p{Script=Adlam}|\p{Script=Hanifi_Rohingya})',
    unicode: true,
  );

  static const List<String> _latin = <String>['latn', 'DFLT'];

  /// The first script's tags, with the default tags after it.
  static List<String> _scriptsOf(String text) => _leadingScript(text.runes).tags;
}

/// Opens [face]'s shaping tables, recording a malformed table on its [status].
FontShaper? readFontShaper(FontFace face, FontOutlines outlines, VariableFontAxes coordinates, FontReadStatus status) =>
    status.read('shaping tables', () => FontShaper._read(face, outlines, coordinates, status));
