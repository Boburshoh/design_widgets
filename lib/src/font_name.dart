import 'package:flutter/foundation.dart' show immutable;

/// A font by the family and style names inside its file, such as `Inter` and `Black`; an app can list its
/// fonts as an enum implementing this.
abstract interface class FontName {
  /// Creates the name of [style] in [family].
  const factory FontName(String family, String style) = _FontName;

  /// The family, as `Inter`.
  String get family;

  /// The style within [family], as `Regular`, `Heavy` or `Black Italic`.
  String get style;
}

@immutable
final class _FontName implements FontName {
  const _FontName(this.family, this.style);

  @override
  final String family;

  @override
  final String style;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FontName && other.family == family && other.style == style;

  @override
  int get hashCode => Object.hash(family, style);

  @override
  String toString() => 'FontName($family, $style)';
}

/// Whether [a] and [b] name the same font, whatever types they are.
bool sameFont(FontName a, FontName b) => a.family == b.family && a.style == b.style;
