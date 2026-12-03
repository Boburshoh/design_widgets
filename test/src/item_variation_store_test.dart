import 'dart:typed_data';

import 'package:design_widgets/src/font_bytes.dart';
import 'package:design_widgets/src/item_variation_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the region weighs advances and blended outlines at and between its bounds and peak', () {
    final ByteData data = ByteData(32)
      ..setUint16(0, 1)
      ..setUint32(2, 12)
      ..setUint16(6, 1)
      ..setUint32(8, 22)
      ..setUint16(12, 1)
      ..setUint16(14, 1)
      ..setInt16(16, 0x1000)
      ..setInt16(18, 0x2000)
      ..setInt16(20, 0x3000)
      ..setUint16(22, 1)
      ..setUint16(24, 1)
      ..setUint16(26, 1)
      ..setInt16(30, 20);
    final ItemVariationStore store = ItemVariationStore(FontBytes(data, 'HVAR'));
    for (final (double at, double weight) in <(double, double)>[
      (0.125, 0),
      (0.25, 0),
      (0.375, 0.5),
      (0.5, 1),
      (0.625, 0.5),
      (0.75, 0),
      (0.875, 0),
    ]) {
      expect(store.scalars(0, <double>[at]), <double>[weight], reason: 'axis at $at');
      expect(store.delta(0, 0, <double>[at]), 20 * weight, reason: 'axis at $at');
    }
  });
}
