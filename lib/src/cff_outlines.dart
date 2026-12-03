import 'dart:typed_data';

import 'font_bytes.dart';
import 'glyph_outline_source.dart';
import 'item_variation_store.dart';
import 'outline_sink.dart';

/// A CFF font's glyphs (its `CFF ` or `CFF2` table): each glyph's Type 2 charstring run as an outline, in font units
/// with y up.
final class CffGlyphs implements GlyphOutlineSource {
  CffGlyphs._(
    this._data,
    this._charStrings,
    this._globalSubrs,
    this._localSubrs,
    this._fontOfGlyph, [
    this._variations,
  ]);

  /// Reads the indexes of [cff], or null when the table has no supported charstrings.
  static CffGlyphs? read(FontBytes cff) {
    final int major = cff.u8(0);
    if (major == 2) return _readCff2(cff);
    if (major != 1) return null;
    final _Index names = _Index.at(cff, cff.u8(2));
    final _Index topDicts = _Index.at(cff, names.next);
    final _Index strings = _Index.at(cff, topDicts.next);
    final _Index globalSubrs = _Index.at(cff, strings.next);
    if (topDicts.count == 0) return null;
    final Map<int, List<double>> top = _dict(cff, topDicts.start(0), topDicts.end(0));
    if ((top[_charstringType]?.first ?? 2) != 2) return null;
    final int? charStringsAt = top[17]?.first.toInt();
    if (charStringsAt == null) return null;
    final _Index charStrings = _Index.at(cff, charStringsAt);

    _Index? subrsOf(List<double>? private) {
      if (private == null || private.length < 2) return null;
      final int size = private[0].toInt(), at = private[1].toInt();
      final int? subrs = _dict(cff, at, at + size)[19]?.first.toInt();
      return subrs == null ? null : _Index.at(cff, at + subrs);
    }

    // A CID-keyed font has a Private DICT for each of its fonts, and says which font each glyph is in.
    final int? fdArrayAt = top[_fdArrayOp]?.first.toInt(), fdSelectAt = top[_fdSelectOp]?.first.toInt();
    if (fdArrayAt != null && fdSelectAt != null) {
      final _Index fonts = _Index.at(cff, fdArrayAt);
      final List<_Index?> local = <_Index?>[
        for (int i = 0; i < fonts.count; i++) subrsOf(_dict(cff, fonts.start(i), fonts.end(i))[18]),
      ];
      return CffGlyphs._(cff, charStrings, globalSubrs, local, _fdSelect(cff, fdSelectAt, charStrings.count));
    }
    return CffGlyphs._(cff, charStrings, globalSubrs, <_Index?>[subrsOf(top[18])], null);
  }

  /// A CFF2 table: its Top DICT right after the header, its INDEXes counted in 32 bits, every glyph in a font of its
  /// FDArray, and `blend` moving its numbers by the variation store's regions.
  static CffGlyphs? _readCff2(FontBytes cff) {
    final int topAt = cff.u8(2), topLength = cff.u16(3);
    final Map<int, List<double>> top = _dict(cff, topAt, topAt + topLength);
    final _Index globalSubrs = _Index.at(cff, topAt + topLength, long: true);
    final int? charStringsAt = top[17]?.first.toInt(), fdArrayAt = top[_fdArrayOp]?.first.toInt();
    if (charStringsAt == null || fdArrayAt == null) return null;
    final _Index charStrings = _Index.at(cff, charStringsAt, long: true);
    final _Index fonts = _Index.at(cff, fdArrayAt, long: true);
    final List<_Index?> local = <_Index?>[];
    final List<int> vsindexes = <int>[];
    for (int i = 0; i < fonts.count; i++) {
      final List<double>? private = _dict(cff, fonts.start(i), fonts.end(i))[18];
      if (private == null || private.length < 2) {
        local.add(null);
        vsindexes.add(0);
        continue;
      }
      final int size = private[0].toInt(), at = private[1].toInt();
      final Map<int, List<double>> dict = _dict(cff, at, at + size);
      final int? subrs = dict[19]?.first.toInt();
      local.add(subrs == null ? null : _Index.at(cff, at + subrs, long: true));
      vsindexes.add(dict[22]?.first.toInt() ?? 0);
    }
    final int? fdSelectAt = top[_fdSelectOp]?.first.toInt();
    final Uint8List? fontOfGlyph = fdSelectAt == null ? null : _fdSelect(cff, fdSelectAt, charStrings.count);
    final int? storeAt = top[24]?.first.toInt();
    final FontBytes? store = storeAt == null ? null : cff.sub(storeAt + 2);
    return CffGlyphs._(cff, charStrings, globalSubrs, local, fontOfGlyph, (
      store: store,
      coords: const <double>[],
      vsindexes: vsindexes,
    ));
  }

  final FontBytes _data;
  final _Index _charStrings;
  final _Index _globalSubrs;
  final List<_Index?> _localSubrs;
  final Uint8List? _fontOfGlyph;

  /// A CFF2 table's variation store, where on the axes, and each font's default `vsindex`; null for `CFF `.
  final ({FontBytes? store, List<double> coords, List<int> vsindexes})? _variations;

  final Map<int, List<double>> _scalars = <int, List<double>>{};

  /// How much each region of the variation store's data [vsindex] applies.
  List<double> _scalarsOf(int vsindex) => _scalars[vsindex] ??= switch (_variations) {
    (store: final FontBytes store, coords: final List<double> coords, vsindexes: _) => ItemVariationStore(
      store,
    ).scalars(vsindex, coords),
    _ => const <double>[],
  };

  /// Uses the same indexes at [coords], normalized as the variable font's axes count them.
  CffGlyphs at(List<double> coords) {
    final ({FontBytes? store, List<double> coords, List<int> vsindexes})? variation = _variations;
    if (variation == null || coords.isEmpty) return this;
    return CffGlyphs._(_data, _charStrings, _globalSubrs, _localSubrs, _fontOfGlyph, (
      store: variation.store,
      coords: coords,
      vsindexes: variation.vsindexes,
    ));
  }

  /// How many glyphs it has.
  int get glyphCount => _charStrings.count;

  /// [glyph]'s outline into [sink]: each contour closed back to its start with a line when it doesn't end there.
  @override
  void write(int glyph, OutlineSink sink) {
    if (glyph < 0 || glyph >= glyphCount) return;
    final int font = _fontOfGlyph?[glyph] ?? 0;
    final _Index? local = font < _localSubrs.length ? _localSubrs[font] : null;
    final _Charstring charstring = _Charstring(_data, _globalSubrs, local, sink);
    if (_variations case (store: _, coords: _, vsindexes: final List<int> vsindexes)) {
      charstring.cff2(font < vsindexes.length ? vsindexes[font] : 0, _scalarsOf);
    }
    charstring.run(_charStrings.start(glyph), _charStrings.end(glyph));
  }

  static const int _charstringType = 0x0C06, _fdArrayOp = 0x0C24, _fdSelectOp = 0x0C25;

  /// Each glyph's font in a CID-keyed font, by its FDSelect: format 0, a font a glyph, or 3 and CFF2's 4, ranges.
  static Uint8List _fdSelect(FontBytes cff, int at, int glyphs) {
    final Uint8List fonts = Uint8List(glyphs);
    switch (cff.u8(at)) {
      case 0:
        for (int g = 0; g < glyphs; g++) {
          fonts[g] = cff.u8(at + 1 + g);
        }
      case 3:
        final int ranges = cff.u16(at + 1);
        for (int r = 0; r < ranges; r++) {
          final int first = cff.u16(at + 3 + 3 * r), font = cff.u8(at + 5 + 3 * r);
          final int next = cff.u16(at + 6 + 3 * r);
          for (int g = first; g < next && g < glyphs; g++) {
            fonts[g] = font;
          }
        }
      case 4:
        final int ranges = cff.u32(at + 1);
        for (int r = 0; r < ranges; r++) {
          final int first = cff.u32(at + 5 + 6 * r), font = cff.u16(at + 9 + 6 * r);
          final int next = cff.u32(at + 11 + 6 * r);
          for (int g = first; g < next && g < glyphs; g++) {
            fonts[g] = font;
          }
        }
      default:
        throw const FormatException('FDSelect format');
    }
    return fonts;
  }

  /// A DICT's operands by operator, an escaped operator as 0x0C00 + its second byte.
  static Map<int, List<double>> _dict(FontBytes data, int start, int end) {
    final Map<int, List<double>> dict = <int, List<double>>{};
    List<double> operands = <double>[];
    int at = start;
    while (at < end) {
      final int b0 = data.u8(at++);
      if (b0 <= 27) {
        final int operator = b0 == 12 ? 0x0C00 + data.u8(at++) : b0;
        dict[operator] = operands;
        operands = <double>[];
      } else {
        final (double value, int next) = _number(data, b0, at, dictionary: true);
        operands.add(value);
        at = next;
      }
    }
    return dict;
  }

  static (double, int) _number(FontBytes data, int first, int at, {required bool dictionary}) => switch (first) {
    28 => (data.i16(at).toDouble(), at + 2),
    29 when dictionary => (data.i32(at).toDouble(), at + 4),
    30 when dictionary => _real(data, at),
    >= 32 && <= 246 => ((first - 139).toDouble(), at),
    >= 247 && <= 250 => (((first - 247) * 256 + data.u8(at) + 108).toDouble(), at + 1),
    >= 251 && <= 254 => ((-(first - 251) * 256 - data.u8(at) - 108).toDouble(), at + 1),
    255 when !dictionary => (data.fixed(at), at + 4),
    _ => throw const FormatException('DICT operand'),
  };

  /// A DICT's real number at [at], nibble by nibble; it and where what follows it starts.
  static (double, int) _real(FontBytes data, int at) {
    final StringBuffer text = StringBuffer();
    while (true) {
      final int byte = data.u8(at++);
      for (final int nibble in <int>[byte >> 4, byte & 0xF]) {
        switch (nibble) {
          case <= 9:
            text.write(nibble);
          case 0xA:
            text.write('.');
          case 0xB:
            text.write('E');
          case 0xC:
            text.write('E-');
          case 0xE:
            text.write('-');
          case 0xF:
            return (double.tryParse(text.toString()) ?? 0, at);
        }
      }
    }
  }
}

/// A CFF INDEX: [count] pieces of data, one after another.
final class _Index {
  _Index._(this._data, this.count, this._offSize, this._offsets, this._base);

  /// The INDEX at [at]; a [long] one, CFF2's, counts in 32 bits.
  factory _Index.at(FontBytes data, int at, {bool long = false}) {
    final int count = long ? data.u32(at) : data.u16(at);
    final int header = long ? 4 : 2;
    if (count == 0) return _Index._(data, 0, 0, at + header, at + header);
    final int offSize = data.u8(at + header);
    final int offsets = at + header + 1;
    return _Index._(data, count, offSize, offsets, offsets + (count + 1) * offSize - 1);
  }

  final FontBytes _data;
  final int count;
  final int _offSize;
  final int _offsets;
  final int _base;

  int _offset(int i) {
    int value = 0;
    for (int k = 0; k < _offSize; k++) {
      value = value << 8 | _data.u8(_offsets + i * _offSize + k);
    }
    return _base + value;
  }

  int start(int i) => _offset(i);

  int end(int i) => _offset(i + 1);

  /// Where what follows the INDEX starts.
  int get next => count == 0 ? _base : _offset(count);
}

/// A Type 2 charstring run into an [OutlineSink]: its hints skipped, its subroutines followed.
final class _Charstring {
  _Charstring(this._data, this._global, this._local, this._sink);

  final FontBytes _data;
  final _Index _global;
  final _Index? _local;
  final OutlineSink _sink;

  final List<double> _stack = <double>[];
  double _x = 0, _y = 0, _startX = 0, _startY = 0;
  bool _open = false;
  bool _widthTaken = false;
  int _stems = 0;
  bool _ended = false;

  /// A CFF2 charstring's: its `vsindex`, and how much each region weighs at it; null for a CFF one.
  int _vsindex = 0;
  List<double> Function(int vsindex)? _scalars;

  /// Runs it as a CFF2 charstring: no width, `vsindex` starting at [vsindex], `blend` weighing by [scalars].
  void cff2(int vsindex, List<double> Function(int vsindex) scalars) {
    _vsindex = vsindex;
    _scalars = scalars;
    _widthTaken = true;
  }

  /// CFF2's `blend`: the last operand counts the values, each followed, after them all, by its delta for each
  /// region; each value moves by its deltas weighed, and the deltas go.
  void _blend() {
    final List<double> s = _stack;
    final List<double> Function(int)? scalarsOf = _scalars;
    if (scalarsOf == null || s.isEmpty) throw const FormatException('blend');
    final int n = s.removeLast().toInt();
    final List<double> scalars = scalarsOf(_vsindex);
    final int regions = scalars.length;
    final int base = s.length - n * (regions + 1);
    if (n < 0 || base < 0) throw const FormatException('blend operands');
    for (int i = 0; i < n; i++) {
      double v = s[base + i];
      for (int r = 0; r < regions; r++) {
        v += scalars[r] * s[base + n + i * regions + r];
      }
      s[base + i] = v;
    }
    s.removeRange(base + n, s.length);
  }

  void run(int start, int end) {
    _run(start, end, 0);
    _closeContour();
  }

  static int _bias(int count) => count < 1240
      ? 107
      : count < 33900
      ? 1131
      : 32768;

  /// The first stack-clearing operator may carry the glyph's width first: one operand more than it takes.
  void _takeWidth(bool extra) {
    if (!_widthTaken && extra && _stack.isNotEmpty) _stack.removeAt(0);
    _widthTaken = true;
  }

  void _stemHints() {
    _takeWidth(_stack.length.isOdd);
    _stems += _stack.length ~/ 2;
    _stack.clear();
  }

  /// How close a contour can come to its starting point without a final line.
  static const double _contourClosureTolerance = 1e-6;

  void _closeContour() {
    if (!_open) return;
    // A blended CFF2 contour can miss its start by a rounding error, already back there.
    if ((_x - _startX).abs() > _contourClosureTolerance || (_y - _startY).abs() > _contourClosureTolerance) {
      _sink.lineTo(_startX, _startY);
    }
    _sink.close();
    _open = false;
  }

  void _moveTo(double dx, double dy) {
    _closeContour();
    _x += dx;
    _y += dy;
    _startX = _x;
    _startY = _y;
    _sink.moveTo(_x, _y);
    _open = true;
  }

  void _lineTo(double dx, double dy) {
    _x += dx;
    _y += dy;
    _sink.lineTo(_x, _y);
  }

  void _curveTo(double dx1, double dy1, double dx2, double dy2, double dx3, double dy3) {
    final double x1 = _x + dx1, y1 = _y + dy1;
    final double x2 = x1 + dx2, y2 = y1 + dy2;
    _x = x2 + dx3;
    _y = y2 + dy3;
    _sink.cubicTo(x1, y1, x2, y2, _x, _y);
  }

  void _run(int start, int end, int depth) {
    if (depth > 10) throw const FormatException('subroutines nested too deep');
    int at = start;
    while (at < end && !_ended) {
      final int b0 = _data.u8(at++);
      if (b0 >= 32 || b0 == 28) {
        final (double value, int next) = CffGlyphs._number(_data, b0, at, dictionary: false);
        _stack.add(value);
        at = next;
        continue;
      }
      final List<double> s = _stack;
      final _CharstringOperator op = _CharstringOperator.fromByte(b0);
      switch (op) {
        case .hstem || .vstem || .hstemhm || .vstemhm:
          _stemHints();
        case .hintmask || .cntrmask:
          // A hintmask's operands are the vstems before it, when there's no vstem operator.
          _stemHints();
          at += (_stems + 7) >> 3;
        case .rmoveto:
          _takeWidth(s.length > 2);
          _moveTo(s[s.length - 2], s[s.length - 1]);
          s.clear();
        case .hmoveto:
          _takeWidth(s.length > 1);
          _moveTo(s.last, 0);
          s.clear();
        case .vmoveto:
          _takeWidth(s.length > 1);
          _moveTo(0, s.last);
          s.clear();
        case .rlineto:
          for (int i = 0; i + 1 < s.length; i += 2) {
            _lineTo(s[i], s[i + 1]);
          }
          s.clear();
        case .hlineto || .vlineto:
          bool horizontal = op == .hlineto;
          for (final double d in s) {
            horizontal ? _lineTo(d, 0) : _lineTo(0, d);
            horizontal = !horizontal;
          }
          s.clear();
        case .rrcurveto || .rcurveline || .rlinecurve || .vvcurveto || .hhcurveto || .vhcurveto || .hvcurveto:
          _drawCurves(op);
        case .callsubr || .callgsubr:
          final _Index? subrs = op == .callsubr ? _local : _global;
          if (subrs == null || s.isEmpty) throw const FormatException('subroutine');
          final int index = s.removeLast().toInt() + _bias(subrs.count);
          if (index < 0 || index >= subrs.count) throw const FormatException('subroutine index');
          _run(subrs.start(index), subrs.end(index), depth + 1);
        case .returnFromSubroutine:
          return;
        case .endchar:
          _takeWidth(s.length == 1 || s.length == 5);
          if (s.length == 4) throw UnsupportedError('CFF seac glyph');
          s.clear();
          _closeContour();
          _ended = true;
        case .vsindex when _scalars != null && s.isNotEmpty:
          _vsindex = s.removeLast().toInt();
          s.clear();
        case .blend when _scalars != null:
          _blend();
        case .escape:
          _escaped(_EscapedOperator.fromByte(_data.u8(at++)));
        case .vsindex || .blend || .reserved:
          s.clear();
      }
    }
  }

  void _drawCurves(_CharstringOperator op) {
    final List<double> s = _stack;
    switch (op) {
      case .rrcurveto:
        for (int i = 0; i + 5 < s.length; i += 6) {
          _curveTo(s[i], s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5]);
        }
      case .rcurveline:
        int i = 0;
        for (; i + 5 < s.length - 2; i += 6) {
          _curveTo(s[i], s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5]);
        }
        _lineTo(s[i], s[i + 1]);
      case .rlinecurve:
        int i = 0;
        for (; i + 1 < s.length - 6; i += 2) {
          _lineTo(s[i], s[i + 1]);
        }
        _curveTo(s[i], s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5]);
      case .vvcurveto:
        int i = 0;
        double dx1 = 0;
        if (s.length.isOdd) dx1 = s[i++];
        for (; i + 3 < s.length; i += 4) {
          _curveTo(dx1, s[i], s[i + 1], s[i + 2], 0, s[i + 3]);
          dx1 = 0;
        }
      case .hhcurveto:
        int i = 0;
        double dy1 = 0;
        if (s.length.isOdd) dy1 = s[i++];
        for (; i + 3 < s.length; i += 4) {
          _curveTo(s[i], dy1, s[i + 1], s[i + 2], s[i + 3], 0);
          dy1 = 0;
        }
      case .vhcurveto || .hvcurveto:
        bool horizontal = op == .hvcurveto;
        for (int i = 0; i + 3 < s.length; i += 4) {
          // The last curve takes a fifth operand, its end's other coordinate.
          final double last = s.length - i == 5 ? s[i + 4] : 0;
          if (horizontal) {
            _curveTo(s[i], 0, s[i + 1], s[i + 2], last, s[i + 3]);
          } else {
            _curveTo(0, s[i], s[i + 1], s[i + 2], s[i + 3], last);
          }
          horizontal = !horizontal;
        }
      default:
        throw StateError('Expected a curve operator');
    }
    s.clear();
  }

  void _escaped(_EscapedOperator op) {
    final List<double> s = _stack;
    switch (op) {
      case .flex when s.length >= 12:
        _curveTo(s[0], s[1], s[2], s[3], s[4], s[5]);
        _curveTo(s[6], s[7], s[8], s[9], s[10], s[11]);
      case .hflex when s.length >= 7:
        final double y = _y;
        _curveTo(s[0], 0, s[1], s[2], s[3], 0);
        _curveTo(s[4], 0, s[5], y - _y, s[6], 0);
      case .hflex1 when s.length >= 9:
        final double y = _y;
        _curveTo(s[0], s[1], s[2], s[3], s[4], 0);
        _curveTo(s[5], 0, s[6], s[7], s[8], y - (_y + s[7]));
      case .flex1 when s.length >= 11:
        // The last point goes back to the start's y, or its x, whichever way the flex runs.
        final double x0 = _x, y0 = _y;
        double dx = 0, dy = 0;
        for (int i = 0; i < 10; i += 2) {
          dx += s[i];
          dy += s[i + 1];
        }
        _curveTo(s[0], s[1], s[2], s[3], s[4], s[5]);
        final double x1 = _x + s[6], y1 = _y + s[7], x2 = x1 + s[8], y2 = y1 + s[9];
        final bool across = dx.abs() > dy.abs();
        _x = across ? x2 + s[10] : x0;
        _y = across ? y0 : y2 + s[10];
        _sink.cubicTo(x1, y1, x2, y2, _x, _y);
      case .dotsection ||
          .and ||
          .or ||
          .not ||
          .abs ||
          .add ||
          .sub ||
          .div ||
          .neg ||
          .eq ||
          .drop ||
          .put ||
          .get ||
          .ifelse ||
          .random ||
          .mul ||
          .sqrt ||
          .dup ||
          .exch ||
          .stackIndex ||
          .roll ||
          .reserved ||
          .flex ||
          .hflex ||
          .hflex1 ||
          .flex1:
        break;
    }
    s.clear();
  }
}

/// Single-byte Type 2 and CFF2 charstring operators.
enum _CharstringOperator {
  hstem(1),
  vstem(3),
  vmoveto(4),
  rlineto(5),
  hlineto(6),
  vlineto(7),
  rrcurveto(8),
  callsubr(10),
  returnFromSubroutine(11),
  escape(12),
  endchar(14),
  vsindex(15),
  blend(16),
  hstemhm(18),
  hintmask(19),
  cntrmask(20),
  rmoveto(21),
  hmoveto(22),
  vstemhm(23),
  rcurveline(24),
  rlinecurve(25),
  vvcurveto(26),
  hhcurveto(27),
  callgsubr(29),
  vhcurveto(30),
  hvcurveto(31),
  reserved(-1);

  const _CharstringOperator(this.code);

  final int code;

  static final Map<int, _CharstringOperator> _byCode = Map.unmodifiable({for (final op in values) op.code: op});

  static _CharstringOperator fromByte(int code) => _byCode[code] ?? .reserved;
}

/// Type 2 and CFF2 charstring operators that follow the escape byte.
enum _EscapedOperator {
  dotsection(0),
  and(3),
  or(4),
  not(5),
  abs(9),
  add(10),
  sub(11),
  div(12),
  neg(14),
  eq(15),
  drop(18),
  put(20),
  get(21),
  ifelse(22),
  random(23),
  mul(24),
  sqrt(26),
  dup(27),
  exch(28),
  stackIndex(29),
  roll(30),
  hflex(34),
  flex(35),
  hflex1(36),
  flex1(37),
  reserved(-1);

  const _EscapedOperator(this.code);

  final int code;

  static final Map<int, _EscapedOperator> _byCode = Map.unmodifiable({for (final op in values) op.code: op});

  static _EscapedOperator fromByte(int code) => _byCode[code] ?? .reserved;
}
