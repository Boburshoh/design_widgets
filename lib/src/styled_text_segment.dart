import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'dart_literal.dart';
import 'fill.dart';
import 'paragraph.dart';
import 'typography.dart';

/// Fields that [StyledTextSegment.copyWith] can clear.
enum StyledTextSegmentField {
  /// The segment's typography overrides.
  typography,

  /// The segment's paragraph overrides.
  paragraph,

  /// The segment's fill override.
  fill,

  /// The segment's link.
  hyperlink,
}

/// A run of a text's characters styled apart from the rest: each property its [typography] and [paragraph] set
/// overrides the text's own for these characters, each left null keeps it. `DesignText.segments` takes them in order.
@immutable
final class StyledTextSegment {
  /// [characters] with the properties given.
  const StyledTextSegment(this.characters, {this.typography, this.paragraph, this.fill, this.hyperlink});

  /// The characters, as the text holds them.
  final String characters;

  /// Their letters' type over the text's: each property set is theirs, each null the text's. A segment's own font
  /// starts from that font's style, not the text's variable font axes.
  final DesignTypography? typography;

  /// The settings of the paragraphs they're in, over the text's: a paragraph takes them from the segment its first
  /// character is in.
  final DesignParagraph? paragraph;

  /// Their fill layers, topmost first, in place of the text's.
  final List<Fill>? fill;

  /// The URL they link to. `DesignText.onLinkTap` enables announcing and tapping the link.
  /// Use [typography] to draw an underline.
  final String? hyperlink;

  /// This segment with the given fields changed. Fields in [clear] lose their override or link.
  StyledTextSegment copyWith({
    String? characters,
    DesignTypography? typography,
    DesignParagraph? paragraph,
    List<Fill>? fill,
    String? hyperlink,
    Set<StyledTextSegmentField> clear = const {},
  }) => StyledTextSegment(
    characters ?? this.characters,
    typography: clear.contains(StyledTextSegmentField.typography) ? null : typography ?? this.typography,
    paragraph: clear.contains(StyledTextSegmentField.paragraph) ? null : paragraph ?? this.paragraph,
    fill: clear.contains(StyledTextSegmentField.fill) ? null : fill ?? this.fill,
    hyperlink: clear.contains(StyledTextSegmentField.hyperlink) ? null : hyperlink ?? this.hyperlink,
  );

  @override
  bool operator ==(Object other) =>
      other is StyledTextSegment &&
      other.characters == characters &&
      other.typography == typography &&
      other.paragraph == paragraph &&
      listEquals(other.fill, fill) &&
      other.hyperlink == hyperlink;

  @override
  int get hashCode =>
      Object.hash(characters, typography, paragraph, fill == null ? null : Object.hashAll(fill!), hyperlink);

  @override
  String toString() => dartConstructor(
    'StyledTextSegment',
    positional: <Object?>[characters],
    named: <String, Object?>{'typography': typography, 'paragraph': paragraph, 'fill': fill, 'hyperlink': hyperlink},
  );
}

/// How a segment contributes to a text's runs.
extension StyledTextSegmentRendering on StyledTextSegment {
  /// Whether it sets nothing of its characters' own style: at most its paragraphs'.
  bool get isPlainCharacters => (typography == null || typography!.isEmpty) && fill == null && hyperlink == null;
}
