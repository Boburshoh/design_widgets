import 'dart:typed_data';

import 'package:design_widgets/src/character_map.dart';
import 'package:design_widgets/src/font_bytes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('format 4 searches delta and glyph array segments', () {
    final ByteData data = ByteData(58)
      ..setUint16(2, 1)
      ..setUint16(4, 3)
      ..setUint16(6, 1)
      ..setUint32(8, 12)
      ..setUint16(12, 4)
      ..setUint16(14, 46)
      ..setUint16(18, 6)
      ..setUint16(26, 0x42)
      ..setUint16(28, 0x46)
      ..setUint16(30, 0xFFFF)
      ..setUint16(34, 0x41)
      ..setUint16(36, 0x44)
      ..setUint16(38, 0xFFFF)
      ..setInt16(40, -62)
      ..setInt16(42, 1)
      ..setInt16(44, 1)
      ..setUint16(48, 4)
      ..setUint16(52, 6)
      ..setUint16(56, 8);
    final CharacterMap map = CharacterMap.read(FontBytes(data, 'cmap'), 10)!;
    expect(
      <int>[
        for (final int c in <int>[0x40, 0x41, 0x42, 0x43, 0x44, 0x45, 0x46, 0x47, 0xFFFF]) map.glyphOf(c),
      ],
      <int>[0, 3, 4, 0, 7, 0, 9, 0, 0],
    );
    expect(map.lettersOf(<int>{3, 7, 9}), <int, List<String>>{
      3: <String>['A'],
      7: <String>['D'],
      9: <String>['F'],
    });
  });

  test('format 12 searches groups and stops at the last glyph', () {
    final ByteData data = ByteData(52)
      ..setUint16(2, 1)
      ..setUint16(4, 3)
      ..setUint16(6, 10)
      ..setUint32(8, 12)
      ..setUint16(12, 12)
      ..setUint32(16, 40)
      ..setUint32(24, 2)
      ..setUint32(28, 0x10000)
      ..setUint32(32, 0x10002)
      ..setUint32(36, 1)
      ..setUint32(40, 0x10006)
      ..setUint32(44, 0x10009)
      ..setUint32(48, 8);
    final CharacterMap map = CharacterMap.read(FontBytes(data, 'cmap'), 10)!;
    expect(
      <int>[
        for (final int c in <int>[0xFFFF, 0x10000, 0x10002, 0x10003, 0x10005, 0x10006, 0x10007, 0x10008, 0x1000A])
          map.glyphOf(c),
      ],
      <int>[0, 1, 3, 0, 0, 8, 9, 0, 0],
    );
    expect(map.lettersOf(<int>{2, 9, 10}), <int, List<String>>{
      2: <String>['\u{10001}'],
      9: <String>['\u{10007}'],
    });
  });
}
