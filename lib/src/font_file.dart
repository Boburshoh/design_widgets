import 'dart:typed_data';

/// Reads [length] bytes of a font file from [offset].
typedef FontFileBytes = ByteData Function(int offset, int length);

/// What a font file says about one of its faces: its names and the measures a text layout needs.
final class FontFile {
  const FontFile._({
    required this.index,
    required this.family,
    required this.style,
    required this.weight,
    required this.italic,
    required this.unitsPerEm,
    required this.ascender,
    required this.descender,
    required this.lineGap,
    required this.capHeight,
  });

  /// Every face in [bytes] (one per face of a collection); throws a [FormatException] for a non-TrueType/OpenType file.
  static List<FontFile> read(Uint8List bytes) =>
      readFrom((int offset, int length) => ByteData.sublistView(bytes, offset, offset + length));

  /// As [read], taking only the few bytes it needs from [bytes]: a file's header and name tables, however big.
  static List<FontFile> readFrom(FontFileBytes bytes) {
    try {
      final ByteData header = bytes(0, 12);
      if (header.getUint32(0) != _ttcf) return <FontFile>[_face(bytes, 0, 0)];
      final int count = header.getUint32(8);
      final ByteData offsets = bytes(12, 4 * count);
      return <FontFile>[for (int i = 0; i < count; i++) _face(bytes, offsets.getUint32(4 * i), i)];
    } on RangeError {
      throw const FormatException('not a font file');
    }
  }

  /// The face at [index] of the collection [bytes], as a font file of its own; [bytes] itself when it isn't a
  /// collection.
  static Uint8List extract(Uint8List bytes, int index) {
    final ByteData data = ByteData.sublistView(bytes);
    if (data.getUint32(0) != _ttcf) return bytes;
    final int face = data.getUint32(12 + 4 * index);
    final int count = data.getUint16(face + 4);
    int size = 12 + 16 * count;
    for (int i = 0; i < count; i++) {
      size += (data.getUint32(face + 12 + 16 * i + 12) + 3) & ~3;
    }
    final Uint8List out = Uint8List(size);
    final ByteData put = ByteData.sublistView(out);
    out.setRange(0, 12, bytes, face);
    int at = 12 + 16 * count;
    for (int i = 0; i < count; i++) {
      final int record = face + 12 + 16 * i;
      final int offset = data.getUint32(record + 8);
      final int length = data.getUint32(record + 12);
      out.setRange(12 + 16 * i, 12 + 16 * i + 8, bytes, record);
      put
        ..setUint32(12 + 16 * i + 8, at)
        ..setUint32(12 + 16 * i + 12, length);
      out.setRange(at, at + length, bytes, offset);
      at += (length + 3) & ~3;
    }
    return out;
  }

  /// Its place in a collection; `0` in a font file.
  final int index;

  /// The family, as `Inter`: the typographic family name, else the family name.
  final String family;

  /// The style, as `Black`: the typographic subfamily name, else the subfamily name.
  final String style;

  /// `100`–`1000`, as the file declares it.
  final int weight;

  /// Whether the face is italic.
  final bool italic;

  /// The font units in one em.
  final int unitsPerEm;

  /// How far the font reaches above the baseline, in font units.
  final int ascender;

  /// How far the font reaches below the baseline, in font units; positive.
  final int descender;

  /// The extra space between lines, in font units.
  final int lineGap;

  /// The height of capital letters, in font units.
  final int capHeight;

  static const int _ttcf = 0x74746366;

  static FontFile _face(FontFileBytes bytes, int offset, int index) {
    final ByteData sfnt = bytes(offset, 12);
    final int version = sfnt.getUint32(0);
    if (version != 0x00010000 && version != 0x4F54544F && version != 0x74727565) {
      throw const FormatException('not a font file');
    }
    final int count = sfnt.getUint16(4);
    final ByteData records = bytes(offset + 12, 16 * count);
    final Map<String, (int, int)> tables = <String, (int, int)>{};
    for (int i = 0; i < count; i++) {
      final String tag = String.fromCharCodes(Uint8List.sublistView(records, 16 * i, 16 * i + 4));
      tables[tag] = (records.getUint32(16 * i + 8), records.getUint32(16 * i + 12));
    }
    ByteData? table(String tag) => switch (tables[tag]) {
      (final int at, final int length) => bytes(at, length),
      null => null,
    };
    final ByteData? head = table('head');
    final ByteData? hhea = table('hhea');
    if (head == null || hhea == null) throw const FormatException('the font has no head or hhea table');
    final int unitsPerEm = head.getUint16(18);
    int ascender = hhea.getInt16(4);
    int descender = -hhea.getInt16(6);
    int lineGap = hhea.getInt16(8);
    int weight = 400;
    bool italic = (head.getUint16(44) & 2) != 0;
    // Without a cap height, 70% of the em is where most fonts put it.
    int capHeight = (unitsPerEm * 0.7).round();
    final ByteData? os2 = table('OS/2');
    if (os2 != null) {
      weight = os2.getUint16(4);
      final int selection = os2.getUint16(62);
      italic = (selection & 1) != 0;
      // Bit 7 asks for the typographic measures instead of the hhea ones, as does an empty hhea.
      if ((selection & 0x80) != 0 || ascender == 0 && descender == 0) {
        ascender = os2.getInt16(68);
        descender = -os2.getInt16(70);
        lineGap = os2.getInt16(72);
      }
      if (os2.getUint16(0) >= 2 && os2.lengthInBytes >= 90 && os2.getInt16(88) > 0) capHeight = os2.getInt16(88);
    }
    final ByteData? name = table('name');
    final Map<int, String> names = name == null ? const <int, String>{} : _names(name);
    final String family = names[16] ?? names[1] ?? '';
    final String style = names[17] ?? names[2] ?? 'Regular';
    return FontFile._(
      index: index,
      family: family,
      style: style,
      weight: weight,
      italic: italic,
      unitsPerEm: unitsPerEm,
      ascender: ascender,
      descender: descender,
      lineGap: lineGap,
      capHeight: capHeight,
    );
  }

  /// Family (1, 16) and style (2, 17) names, in English where the file has it.
  static Map<int, String> _names(ByteData data) {
    const int table = 0;
    final int count = data.getUint16(table + 2);
    final int strings = table + data.getUint16(table + 4);
    final Map<int, (int, String)> best = <int, (int, String)>{};
    for (int i = 0; i < count; i++) {
      final int record = table + 6 + 12 * i;
      final int platform = data.getUint16(record);
      final int encoding = data.getUint16(record + 2);
      final int language = data.getUint16(record + 4);
      final int id = data.getUint16(record + 6);
      if (id != 1 && id != 2 && id != 16 && id != 17) continue;
      // Windows US English first, then any Windows, Mac Roman, Unicode.
      final int rank = switch (platform) {
        3 when language == 0x409 => 0,
        3 => 1,
        1 when encoding == 0 => 2,
        0 => 3,
        _ => -1,
      };
      if (rank < 0 || (best[id]?.$1 ?? 4) <= rank) continue;
      final int start = strings + data.getUint16(record + 10);
      final Uint8List raw = Uint8List.sublistView(data, start, start + data.getUint16(record + 8));
      best[id] = (rank, platform == 1 ? String.fromCharCodes(raw) : _utf16(raw));
    }
    return <int, String>{for (final MapEntry<int, (int, String)> e in best.entries) e.key: e.value.$2};
  }

  static String _utf16(Uint8List raw) =>
      String.fromCharCodes(<int>[for (int i = 0; i + 1 < raw.length; i += 2) raw[i] << 8 | raw[i + 1]]);

  @override
  String toString() => 'FontFile($family $style, weight: $weight${italic ? ', italic' : ''})';
}
