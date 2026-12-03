import 'dart:typed_data';

/// A bounds-checked view of a font table, with offsets relative to the start of the table.
extension type FontBytes._((ByteData data, String table, int offset) _view) {
  /// Reads [data] as [table], starting at [offset] within that table.
  FontBytes(ByteData data, String table, {int offset = 0}) : this._((data, table, offset));

  /// Reads a file range from a source that supplies just the bytes requested.
  static FontBytes range(ByteData Function(int, int) read, String table, int offset, int length) {
    try {
      final ByteData data = read(offset, length);
      if (data.lengthInBytes == length) return FontBytes(data, table);
    } on RangeError {
      throw FontFormatException(table, 0);
    }
    throw FontFormatException(table, 0);
  }

  /// The length of this view.
  int get lengthInBytes => _view.$1.lengthInBytes;

  int _check(int offset, int length) {
    if (offset < 0 || length < 0 || offset > lengthInBytes - length) {
      throw FontFormatException(_view.$2, _view.$3 + offset);
    }
    return offset;
  }

  /// An unsigned byte at [offset].
  int u8(int offset) => _view.$1.getUint8(_check(offset, 1));

  /// A signed byte at [offset].
  int i8(int offset) => _view.$1.getInt8(_check(offset, 1));

  /// An unsigned big-endian 16-bit integer at [offset].
  int u16(int offset) => _view.$1.getUint16(_check(offset, 2));

  /// A signed big-endian 16-bit integer at [offset].
  int i16(int offset) => _view.$1.getInt16(_check(offset, 2));

  /// An unsigned big-endian 24-bit integer at [offset].
  int u24(int offset) {
    _check(offset, 3);
    return _view.$1.getUint16(offset) << 8 | _view.$1.getUint8(offset + 2);
  }

  /// An unsigned big-endian 32-bit integer at [offset].
  int u32(int offset) => _view.$1.getUint32(_check(offset, 4));

  /// A signed big-endian 32-bit integer at [offset].
  int i32(int offset) => _view.$1.getInt32(_check(offset, 4));

  /// A signed 2.14 fixed-point number at [offset].
  double f2dot14(int offset) => i16(offset) / 16384;

  /// A signed 16.16 fixed-point number at [offset].
  double fixed(int offset) => i32(offset) / 65536;

  /// A four-byte OpenType tag at [offset].
  String tag(int offset) {
    _check(offset, 4);
    return String.fromCharCodes(Uint8List.sublistView(_view.$1, offset, offset + 4));
  }

  /// A view at [offset], through [length] bytes or to the end of this view.
  FontBytes sub(int offset, [int? length]) {
    final int size = length ?? lengthInBytes - offset;
    _check(offset, size);
    return FontBytes(ByteData.sublistView(_view.$1, offset, offset + size), _view.$2, offset: _view.$3 + offset);
  }
}

/// A read outside the bytes available for [table].
final class FontFormatException implements FormatException {
  /// Identifies the table and starting offset of a read outside its bounds.
  const FontFormatException(this.table, this.offset);

  /// The table the read was made against.
  final String table;

  @override
  final int offset;

  @override
  String get message => 'Read outside $table at offset $offset';

  @override
  Object? get source => null;

  @override
  String toString() => 'FontFormatException: $message';
}
