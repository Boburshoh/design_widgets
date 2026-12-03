import 'dart:typed_data' show Float32List;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show immutable;

import 'dart_literal.dart';

/// A color and its opacity: a 6-digit hex value, or finer channels that lie between two hex levels.
@immutable
final class HexColor {
  /// Creates a color from a `0xRRGGBB` [hex] value and an [opacity] percent.
  const HexColor(int hex, {this.opacity = 100})
    : _hex = hex,
      _r = null,
      _g = null,
      _b = null,
      assert(hex >= 0 && hex <= 0xFFFFFF, 'hex must be a 6-digit RRGGBB value'),
      assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// Creates a color from `RGB` channels, each from `0` to `1`, and an [opacity] percent: `0.85` lies between the hex
  /// levels `D8` and `D9`.
  const HexColor.fractions(double r, double g, double b, {this.opacity = 100})
    : _hex = null,
      _r = r,
      _g = g,
      _b = b,
      assert(r >= 0 && r <= 1 && g >= 0 && g <= 1 && b >= 0 && b <= 1, 'r, g and b must be 0–1'),
      assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The color's alpha becomes [opacity].
  HexColor.fromColor(Color color) : this.fractions(color.r, color.g, color.b, opacity: color.a * 100);

  final int? _hex;
  final double? _r, _g, _b;

  /// The opacity, in percent from `0` to `100`.
  final double opacity;

  /// The red channel, from `0` to `1`.
  double get r => _r ?? ((_hex! >> 16) & 0xFF) / 255;

  /// The green channel, from `0` to `1`.
  double get g => _g ?? ((_hex! >> 8) & 0xFF) / 255;

  /// The blue channel, from `0` to `1`.
  double get b => _b ?? (_hex! & 0xFF) / 255;

  /// The color as `0xRRGGBB`, each channel at its nearest hex level.
  int get hex {
    final int? packed = _hex;
    if (packed != null) return packed;
    final Float32List channel32 = Float32List(1);
    int level(double channel) => ((channel32..[0] = channel)[0] * 255).round().clamp(0, 255);
    return level(r) << 16 | level(g) << 8 | level(b);
  }

  /// This color as Flutter draws it, with [opacity] as its alpha, at its nearest hex level rather than its finer
  /// channels. Flutter's renderer works in hex levels at its own steps anyway, and drawn from levels first, colors come
  /// out closer to their exports than drawn from the finer color.
  Color toColor() => Color(0xFF000000 | hex).withValues(alpha: opacity / 100);

  /// [hex] as six upper-case digits, such as `3B5BDB`.
  String get hexString => hex.toRadixString(16).padLeft(6, '0').toUpperCase();

  /// This color with a replacement [hex] value, [opacity], or both.
  ///
  /// Leaving [hex] out preserves the exact color channels.
  HexColor copyWith({int? hex, double? opacity}) {
    final int? replacement = hex ?? _hex;
    final double alpha = opacity ?? this.opacity;
    if (replacement != null) return HexColor(replacement, opacity: alpha);
    return HexColor.fractions(r, g, b, opacity: alpha);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HexColor && other.r == r && other.g == g && other.b == b && other.opacity == opacity;

  @override
  int get hashCode => Object.hash(r, g, b, opacity);

  @override
  String toString() {
    final String alpha = opacity == 100 ? '' : ', opacity: ${dartLiteral(opacity)}';
    if (_hex != null || this == HexColor(hex, opacity: opacity)) return 'HexColor(0x$hexString$alpha)';
    return 'HexColor.fractions(${dartLiteral(r)}, ${dartLiteral(g)}, ${dartLiteral(b)}$alpha)';
  }
}
