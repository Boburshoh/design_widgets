import 'package:flutter/foundation.dart' show immutable, mapEquals;

import 'dart_literal.dart';

/// A variable font's axis, by the four-letter tag the font gives it: the registered ones by name, any other as the font
/// tags it, as Roboto Flex's grade: `FontAxisTag('GRAD')`.
extension type const FontAxisTag(
  /// The axis's four-letter tag, such as `wght`.
  String value,
) {
  /// Weight, `wght`: from thin to black, 400 regular.
  static const FontAxisTag weight = FontAxisTag('wght');

  /// Width, `wdth`: a percent of the normal width, 100 normal.
  static const FontAxisTag width = FontAxisTag('wdth');

  /// Slant, `slnt`: degrees leaning, negative to the right, 0 upright.
  static const FontAxisTag slant = FontAxisTag('slnt');

  /// Italic, `ital`: 0 roman to 1 italic.
  static const FontAxisTag italic = FontAxisTag('ital');

  /// Optical size, `opsz`: the size in points the letters are drawn for.
  static const FontAxisTag opticalSize = FontAxisTag('opsz');
}

/// Registered axes that [VariableFontAxes.copyWith] can clear.
enum VariableFontAxesField {
  /// The weight axis.
  weight,

  /// The width axis.
  width,

  /// The slant axis.
  slant,

  /// The italic axis.
  italic,

  /// The optical size axis.
  opticalSize,
}

/// Where a variable font is drawn on its axes, each in its own units. The registered axes by their names,
/// `VariableFontAxes(weight: 550, slant: -5)`. A font's own axes go in [custom] by tag.
/// An axis left out keeps its place, with automatic [opticalSize] for text.
@immutable
final class VariableFontAxes {
  /// Each axis given at its value; the others where the font's style puts them.
  const VariableFontAxes({this.weight, this.width, this.slant, this.italic, this.opticalSize, this.custom = const {}});

  /// Each axis in [values] at its value, the registered ones by their names.
  factory VariableFontAxes.of(Map<FontAxisTag, double> values) => VariableFontAxes(
    weight: values[FontAxisTag.weight],
    width: values[FontAxisTag.width],
    slant: values[FontAxisTag.slant],
    italic: values[FontAxisTag.italic],
    opticalSize: values[FontAxisTag.opticalSize],
    custom: <FontAxisTag, double>{
      for (final MapEntry<FontAxisTag, double>(:FontAxisTag key, :double value) in values.entries)
        if (!_registered.contains(key)) key: value,
    },
  );

  /// No axis moved.
  static const VariableFontAxes none = VariableFontAxes();

  static const Set<FontAxisTag> _registered = <FontAxisTag>{
    FontAxisTag.weight,
    FontAxisTag.width,
    FontAxisTag.slant,
    FontAxisTag.italic,
    FontAxisTag.opticalSize,
  };

  /// On [FontAxisTag.weight], as `550` between Regular's 400 and Bold's 700.
  final double? weight;

  /// On [FontAxisTag.width], as `75` for condensed.
  final double? width;

  /// On [FontAxisTag.slant], as `-10`.
  final double? slant;

  /// On [FontAxisTag.italic], as `1`.
  final double? italic;

  /// On [FontAxisTag.opticalSize], as `14`. Text defaults to the run's scaled font size within the axis's range,
  /// before any reduction for synthesized superscripts or subscripts.
  final double? opticalSize;

  /// The font's own axes, by their tags: `{FontAxisTag('GRAD'): 50}`. The registered ones go by their names above.
  final Map<FontAxisTag, double> custom;

  /// These axes with the given values changed. Axes in [clear] return to where the font's style puts them.
  VariableFontAxes copyWith({
    double? weight,
    double? width,
    double? slant,
    double? italic,
    double? opticalSize,
    Map<FontAxisTag, double>? custom,
    Set<VariableFontAxesField> clear = const {},
  }) => VariableFontAxes(
    weight: clear.contains(VariableFontAxesField.weight) ? null : weight ?? this.weight,
    width: clear.contains(VariableFontAxesField.width) ? null : width ?? this.width,
    slant: clear.contains(VariableFontAxesField.slant) ? null : slant ?? this.slant,
    italic: clear.contains(VariableFontAxesField.italic) ? null : italic ?? this.italic,
    opticalSize: clear.contains(VariableFontAxesField.opticalSize) ? null : opticalSize ?? this.opticalSize,
    custom: custom ?? this.custom,
  );

  /// Every axis given, by its tag.
  Map<FontAxisTag, double> get values => <FontAxisTag, double>{
    FontAxisTag.weight: ?weight,
    FontAxisTag.width: ?width,
    FontAxisTag.slant: ?slant,
    FontAxisTag.italic: ?italic,
    FontAxisTag.opticalSize: ?opticalSize,
    for (final MapEntry<FontAxisTag, double>(:FontAxisTag key, :double value) in custom.entries)
      if (!_registered.contains(key)) key: value,
  };

  /// The value given [axis]; null for none.
  double? operator [](FontAxisTag axis) => values[axis];

  /// Whether no axis is given.
  bool get isEmpty => values.isEmpty;

  @override
  bool operator ==(Object other) => other is VariableFontAxes && mapEquals(other.values, values);

  @override
  int get hashCode =>
      Object.hashAllUnordered(values.entries.map((MapEntry<FontAxisTag, double> e) => (e.key, e.value)));

  @override
  String toString() {
    final List<String> customAxes = <String>[
      for (final MapEntry<FontAxisTag, double> axis in custom.entries)
        'FontAxisTag(${dartLiteral(axis.key.value)}): ${dartLiteral(axis.value)}',
    ];
    final List<String> arguments = <String>[
      if (weight != null) 'weight: ${dartLiteral(weight)}',
      if (width != null) 'width: ${dartLiteral(width)}',
      if (slant != null) 'slant: ${dartLiteral(slant)}',
      if (italic != null) 'italic: ${dartLiteral(italic)}',
      if (opticalSize != null) 'opticalSize: ${dartLiteral(opticalSize)}',
      if (customAxes.isNotEmpty) 'custom: {${customAxes.join(', ')}}',
    ];
    return 'VariableFontAxes(${arguments.join(', ')})';
  }
}

/// Axis values by their tags' text, as the font's tables name the axes.
extension FontAxesByTag on VariableFontAxes {
  /// [VariableFontAxes.values] by their tags' text.
  Map<String, double> get byTag => <String, double>{
    for (final MapEntry<FontAxisTag, double>(:FontAxisTag key, :double value) in values.entries) key.value: value,
  };
}

/// One of a variable font's design axes, in its own units.
@immutable
final class FontAxis {
  /// An axis from [min] to [max], at [defaultValue] in the font's default style.
  const FontAxis(this.tag, this.min, this.defaultValue, this.max);

  /// Which axis it is: [FontAxisTag.weight], or the font's own.
  final FontAxisTag tag;

  /// The lowest value the font draws.
  final double min;

  /// The value its default style sits at.
  final double defaultValue;

  /// The highest value the font draws.
  final double max;

  /// [value] on this axis as the font's tables count it: -1 at [min], 0 at [defaultValue], 1 at [max].
  double normalize(double value) {
    final double v = value.clamp(min, max);
    if (v < defaultValue) return defaultValue == min ? 0 : (v - defaultValue) / (defaultValue - min);
    if (v > defaultValue) return max == defaultValue ? 0 : (v - defaultValue) / (max - defaultValue);
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FontAxis &&
          tag == other.tag &&
          min == other.min &&
          defaultValue == other.defaultValue &&
          max == other.max;

  @override
  int get hashCode => Object.hash(tag, min, defaultValue, max);

  @override
  String toString() =>
      'FontAxis(FontAxisTag(${dartLiteral(tag.value)}), ${dartLiteral(min)}, '
      '${dartLiteral(defaultValue)}, ${dartLiteral(max)})';
}

/// A style a variable font names, as `Semi Bold`, and where on its axes it sits.
@immutable
final class FontInstance {
  /// The style [style] at [coordinates].
  const FontInstance(this.style, this.coordinates);

  /// Its name, as the font names it.
  final String style;

  /// Where on each axis.
  final VariableFontAxes coordinates;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FontInstance && style == other.style && coordinates == other.coordinates;

  @override
  int get hashCode => Object.hash(style, coordinates);

  @override
  String toString() => dartConstructor('FontInstance', positional: <Object?>[style, coordinates]);
}
