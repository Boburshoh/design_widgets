import 'package:flutter/foundation.dart' show immutable;

import 'hex_color.dart';
import 'typography.dart';

/// The resolved [UnderlineDetails] for a text run, with [color] null for the letters' fill.
@immutable
final class TextUnderline {
  /// An underline of the given details.
  const TextUnderline({
    required this.style,
    required this.thickness,
    required this.offset,
    required this.skipInk,
    this.color,
  });

  /// Resolves the [details] of a whole text, using defaults for omitted fields.
  TextUnderline.of(UnderlineDetails? details)
    : style = details?.style ?? UnderlineDetails.defaultStyle,
      thickness = details?.thickness ?? UnderlineDetails.defaultThickness,
      offset = details?.offset ?? UnderlineDetails.defaultOffset,
      skipInk = details?.skipInk ?? UnderlineDetails.defaultSkipInk,
      color = (details?.color ?? UnderlineDetails.defaultColor).color;

  /// How it's drawn: a band, dots or a wave.
  final UnderlineStyle style;

  /// How thick it is.
  final UnderlineLength thickness;

  /// How far below the baseline its top lies.
  final UnderlineLength offset;

  /// Whether it breaks where a letter reaches down through it.
  final bool skipInk;

  /// Its own color; null for the letters' fill.
  final HexColor? color;

  /// This underline with the details [own] sets over it.
  TextUnderline under(UnderlineDetails? own) => TextUnderline(
    style: own?.style ?? style,
    thickness: own?.thickness ?? thickness,
    offset: own?.offset ?? offset,
    skipInk: own?.skipInk ?? skipInk,
    color: switch (own?.color) {
      null => color,
      final UnderlineColor set => set.color,
    },
  );

  /// Scales explicitly pixel-sized lengths. Percent and automatic lengths use the scaled font size.
  TextUnderline scaledBy(double factor) {
    if (factor == 1) return this;
    UnderlineLength scale(UnderlineLength length) => switch (length) {
      PixelUnderlineLength(:final double value) => UnderlineLength.pixels(value * factor),
      _ => length,
    };
    return TextUnderline(
      style: style,
      thickness: scale(thickness),
      offset: scale(offset),
      skipInk: skipInk,
      color: color,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextUnderline &&
          style == other.style &&
          thickness == other.thickness &&
          offset == other.offset &&
          skipInk == other.skipInk &&
          color == other.color;

  @override
  int get hashCode => Object.hash(style, thickness, offset, skipInk, color);
}
