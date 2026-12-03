import 'font_bytes.dart';

/// An item variation store for glyph advances and blended outlines.
final class ItemVariationStore {
  /// Uses the variation store in [data].
  const ItemVariationStore(this._data);

  final FontBytes _data;

  (FontBytes, FontBytes)? _parts(int outer) {
    if (outer >= _data.u16(6)) return null;
    return (_data.sub(_data.u32(2)), _data.sub(_data.u32(8 + 4 * outer)));
  }

  /// The delta of item [inner] in variation data [outer] at [coords].
  double delta(int outer, int inner, List<double> coords) {
    final (FontBytes, FontBytes)? parts = _parts(outer);
    if (parts == null) return 0;
    final (FontBytes regions, FontBytes data) = parts;
    final int items = data.u16(0), wordFlags = data.u16(2), regionIndexes = data.u16(4);
    if (inner >= items) return 0;
    final bool long = wordFlags & 0x8000 != 0;
    final int words = wordFlags & 0x7FFF;
    final int rowSize = long ? 4 * words + 2 * (regionIndexes - words) : 2 * words + (regionIndexes - words);
    int at = 6 + 2 * regionIndexes + rowSize * inner;
    double delta = 0;
    for (int r = 0; r < regionIndexes; r++) {
      final int value;
      if (r < words) {
        value = long ? data.i32(at) : data.i16(at);
        at += long ? 4 : 2;
      } else {
        value = long ? data.i16(at) : data.i8(at);
        at += long ? 2 : 1;
      }
      if (value != 0) delta += _regionScalar(regions, data.u16(6 + 2 * r), coords) * value;
    }
    return delta;
  }

  /// Each region's weight in variation data [outer] at [coords], in the order used by CFF2's blend.
  List<double> scalars(int outer, List<double> coords) {
    final (FontBytes, FontBytes)? parts = _parts(outer);
    if (parts == null) return const <double>[];
    final (FontBytes regions, FontBytes data) = parts;
    final bool atDefault = coords.every((double c) => c == 0);
    return <double>[
      for (int r = 0; r < data.u16(4); r++) atDefault ? 0 : _regionScalar(regions, data.u16(6 + 2 * r), coords),
    ];
  }

  static double _regionScalar(FontBytes regions, int region, List<double> coords) {
    final int axisCount = regions.u16(0);
    if (region >= regions.u16(2)) return 0;
    double scalar = 1;
    for (int a = 0; a < axisCount && scalar != 0; a++) {
      final int axis = 4 + 6 * (region * axisCount + a);
      final double start = regions.f2dot14(axis), peak = regions.f2dot14(axis + 2);
      final double end = regions.f2dot14(axis + 4), v = a < coords.length ? coords[a] : 0;
      if (peak == 0 || v == peak) continue;
      if (start > peak || peak > end || start < 0 && end > 0) continue;
      if (v <= start || v >= end) {
        scalar = 0;
      } else {
        scalar *= v < peak ? (v - start) / (peak - start) : (end - v) / (end - peak);
      }
    }
    return scalar;
  }
}
