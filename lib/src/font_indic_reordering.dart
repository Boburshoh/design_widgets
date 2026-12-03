// Follows HarfBuzz's Indic reordering; see NOTICE.

import 'font_indic_data.dart';
import 'font_indic_syllables.dart';
import 'font_shaping_glyph.dart';

enum _RephaMode { implicit, explicit, encoded }

/// The version-two Indic shaping choices of a script.
enum IndicScript {
  /// Devanagari positions the repha before post-base forms.
  devanagari(0x094D),

  /// Bengali positions the repha after below-base forms.
  bengali(0x09CD, rephaPosition: .afterBelow),

  /// Gujarati positions the repha before post-base forms.
  gujarati(0x0ACD),

  /// Tamil moves a left matra past any surviving explicit virama.
  tamil(0x0BCD, rephaPosition: .afterPost, matraBeforeBase: true),

  /// Telugu forms repha with an explicit joiner.
  telugu(0x0C4D, rephaMode: .explicit, rephaPosition: .afterPost, belowBeforeBase: false),

  /// Kannada accepts an implicit repha and normalizes the position of a joiner in its Ra sequence.
  kannada(0x0CCD, rephaPosition: .afterPost, belowBeforeBase: false),

  /// Malayalam has an encoded dot reph.
  malayalam(0x0D4D, rephaMode: .encoded, rephaPosition: .afterMain, matraBeforeBase: true);

  const IndicScript(
    this.virama, {
    this._rephaMode = .implicit,
    this.rephaPosition = .beforePost,
    this.belowBeforeBase = true,
    this.matraBeforeBase = false,
  });

  /// The nominal virama whose glyph is used to probe the font's consonant forms.
  final int virama;
  final _RephaMode _rephaMode;

  /// The syllable position associated with the script's repha.
  final IndicPosition rephaPosition;

  /// Whether the below-base feature applies before the base as well as after it.
  final bool belowBeforeBase;

  /// Whether the final left matra sits directly before the base.
  final bool matraBeforeBase;
}

/// Selective OpenType feature stages and their per-glyph mask bits.
enum IndicFeature {
  /// Nukta forms.
  nukt,

  /// Required consonant ligatures.
  akhn,

  /// The initial ra and virama's repha form.
  rphf,

  /// Rakar forms.
  rkrf,

  /// Pre-base forms that reorder after substitution.
  pref,

  /// Below-base forms.
  blwf,

  /// Above-base forms.
  abvf,

  /// Half forms.
  half,

  /// Post-base forms.
  pstf,

  /// Vattu variants.
  vatu,

  /// Conjunct forms.
  cjct,

  /// Forms following a Khmer coeng and Ro.
  cfar,

  /// Word-initial forms.
  init;

  /// The bit permitting this feature to start at a glyph.
  int get mask => 1 << index;
}

/// Whether a font's [feature] would substitute the given sequence of glyph IDs.
typedef IndicFormProbe = bool Function(IndicFeature feature, List<int> glyphs);

/// Assigns the initial positions and feature masks in each already-segmented syllable.
void reorderIndicInitially(List<ShapingGlyph> glyphs, IndicScript script, int virama, IndicFormProbe wouldSubstitute) {
  final _IndicInitial initial = _IndicInitial(glyphs, script, wouldSubstitute);
  for (final ShapingGlyph glyph in glyphs) {
    if (virama != 0 && glyph.position == .base) glyph.position = initial.positionOf(glyph.glyph, virama);
  }
  for (final (int start, int end) in indicSyllableRanges(glyphs)) {
    if (glyphs[start].reorders) initial.reorder(start, end);
  }
}

/// Places left matras, formed rephas and pref forms after the basic lookups.
void reorderIndicFinally(List<ShapingGlyph> glyphs, IndicScript script, int virama) {
  final _IndicFinal finalOrder = _IndicFinal(glyphs, script);
  for (final (int start, int end) in indicSyllableRanges(glyphs)) {
    for (int i = start; i < end; i++) {
      final ShapingGlyph glyph = glyphs[i];
      if (virama != 0 && glyph.glyph == virama && glyph.ligated && glyph.multiplied) {
        glyph
          ..category = .virama
          ..components = null
          ..multiplePart = null;
      }
    }
    finalOrder.reorder(start, end);
  }
}

bool _consonant(ShapingGlyph glyph) =>
    !glyph.ligated &&
    switch (glyph.category) {
      .consonant ||
      .ra ||
      .consonantMedial ||
      .consonantWithStacker ||
      .vowelIndependent ||
      .consonantPlaceholder ||
      .dottedCircle => true,
      _ => false,
    };

bool _halant(ShapingGlyph glyph) => !glyph.ligated && glyph.category == .virama;

bool _matra(ShapingGlyph glyph) =>
    !glyph.ligated && (glyph.category == .vowelDependent || glyph.category == .postVowel);

bool _formedLigature(ShapingGlyph glyph) => glyph.ligated && !glyph.multiplied;

final class _IndicInitial {
  const _IndicInitial(this._glyphs, this._script, this._probe);

  final List<ShapingGlyph> _glyphs;
  final IndicScript _script;
  final IndicFormProbe _probe;

  IndicPosition positionOf(int consonant, int virama) {
    bool takes(IndicFeature feature) =>
        _probe(feature, <int>[virama, consonant]) || _probe(feature, <int>[consonant, virama]);
    if (takes(.blwf) || takes(.vatu)) return .below;
    if (takes(.pstf) || takes(.pref)) return .postConsonant;
    return .base;
  }

  void reorder(int start, int end) {
    if (_script == .kannada &&
        start + 2 < end &&
        _glyphs[start].category == .ra &&
        _halant(_glyphs[start + 1]) &&
        _glyphs[start + 2].category == .joiner) {
      mergeGlyphClusters(_glyphs, start + 1, start + 3);
      _glyphs.insert(start + 1, _glyphs.removeAt(start + 2));
    }
    final int rephaEnd = _rephaEnd(start, end);
    final int base = _base(start, end, rephaEnd);
    for (int i = start; i < base; i++) {
      if (_glyphs[i].position.index > IndicPosition.preConsonant.index) _glyphs[i].position = .preConsonant;
    }
    if (base < end) _glyphs[base].position = .base;
    if (rephaEnd > start && (base != start || rephaEnd - start > 2)) _glyphs[start].position = .repha;
    _attachMarks(start, end);
    _attachPostBase(base, end);
    final int sortedBase = _sort(start, end);
    _setMasks(start, end, sortedBase);
  }

  int _rephaEnd(int start, int end) {
    if (_script._rephaMode == .encoded) {
      if (_glyphs[start].category != .consonantPrecedingRepha) return start;
      return _afterJoiners(start + 1, end);
    }
    if (start + 2 >= end) return start;
    final ShapingGlyph third = _glyphs[start + 2];
    final bool explicit = _script._rephaMode == .explicit;
    if (explicit ? third.category != .joiner : third.isJoinControl) return start;
    final List<int> head = <int>[_glyphs[start].glyph, _glyphs[start + 1].glyph];
    if (!_probe(.rphf, head) && !(explicit && _probe(.rphf, <int>[...head, third.glyph]))) return start;
    return _afterJoiners(start + 2, end);
  }

  int _afterJoiners(int at, int end) {
    while (at < end && _glyphs[at].isJoinControl) {
      at++;
    }
    return at;
  }

  int _base(int start, int end, int limit) {
    int base = limit > start ? start : end;
    bool sawBelow = false;
    for (int i = end - 1; i >= limit || i == end - 1; i--) {
      final ShapingGlyph glyph = _glyphs[i];
      if (_consonant(glyph)) {
        base = i;
        if (glyph.position != .below && (glyph.position != .postConsonant || sawBelow)) break;
        sawBelow |= glyph.position == .below;
      } else if (i > start && glyph.category == .joiner && _halant(_glyphs[i - 1])) {
        break;
      }
    }
    return base;
  }

  void _attachMarks(int start, int end) {
    IndicPosition previous = .start;
    for (int i = start; i < end; i++) {
      final ShapingGlyph glyph = _glyphs[i];
      switch (glyph.category) {
        case .joiner || .nonJoiner || .nukta || .registerShifter || .consonantMedial || .virama:
          glyph.position = previous;
          if (glyph.category == .virama && previous == .preMatra) {
            for (int j = i - 1; j >= start; j--) {
              if (_glyphs[j].position == .preMatra) continue;
              glyph.position = _glyphs[j].position;
              break;
            }
          }
        default:
          if (glyph.position == .finalMark) continue;
          if (glyph.category == .postVowel && i > start && _glyphs[i - 1].category == .syllableModifier) {
            _glyphs[i - 1].position = glyph.position;
          }
          previous = glyph.position;
      }
    }
  }

  void _attachPostBase(int base, int end) {
    int previous = base;
    for (int i = base + 1; i < end; i++) {
      final ShapingGlyph glyph = _glyphs[i];
      if (_consonant(glyph)) {
        for (int j = previous + 1; j < i; j++) {
          if (_glyphs[j].position.index < IndicPosition.finalMark.index) _glyphs[j].position = glyph.position;
        }
        previous = i;
      } else if (_matra(glyph)) {
        previous = i;
      }
    }
  }

  int _sort(int start, int end) {
    final List<(int, ShapingGlyph)> ordered = _glyphs.getRange(start, end).indexed.toList()
      ..sort((a, b) {
        final int compared = a.$2.position.index.compareTo(b.$2.position.index);
        return compared == 0 ? a.$1.compareTo(b.$1) : compared;
      });
    final int relativeBase = ordered.indexWhere((entry) => entry.$2.position == .base);
    final int base = relativeBase == -1 ? end : start + relativeBase;
    _reverseMatras(ordered, base - start);
    _glyphs.setRange(start, end, ordered.map((entry) => entry.$2));
    if (end - start > 127) {
      mergeGlyphClusters(_glyphs, base, end);
    } else {
      _mergeSortCycles(ordered, start, base, end);
    }
    return base;
  }

  void _reverseMatras(List<(int, ShapingGlyph)> order, int base) {
    int start = 0;
    while (start < base && order[start].$2.position != .preMatra) {
      start++;
    }
    int end = start;
    while (end < base && order[end].$2.position == .preMatra) {
      end++;
    }
    if (end - start < 2) return;
    _reverse(order, start, end);
    for (int i = start; i < end; i++) {
      if (!_matra(order[i].$2)) continue;
      _reverse(order, start, i + 1);
      start = i + 1;
    }
  }

  void _mergeSortCycles(List<(int, ShapingGlyph)> order, int start, int base, int end) {
    final List<bool> visited = List<bool>.filled(order.length, false);
    for (int i = base; i < end; i++) {
      if (visited[i - start]) continue;
      int left = i, right = i, at = i;
      do {
        visited[at - start] = true;
        at = start + order[at - start].$1;
        if (at < left) left = at;
        if (at > right) right = at;
      } while (at != i);
      mergeGlyphClusters(_glyphs, left < base ? base : left, right + 1);
    }
  }

  void _setMasks(int start, int end, int base) {
    final int pre = IndicFeature.half.mask | (_script.belowBeforeBase ? IndicFeature.blwf.mask : 0);
    final int post = IndicFeature.blwf.mask | IndicFeature.abvf.mask | IndicFeature.pstf.mask;
    for (int i = start; i < end; i++) {
      final ShapingGlyph glyph = _glyphs[i];
      if (glyph.position == .repha) glyph.mask |= IndicFeature.rphf.mask;
      if (i < base) glyph.mask |= pre;
      if (i > base) glyph.mask |= post;
    }
    for (int i = base + 1; i + 1 < end; i++) {
      if (!_probe(.pref, <int>[_glyphs[i].glyph, _glyphs[i + 1].glyph])) continue;
      _glyphs[i].mask |= IndicFeature.pref.mask;
      _glyphs[i + 1].mask |= IndicFeature.pref.mask;
      break;
    }
    for (int i = start + 1; i < end; i++) {
      if (_glyphs[i].category != .nonJoiner) continue;
      for (int j = i - 1; j >= start; j--) {
        _glyphs[j].mask &= ~IndicFeature.half.mask;
        if (_consonant(_glyphs[j])) break;
      }
    }
  }
}

void _reverse<T>(List<T> values, int start, int end) {
  for (int right = end - 1; start < right; start++, right--) {
    final T first = values[start];
    values[start] = values[right];
    values[right] = first;
  }
}

final class _IndicFinal {
  const _IndicFinal(this._glyphs, this._script);

  final List<ShapingGlyph> _glyphs;
  final IndicScript _script;

  void reorder(int start, int end) {
    final (int base, bool tryPref) = _locateBase(start, end);
    _moveMatras(start, end, base);
    final int baseAfterRepha = _moveRepha(start, end, base);
    if (tryPref) _movePref(start, end, baseAfterRepha);
    if (_glyphs[start].position == .preMatra &&
        (start == 0 || !_insideWord.hasMatch(String.fromCharCode(_glyphs[start - 1].code)))) {
      _glyphs[start].mask |= IndicFeature.init.mask;
    }
  }

  static final RegExp _insideWord = RegExp(r'[\p{Cf}\p{Cn}\p{Co}\p{Cs}\p{L}\p{M}]', unicode: true);

  (int, bool) _locateBase(int start, int end) {
    int base = start;
    while (base < end && _glyphs[base].position.index < IndicPosition.base.index) {
      base++;
    }
    bool tryPref = true;
    if (base < end) {
      for (int i = base + 1; i < end; i++) {
        final ShapingGlyph candidate = _glyphs[i];
        if (candidate.mask & IndicFeature.pref.mask == 0) continue;
        if (!candidate.substituted || !_formedLigature(candidate)) {
          base = i;
          while (base < end && _halant(_glyphs[base])) {
            base++;
          }
          if (base < end) _glyphs[base].position = .base;
          tryPref = false;
        }
        break;
      }
      if (_script == .malayalam && base < end) base = _malayalamBase(base, end);
      if (base < end && start < base && _glyphs[base].position.index > IndicPosition.base.index) base--;
    }
    if (base == end && _glyphs[end - 1].category == .joiner && !_glyphs[end - 1].ligated) base--;
    if (base < end) {
      while (base > start && (_halant(_glyphs[base]) || !_glyphs[base].ligated && _glyphs[base].category == .nukta)) {
        base--;
      }
    }
    return (base, tryPref);
  }

  int _malayalamBase(int base, int end) {
    for (int i = base + 1; i < end; i++) {
      while (i < end && _glyphs[i].isJoinControl) {
        i++;
      }
      if (i == end || !_halant(_glyphs[i])) break;
      i++;
      while (i < end && _glyphs[i].isJoinControl) {
        i++;
      }
      if (i < end && _consonant(_glyphs[i]) && _glyphs[i].position == .below) {
        base = i;
        _glyphs[base].position = .base;
      }
    }
    return base;
  }

  void _moveMatras(int start, int end, int base) {
    if (start + 1 == end || start >= base) return;
    int target = base == end ? base - 2 : base - 1;
    if (!_script.matraBeforeBase) target = _matraTarget(start, end, target);
    final int clusterEnd = base == end ? end : base + 1;
    if (start < target && _glyphs[target].position != .preMatra) {
      for (int i = target - 1; i >= start; i--) {
        if (_glyphs[i].position != .preMatra) continue;
        _glyphs.insert(target, _glyphs.removeAt(i));
        mergeGlyphClusters(_glyphs, target--, clusterEnd);
      }
    } else {
      for (int i = start; i < base; i++) {
        if (_glyphs[i].position != .preMatra) continue;
        mergeGlyphClusters(_glyphs, i, clusterEnd);
        break;
      }
    }
  }

  int _matraTarget(int start, int end, int target) {
    while (target > start) {
      final ShapingGlyph glyph = _glyphs[target];
      if (_matra(glyph) || _halant(glyph) && glyph.position == .preMatra) return start;
      if (_halant(glyph) && (target + 1 == end || _glyphs[target + 1].category != .joiner)) return target;
      target--;
    }
    return start;
  }

  int _moveRepha(int start, int end, int base) {
    final ShapingGlyph first = _glyphs[start];
    if (start + 1 == end ||
        first.position != .repha ||
        (first.category == .consonantPrecedingRepha) == _formedLigature(first)) {
      return base;
    }
    final int target = _rephaTarget(start, end, base);
    mergeGlyphClusters(_glyphs, start, target + 1);
    if (target > start) _glyphs.insert(target, _glyphs.removeAt(start));
    return start < base && base <= target ? base - 1 : base;
  }

  int _rephaTarget(int start, int end, int base) {
    for (int i = start + 1; i < base; i++) {
      if (_halant(_glyphs[i])) return i + (i + 1 < base && _glyphs[i + 1].isJoinControl ? 1 : 0);
    }
    if (base < end) {
      switch (_script.rephaPosition) {
        case .afterMain:
          int target = base;
          while (target + 1 < end && _glyphs[target + 1].position.index <= IndicPosition.afterMain.index) {
            target++;
          }
          return target;
        case .afterBelow:
          int target = base;
          while (target + 1 < end && !_endsBelowForms(_glyphs[target + 1].position)) {
            target++;
          }
          return target;
        default:
          break;
      }
    }
    int target = end - 1;
    while (target > start && _glyphs[target].position == .finalMark) {
      target--;
    }
    if (_halant(_glyphs[target])) {
      for (int i = base + 1; i < target; i++) {
        if (_matra(_glyphs[i])) target--;
      }
    }
    return target;
  }

  bool _endsBelowForms(IndicPosition position) => switch (position) {
    .postConsonant || .afterPost || .finalMark => true,
    _ => false,
  };

  void _movePref(int start, int end, int base) {
    for (int i = base + 1; i < end; i++) {
      final ShapingGlyph glyph = _glyphs[i];
      if (glyph.mask & IndicFeature.pref.mask == 0) continue;
      if (!_formedLigature(glyph)) break;
      int target = base;
      if (!_script.matraBeforeBase) {
        while (target > start && !_matra(_glyphs[target - 1]) && !_halant(_glyphs[target - 1])) {
          target--;
        }
      }
      if (target > start && _halant(_glyphs[target - 1]) && _glyphs[target].isJoinControl) target++;
      mergeGlyphClusters(_glyphs, target, i + 1);
      _glyphs.insert(target, _glyphs.removeAt(i));
      break;
    }
  }
}
