import 'dart:math' as math;
import 'dart:typed_data';

import 'font_bytes.dart';
import 'item_variation_store.dart';
import 'variable_font_axes.dart';

/// A variable font's axes, how its `avar` bends them, and its glyphs' `gvar` deltas.
final class GlyphVariations {
  GlyphVariations._(this.axes, this._avar, this._gvar, this._hvar);

  /// [fvar]'s axes with [avar]'s maps, [gvar]'s outline deltas and [hvar]'s advance deltas; null without axes or
  /// outline deltas.
  static GlyphVariations? read(FontBytes? fvar, FontBytes? avar, FontBytes? gvar, [FontBytes? hvar]) {
    if (fvar == null || gvar == null) return null;
    final List<FontAxis> axes = readAxes(fvar);
    if (axes.isEmpty) return null;
    return GlyphVariations._(axes, avar == null ? null : _segments(avar, axes.length), gvar, hvar);
  }

  /// [fvar]'s axes, in its order.
  static List<FontAxis> readAxes(FontBytes fvar) {
    final int axesAt = fvar.u16(4), count = fvar.u16(8), size = fvar.u16(10);
    return <FontAxis>[
      for (int i = 0; i < count; i++)
        FontAxis(
          FontAxisTag(fvar.tag(axesAt + size * i)),
          fvar.fixed(axesAt + size * i + 4),
          fvar.fixed(axesAt + size * i + 8),
          fvar.fixed(axesAt + size * i + 12),
        ),
    ];
  }

  /// The font's axes, in its order.
  final List<FontAxis> axes;
  final List<List<(double, double)>>? _avar;
  final FontBytes _gvar;
  final FontBytes? _hvar;

  /// How far [glyph]'s advance moves at [coords], in font units, as `HVAR` says; 0 without it.
  double advanceDelta(int glyph, List<double> coords) {
    final FontBytes? h = _hvar;
    if (h == null || coords.every((double c) => c == 0)) return 0;
    final int storeAt = h.u32(4), mapAt = h.u32(8);
    int outer = 0, inner = glyph;
    if (mapAt != 0) {
      final int format = h.u8(mapAt), entry = h.u8(mapAt + 1);
      final int count = format == 0 ? h.u16(mapAt + 2) : h.u32(mapAt + 2);
      final int data = mapAt + (format == 0 ? 4 : 6);
      final int size = ((entry & 0x30) >> 4) + 1, innerBits = (entry & 0x0F) + 1;
      final int at = data + size * math.min(glyph, count - 1);
      int value = 0;
      for (int b = 0; b < size; b++) {
        value = value << 8 | h.u8(at + b);
      }
      outer = value >> innerBits;
      inner = value & ((1 << innerBits) - 1);
    }
    return ItemVariationStore(h.sub(storeAt)).delta(outer, inner, coords);
  }

  /// [coordinates], in the axes' units, as the tables count them; an axis left out sits at its default.
  List<double> normalize(VariableFontAxes coordinates) => <double>[
    for (final (int i, FontAxis axis) in axes.indexed)
      _bend(i, axis.normalize(coordinates[axis.tag] ?? axis.defaultValue)),
  ];

  double _bend(int axis, double v) {
    final List<(double, double)>? map = _avar?[axis];
    if (map == null || map.length < 2) return v;
    for (int k = 1; k < map.length; k++) {
      final (double fromA, double toA) = map[k - 1];
      final (double fromB, double toB) = map[k];
      if (v <= fromB) return fromB == fromA ? toA : toA + (v - fromA) * (toB - toA) / (fromB - fromA);
    }
    return map.last.$2;
  }

  static List<List<(double, double)>> _segments(FontBytes avar, int axisCount) {
    final List<List<(double, double)>> maps = <List<(double, double)>>[];
    int at = 8;
    for (int a = 0; a < axisCount && a < avar.u16(6); a++) {
      final int count = avar.u16(at);
      maps.add(<(double, double)>[
        for (int k = 0; k < count; k++) (avar.f2dot14(at + 2 + 4 * k), avar.f2dot14(at + 4 + 4 * k)),
      ]);
      at += 2 + 4 * count;
    }
    return maps;
  }

  /// How far each of [glyph]'s [points] points moves at [coords]; [points] counts the four phantom points after the
  /// outline's or components'. [xs], [ys] and [contourEnds] are a simple glyph's own points, to infer the moves of
  /// the points a variation leaves out; null for a composite glyph, whose components all move or stay. Null when
  /// nothing moves.
  (Float64List, Float64List)? deltas(
    int glyph,
    int points,
    List<double> coords, {
    Float64List? xs,
    Float64List? ys,
    List<int>? contourEnds,
  }) {
    if (coords.every((double c) => c == 0)) return null;
    final FontBytes g = _gvar;
    final int axisCount = g.u16(4), sharedCount = g.u16(6), sharedAt = g.u32(8);
    final int glyphCount = g.u16(12), flags = g.u16(14), dataAt = g.u32(16);
    if (glyph >= glyphCount || axisCount != coords.length) return null;
    final FontBytes? data = _glyphData(g, glyph, flags, dataAt);
    if (data == null) return null;
    final int countFlags = data.u16(0);
    final int tuples = countFlags & 0x0FFF;
    int serialized = data.u16(2);
    List<int>? sharedPoints;
    if (countFlags & 0x8000 != 0) {
      final (List<int>? read, int after) = _points(data, serialized);
      sharedPoints = read;
      serialized = after;
    }
    final Float64List dx = Float64List(points), dy = Float64List(points);
    bool moved = false;
    int header = 4;
    for (int t = 0; t < tuples; t++) {
      final int size = data.u16(header), index = data.u16(header + 2);
      header += 4;
      final List<double> peak;
      if (index & 0x8000 != 0) {
        peak = <double>[for (int a = 0; a < axisCount; a++) data.f2dot14(header + 2 * a)];
        header += 2 * axisCount;
      } else {
        final int shared = index & 0x0FFF;
        peak = shared >= sharedCount
            ? List<double>.filled(axisCount, 0)
            : <double>[for (int a = 0; a < axisCount; a++) g.f2dot14(sharedAt + 2 * (shared * axisCount + a))];
      }
      List<double>? low, high;
      if (index & 0x4000 != 0) {
        low = <double>[for (int a = 0; a < axisCount; a++) data.f2dot14(header + 2 * a)];
        high = <double>[for (int a = 0; a < axisCount; a++) data.f2dot14(header + 2 * (axisCount + a))];
        header += 4 * axisCount;
      }
      final double scalar = _scalar(coords, peak, low, high);
      int at = serialized;
      serialized += size;
      if (scalar == 0) continue;
      List<int>? which = sharedPoints;
      if (index & 0x2000 != 0) {
        final (List<int>? read, int after) = _points(data, at);
        which = read;
        at = after;
      }
      final int count = which?.length ?? points;
      final (Float64List tx, int afterX) = _deltas(data, at, count);
      final (Float64List ty, _) = _deltas(data, afterX, count);
      final (Float64List ux, Float64List uy) = _scaleTuple(
        tx,
        ty,
        points,
        count,
        which,
        scalar,
        xs: xs,
        ys: ys,
        contourEnds: contourEnds,
      );
      for (int p = 0; p < points; p++) {
        dx[p] += ux[p];
        dy[p] += uy[p];
      }
      moved = true;
    }
    return moved ? (dx, dy) : null;
  }

  static FontBytes? _glyphData(FontBytes g, int glyph, int flags, int dataAt) {
    final bool long = flags & 1 != 0;
    final int start = long ? g.u32(20 + 4 * glyph) : 2 * g.u16(20 + 2 * glyph);
    final int end = long ? g.u32(24 + 4 * glyph) : 2 * g.u16(22 + 2 * glyph);
    return end <= start ? null : g.sub(dataAt + start, end - start);
  }

  static (Float64List, Float64List) _scaleTuple(
    Float64List tx,
    Float64List ty,
    int points,
    int count,
    List<int>? which,
    double scalar, {
    Float64List? xs,
    Float64List? ys,
    List<int>? contourEnds,
  }) {
    // In 16.16 fixed point: the scalar, each delta scaled by it, and the moves inferred from those, each to a
    // 65536th.
    final double fixed = _fixed(scalar);
    final Float64List ux = Float64List(points), uy = Float64List(points);
    if (which == null) {
      for (int p = 0; p < math.min(points, count); p++) {
        ux[p] = _fixed(tx[p] * fixed);
        uy[p] = _fixed(ty[p] * fixed);
      }
    } else {
      final List<bool> touched = List<bool>.filled(points, false);
      for (int k = 0; k < which.length; k++) {
        final int p = which[k];
        if (p >= points) continue;
        ux[p] += _fixed(tx[k] * fixed);
        uy[p] += _fixed(ty[k] * fixed);
        touched[p] = true;
      }
      if (xs != null && ys != null && contourEnds != null) {
        _interpolate(ux, xs, touched, contourEnds);
        _interpolate(uy, ys, touched, contourEnds);
      }
    }
    return (ux, uy);
  }

  static double _fixed(double v) => (v * 65536).roundToDouble() / 65536;

  /// How much of a variation applies at [coords]: within its region, 1 at its peak and falling to 0 at its edges.
  static double _scalar(List<double> coords, List<double> peak, List<double>? low, List<double>? high) {
    double scalar = 1;
    for (int a = 0; a < peak.length; a++) {
      final double p = peak[a], v = coords[a];
      if (p == 0) continue;
      final double start = low?[a] ?? math.min(0, p), end = high?[a] ?? math.max(0, p);
      if (v == p) continue;
      if (v < start || v > end || v == 0 && low == null) return 0;
      scalar *= v < p ? (p == start ? 1 : (v - start) / (p - start)) : (p == end ? 1 : (end - v) / (end - p));
    }
    return scalar;
  }

  /// Packed point numbers at [at]: null for all points; and where the data after them starts.
  static (List<int>?, int) _points(FontBytes data, int at) {
    int count = data.u8(at++);
    if (count == 0) return (null, at);
    if (count & 0x80 != 0) count = (count & 0x7F) << 8 | data.u8(at++);
    final List<int> points = <int>[];
    int point = 0;
    while (points.length < count) {
      final int control = data.u8(at++);
      final bool words = control & 0x80 != 0;
      for (int k = (control & 0x7F) + 1; k > 0 && points.length < count; k--) {
        if (words) {
          point += data.u16(at);
          at += 2;
        } else {
          point += data.u8(at++);
        }
        points.add(point);
      }
    }
    return (points, at);
  }

  /// [count] packed deltas at [at], and where the data after them starts.
  static (Float64List, int) _deltas(FontBytes data, int at, int count) {
    final Float64List out = Float64List(count);
    int k = 0;
    while (k < count) {
      final int control = data.u8(at++);
      final int run = (control & 0x3F) + 1;
      for (int r = 0; r < run && k < count; r++, k++) {
        if (control & 0x80 != 0) {
          out[k] = 0;
        } else if (control & 0x40 != 0) {
          out[k] = data.i16(at).toDouble();
          at += 2;
        } else {
          out[k] = data.i8(at++).toDouble();
        }
      }
    }
    return (out, at);
  }

  /// The moves of the points [touched] leaves out, contour by contour, from the nearest moved points on either side:
  /// shifted with the nearer when outside them, in proportion between them (TrueType's IUP).
  static void _interpolate(Float64List delta, Float64List original, List<bool> touched, List<int> contourEnds) {
    int first = 0;
    for (final int last in contourEnds) {
      final List<int> moved = <int>[
        for (int p = first; p <= last; p++)
          if (touched[p]) p,
      ];
      if (moved.isNotEmpty && moved.length <= last - first) {
        int next(int p) => p == last ? first : p + 1;
        for (int k = 0; k < moved.length; k++) {
          final int a = moved[k], b = moved[(k + 1) % moved.length];
          for (int p = next(a); p != b; p = next(p)) {
            delta[p] = _between(original[p], original[a], original[b], delta[a], delta[b]);
          }
        }
      }
      first = last + 1;
    }
  }

  /// The move of a point at [x] between points at [x1] and [x2] moved [d1] and [d2]: its place between their new
  /// places, by a ratio cut to a 65536th, less [x].
  static double _between(double x, double x1, double x2, double d1, double d2) {
    if (x1 == x2) return d1 == d2 ? d1 : 0;
    final (double lo, double dLo, double hi, double dHi) = x1 < x2 ? (x1, d1, x2, d2) : (x2, d2, x1, d1);
    if (x <= lo) return dLo;
    if (x >= hi) return dHi;
    final double scale = _fixed((hi + dHi - lo - dLo) / (hi - lo));
    return lo + dLo + _fixed((x - lo) * scale) - x;
  }
}
