import 'dart:typed_data';

import 'package:design_widgets/src/font_bytes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final FontBytes bytes = FontBytes(ByteData(4)..setUint32(0, 0xFF808080), 'test');
  final List<(String, Object Function(int), int, Object)> accessors = <(String, Object Function(int), int, Object)>[
    ('u8', bytes.u8, 3, 0x80),
    ('i8', bytes.i8, 3, -0x80),
    ('u16', bytes.u16, 2, 0x8080),
    ('i16', bytes.i16, 2, -0x7F80),
    ('u24', bytes.u24, 1, 0x808080),
    ('u32', bytes.u32, 0, 0xFF808080),
    ('i32', bytes.i32, 0, -0x7F7F80),
    ('f2dot14', bytes.f2dot14, 2, -0x7F80 / 16384),
    ('fixed', bytes.fixed, 0, -0x7F7F80 / 65536),
    ('tag', bytes.tag, 0, '\xFF\x80\x80\x80'),
  ];
  for (final (String name, Object Function(int) read, int last, Object value) in accessors) {
    test('$name reads at the last valid offset and rejects the next one', () {
      expect(read(last), value);
      expect(() => read(last + 1), throwsA(_at(last + 1)));
      expect(() => read(-1), throwsA(_at(-1)));
    });
  }

  test('subviews keep the table and report offsets from its start', () {
    expect(bytes.sub(4).lengthInBytes, 0);
    expect(() => bytes.sub(5), throwsA(_at(5)));
    expect(() => bytes.sub(3, 2), throwsA(_at(3)));
    expect(() => bytes.sub(2, -1), throwsA(_at(2)));
    expect(() => bytes.sub(1).sub(1, 1).u16(0), throwsA(_at(2)));
  });
}

Matcher _at(int offset) => isA<FormatException>()
    .having((FormatException error) => error.offset, 'offset', offset)
    .having((FormatException error) => error.message, 'message', allOf(contains('test'), contains('$offset')));
