import 'dart:typed_data';

import 'font_bytes.dart';
import 'glyph_outline_source.dart';
import 'glyph_variations.dart';
import 'outline_sink.dart';

/// The outlines in a TrueType face's glyf table, at one position on its axes.
final class GlyfOutlines implements GlyphOutlineSource {
  /// Uses the glyph data and offsets of the face and its selected axis coordinates.
  GlyfOutlines(this._glyf, this._loca, this._longOffsets, this._glyphCount, this._variations, this._coords);

  final FontBytes _glyf;
  final FontBytes _loca;
  final bool _longOffsets;
  final int _glyphCount;
  final GlyphVariations? _variations;
  final List<double> _coords;

  (int, int) _range(int glyph) {
    if (glyph < 0 || glyph >= _glyphCount) return (0, 0);
    return _longOffsets
        ? (_loca.u32(4 * glyph), _loca.u32(4 * glyph + 4))
        : (2 * _loca.u16(2 * glyph), 2 * _loca.u16(2 * glyph + 2));
  }

  @override
  void write(int glyph, OutlineSink sink) => _emit(glyph, 0, sink);

  void _emit(int glyph, int depth, OutlineSink path, [_ComponentTransform? transform]) {
    final (int start, int end) = _range(glyph);
    if (end <= start || depth > 8) return;
    final FontBytes data = _glyf.sub(start, end - start);
    final int contours = data.i16(0);
    if (contours >= 0) {
      _simple(glyph, data, contours, path, transform);
    } else {
      _composite(glyph, data, path, depth, transform);
    }
  }

  /// A simple glyph's contours: on-curve points joined by lines, or by quadratic curves through the off-curve points
  /// between them, with an on-curve point implied halfway between two off-curve ones.
  void _simple(int glyph, FontBytes data, int contours, OutlineSink path, _ComponentTransform? transform) {
    if (contours == 0) return;
    final List<int> ends = <int>[for (int i = 0; i < contours; i++) data.u16(10 + 2 * i)];
    final int points = ends.last + 1;
    int at = 10 + 2 * contours;
    at += 2 + data.u16(at);
    final Uint8List flags = Uint8List(points);
    for (int i = 0; i < points;) {
      final int flag = data.u8(at++);
      flags[i++] = flag;
      if (flag & 8 != 0) {
        for (int repeat = data.u8(at++); repeat > 0 && i < points; repeat--) {
          flags[i++] = flag;
        }
      }
    }
    final Float64List xs = Float64List(points), ys = Float64List(points);
    int value = 0;
    for (int i = 0; i < points; i++) {
      final int flag = flags[i];
      if (flag & 2 != 0) {
        final int d = data.u8(at++);
        value += flag & 16 != 0 ? d : -d;
      } else if (flag & 16 == 0) {
        value += data.i16(at);
        at += 2;
      }
      xs[i] = value.toDouble();
    }
    value = 0;
    for (int i = 0; i < points; i++) {
      final int flag = flags[i];
      if (flag & 4 != 0) {
        final int d = data.u8(at++);
        value += flag & 32 != 0 ? d : -d;
      } else if (flag & 32 == 0) {
        value += data.i16(at);
        at += 2;
      }
      ys[i] = value.toDouble();
    }
    // A variable font moves the points; the four after them place the glyph, unused here.
    if (_variations?.deltas(glyph, points + 4, _coords, xs: xs, ys: ys, contourEnds: ends) case (
      final Float64List dx,
      final Float64List dy,
    )) {
      // Moved points are rounded to whole units.
      for (int i = 0; i < points; i++) {
        xs[i] = _whole(xs[i] + dx[i]);
        ys[i] = _whole(ys[i] + dy[i]);
      }
    }
    if (transform != null) {
      // Implied quadratic points are rounded in the parent glyph's coordinates.
      for (int i = 0; i < points; i++) {
        final double x = xs[i], y = ys[i];
        xs[i] = transform.xx * x + transform.xy * y + transform.dx;
        ys[i] = transform.yx * x + transform.yy * y + transform.dy;
      }
    }
    int first = 0;
    for (final int last in ends) {
      _contour(path, flags, xs, ys, first, last);
      first = last + 1;
    }
  }

  static void _contour(OutlineSink path, Uint8List flags, Float64List xs, Float64List ys, int first, int last) {
    final int count = last - first + 1;
    if (count <= 0) return;
    bool on(int i) => flags[first + i % count] & 1 != 0;
    double x(int i) => xs[first + i % count];
    double y(int i) => ys[first + i % count];
    int start = 0;
    while (start < count && !on(start)) {
      start++;
    }
    final bool allOff = start == count;
    // With no point on the curve, it starts halfway between the last and the first.
    final double sx = allOff ? _mid(x(count - 1), x(0)) : x(start);
    final double sy = allOff ? _mid(y(count - 1), y(0)) : y(start);
    path.moveTo(sx, sy);
    double? cx, cy;
    for (int k = allOff ? 0 : 1; k <= count; k++) {
      final bool closing = k == count;
      final int i = (allOff ? 0 : start) + k;
      final double px = closing ? sx : x(i), py = closing ? sy : y(i);
      if (closing || on(i)) {
        if (cx == null) {
          path.lineTo(px, py);
        } else {
          path.quadTo(cx, cy!, px, py);
          cx = cy = null;
        }
      } else {
        if (cx != null) path.quadTo(cx, cy!, _mid(cx, px), _mid(cy, py));
        cx = px;
        cy = py;
      }
    }
    path.close();
  }

  /// [v] rounded to a whole unit as a varied point is: halves up (416.5 to 417, -7.5 to -7).
  static double _whole(double v) => (v + 0.5).floorToDouble();

  /// The on-curve point implied between two off-curve ones: halfway, cut to a whole unit towards 0 between whole-unit
  /// points, as an integer halving does in TrueType rasterizers.
  static double _mid(double a, double b) {
    final double m = (a + b) / 2;
    return a == a.roundToDouble() && b == b.roundToDouble() ? m.truncateToDouble() : m;
  }

  /// A composite glyph: other glyphs, each moved and scaled; a variable font moves each one's offset.
  void _composite(int glyph, FontBytes data, OutlineSink path, int depth, _ComponentTransform? transform) {
    final List<(int, _ComponentTransform)> parts = <(int, _ComponentTransform)>[];
    int at = 10;
    while (true) {
      final int flags = data.u16(at);
      final int component = data.u16(at + 2);
      if (flags & 2 == 0) throw UnsupportedError('composite glyph placed by matching points');
      at += 4;
      double dx, dy;
      if (flags & 1 != 0) {
        dx = data.i16(at).toDouble();
        dy = data.i16(at + 2).toDouble();
        at += 4;
      } else {
        dx = data.i8(at).toDouble();
        dy = data.i8(at + 1).toDouble();
        at += 2;
      }
      double a = 1, b = 0, c = 0, d = 1;
      if (flags & 8 != 0) {
        a = d = data.f2dot14(at);
        at += 2;
      } else if (flags & 0x40 != 0) {
        a = data.f2dot14(at);
        d = data.f2dot14(at + 2);
        at += 4;
      } else if (flags & 0x80 != 0) {
        a = data.f2dot14(at);
        b = data.f2dot14(at + 2);
        c = data.f2dot14(at + 4);
        d = data.f2dot14(at + 6);
        at += 8;
      }
      parts.add((component, _ComponentTransform(a, b, c, d, dx, dy)));
      if (flags & 0x20 == 0) break;
    }
    final (Float64List, Float64List)? moves = _variations?.deltas(glyph, parts.length + 4, _coords);
    for (final (int i, (int glyph, _ComponentTransform component)) in parts.indexed) {
      final _ComponentTransform local = moves == null
          ? component
          : _ComponentTransform(
              component.xx,
              component.yx,
              component.xy,
              component.yy,
              _whole(component.dx + moves.$1[i]),
              _whole(component.dy + moves.$2[i]),
            );
      _emit(glyph, depth + 1, path, transform == null ? local : transform.withComponent(local));
    }
  }
}

/// Maps a composite glyph's component onto the outer glyph's coordinate system.
final class _ComponentTransform {
  const _ComponentTransform(this.xx, this.yx, this.xy, this.yy, this.dx, this.dy);

  final double xx, yx, xy, yy, dx, dy;

  _ComponentTransform withComponent(_ComponentTransform component) => _ComponentTransform(
    xx * component.xx + xy * component.yx,
    yx * component.xx + yy * component.yx,
    xx * component.xy + xy * component.yy,
    yx * component.xy + yy * component.yy,
    xx * component.dx + xy * component.dy + dx,
    yx * component.dx + yy * component.dy + dy,
  );
}
