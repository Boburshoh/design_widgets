import 'package:flutter/foundation.dart' show immutable, mapEquals;

import 'dart_literal.dart';
import 'letter_case.dart';
import 'number_style.dart';
import 'open_type_feature.dart';

/// Fields that [TypeDetails.copyWith] can clear.
enum TypeDetailsField {
  /// Petite capitals.
  petiteCapitals,

  /// Case-sensitive forms.
  caseSensitiveForms,

  /// Capital spacing.
  capitalSpacing,

  /// Titling alternates.
  titling,

  /// The figures' style.
  numberStyle,

  /// Superscript or subscript position.
  position,

  /// Stacked fractions.
  fractions,

  /// Alternative fractions.
  alternativeFractions,

  /// Slashed zero.
  slashedZero,

  /// Standard ligatures.
  ligatures,

  /// Discretionary ligatures.
  rareLigatures,

  /// Historical ligatures.
  historicalLigatures,

  /// Contextual alternates.
  contextualAlternates,

  /// Required contextual alternates.
  requiredContextualAlternates,

  /// Ordinals.
  ordinals,

  /// Swash.
  swash,

  /// Required variation alternates.
  requiredVariationAlternates,

  /// Historical forms.
  historicalForms,

  /// Ornaments.
  ornaments,

  /// Stylistic alternates.
  stylisticAlternates,

  /// Mathematical Greek.
  mathematicalGreek,

  /// Kerning pairs.
  kerningPairs,

  /// Fraction denominators.
  fractionDenominators,

  /// Fraction numerators.
  fractionNumerators,

  /// Scientific inferiors.
  scientificInferiors,

  /// Cursive positioning.
  cursivePositioning,

  /// Terminal forms.
  terminalForms,

  /// Initial forms.
  initialForms,

  /// Isolated forms.
  isolatedForms,

  /// Medial forms.
  medialForms,
}

/// The OpenType features a text's letters are drawn with, one property for each feature or set of features. A toggle
/// `true` turns its feature on, `false` off, and null leaves the font's default, its feature left out of
/// [openTypeFeatures]. On a `StyledTextSegment`, null keeps the text's.
///
/// `DesignParagraph` holds paragraph indent, `DesignText` holds hanging punctuation and hanging lists, and letter case
/// is `DesignTypography.letterCase`.
@immutable
final class TypeDetails {
  /// Creates details with the specified rows set.
  const TypeDetails({
    this.petiteCapitals,
    this.caseSensitiveForms,
    this.capitalSpacing,
    this.titling,
    this.numberStyle,
    this.position,
    this.fractions,
    this.alternativeFractions,
    this.slashedZero,
    this.ligatures,
    this.rareLigatures,
    this.historicalLigatures,
    this.contextualAlternates,
    this.requiredContextualAlternates,
    this.ordinals,
    this.swash,
    this.requiredVariationAlternates,
    this.historicalForms,
    this.ornaments,
    this.stylisticAlternates,
    this.stylisticSets = const <int, bool>{},
    this.characterVariants = const <int, bool>{},
    this.mathematicalGreek,
    this.kerningPairs,
    this.fractionDenominators,
    this.fractionNumerators,
    this.scientificInferiors,
    this.cursivePositioning,
    this.terminalForms,
    this.initialForms,
    this.isolatedForms,
    this.medialForms,
    this.moreFeatures = const <OpenTypeFeature, bool>{},
  });

  /// The properties [features] set, by tag: `{SS01: true, KERN: false}` gives
  /// `stylisticSets: {1: true}, kerningPairs: false`. The number style, position and fractions aren't among [features];
  /// they're given apart.
  factory TypeDetails.fromOpenTypeFeatures(
    Map<OpenTypeFeature, bool> features, {
    NumberStyle? numberStyle,
    NumberPosition? position,
    bool? fractions,
  }) {
    final Map<int, bool> sets = <int, bool>{};
    final Map<int, bool> variants = <int, bool>{};
    final Map<OpenTypeFeature, bool> more = <OpenTypeFeature, bool>{};
    for (final MapEntry<OpenTypeFeature, bool>(:OpenTypeFeature key, :bool value) in features.entries) {
      if (_rowFeatures.contains(key)) continue;
      final int? set = _numbered(key, 'SS');
      final int? variant = _numbered(key, 'CV');
      if (set != null) {
        sets[set] = value;
      } else if (variant != null) {
        variants[variant] = value;
      } else {
        more[key] = value;
      }
    }
    return TypeDetails(
      petiteCapitals: features[OpenTypeFeature.pcap],
      caseSensitiveForms: features[OpenTypeFeature.caseSensitive],
      capitalSpacing: features[OpenTypeFeature.cpsp],
      titling: features[OpenTypeFeature.titl],
      numberStyle: numberStyle,
      position: position,
      fractions: fractions,
      alternativeFractions: features[OpenTypeFeature.afrc],
      slashedZero: features[OpenTypeFeature.zero],
      ligatures: features[OpenTypeFeature.liga],
      rareLigatures: features[OpenTypeFeature.dlig],
      historicalLigatures: features[OpenTypeFeature.hlig],
      contextualAlternates: features[OpenTypeFeature.calt],
      requiredContextualAlternates: features[OpenTypeFeature.rclt],
      ordinals: features[OpenTypeFeature.ordn],
      swash: features[OpenTypeFeature.swsh],
      requiredVariationAlternates: features[OpenTypeFeature.rvrn],
      historicalForms: features[OpenTypeFeature.hist],
      ornaments: features[OpenTypeFeature.ornm],
      stylisticAlternates: features[OpenTypeFeature.salt],
      stylisticSets: sets,
      characterVariants: variants,
      mathematicalGreek: features[OpenTypeFeature.mgrk],
      kerningPairs: features[OpenTypeFeature.kern],
      fractionDenominators: features[OpenTypeFeature.dnom],
      fractionNumerators: features[OpenTypeFeature.numr],
      scientificInferiors: features[OpenTypeFeature.sinf],
      cursivePositioning: features[OpenTypeFeature.curs],
      terminalForms: features[OpenTypeFeature.fina],
      initialForms: features[OpenTypeFeature.init],
      isolatedForms: features[OpenTypeFeature.isol],
      medialForms: features[OpenTypeFeature.medi],
      moreFeatures: more,
    );
  }

  /// A new text's number style, the font's own: a text's while its [numberStyle] is null.
  static const NumberStyle defaultNumberStyle = NumberStyle.fontDefault;

  /// A new text's position, on the baseline: a text's while its [position] is null.
  static const NumberPosition defaultPosition = NumberPosition.normal;

  /// Whether a new text's fractions are stacked, as they aren't: a text's while its [fractions] is null.
  static const bool defaultFractions = false;

  /// Petite capitals, `PCAP`.
  final bool? petiteCapitals;

  /// Case-sensitive forms, `CASE`.
  final bool? caseSensitiveForms;

  /// Capital spacing, `CPSP`.
  final bool? capitalSpacing;

  /// Titling alternates, `TITL`.
  final bool? titling;

  /// The figures' style, lining or old-style and proportional or monospaced in one value, as the row's segments set
  /// `LNUM`, `ONUM`, `PNUM` and `TNUM`. Default [defaultNumberStyle].
  final NumberStyle? numberStyle;

  /// Superscripts (`SUPS`) or subscripts (`SUBS`): the font's own forms, or, where it has none for every character, its
  /// regular ones a size smaller, a weight heavier, raised or lowered. Default [defaultPosition].
  final NumberPosition? position;

  /// A number, a slash and a number drawn as one stacked fraction, `FRAC`; `false` as typed. Default
  /// [defaultFractions].
  final bool? fractions;

  /// Alternative fractions, `AFRC`.
  final bool? alternativeFractions;

  /// Slashed zero, `ZERO`.
  final bool? slashedZero;

  /// Standard ligatures, `LIGA`; the font's default is on.
  final bool? ligatures;

  /// Discretionary ligatures, `DLIG`.
  final bool? rareLigatures;

  /// Historical ligatures, `HLIG`.
  final bool? historicalLigatures;

  /// Contextual alternates, `CALT`; the font's default is on.
  final bool? contextualAlternates;

  /// Required contextual alternates, `RCLT`; the font's default is on.
  final bool? requiredContextualAlternates;

  /// Ordinals, `ORDN`.
  final bool? ordinals;

  /// Swash, `SWSH`.
  final bool? swash;

  /// Required variation alternates, `RVRN`.
  final bool? requiredVariationAlternates;

  /// Historical forms, `HIST`.
  final bool? historicalForms;

  /// Ornaments, `ORNM`.
  final bool? ornaments;

  /// Stylistic alternates, `SALT`.
  final bool? stylisticAlternates;

  /// Stylistic sets by number, 1 to 20 for `SS01` to `SS20`: `{1: true}` turns the first on.
  final Map<int, bool> stylisticSets;

  /// Character variants by number, 1 to 99 for `CV01` to `CV99`.
  final Map<int, bool> characterVariants;

  /// Mathematical Greek, `MGRK`.
  final bool? mathematicalGreek;

  /// Kerning, `KERN`; the font's default is on.
  final bool? kerningPairs;

  /// Denominators, `DNOM`.
  final bool? fractionDenominators;

  /// Numerators, `NUMR`.
  final bool? fractionNumerators;

  /// Scientific inferiors, `SINF`.
  final bool? scientificInferiors;

  /// Cursive positioning, `CURS`; the font's default is on.
  final bool? cursivePositioning;

  /// Terminal forms, `FINA`.
  final bool? terminalForms;

  /// Initial forms, `INIT`.
  final bool? initialForms;

  /// Isolated forms, `ISOL`.
  final bool? isolatedForms;

  /// Medial forms, `MEDI`.
  final bool? medialForms;

  /// Every other feature by its tag, as `AALT`, `CCMP`, `LOCL` or `RLIG`. A feature a property above sets is that
  /// property's: an entry for it here is overridden.
  final Map<OpenTypeFeature, bool> moreFeatures;

  /// These details with the given fields changed. Fields in [clear] return to the font's default, or to the text's
  /// setting on a segment.
  TypeDetails copyWith({
    bool? petiteCapitals,
    bool? caseSensitiveForms,
    bool? capitalSpacing,
    bool? titling,
    NumberStyle? numberStyle,
    NumberPosition? position,
    bool? fractions,
    bool? alternativeFractions,
    bool? slashedZero,
    bool? ligatures,
    bool? rareLigatures,
    bool? historicalLigatures,
    bool? contextualAlternates,
    bool? requiredContextualAlternates,
    bool? ordinals,
    bool? swash,
    bool? requiredVariationAlternates,
    bool? historicalForms,
    bool? ornaments,
    bool? stylisticAlternates,
    Map<int, bool>? stylisticSets,
    Map<int, bool>? characterVariants,
    bool? mathematicalGreek,
    bool? kerningPairs,
    bool? fractionDenominators,
    bool? fractionNumerators,
    bool? scientificInferiors,
    bool? cursivePositioning,
    bool? terminalForms,
    bool? initialForms,
    bool? isolatedForms,
    bool? medialForms,
    Map<OpenTypeFeature, bool>? moreFeatures,
    Set<TypeDetailsField> clear = const {},
  }) {
    T? keep<T>(TypeDetailsField field, T? update, T? current) => clear.contains(field) ? null : update ?? current;
    const TypeDetailsField contextual = .requiredContextualAlternates;
    const TypeDetailsField variation = .requiredVariationAlternates;

    return TypeDetails(
      petiteCapitals: keep(.petiteCapitals, petiteCapitals, this.petiteCapitals),
      caseSensitiveForms: keep(.caseSensitiveForms, caseSensitiveForms, this.caseSensitiveForms),
      capitalSpacing: keep(.capitalSpacing, capitalSpacing, this.capitalSpacing),
      titling: keep(.titling, titling, this.titling),
      numberStyle: keep(.numberStyle, numberStyle, this.numberStyle),
      position: keep(.position, position, this.position),
      fractions: keep(.fractions, fractions, this.fractions),
      alternativeFractions: keep(.alternativeFractions, alternativeFractions, this.alternativeFractions),
      slashedZero: keep(.slashedZero, slashedZero, this.slashedZero),
      ligatures: keep(.ligatures, ligatures, this.ligatures),
      rareLigatures: keep(.rareLigatures, rareLigatures, this.rareLigatures),
      historicalLigatures: keep(.historicalLigatures, historicalLigatures, this.historicalLigatures),
      contextualAlternates: keep(.contextualAlternates, contextualAlternates, this.contextualAlternates),
      requiredContextualAlternates: keep(contextual, requiredContextualAlternates, this.requiredContextualAlternates),
      ordinals: keep(.ordinals, ordinals, this.ordinals),
      swash: keep(.swash, swash, this.swash),
      requiredVariationAlternates: keep(variation, requiredVariationAlternates, this.requiredVariationAlternates),
      historicalForms: keep(.historicalForms, historicalForms, this.historicalForms),
      ornaments: keep(.ornaments, ornaments, this.ornaments),
      stylisticAlternates: keep(.stylisticAlternates, stylisticAlternates, this.stylisticAlternates),
      stylisticSets: stylisticSets ?? this.stylisticSets,
      characterVariants: characterVariants ?? this.characterVariants,
      mathematicalGreek: keep(.mathematicalGreek, mathematicalGreek, this.mathematicalGreek),
      kerningPairs: keep(.kerningPairs, kerningPairs, this.kerningPairs),
      fractionDenominators: keep(.fractionDenominators, fractionDenominators, this.fractionDenominators),
      fractionNumerators: keep(.fractionNumerators, fractionNumerators, this.fractionNumerators),
      scientificInferiors: keep(.scientificInferiors, scientificInferiors, this.scientificInferiors),
      cursivePositioning: keep(.cursivePositioning, cursivePositioning, this.cursivePositioning),
      terminalForms: keep(.terminalForms, terminalForms, this.terminalForms),
      initialForms: keep(.initialForms, initialForms, this.initialForms),
      isolatedForms: keep(.isolatedForms, isolatedForms, this.isolatedForms),
      medialForms: keep(.medialForms, medialForms, this.medialForms),
      moreFeatures: moreFeatures ?? this.moreFeatures,
    );
  }

  /// Each feature these properties set, by its tag, without the number style, position and fractions, which are kept
  /// apart.
  Map<OpenTypeFeature, bool> get openTypeFeatures => <OpenTypeFeature, bool>{
    ...moreFeatures,
    for (final MapEntry<int, bool>(:int key, :bool value) in stylisticSets.entries) ?_byNumber('SS', key): value,
    for (final MapEntry<int, bool>(:int key, :bool value) in characterVariants.entries) ?_byNumber('CV', key): value,
    for (final (OpenTypeFeature feature, bool? value) in _rows) feature: ?value,
  };

  /// The OpenType tags these details and [letterCase] turn on or off when shaping text.
  Map<String, bool> featureTags({TextCase letterCase = .asTyped}) => <String, bool>{
    for (final MapEntry<OpenTypeFeature, bool>(:OpenTypeFeature key, :bool value) in openTypeFeatures.entries)
      key.tag.toLowerCase(): value,
    ..._variantFeatures(
      numberStyle: numberStyle ?? defaultNumberStyle,
      position: position ?? defaultPosition,
      fractions: fractions ?? defaultFractions,
      textCase: letterCase,
    ),
  };

  /// Whether it sets no row.
  bool get isEmpty =>
      numberStyle == null &&
      position == null &&
      fractions == null &&
      stylisticSets.isEmpty &&
      characterVariants.isEmpty &&
      moreFeatures.isEmpty &&
      _rows.every(((OpenTypeFeature, bool?) row) => row.$2 == null);

  List<(OpenTypeFeature, bool?)> get _rows => <(OpenTypeFeature, bool?)>[
    (.pcap, petiteCapitals),
    (.caseSensitive, caseSensitiveForms),
    (.cpsp, capitalSpacing),
    (.titl, titling),
    (.afrc, alternativeFractions),
    (.zero, slashedZero),
    (.liga, ligatures),
    (.dlig, rareLigatures),
    (.hlig, historicalLigatures),
    (.calt, contextualAlternates),
    (.rclt, requiredContextualAlternates),
    (.ordn, ordinals),
    (.swsh, swash),
    (.rvrn, requiredVariationAlternates),
    (.hist, historicalForms),
    (.ornm, ornaments),
    (.salt, stylisticAlternates),
    (.mgrk, mathematicalGreek),
    (.kern, kerningPairs),
    (.dnom, fractionDenominators),
    (.numr, fractionNumerators),
    (.sinf, scientificInferiors),
    (.curs, cursivePositioning),
    (.fina, terminalForms),
    (.init, initialForms),
    (.isol, isolatedForms),
    (.medi, medialForms),
  ];

  static const Set<OpenTypeFeature> _rowFeatures = <OpenTypeFeature>{
    .pcap,
    .caseSensitive,
    .cpsp,
    .titl,
    .afrc,
    .zero,
    .liga,
    .dlig,
    .hlig,
    .calt,
    .rclt,
    .ordn,
    .swsh,
    .rvrn,
    .hist,
    .ornm,
    .salt,
    .mgrk,
    .kern,
    .dnom,
    .numr,
    .sinf,
    .curs,
    .fina,
    .init,
    .isol,
    .medi,
  };

  static OpenTypeFeature? _byNumber(String prefix, int number) =>
      OpenTypeFeature.fromTag('$prefix${number.toString().padLeft(2, '0')}');

  static int? _numbered(OpenTypeFeature feature, String prefix) {
    final String tag = feature.tag;
    return tag.startsWith(prefix) ? int.tryParse(tag.substring(prefix.length)) : null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TypeDetails &&
          other.numberStyle == numberStyle &&
          other.position == position &&
          other.fractions == fractions &&
          mapEquals(other.stylisticSets, stylisticSets) &&
          mapEquals(other.characterVariants, characterVariants) &&
          mapEquals(other.moreFeatures, moreFeatures) &&
          _sameRows(other);

  bool _sameRows(TypeDetails other) {
    final List<(OpenTypeFeature, bool?)> mine = _rows, theirs = other._rows;
    for (int i = 0; i < mine.length; i++) {
      if (mine[i].$2 != theirs[i].$2) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    numberStyle,
    position,
    fractions,
    Object.hashAllUnordered(stylisticSets.entries.map((MapEntry<int, bool> e) => (e.key, e.value))),
    Object.hashAllUnordered(characterVariants.entries.map((MapEntry<int, bool> e) => (e.key, e.value))),
    Object.hashAllUnordered(moreFeatures.entries.map((MapEntry<OpenTypeFeature, bool> e) => (e.key, e.value))),
    Object.hashAll(_rows.map(((OpenTypeFeature, bool?) row) => row.$2)),
  );

  @override
  String toString() => dartConstructor(
    'TypeDetails',
    named: <String, Object?>{
      'petiteCapitals': petiteCapitals,
      'caseSensitiveForms': caseSensitiveForms,
      'capitalSpacing': capitalSpacing,
      'titling': titling,
      'numberStyle': numberStyle,
      'position': position,
      'fractions': fractions,
      'alternativeFractions': alternativeFractions,
      'slashedZero': slashedZero,
      'ligatures': ligatures,
      'rareLigatures': rareLigatures,
      'historicalLigatures': historicalLigatures,
      'contextualAlternates': contextualAlternates,
      'requiredContextualAlternates': requiredContextualAlternates,
      'ordinals': ordinals,
      'swash': swash,
      'requiredVariationAlternates': requiredVariationAlternates,
      'historicalForms': historicalForms,
      'ornaments': ornaments,
      'stylisticAlternates': stylisticAlternates,
      if (stylisticSets.isNotEmpty) 'stylisticSets': stylisticSets,
      if (characterVariants.isNotEmpty) 'characterVariants': characterVariants,
      'mathematicalGreek': mathematicalGreek,
      'kerningPairs': kerningPairs,
      'fractionDenominators': fractionDenominators,
      'fractionNumerators': fractionNumerators,
      'scientificInferiors': scientificInferiors,
      'cursivePositioning': cursivePositioning,
      'terminalForms': terminalForms,
      'initialForms': initialForms,
      'isolatedForms': isolatedForms,
      'medialForms': medialForms,
      if (moreFeatures.isNotEmpty) 'moreFeatures': moreFeatures,
    },
  );
}

/// [over]'s rows in place of [details]' where it sets them, its numbered sets and features key by key. Unexported.
TypeDetails mergeDetails(TypeDetails details, TypeDetails? over) {
  if (over == null || over.isEmpty) return details;
  if (details.isEmpty) return over;
  return TypeDetails(
    petiteCapitals: over.petiteCapitals ?? details.petiteCapitals,
    caseSensitiveForms: over.caseSensitiveForms ?? details.caseSensitiveForms,
    capitalSpacing: over.capitalSpacing ?? details.capitalSpacing,
    titling: over.titling ?? details.titling,
    numberStyle: over.numberStyle ?? details.numberStyle,
    position: over.position ?? details.position,
    fractions: over.fractions ?? details.fractions,
    alternativeFractions: over.alternativeFractions ?? details.alternativeFractions,
    slashedZero: over.slashedZero ?? details.slashedZero,
    ligatures: over.ligatures ?? details.ligatures,
    rareLigatures: over.rareLigatures ?? details.rareLigatures,
    historicalLigatures: over.historicalLigatures ?? details.historicalLigatures,
    contextualAlternates: over.contextualAlternates ?? details.contextualAlternates,
    requiredContextualAlternates: over.requiredContextualAlternates ?? details.requiredContextualAlternates,
    ordinals: over.ordinals ?? details.ordinals,
    swash: over.swash ?? details.swash,
    requiredVariationAlternates: over.requiredVariationAlternates ?? details.requiredVariationAlternates,
    historicalForms: over.historicalForms ?? details.historicalForms,
    ornaments: over.ornaments ?? details.ornaments,
    stylisticAlternates: over.stylisticAlternates ?? details.stylisticAlternates,
    stylisticSets: <int, bool>{...details.stylisticSets, ...over.stylisticSets},
    characterVariants: <int, bool>{...details.characterVariants, ...over.characterVariants},
    mathematicalGreek: over.mathematicalGreek ?? details.mathematicalGreek,
    kerningPairs: over.kerningPairs ?? details.kerningPairs,
    fractionDenominators: over.fractionDenominators ?? details.fractionDenominators,
    fractionNumerators: over.fractionNumerators ?? details.fractionNumerators,
    scientificInferiors: over.scientificInferiors ?? details.scientificInferiors,
    cursivePositioning: over.cursivePositioning ?? details.cursivePositioning,
    terminalForms: over.terminalForms ?? details.terminalForms,
    initialForms: over.initialForms ?? details.initialForms,
    isolatedForms: over.isolatedForms ?? details.isolatedForms,
    medialForms: over.medialForms ?? details.medialForms,
    moreFeatures: <OpenTypeFeature, bool>{...details.moreFeatures, ...over.moreFeatures},
  );
}

/// The font features, by tag, that a text's number style, position, fraction and case turn on. Unexported: the
/// renderer's and shaper's raw tags.
Map<String, bool> _variantFeatures({
  NumberStyle numberStyle = .fontDefault,
  NumberPosition position = .normal,
  bool fractions = false,
  TextCase textCase = .asTyped,
}) => <String, bool>{
  ...switch (numberStyle) {
    .fontDefault => const <String, bool>{},
    .proportionalLining => const <String, bool>{'lnum': true, 'pnum': true},
    .monospaceLining => const <String, bool>{'lnum': true, 'tnum': true},
    .proportionalOldstyle => const <String, bool>{'onum': true, 'pnum': true},
    .monospaceOldstyle => const <String, bool>{'onum': true, 'tnum': true},
  },
  if (position == .superscript) 'sups': true,
  if (position == .subscript) 'subs': true,
  if (fractions) 'frac': true,
  ...switch (textCase) {
    .smallCaps => const <String, bool>{'smcp': true},
    .forcedSmallCaps => const <String, bool>{'smcp': true, 'c2sc': true},
    _ => const <String, bool>{},
  },
};
