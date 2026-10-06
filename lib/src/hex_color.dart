import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show immutable;

/// A 6-digit hex value plus an opacity percentage.
@immutable
final class HexColor {
  /// Creates a color from a `0xRRGGBB` [hex] value and an [opacity] percent.
  const HexColor(this.hex, {this.opacity = 100})
    : assert(hex >= 0 && hex <= 0xFFFFFF, 'hex must be a 6-digit RRGGBB value'),
      assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The color's alpha becomes [opacity].
  HexColor.fromColor(Color color) : hex = color.toARGB32() & 0xFFFFFF, opacity = color.a * 100;

  /// The color, as `0xRRGGBB`.
  final int hex;

  /// The opacity, in percent from `0` to `100`.
  final double opacity;

  /// This color as Flutter draws it, with [opacity] as its alpha.
  Color toColor() => Color(0xFF000000 | hex).withValues(alpha: opacity / 100);

  /// [hex] as six upper-case digits, such as `3B5BDB`.
  String get hexString => hex.toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is HexColor && other.hex == hex && other.opacity == opacity;

  @override
  int get hashCode => Object.hash(hex, opacity);

  @override
  String toString() => 'HexColor($hexString, $opacity%)';
}
