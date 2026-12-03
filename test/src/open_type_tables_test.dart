import 'dart:typed_data';

import 'package:design_widgets/src/font_bytes.dart';
import 'package:design_widgets/src/open_type_tables.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a two-table directory and fetches the table contents by range', () {
    final Uint8List bytes = Uint8List(47);
    final ByteData data = ByteData.sublistView(bytes);
    _header(data, 0, 2);
    _record(data, 12, 0x6E616D65, 44, 2); // name
    _record(data, 28, 0x706F7374, 46, 1); // post
    data
      ..setUint16(44, 0xABCD)
      ..setUint8(46, 0xEF);

    final List<(int, int)> requests = <(int, int)>[];
    final FontFace face = FontFace.readFrom((int offset, int length) {
      requests.add((offset, length));
      return ByteData.sublistView(bytes, offset, offset + length);
    }).single;

    expect(face.tables, <String, (int, int)>{'name': (44, 2), 'post': (46, 1)});
    expect(requests, <(int, int)>[(0, 12), (0, 12), (12, 32)]);
    expect(face.table('name')!.u16(0), 0xABCD);
    expect(face.table('post')!.u8(0), 0xEF);
    expect(face.table('cmap'), isNull);
    expect(requests.skip(3), <(int, int)>[(44, 2), (46, 1)]);
  });

  test('finds both directories in a collection', () {
    final Uint8List bytes = Uint8List(78);
    final ByteData data = ByteData.sublistView(bytes)
      ..setUint32(0, 0x74746366)
      ..setUint32(4, 0x00010000)
      ..setUint32(8, 2)
      ..setUint32(12, 20)
      ..setUint32(16, 48)
      ..setUint8(76, 1)
      ..setUint8(77, 2);
    _header(data, 20, 1);
    _header(data, 48, 1);
    _record(data, 32, 0x6E616D65, 76, 1);
    _record(data, 60, 0x6E616D65, 77, 1);

    final List<FontFace> faces = FontFace.readFrom(
      (int offset, int length) => ByteData.sublistView(bytes, offset, offset + length),
    ).toList();
    expect(faces.map((FontFace face) => face.index), <int>[0, 1]);
    expect(faces.every((FontFace face) => face.isCollection), isTrue);
    expect(faces.map((FontFace face) => face.table('name')!.u8(0)), <int>[1, 2]);
    expect(FontFace.read(bytes, index: 1).tables, faces.last.tables);
  });

  test('rejects a table that extends past its file', () {
    final Uint8List bytes = Uint8List(29);
    final ByteData data = ByteData.sublistView(bytes);
    _header(data, 0, 1);
    _record(data, 12, 0x6E616D65, 28, 2);

    final FontFace face = FontFace.read(bytes);
    expect(
      () => face.table('name'),
      throwsA(isA<FontFormatException>().having((FontFormatException error) => error.table, 'table', 'name')),
    );
  });
}

void _header(ByteData data, int offset, int count) {
  data
    ..setUint32(offset, 0x00010000)
    ..setUint16(offset + 4, count);
}

void _record(ByteData data, int at, int tag, int offset, int length) {
  data
    ..setUint32(at, tag)
    ..setUint32(at + 8, offset)
    ..setUint32(at + 12, length);
}
