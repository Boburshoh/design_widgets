import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';
import 'typography.dart';

/// Fields that [DesignParagraph.copyWith] can clear.
enum DesignParagraphField {
  /// The list style.
  listStyle,

  /// The spacing between list items.
  listSpacing,

  /// The spacing between paragraphs.
  paragraphSpacing,

  /// The first-line indent.
  paragraphIndent,

  /// The nesting level of a list item.
  indentation,

  /// The paragraph's reading direction.
  textDirection,
}

/// How a text's paragraphs are set: list style, list spacing, paragraph spacing, paragraph indent, list level and
/// direction. Hanging punctuation and hanging lists are the whole text's: `DesignText.hangingPunctuation` and
/// `hangingLists`.
///
/// On a `DesignText`, a property left null takes the default it names. On a `StyledTextSegment`, it keeps the text's; a
/// paragraph takes each from the segment its first character is in.
@immutable
final class DesignParagraph {
  /// Paragraph settings with the properties given set.
  const DesignParagraph({
    this.listStyle,
    this.listSpacing,
    this.paragraphSpacing,
    this.paragraphIndent,
    this.indentation,
    this.textDirection,
  }) : assert(listSpacing == null || listSpacing >= 0, 'listSpacing must be >= 0'),
       assert(paragraphSpacing == null || paragraphSpacing >= 0, 'paragraphSpacing must be >= 0'),
       assert(paragraphIndent == null || paragraphIndent >= 0, 'paragraphIndent must be >= 0'),
       assert(indentation == null || indentation >= 1 && indentation <= 5, 'indentation must be 1 to 5');

  /// A new text's list style, none: a `DesignText`'s while its [listStyle] is null.
  static const TextListStyle defaultListStyle = TextListStyle.none;

  /// A new text's list spacing, 0: a `DesignText`'s while its [listSpacing] is null.
  static const double defaultListSpacing = 0;

  /// A new text's paragraph spacing, 0: a `DesignText`'s while its [paragraphSpacing] is null.
  static const double defaultParagraphSpacing = 0;

  /// A new text's paragraph indent, 0: a `DesignText`'s while its [paragraphIndent] is null.
  static const double defaultParagraphIndent = 0;

  /// A new text's list level, 1: a `DesignText`'s while its [indentation] is null.
  static const int defaultIndentation = 1;

  /// A new text's direction, from its letters: a `DesignText`'s while its [textDirection] is null.
  static const ParagraphDirection defaultTextDirection = ParagraphDirection.auto;

  /// Whether each paragraph is a list item: its lines set in, its first marked by a bullet or its number. Default
  /// [defaultListStyle].
  final TextListStyle? listStyle;

  /// The space after a list item followed by another, in logical pixels, in place of [paragraphSpacing]. Default
  /// [defaultListSpacing].
  final double? listSpacing;

  /// The space after each paragraph but the last, in logical pixels: the line after a line break starts this much
  /// lower. Default [defaultParagraphSpacing].
  final double? paragraphSpacing;

  /// How far each paragraph's first line is set in, in logical pixels; a list item's isn't. Default
  /// [defaultParagraphIndent].
  final double? paragraphIndent;

  /// The paragraph's nesting level, from 1 to 5. Default [defaultIndentation].
  final int? indentation;

  /// Which way each paragraph runs: its letters' runs ordered and its list marker placed from that side, its alignment
  /// kept. Drawn, a text runs as its first paragraph does. Default [defaultTextDirection].
  final ParagraphDirection? textDirection;

  /// These settings with the given properties changed. Fields in [clear] return to the default, or to the text's
  /// setting on a segment.
  DesignParagraph copyWith({
    TextListStyle? listStyle,
    double? listSpacing,
    double? paragraphSpacing,
    double? paragraphIndent,
    int? indentation,
    ParagraphDirection? textDirection,
    Set<DesignParagraphField> clear = const {},
  }) => DesignParagraph(
    listStyle: clear.contains(DesignParagraphField.listStyle) ? null : listStyle ?? this.listStyle,
    listSpacing: clear.contains(DesignParagraphField.listSpacing) ? null : listSpacing ?? this.listSpacing,
    paragraphSpacing: clear.contains(DesignParagraphField.paragraphSpacing)
        ? null
        : paragraphSpacing ?? this.paragraphSpacing,
    paragraphIndent: clear.contains(DesignParagraphField.paragraphIndent)
        ? null
        : paragraphIndent ?? this.paragraphIndent,
    indentation: clear.contains(DesignParagraphField.indentation) ? null : indentation ?? this.indentation,
    textDirection: clear.contains(DesignParagraphField.textDirection) ? null : textDirection ?? this.textDirection,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DesignParagraph &&
          other.listStyle == listStyle &&
          other.listSpacing == listSpacing &&
          other.paragraphSpacing == paragraphSpacing &&
          other.paragraphIndent == paragraphIndent &&
          other.indentation == indentation &&
          other.textDirection == textDirection;

  @override
  int get hashCode =>
      Object.hash(listStyle, listSpacing, paragraphSpacing, paragraphIndent, indentation, textDirection);

  @override
  String toString() => dartConstructor(
    'DesignParagraph',
    named: <String, Object?>{
      'listStyle': listStyle,
      'listSpacing': listSpacing,
      'paragraphSpacing': paragraphSpacing,
      'paragraphIndent': paragraphIndent,
      'indentation': indentation,
      'textDirection': textDirection,
    },
  );
}
