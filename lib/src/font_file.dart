import 'font_bytes.dart';
import 'font_read_status.dart';
import 'glyph_variations.dart';
import 'open_type_tables.dart';
import 'variable_font_axes.dart';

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
    required this.underlinePosition,
    required this.underlineThickness,
    required this.strikeoutPosition,
    required this.strikeoutSize,
    this.axes = const <FontAxis>[],
    this.instances = const <FontInstance>[],
  });

  /// Reads the metadata for every face in [bytes], fetching only the required ranges.
  static List<FontFile> readFrom(FontFileBytes bytes) {
    try {
      return <FontFile>[for (final FontFace face in FontFace.readFrom(bytes)) read(face)];
    } on RangeError {
      throw const FormatException('not a font file');
    }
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

  /// Where an underline sits, in font units from the baseline, negative below it: the `post` table's.
  final int underlinePosition;

  /// How thick an underline is, in font units.
  final int underlineThickness;

  /// How far above the baseline a strikethrough's top is, in font units: the `OS/2` table's.
  final int strikeoutPosition;

  /// How thick a strikethrough is, in font units.
  final int strikeoutSize;

  /// A variable font's axes; empty for a font of one style.
  final List<FontAxis> axes;

  /// The styles a variable font names, as `Semi Bold`, each at its place on [axes]; its default [style] among them.
  final List<FontInstance> instances;

  /// Reads the names, metrics and axes of [face].
  static FontFile read(FontFace face) {
    final FontBytes? head = face.table('head');
    final FontBytes? hhea = face.table('hhea');
    if (head == null || hhea == null) throw const FormatException('the font has no head or hhea table');
    final int unitsPerEm = head.u16(18);
    if (unitsPerEm == 0) throw const FormatException('zero units per em');
    int ascender = hhea.i16(4);
    int descender = -hhea.i16(6);
    int lineGap = hhea.i16(8);
    int weight = 400;
    bool italic = (head.u16(44) & 2) != 0;
    // Without a cap height, 70% of the em is where most fonts put it.
    int capHeight = (unitsPerEm * 0.7).round();
    final FontBytes? os2 = face.table('OS/2');
    if (os2 != null) {
      weight = os2.u16(4);
      final int selection = os2.u16(62);
      italic = (selection & 1) != 0;
      // Bit 7 asks for the typographic measures instead of the hhea ones, as does an empty hhea.
      if ((selection & 0x80) != 0 || ascender == 0 && descender == 0) {
        ascender = os2.i16(68);
        descender = -os2.i16(70);
        lineGap = os2.i16(72);
      }
      if (os2.u16(0) >= 2 && os2.lengthInBytes >= 90 && os2.i16(88) > 0) capHeight = os2.i16(88);
    }
    // Without them, a line a twentieth of an em thick, a tenth below the baseline or at half the capitals' height.
    final int thickness = (unitsPerEm / 20).round();
    int underlinePosition = -(unitsPerEm / 10).round(), underlineThickness = thickness;
    int strikeoutPosition = (capHeight / 2 + thickness / 2).round(), strikeoutSize = thickness;
    final FontBytes? post = face.table('post');
    if (post != null && post.lengthInBytes >= 12 && post.i16(10) > 0) {
      underlinePosition = post.i16(8);
      underlineThickness = post.i16(10);
    }
    if (os2 != null && os2.lengthInBytes >= 30 && os2.i16(26) > 0) {
      strikeoutSize = os2.i16(26);
      strikeoutPosition = os2.i16(28);
    }
    final FontBytes? fvar = face.table('fvar');
    final List<FontAxis> axes = fvar == null ? const <FontAxis>[] : GlyphVariations.readAxes(fvar);
    final List<(int, VariableFontAxes)> named = fvar == null ? const <(int, VariableFontAxes)>[] : _named(fvar, axes);
    final FontBytes? name = face.table('name');
    final Map<int, String> names = name == null
        ? const <int, String>{}
        : _names(name, <int>{1, 2, 16, 17, for (final (int id, _) in named) id});
    final String family = names[16] ?? names[1] ?? '';
    final String style = names[17] ?? names[2] ?? 'Regular';
    return FontFile._(
      index: face.index,
      family: family,
      style: style,
      weight: weight,
      italic: italic,
      unitsPerEm: unitsPerEm,
      ascender: ascender,
      descender: descender,
      lineGap: lineGap,
      capHeight: capHeight,
      underlinePosition: underlinePosition,
      underlineThickness: underlineThickness,
      strikeoutPosition: strikeoutPosition,
      strikeoutSize: strikeoutSize,
      axes: axes,
      instances: <FontInstance>[
        for (final (int id, VariableFontAxes coordinates) in named)
          if (names[id] case final String instance) FontInstance(instance, coordinates),
      ],
    );
  }

  /// [fvar]'s named instances: each one's name ID and its coordinates by axis tag.
  static List<(int, VariableFontAxes)> _named(FontBytes fvar, List<FontAxis> axes) {
    final int axesAt = fvar.u16(4), axisSize = fvar.u16(10);
    final int count = fvar.u16(12), size = fvar.u16(14);
    final int first = axesAt + axisSize * axes.length;
    return <(int, VariableFontAxes)>[
      for (int i = 0; i < count; i++)
        (
          fvar.u16(first + size * i),
          VariableFontAxes.of(<FontAxisTag, double>{
            for (final (int a, FontAxis axis) in axes.indexed) axis.tag: fvar.fixed(first + size * i + 4 + 4 * a),
          }),
        ),
    ];
  }

  /// The names [ids] name, in English where the file has it: family (1, 16), style (2, 17), and instances' styles.
  static Map<int, String> _names(FontBytes data, Set<int> ids) {
    final int count = data.u16(2);
    final int strings = data.u16(4);
    final Map<int, (int, String)> best = <int, (int, String)>{};
    for (int i = 0; i < count; i++) {
      final int record = 6 + 12 * i;
      final int platform = data.u16(record);
      final int encoding = data.u16(record + 2);
      final int language = data.u16(record + 4);
      final int id = data.u16(record + 6);
      if (!ids.contains(id)) continue;
      // Windows US English first, then any Windows, Mac Roman, Unicode.
      final int rank = switch (platform) {
        3 when language == 0x409 => 0,
        3 => 1,
        1 when encoding == 0 => 2,
        0 => 3,
        _ => -1,
      };
      if (rank < 0 || (best[id]?.$1 ?? 4) <= rank) continue;
      final int start = strings + data.u16(record + 10);
      final FontBytes raw = data.sub(start, data.u16(record + 8));
      best[id] = (rank, platform == 1 ? _singleByte(raw) : _utf16(raw));
    }
    return <int, String>{for (final MapEntry<int, (int, String)> e in best.entries) e.key: e.value.$2};
  }

  static String _singleByte(FontBytes raw) =>
      String.fromCharCodes(<int>[for (int i = 0; i < raw.lengthInBytes; i++) raw.u8(i)]);

  static String _utf16(FontBytes raw) =>
      String.fromCharCodes(<int>[for (int i = 0; i + 1 < raw.lengthInBytes; i += 2) raw.u16(i)]);

  @override
  String toString() => 'FontFile($family $style, weight: $weight${italic ? ', italic' : ''})';
}

/// Reads the face for registration, keeping its name when another table was unreadable.
(FontFile, FontReadStatus) readRegisteredFontFace(FontFace face, String fallbackFamily) {
  final FontReadStatus status = FontReadStatus();
  final FontFile? file = status.read('font metadata', () => FontFile.read(face));
  if (file != null) {
    status.read('maximum profile', () {
      if (face.table('maxp') case final FontBytes profile) {
        // OpenType maxp 1.0 has 13 more fields than the CFF profile's version and glyph count.
        final int minimum = profile.u32(0) == 0x00010000 ? 32 : 6;
        if (profile.lengthInBytes < minimum || profile.u16(4) == 0) {
          throw const FormatException('incomplete maxp table');
        }
      }
    });
    return (file, status);
  }
  final FontReadStatus namesStatus = FontReadStatus();
  final Map<int, String>? names = namesStatus.read<Map<int, String>?>('font names', () {
    final FontBytes? table = face.table('name');
    return table == null ? null : FontFile._names(table, <int>{1, 2, 16, 17});
  });
  return (
    FontFile._(
      index: face.index,
      family: names?[16] ?? names?[1] ?? fallbackFamily,
      style: names?[17] ?? names?[2] ?? 'Regular',
      weight: 400,
      italic: false,
      unitsPerEm: 1000,
      ascender: 800,
      descender: 200,
      lineGap: 0,
      capHeight: 700,
      underlinePosition: -100,
      underlineThickness: 50,
      strikeoutPosition: 375,
      strikeoutSize: 50,
    ),
    status,
  );
}
