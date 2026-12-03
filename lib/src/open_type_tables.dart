import 'dart:typed_data';

import 'cff_outlines.dart';
import 'character_map.dart';
import 'font_bytes.dart';
import 'font_feature_coverage.dart';
import 'opentype_layout.dart';

/// Reads [length] bytes of a font file from [offset].
typedef FontFileBytes = ByteData Function(int offset, int length);

const int _collectionTag = 0x74746366;

/// The directory of one face of a TrueType or OpenType font.
final class FontFace {
  FontFace._(this.bytes, this.index, this.offset, this.isCollection) : _records = fontTables(bytes, offset);

  /// Reads one face of [bytes], choosing the face by [index] in a collection.
  static FontFace read(Uint8List bytes, {int index = 0}) {
    ByteData at(int offset, int length) => ByteData.sublistView(bytes, offset, offset + length);
    final (bool collection, List<int> offsets) = fontFaceOffsets(at);
    return FontFace._(at, index, offsets[index], collection);
  }

  /// Reads each face's directory from [bytes]. The table contents are read when requested.
  static Iterable<FontFace> readFrom(FontFileBytes bytes) sync* {
    final (bool collection, List<int> offsets) = fontFaceOffsets(bytes);
    for (final (int index, int offset) in offsets.indexed) {
      yield FontFace._(bytes, index, offset, collection);
    }
  }

  final List<(String, int, int)> _records;
  final Map<String, FontBytes> _tableData = <String, FontBytes>{};

  late final LayoutTable? _substitutions = _layout('GSUB');
  late final LayoutTable? _positions = _layout('GPOS');
  late final FontFeatureCoverage _coverage = FontFeatureCoverage.read(_layoutTables());
  late final GlyphDefinitions _glyphDefinitions = GlyphDefinitions.read(table('GDEF'));

  LayoutTable? _layout(String tag) {
    final FontBytes? data = table(tag);
    return data == null ? null : LayoutTable(data);
  }

  Iterable<(LayoutTable, bool)> _layoutTables() sync* {
    if (_substitutions case final LayoutTable table) yield (table, false);
    if (_positions case final LayoutTable table) yield (table, true);
  }

  late final (FontBytes?, FontBytes?) _cffTables = (table('CFF '), table('CFF2'));
  late final CffGlyphs? _cffGlyphs = switch (_cffTables) {
    (final FontBytes cff, _) || (null, final FontBytes cff) => CffGlyphs.read(cff),
    (null, null) => null,
  };

  late final CharacterMap? _characterMap = _readCharacterMap();

  CharacterMap? _readCharacterMap() {
    final FontBytes? cmap = table('cmap'), maxp = table('maxp');
    return cmap == null || maxp == null ? null : CharacterMap.read(cmap, maxp.u16(4));
  }

  /// A ranged reader for the source file, using absolute file offsets.
  final FontFileBytes bytes;

  /// The face's index in its file.
  final int index;

  /// The file offset of the face's header.
  final int offset;

  /// Whether the face is stored in a collection.
  final bool isCollection;

  /// The tables by tag, with their offsets from the start of the file and their lengths.
  late final Map<String, (int, int)> tables = Map<String, (int, int)>.unmodifiable(<String, (int, int)>{
    for (final (String tag, int offset, int length) in _records) tag: (offset, length),
  });

  /// Packs this face of [file] into a standalone font file.
  ///
  /// Set [adjustChecksum] to false to keep the original `head` checksum adjustment.
  Uint8List standalone(Uint8List file, {bool adjustChecksum = true}) => _standaloneFontFace(file, this, adjustChecksum);
}

/// Reads table data for the package's font readers.
extension FontFaceReading on FontFace {
  /// The Unicode character map, read once for all of the face's variants.
  CharacterMap? get characterMap => _characterMap;

  /// The face's shared glyph substitution table.
  LayoutTable? get substitutions => _substitutions;

  /// The face's shared glyph positioning table.
  LayoutTable? get positions {
    try {
      return _positions;
    } on FontFormatException {
      return null;
    }
  }

  /// The face's shared glyph classes and mark sets.
  GlyphDefinitions get glyphDefinitions => _glyphDefinitions;

  /// The face's shared substitution and positioning coverage.
  FontFeatureCoverage get featureCoverage => _coverage;

  /// Whether the face contains a CFF2 table.
  bool get hasCff2 => _cffTables.$2 != null;

  /// The face's shared CFF indexes at the selected [coords] when it uses CFF2.
  CffGlyphs? cffGlyphsAt(List<double> coords) => _cffTables.$1 == null ? _cffGlyphs?.at(coords) : _cffGlyphs;

  /// The bytes of [tag], or null when this face has no such table.
  FontBytes? table(String tag) => switch (tables[tag]) {
    (final int start, final int length) => _tableData[tag] ??= FontBytes.range(bytes, tag, start, length),
    null => null,
  };
}

/// Reads whether [bytes] is a collection and the file offset of each of its faces.
(bool, List<int>) fontFaceOffsets(FontFileBytes bytes) {
  final FontBytes header = FontBytes.range(bytes, 'font header', 0, 12);
  if (header.u32(0) != _collectionTag) return (false, const <int>[0]);
  final int count = header.u32(8);
  final FontBytes offsets = FontBytes.range(bytes, 'collection offsets', 12, 4 * count);
  return (true, <int>[for (int i = 0; i < count; i++) offsets.u32(4 * i)]);
}

/// Reads the directory entries of the face at [face] in file order.
List<(String, int, int)> fontTables(FontFileBytes bytes, int face) {
  final FontBytes sfnt = FontBytes.range(bytes, 'face header', face, 12);
  final int version = sfnt.u32(0);
  if (version != 0x00010000 && version != 0x4F54544F && version != 0x74727565) {
    throw const FormatException('not a font file');
  }
  final int count = sfnt.u16(4);
  final FontBytes records = FontBytes.range(bytes, 'table directory', face + 12, 16 * count);
  return <(String, int, int)>[
    for (int i = 0; i < count; i++) (records.tag(16 * i), records.u32(16 * i + 8), records.u32(16 * i + 12)),
  ];
}

Uint8List _standaloneFontFace(Uint8List bytes, FontFace face, bool adjustChecksum) {
  final int count = face._records.length;
  final int header = 12 + 16 * count;
  int padded(int length) => (length + 3) & ~3;
  int length = header;
  for (final (_, int at, int size) in face._records) {
    if (at + size > bytes.length) throw const FormatException('collection table extends past the file');
    length += padded(size);
  }
  if (length > bytes.length + header + 3 * count) {
    throw const FormatException('collection face exceeds the file size');
  }
  final Uint8List result = Uint8List(length)..setRange(0, header, bytes, face.offset);
  final ByteData data = ByteData.sublistView(result);
  final FontBytes standalone = FontBytes(data, 'standalone face');
  int offset = header;
  int? adjustment;
  for (final (int i, (String tag, int at, int size)) in face._records.indexed) {
    final int record = 12 + i * 16;
    data.setUint32(record + 8, offset);
    result.setRange(offset, offset + size, bytes, at);
    if (tag == 'head' && size >= 12) adjustment = offset + 8;
    offset += padded(size);
  }
  if (adjustChecksum && adjustment != null) {
    data.setUint32(adjustment, 0);
    int sum = 0;
    for (int i = 0; i < length; i += 4) {
      sum = (sum + standalone.u32(i)) & 0xFFFFFFFF;
    }
    data.setUint32(adjustment, (0xB1B0AFBA - sum) & 0xFFFFFFFF);
  }
  return result;
}
