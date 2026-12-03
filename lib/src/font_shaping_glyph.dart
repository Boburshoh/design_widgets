import 'font_indic_data.dart';

/// A mutable glyph in an OpenType shaping buffer.
final class ShapingGlyph {
  /// Creates a glyph at the UTF-16 index of its source character.
  ShapingGlyph(this.glyph, this.cluster, {this.code = 0, this.category = .other, this.position = .end});

  /// The glyph ID, which changes when a substitution matches.
  int glyph;

  /// The lowest source index this glyph represents after clustering.
  int cluster;

  /// The source code point before substitution.
  final int code;

  /// The character's role in the syllable grammar.
  IndicCategory category;

  /// The working visual position in a syllable.
  IndicPosition position;

  /// The syllable containing this glyph, or null outside syllabic shaping.
  int? syllable;

  /// The source range whose syllable must stay on one line.
  (int, int)? syllableSource;

  /// Whether the syllable's grammar found a tail without a base.
  bool brokenSyllable = false;

  /// Whether this glyph is in a syllable that undergoes Indic reordering.
  bool reorders = false;

  /// The selective substitution features that can apply to this glyph.
  int mask = 0;

  /// Whether any substitution selected this glyph.
  bool substituted = false;

  /// The source and zero-based part of a multiple substitution, or null for other glyphs.
  (ShapingGlyph, int)? multiplePart;

  /// Whether a multiple substitution produced this glyph.
  bool get multiplied => multiplePart != null;

  /// A format character kept through syllable matching before being removed from the output.
  bool ignorableFormat = false;

  /// Whether a normalized combining grapheme joiner must block font lookups. Null for other glyphs.
  bool? graphemeJoinerBlocks;

  /// The individual source clusters represented by a substituted ligature.
  List<int>? components;

  /// The number of original glyph components in a ligature base.
  int ligatureComponents = 0;

  /// The ligature and one-based component for a glyph skipped while forming it.
  ({ShapingGlyph base, int component})? ligatureMark;

  /// Whether a ligature lookup formed this glyph.
  bool get ligated => components != null;

  /// Whether this glyph still represents a join control.
  bool get isJoinControl => !substituted && (category == .joiner || category == .nonJoiner);

  /// A format character whose glyph can leave the buffer if no lookup consumed it.
  bool get isDefaultIgnorable => isJoinControl || !substituted && (ignorableFormat || code == 0x17B4 || code == 0x17B5);

  /// Gives a multiple substitution the source glyph's shaping state.
  ShapingGlyph withGlyph(int id, int part) =>
      ShapingGlyph(id, cluster, code: code, category: category, position: position)
        ..syllable = syllable
        ..syllableSource = syllableSource
        ..brokenSyllable = brokenSyllable
        ..reorders = reorders
        ..substituted = true
        ..graphemeJoinerBlocks = graphemeJoinerBlocks
        ..multiplePart = (this, part)
        ..components = components
        ..ligatureMark = ligatureMark
        ..mask = mask;
}

/// Gives the reordered range and its adjoining cluster members its lowest source cluster.
void mergeGlyphClusters(List<ShapingGlyph> buffer, int start, int end) {
  if (end - start < 2) return;
  int cluster = buffer[start].cluster;
  for (int i = start + 1; i < end; i++) {
    if (buffer[i].cluster < cluster) cluster = buffer[i].cluster;
  }
  if (buffer[end - 1].cluster != cluster) {
    while (end < buffer.length && buffer[end].cluster == buffer[end - 1].cluster) {
      end++;
    }
  }
  if (buffer[start].cluster != cluster) {
    while (start > 0 && buffer[start - 1].cluster == buffer[start].cluster) {
      start--;
    }
  }
  for (int i = start; i < end; i++) {
    buffer[i].cluster = cluster;
  }
}
