part of 'font_shaping.dart';

/// The nominal advance and the positioning adjustment rounded separately to the layout grid.
double roundedPositionedAdvance(FontOutlines outlines, int glyph, double advance) {
  final double adjustment = advance - outlines.advance(glyph);
  return advance + outlines.gridAdvanceDelta(glyph) + outlines.gridDelta(adjustment);
}

extension _PositionShapes on FontShaper {
  List<ShapedGlyph> _position(
    String text,
    List<ShapingGlyph> glyphs,
    ShapingPlan plan,
    Map<String, bool> features,
    String? script, {
    required bool fontUnits,
  }) {
    double advance(ShapingGlyph glyph) {
      // In font units, attachment offsets include intervening advances before the invisible glyphs are removed.
      if (glyph.isDefaultIgnorable && !fontUnits) return 0;
      final double value = _outlines.advance(glyph.glyph);
      return fontUnits && glyph.syllable != null ? value.roundToDouble() : value;
    }

    final List<double> advances = <double>[for (final ShapingGlyph glyph in glyphs) advance(glyph)];
    final LayoutTable? table = _gpos;
    if (glyphs.isNotEmpty) {
      try {
        return _positionParagraphs(table, text, glyphs, advances, plan, script, features, fontUnits: fontUnits);
      } on FormatException {
        // An unreadable positioning table leaves the substitutions and nominal advances available.
      }
    }
    return <ShapedGlyph>[
      for (final (int index, ShapingGlyph glyph) in glyphs.indexed)
        ShapedGlyph(glyph: glyph.glyph, cluster: glyph.cluster, xAdvance: advances[index], xOffset: 0, yOffset: 0),
    ];
  }

  List<ShapedGlyph> _positionParagraphs(
    LayoutTable? table,
    String text,
    List<ShapingGlyph> glyphs,
    List<double> advances,
    ShapingPlan plan,
    String? script,
    Map<String, bool> features, {
    required bool fontUnits,
  }) {
    final List<ShapedGlyph> shaped = <ShapedGlyph>[];
    final Map<List<String>, List<(int, bool)>> plans = <List<String>, List<(int, bool)>>{};
    int first = 0;
    for (int end = 1; end <= glyphs.length; end++) {
      if (end < glyphs.length && !FontShaper._breaks(text, glyphs, end)) continue;
      final List<ShapingGlyph> paragraph = glyphs.sublist(first, end);
      for (final (int from, int to, _FontScript direction) in _scriptStretches(paragraph, script)) {
        final List<ShapingGlyph> run = paragraph.sublist(from, to);
        final List<double> widths = advances.sublist(first + from, first + to);
        final String? requiredTag = direction.requiredGposTag;
        if (table == null || requiredTag != null && !table.hasScript(requiredTag)) {
          shaped.addAll(_fallbackMarkPositions(_outlines, run, widths, rightToLeft: direction.rightToLeft));
          continue;
        }
        final List<String> tags = script == null ? direction.tags : plan._scripts;
        final List<(int, bool)> lookups = plans.putIfAbsent(
          tags,
          () => _positioningLookups(table, tags, plan._language, features),
        );
        final _Positioning positioning = _Positioning(
          this,
          table,
          run,
          widths,
          rightToLeft: direction.rightToLeft,
          fontUnits: fontUnits && paragraph[from].syllable != null,
          syllabic: paragraph[from].syllable != null,
          drawing: !fontUnits,
        );
        for (final (int index, bool manual) in lookups) {
          positioning.apply(table.lookup(index).positioning, manual: manual);
        }
        shaped.addAll(positioning.finish());
      }
      first = end;
    }
    return shaped;
  }

  List<(int, bool)> _positioningLookups(
    LayoutTable table,
    List<String> scripts,
    String? language,
    Map<String, bool> features,
  ) {
    const Set<String> defaults = <String>{'mark', 'mkmk', 'curs', 'kern', 'dist', 'abvm', 'blwm'};
    final Map<String, Set<int>> byTag = _enabledFeatureLookups(
      table,
      _coords,
      scripts,
      language,
      features,
      defaults.contains,
    );
    final Set<int> manual = <int>{...?byTag['mark'], ...?byTag['mkmk']};
    final Set<int> indices = <int>{for (final Set<int> lookups in byTag.values) ...lookups};
    return <(int, bool)>[for (final int index in indices.toList()..sort()) (index, manual.contains(index))];
  }
}

final class _Positioning {
  _Positioning(
    this._shaper,
    this._table,
    this._glyphs,
    List<double> advances, {
    required this._rightToLeft,
    required this._fontUnits,
    required this._syllabic,
    required this._drawing,
  }) : _places = <_GlyphPosition>[for (final double advance in advances) _GlyphPosition(advance)];

  final FontShaper _shaper;
  final LayoutTable _table;
  final List<ShapingGlyph> _glyphs;
  final List<_GlyphPosition> _places;
  final bool _rightToLeft, _fontUnits, _syllabic, _drawing;
  late final ItemVariationStore? _variations = _shaper._definitions.positioningVariations;
  int _depth = 0;
  late _LookupMatch _match;

  /// Caps nested lookups even when a contextual rule refers to itself.
  static const int _maxDepth = 64;

  /// Aligns the last cursive glyph in a chain to the baseline when set.
  static const int _rightToLeftFlag = 1;

  /// The GDEF glyph class for a combining mark.
  static const int _markClass = 3;

  /// The Device format identifier that names a row in the item variation store.
  static const int _variationIndex = 0x8000;

  void apply(PositioningLookup lookup, {required bool manual}) {
    _match = manual
        ? const _LookupMatch(perSyllable: false, automaticJoiners: false, positioning: true)
        : const _LookupMatch(perSyllable: false, positioning: true);
    for (int i = 0; i < _glyphs.length;) {
      i = _applyAt(lookup, i) ?? i + 1;
    }
  }

  int? _applyAt(PositioningLookup lookup, int at) {
    final int glyph = _glyphs[at].glyph;
    if (_shaper._skips(lookup.flag, glyph)) return null;
    final List<FontBytes> subtables = lookup.subtablesFor(glyph);
    if (subtables.isEmpty) return null;
    if (_depth == _maxDepth) throw const FormatException('positioning lookups nested more than 64 deep');
    _shaper._lookupApplications++;
    _depth++;
    try {
      for (final FontBytes subtable in subtables) {
        final int? next = _applySubtable(lookup, subtable, at);
        if (next != null) return next;
      }
      return null;
    } finally {
      _depth--;
    }
  }

  int? _applySubtable(PositioningLookup lookup, FontBytes table, int at) {
    if (lookup.type == 7 || lookup.type == 8) {
      return _shaper._context(
        (
          flag: lookup.flag,
          match: _match,
          apply: (int lookup, int index) => _applyAt(_table.lookup(lookup).positioning, index),
        ),
        table,
        _glyphs,
        at,
        chained: lookup.type == 8,
      );
    }
    final int index = _coverage(table, 2, at);
    if (index < 0) return null;
    return switch (lookup.type) {
      1 => _single(table, at, index),
      2 => _pair(lookup.flag, table, at, index),
      3 => _cursive(lookup.flag, table, at, index),
      4 || 5 || 6 => _attach(lookup, table, at, index),
      _ => null,
    };
  }

  int _coverage(FontBytes table, int coverageOffset, int glyphIndex) =>
      Coverage(table.sub(table.u16(coverageOffset))).indexOf(_glyphs[glyphIndex].glyph);

  int _single(FontBytes table, int at, int index) {
    final int format = table.u16(4);
    final int record = switch (table.u16(0)) {
      1 => 6,
      2 when index < table.u16(6) => 8 + index * _valueSize(format),
      _ => throw const FormatException('invalid single adjustment'),
    };
    _addValue(table, record, format, _places[at]);
    return at + 1;
  }

  int? _pair(int flags, FontBytes table, int at, int index) {
    final int? next = _shaper._next(flags, _glyphs, at, 1, null, match: _match)?.single;
    if (next == null) return null;
    final int firstFormat = table.u16(4), secondFormat = table.u16(6);
    final int firstSize = _valueSize(firstFormat);
    final int recordSize = firstSize + _valueSize(secondFormat);
    final FontBytes source;
    final int? record;
    switch (table.u16(0)) {
      case 1:
        if (index >= table.u16(8)) throw const FormatException('invalid pair set index');
        source = table.sub(table.u16(10 + 2 * index));
        record = _pairRecord(source, _glyphs[next].glyph, recordSize);
      case 2:
        source = table;
        record = _classPairRecord(table, at, next, recordSize);
      default:
        throw const FormatException('invalid pair adjustment format');
    }
    if (record == null) return null;
    _addValue(source, record, firstFormat, _places[at]);
    _addValue(source, record + firstSize, secondFormat, _places[next]);
    return secondFormat == 0 ? next : next + 1;
  }

  static int? _pairRecord(FontBytes set, int glyph, int valueSize) {
    final int stride = 2 + valueSize;
    int low = 0, high = set.u16(0) - 1;
    while (low <= high) {
      final int middle = (low + high) >> 1;
      final int record = 2 + middle * stride;
      final int second = set.u16(record);
      if (second == glyph) return record + 2;
      if (second < glyph) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return null;
  }

  int _classPairRecord(FontBytes table, int first, int second, int recordSize) {
    final int firstClass = ClassDef(table.sub(table.u16(8))).classOf(_glyphs[first].glyph);
    final int secondClass = ClassDef(table.sub(table.u16(10))).classOf(_glyphs[second].glyph);
    final int secondCount = table.u16(14);
    if (firstClass >= table.u16(12) || secondClass >= secondCount) {
      throw const FormatException('invalid pair class');
    }
    return 16 + (firstClass * secondCount + secondClass) * recordSize;
  }

  /// Each value format bit adds one 16-bit field to the record.
  static int _valueSize(int format) {
    if (format > 0xFF) throw const FormatException('invalid positioning value format');
    int bytes = 0;
    for (int bits = format; bits != 0; bits &= bits - 1) {
      bytes += 2;
    }
    return bytes;
  }

  void _addValue(FontBytes table, int record, int format, _GlyphPosition place) {
    const int fields = 4;
    for (int bit = 0; bit < fields * 2; bit++) {
      if (format & (1 << bit) == 0) continue;
      final double value = bit < fields ? table.i16(record).toDouble() : _delta(table, table.u16(record));
      switch (bit % fields) {
        case 0:
          place.dx += value;
        case 1:
          place.dy += value;
        case 2:
          place.advance += value;
      }
      record += 2;
    }
  }

  double _delta(FontBytes table, int offset) {
    if (offset == 0) return 0;
    final FontBytes device = table.sub(offset);
    if (device.u16(4) != _variationIndex) return 0;
    final double value = _variations?.delta(device.u16(0), device.u16(2), _shaper._coords) ?? 0;
    return _fontUnits ? value.roundToDouble() : value;
  }

  _Anchor? _anchor(FontBytes table, int offset) {
    if (offset == 0) return null;
    final FontBytes anchor = table.sub(offset);
    final double x = anchor.i16(2).toDouble(), y = anchor.i16(4).toDouble();
    double variation(int field) {
      final double value = _delta(anchor, anchor.u16(field));
      return _drawing ? value + _shaper._outlines.gridDelta(value, whole: false) : value;
    }

    return switch (anchor.u16(0)) {
      1 => (x: x, y: y, varied: false),
      // The stored coordinates are the design-space position of the referenced contour point.
      2 when anchor.lengthInBytes >= 8 => (x: x, y: y, varied: false),
      3 => switch ((variation(6), variation(8))) {
        (final double dx, final double dy) => (x: x + dx, y: y + dy, varied: dx != 0 || dy != 0),
      },
      _ => throw const FormatException('invalid anchor format'),
    };
  }

  int? _cursive(int flags, FontBytes table, int at, int index) {
    final int? next = _shaper._next(flags, _glyphs, at, 1, null, match: _match)?.single;
    if (next == null) return null;
    final int nextIndex = _coverage(table, 2, next);
    if (nextIndex < 0) return null;
    if (table.u16(0) != 1 || index >= table.u16(4) || nextIndex >= table.u16(4)) {
      throw const FormatException('invalid cursive anchor index');
    }
    final _Anchor? exit = _anchor(table, table.u16(8 + 4 * index));
    final _Anchor? entry = _anchor(table, table.u16(6 + 4 * nextIndex));
    if (exit == null || entry == null) return null;
    final _GlyphPosition first = _places[at], second = _places[next];
    if (_rightToLeft) {
      final double shift = exit.x + first.dx;
      first.advance -= shift;
      first.dx -= shift;
      second.advance = entry.x + second.dx;
    } else {
      final double shift = entry.x + second.dx;
      first.advance = exit.x + first.dx;
      second.advance -= shift;
      second.dx -= shift;
    }
    final bool lastOnBaseline = flags & _rightToLeftFlag != 0;
    final int child = lastOnBaseline ? at : next, parent = lastOnBaseline ? next : at;
    _places[child]
      ..parent = parent
      ..mark = false
      ..dy = lastOnBaseline ? entry.y - exit.y : exit.y - entry.y;
    return next;
  }

  int? _attach(PositioningLookup lookup, FontBytes table, int at, int index) {
    if (table.u16(0) != 1) throw const FormatException('invalid mark attachment format');
    final int? parent = _markParent(lookup, table, at);
    if (parent == null) return null;
    final int parentIndex = _coverage(table, 4, parent);
    if (parentIndex < 0) return null;
    final int classes = table.u16(6);
    final FontBytes marks = table.sub(table.u16(8));
    if (index >= marks.u16(0)) throw const FormatException('invalid mark index');
    final int markClass = marks.u16(2 + 4 * index);
    if (markClass >= classes) throw const FormatException('invalid mark class');
    final _Anchor? mark = _anchor(marks, marks.u16(4 + 4 * index));
    final FontBytes parents = table.sub(table.u16(10));
    if (parentIndex >= parents.u16(0)) throw const FormatException('invalid mark parent index');
    final _Anchor? base = lookup.type == 5
        ? _ligatureAnchor(parents, parentIndex, parent, at, classes, markClass)
        : _anchor(parents, parents.u16(2 + 2 * (parentIndex * classes + markClass)));
    if (base == null || mark == null) return null;
    _places[at]
      ..parent = parent
      ..mark = true
      ..variedAnchor = base.varied || mark.varied
      ..dx = base.x - mark.x
      ..dy = base.y - mark.y + (_syllabic ? _crossOffset(parent) : 0);
    return at + 1;
  }

  // The cross-axis offset is read when the lookup applies. Only cursive parents contribute along this axis.
  double _crossOffset(int at) {
    double offset = _places[at].dy;
    for (int i = 0; i < _maxDepth; i++) {
      if (_places[at] case _GlyphPosition(mark: false, parent: final int parent)) {
        at = parent;
        offset += _places[at].dy;
      } else {
        break;
      }
    }
    return offset;
  }

  int? _markParent(PositioningLookup lookup, FontBytes table, int at) {
    final bool toMark = lookup.type == 6;
    for (int i = at - 1; i >= 0; i--) {
      final ShapingGlyph glyph = _glyphs[i];
      if (glyph.isDefaultIgnorable && (_match.automaticJoiners || glyph.category != .joiner)) {
        continue;
      }
      if (toMark && _shaper._skips(lookup.flag & ~0xE, glyph.glyph)) continue;
      final bool isMark = _shaper._definitions.glyphClasses?.classOf(glyph.glyph) == _markClass;
      if (!toMark && !isMark) {
        if (_isTrailingBasePart(i, ligature: lookup.type == 5) && _coverage(table, 4, i) < 0) continue;
        return i;
      }
      if (toMark) {
        if (!isMark) return null;
        final target = _glyphs[at].ligatureMark, parent = glyph.ligatureMark;
        return target == parent || _glyphs[at].ligatureComponents != 0 || glyph.ligatureComponents != 0 ? i : null;
      }
    }
    return null;
  }

  // A secondary piece of a split base is eligible only if the lookup explicitly covers it.
  bool _isTrailingBasePart(int index, {required bool ligature}) {
    final ShapingGlyph glyph = _glyphs[index];
    final (ShapingGlyph, int)? part = glyph.multiplePart;
    if (part == null || part.$1.ligatureComponents != 0) return false;
    // A multiple substitution keeps its original attachment to a ligature component.
    if (ligature) return (glyph.ligatureMark?.component ?? part.$2) != 0;
    if (part.$2 == 0 || index == 0 || glyph.ligatureMark != null) return false;
    final ShapingGlyph previous = _glyphs[index - 1];
    return previous.multiplePart == (part.$1, part.$2 - 1) &&
        _shaper._definitions.glyphClasses?.classOf(previous.glyph) != _markClass;
  }

  _Anchor? _ligatureAnchor(FontBytes parents, int index, int parent, int at, int classes, int markClass) {
    final FontBytes ligature = parents.sub(parents.u16(2 + 2 * index));
    final int count = ligature.u16(0);
    if (count == 0) return null;
    final attachment = _glyphs[at].ligatureMark;
    final int component = identical(attachment?.base, _glyphs[parent])
        ? attachment!.component.clamp(1, count) - 1
        : count - 1;
    return _anchor(ligature, ligature.u16(2 + 2 * (component * classes + markClass)));
  }

  Iterable<ShapedGlyph> finish() sync* {
    // The default positioning stages zero marks, and syllable layout keeps the advances of its mark glyphs.
    final ClassDef? classes = _shaper._definitions.glyphClasses;
    if (!_syllabic && classes != null) {
      for (final (int index, ShapingGlyph glyph) in _glyphs.indexed) {
        if (classes.classOf(glyph.glyph) == _markClass) _places[index].advance = 0;
      }
    }
    final List<double> pen = List<double>.filled(_places.length, 0);
    double advance = 0;
    for (int i = 0; i < _places.length; i++) {
      final int index = _rightToLeft ? _places.length - i - 1 : i;
      pen[index] = advance;
      advance += _places[index].advance;
    }
    _resolveAttachments(pen);
    for (final (int index, ShapingGlyph glyph) in _glyphs.indexed) {
      final _GlyphPosition place = _places[index];
      final ShapedGlyph result = ShapedGlyph(
        glyph: glyph.glyph,
        cluster: glyph.cluster,
        xAdvance: place.advance,
        xOffset: place.dx,
        yOffset: place.dy,
      );
      if (place.onGrid case (:final double dx, :final double dy)) {
        shapeMetrics[result] = (dx: dx, dy: dy, splitLigature: null, lookups: null, indic: false);
      }
      yield result;
    }
  }

  /// Resolves attachment parents before their children, even for right-to-left cursive chains.
  void _resolveAttachments(List<double> pen) {
    final FontOutlines outlines = _shaper._outlines;
    double grid(double units, {bool whole = true}) => units + outlines.gridDelta(units, whole: whole);
    final List<double>? gridPen = _drawing && (_syllabic || _places.any((place) => place.variedAnchor))
        ? _roundedPens(outlines)
        : null;
    final List<bool> resolved = List<bool>.filled(_places.length, false);
    final List<bool> visiting = List<bool>.filled(_places.length, false);
    final List<int> chain = <int>[];
    for (int i = 0; i < _places.length; i++) {
      int index = i;
      while (!resolved[index] && _places[index].parent != null) {
        final int parent = _places[index].parent!;
        if (visiting[index]) throw const FormatException('cyclic positioning attachment');
        visiting[index] = true;
        chain.add(index);
        index = parent;
      }
      while (chain.isNotEmpty) {
        final int child = chain.removeLast();
        final _GlyphPosition place = _places[child];
        final int parent = place.parent!;
        final _GlyphPosition base = _places[parent];
        final double penDelta = pen[parent] - pen[child];
        if (place.mark && gridPen != null && (_syllabic || place.variedAnchor)) {
          final double x = _syllabic
              ? grid(place.dx + base.dx)
              : grid(place.dx, whole: false) + (base.onGrid?.dx ?? grid(base.dx, whole: false));
          final double y = _syllabic
              ? grid(place.dy)
              : grid(place.dy, whole: false) + (base.onGrid?.dy ?? grid(base.dy));
          place.onGrid = (dx: x + gridPen[parent] - gridPen[child], dy: y);
        } else if (place.mark && base.mark && !_syllabic) {
          place.onGrid = (
            dx: (base.onGrid?.dx ?? grid(base.dx)) + grid(place.dx + penDelta),
            dy: (base.onGrid?.dy ?? grid(base.dy)) + grid(place.dy),
          );
        }
        if (!place.mark || !_syllabic) place.dy += base.dy;
        if (place.mark) place.dx += base.dx + penDelta;
        visiting[child] = false;
        resolved[child] = true;
      }
    }
  }

  List<double> _roundedPens(FontOutlines outlines) {
    final List<double> pens = List<double>.filled(_places.length, 0);
    double advance = 0;
    for (int i = 0; i < _places.length; i++) {
      final int index = _rightToLeft ? _places.length - i - 1 : i;
      pens[index] = advance;
      advance += roundedPositionedAdvance(outlines, _glyphs[index].glyph, _places[index].advance);
    }
    return pens;
  }
}

typedef _Anchor = ({double x, double y, bool varied});

final class _GlyphPosition {
  _GlyphPosition(this.advance);

  double advance;
  double dx = 0, dy = 0;
  ({double dx, double dy})? onGrid;
  int? parent;
  bool mark = false;
  bool variedAnchor = false;
}
