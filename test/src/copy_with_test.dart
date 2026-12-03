import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/painting.dart' show AssetImage;
import 'package:flutter_test/flutter_test.dart';

typedef _Field<T> = (Object? Function(T) read, T changed, Object? expected);

void _checkCopies<T>(T original, T unchanged, Map<String, _Field<T>> fields, {Map<String, T> cleared = const {}}) {
  Map<String, Object?> read(T value) => <String, Object?>{
    for (final MapEntry<String, _Field<T>> field in fields.entries) field.key: field.value.$1(value),
  };
  final Map<String, Object?> before = read(original);
  expect(unchanged, original);
  expect(read(unchanged), before);
  for (final MapEntry<String, _Field<T>> field in fields.entries) {
    final (_, T changed, Object? expected) = field.value;
    expect(before[field.key], isNot(equals(expected)), reason: '${field.key} has a different test value');
    expect(read(changed), <String, Object?>{...before, field.key: expected}, reason: 'setting ${field.key}');
  }
  for (final MapEntry<String, T> field in cleared.entries) {
    expect(before[field.key], isNotNull);
    expect(read(field.value), <String, Object?>{...before, field.key: null}, reason: 'clearing ${field.key}');
  }
}

void _checkClearable<T, F extends Enum>(
  T original,
  T unchanged,
  List<F> values,
  T Function(Set<F>) clear,
  Map<F, _Field<T>> nullable, {
  Map<String, _Field<T>> other = const {},
}) {
  expect(values, unorderedEquals(nullable.keys));
  _checkCopies(
    original,
    unchanged,
    <String, _Field<T>>{
      ...other,
      for (final MapEntry<F, _Field<T>> field in nullable.entries) field.key.name: field.value,
    },
    cleared: <String, T>{
      for (final F field in nullable.keys) field.name: clear(<F>{field}),
    },
  );
}

void main() {
  test('ImageFill copies each field and inherits fields it was not given', () {
    const ImageFill value = ImageFill(AssetImage('first.png'));
    const AssetImage other = AssetImage('second.png', package: 'art');
    const ImageTransform crop = ImageTransform(m02: 0.5);
    const ImageFilters adjusted = ImageFilters(temperature: -0.75);
    _checkCopies(value, value.copyWith(), <String, _Field<ImageFill>>{
      'image': ((v) => v.image, value.copyWith(image: other), other),
      'scaleMode': ((v) => v.scaleMode, value.copyWith(scaleMode: .tile), ImageScaleMode.tile),
      'rotation': ((v) => v.rotation, value.copyWith(rotation: 270), 270),
      'scalingFactor': ((v) => v.scalingFactor, value.copyWith(scalingFactor: 50), 50),
      'imageTransform': ((v) => v.imageTransform, value.copyWith(imageTransform: crop), crop),
      'filters': ((v) => v.filters, value.copyWith(filters: adjusted), adjusted),
      'opacity': ((v) => v.opacity, value.copyWith(opacity: 0), 0),
      'blendMode': ((v) => v.blendMode, value.copyWith(blendMode: .multiply), PaintBlendMode.multiply),
    });
  });

  test('ImageTransform copies each of the six coefficients independently', () {
    const ImageTransform value = ImageTransform(m02: 0.25, m12: 0.5);
    _checkCopies(value, value.copyWith(), <String, _Field<ImageTransform>>{
      'm00': ((v) => v.m00, value.copyWith(m00: 0), 0),
      'm01': ((v) => v.m01, value.copyWith(m01: 1), 1),
      'm02': ((v) => v.m02, value.copyWith(m02: 0), 0),
      'm10': ((v) => v.m10, value.copyWith(m10: -1), -1),
      'm11': ((v) => v.m11, value.copyWith(m11: 0), 0),
      'm12': ((v) => v.m12, value.copyWith(m12: 0), 0),
    });
  });

  test('ImageFilters copies and resets each adjustment independently', () {
    const ImageFilters value = ImageFilters(
      exposure: 0.1,
      contrast: 0.2,
      saturation: 0.3,
      temperature: 0.4,
      tint: 0.5,
      highlights: 0.6,
      shadows: 0.7,
    );
    _checkCopies(value, value.copyWith(), <String, _Field<ImageFilters>>{
      'exposure': ((v) => v.exposure, value.copyWith(exposure: 0), 0),
      'contrast': ((v) => v.contrast, value.copyWith(contrast: 0), 0),
      'saturation': ((v) => v.saturation, value.copyWith(saturation: 0), 0),
      'temperature': ((v) => v.temperature, value.copyWith(temperature: 0), 0),
      'tint': ((v) => v.tint, value.copyWith(tint: 0), 0),
      'highlights': ((v) => v.highlights, value.copyWith(highlights: 0), 0),
      'shadows': ((v) => v.shadows, value.copyWith(shadows: 0), 0),
    });
  });

  test('DesignTypography copies each property and clears its nullable properties', () {
    const DesignTypography value = DesignTypography(
      fontName: FontName('Inter', 'Regular'),
      fontSize: 12,
      lineHeight: LineHeight.auto,
      letterSpacing: LetterSpacing.none,
      letterCase: .uppercase,
      decoration: .underline,
      underlineDetails: UnderlineDetails(style: .wavy),
      details: TypeDetails(ligatures: false),
      variableFontAxes: VariableFontAxes(weight: 500),
    );
    _checkClearable(
      value,
      value.copyWith(),
      DesignTypographyField.values,
      (clear) => value.copyWith(clear: clear),
      <DesignTypographyField, _Field<DesignTypography>>{
        .fontName: (
          (v) => v.fontName == null ? null : (v.fontName!.family, v.fontName!.style),
          value.copyWith(fontName: const FontName('Roboto', 'Regular')),
          ('Roboto', 'Regular'),
        ),
        .fontSize: ((v) => v.fontSize, value.copyWith(fontSize: 18), 18),
        .lineHeight: ((v) => v.lineHeight, value.copyWith(lineHeight: const .pixels(20)), const LineHeight.pixels(20)),
        .letterSpacing: (
          (v) => v.letterSpacing,
          value.copyWith(letterSpacing: const .pixels(2)),
          const LetterSpacing.pixels(2),
        ),
        .letterCase: ((v) => v.letterCase, value.copyWith(letterCase: .lowercase), TextCase.lowercase),
        .decoration: ((v) => v.decoration, value.copyWith(decoration: .none), TextDecorationLine.none),
        .underlineDetails: (
          (v) => v.underlineDetails,
          value.copyWith(underlineDetails: const UnderlineDetails(style: .dotted)),
          const UnderlineDetails(style: .dotted),
        ),
        .details: (
          (v) => v.details,
          value.copyWith(details: const TypeDetails(ligatures: true)),
          const TypeDetails(ligatures: true),
        ),
        .variableFontAxes: (
          (v) => v.variableFontAxes,
          value.copyWith(variableFontAxes: const VariableFontAxes(weight: 600)),
          const VariableFontAxes(weight: 600),
        ),
      },
    );
    expect(value.copyWith(fontSize: null), value);
    expect(value.copyWith(fontSize: 18, clear: {.fontSize}).fontSize, isNull);
    expect(value.copyWith(clear: DesignTypographyField.values.toSet()), const DesignTypography());
  });

  test('UnderlineDetails copies each row and clears its nullable rows', () {
    const UnderlineDetails value = UnderlineDetails(
      style: .wavy,
      thickness: .pixels(3),
      offset: .pixels(2),
      skipInk: true,
      color: .solid(HexColor(0xFF0000)),
    );
    _checkClearable(
      value,
      value.copyWith(),
      UnderlineDetailsField.values,
      (clear) => value.copyWith(clear: clear),
      <UnderlineDetailsField, _Field<UnderlineDetails>>{
        .style: ((v) => v.style, value.copyWith(style: .dotted), UnderlineStyle.dotted),
        .thickness: ((v) => v.thickness, value.copyWith(thickness: const .pixels(4)), const UnderlineLength.pixels(4)),
        .offset: ((v) => v.offset, value.copyWith(offset: UnderlineLength.auto), UnderlineLength.auto),
        .skipInk: ((v) => v.skipInk, value.copyWith(skipInk: false), false),
        .color: ((v) => v.color, value.copyWith(color: UnderlineColor.auto), UnderlineColor.auto),
      },
    );
  });

  test('DesignParagraph copies each setting and clears its nullable settings', () {
    const DesignParagraph value = DesignParagraph(
      listStyle: .bulleted,
      listSpacing: 1,
      paragraphSpacing: 2,
      paragraphIndent: 3,
      indentation: 2,
      textDirection: .rightToLeft,
    );
    _checkClearable(
      value,
      value.copyWith(),
      DesignParagraphField.values,
      (clear) => value.copyWith(clear: clear),
      <DesignParagraphField, _Field<DesignParagraph>>{
        .listStyle: ((v) => v.listStyle, value.copyWith(listStyle: .numbered), TextListStyle.numbered),
        .listSpacing: ((v) => v.listSpacing, value.copyWith(listSpacing: 0), 0),
        .paragraphSpacing: ((v) => v.paragraphSpacing, value.copyWith(paragraphSpacing: 8), 8),
        .paragraphIndent: ((v) => v.paragraphIndent, value.copyWith(paragraphIndent: 4), 4),
        .indentation: ((v) => v.indentation, value.copyWith(indentation: 1), 1),
        .textDirection: (
          (v) => v.textDirection,
          value.copyWith(textDirection: .leftToRight),
          ParagraphDirection.leftToRight,
        ),
      },
    );
  });

  test('StyledTextSegment copies characters and can clear each override and link', () {
    const StyledTextSegment value = StyledTextSegment(
      'A',
      typography: DesignTypography(fontSize: 14),
      paragraph: DesignParagraph(listSpacing: 2),
      fill: <Fill>[.solid(HexColor(0xFF0000))],
      hyperlink: 'https://example.com/a',
    );
    _checkClearable(
      value,
      value.copyWith(),
      StyledTextSegmentField.values,
      (clear) => value.copyWith(clear: clear),
      <StyledTextSegmentField, _Field<StyledTextSegment>>{
        .typography: (
          (v) => v.typography,
          value.copyWith(typography: const DesignTypography(fontSize: 18)),
          const DesignTypography(fontSize: 18),
        ),
        .paragraph: (
          (v) => v.paragraph,
          value.copyWith(paragraph: const DesignParagraph(listSpacing: 8)),
          const DesignParagraph(listSpacing: 8),
        ),
        .fill: ((v) => v.fill, value.copyWith(fill: const <Fill>[]), const <Fill>[]),
        .hyperlink: ((v) => v.hyperlink, value.copyWith(hyperlink: 'https://example.com/b'), 'https://example.com/b'),
      },
      other: <String, _Field<StyledTextSegment>>{
        'characters': ((v) => v.characters, value.copyWith(characters: ''), ''),
      },
    );
  });

  test('TypeDetails copies each feature and clears only the nullable settings', () {
    const TypeDetails value = TypeDetails(
      petiteCapitals: true,
      caseSensitiveForms: true,
      capitalSpacing: true,
      titling: true,
      numberStyle: .monospaceLining,
      position: .superscript,
      fractions: true,
      alternativeFractions: true,
      slashedZero: true,
      ligatures: true,
      rareLigatures: true,
      historicalLigatures: true,
      contextualAlternates: true,
      requiredContextualAlternates: true,
      ordinals: true,
      swash: true,
      requiredVariationAlternates: true,
      historicalForms: true,
      ornaments: true,
      stylisticAlternates: true,
      stylisticSets: <int, bool>{1: true},
      characterVariants: <int, bool>{2: true},
      mathematicalGreek: true,
      kerningPairs: true,
      fractionDenominators: true,
      fractionNumerators: true,
      scientificInferiors: true,
      cursivePositioning: true,
      terminalForms: true,
      initialForms: true,
      isolatedForms: true,
      medialForms: true,
      moreFeatures: <OpenTypeFeature, bool>{OpenTypeFeature.aalt: true},
    );
    _checkClearable(
      value,
      value.copyWith(),
      TypeDetailsField.values,
      (clear) => value.copyWith(clear: clear),
      <TypeDetailsField, _Field<TypeDetails>>{
        .petiteCapitals: ((v) => v.petiteCapitals, value.copyWith(petiteCapitals: false), false),
        .caseSensitiveForms: ((v) => v.caseSensitiveForms, value.copyWith(caseSensitiveForms: false), false),
        .capitalSpacing: ((v) => v.capitalSpacing, value.copyWith(capitalSpacing: false), false),
        .titling: ((v) => v.titling, value.copyWith(titling: false), false),
        .numberStyle: ((v) => v.numberStyle, value.copyWith(numberStyle: .fontDefault), NumberStyle.fontDefault),
        .position: ((v) => v.position, value.copyWith(position: .subscript), NumberPosition.subscript),
        .fractions: ((v) => v.fractions, value.copyWith(fractions: false), false),
        .alternativeFractions: ((v) => v.alternativeFractions, value.copyWith(alternativeFractions: false), false),
        .slashedZero: ((v) => v.slashedZero, value.copyWith(slashedZero: false), false),
        .ligatures: ((v) => v.ligatures, value.copyWith(ligatures: false), false),
        .rareLigatures: ((v) => v.rareLigatures, value.copyWith(rareLigatures: false), false),
        .historicalLigatures: ((v) => v.historicalLigatures, value.copyWith(historicalLigatures: false), false),
        .contextualAlternates: ((v) => v.contextualAlternates, value.copyWith(contextualAlternates: false), false),
        .requiredContextualAlternates: (
          (v) => v.requiredContextualAlternates,
          value.copyWith(requiredContextualAlternates: false),
          false,
        ),
        .ordinals: ((v) => v.ordinals, value.copyWith(ordinals: false), false),
        .swash: ((v) => v.swash, value.copyWith(swash: false), false),
        .requiredVariationAlternates: (
          (v) => v.requiredVariationAlternates,
          value.copyWith(requiredVariationAlternates: false),
          false,
        ),
        .historicalForms: ((v) => v.historicalForms, value.copyWith(historicalForms: false), false),
        .ornaments: ((v) => v.ornaments, value.copyWith(ornaments: false), false),
        .stylisticAlternates: ((v) => v.stylisticAlternates, value.copyWith(stylisticAlternates: false), false),
        .mathematicalGreek: ((v) => v.mathematicalGreek, value.copyWith(mathematicalGreek: false), false),
        .kerningPairs: ((v) => v.kerningPairs, value.copyWith(kerningPairs: false), false),
        .fractionDenominators: ((v) => v.fractionDenominators, value.copyWith(fractionDenominators: false), false),
        .fractionNumerators: ((v) => v.fractionNumerators, value.copyWith(fractionNumerators: false), false),
        .scientificInferiors: ((v) => v.scientificInferiors, value.copyWith(scientificInferiors: false), false),
        .cursivePositioning: ((v) => v.cursivePositioning, value.copyWith(cursivePositioning: false), false),
        .terminalForms: ((v) => v.terminalForms, value.copyWith(terminalForms: false), false),
        .initialForms: ((v) => v.initialForms, value.copyWith(initialForms: false), false),
        .isolatedForms: ((v) => v.isolatedForms, value.copyWith(isolatedForms: false), false),
        .medialForms: ((v) => v.medialForms, value.copyWith(medialForms: false), false),
      },
      other: <String, _Field<TypeDetails>>{
        'stylisticSets': ((v) => v.stylisticSets, value.copyWith(stylisticSets: const {}), const <int, bool>{}),
        'characterVariants': (
          (v) => v.characterVariants,
          value.copyWith(characterVariants: const {}),
          const <int, bool>{},
        ),
        'moreFeatures': (
          (v) => v.moreFeatures,
          value.copyWith(moreFeatures: const {}),
          const <OpenTypeFeature, bool>{},
        ),
      },
    );
  });

  test('VariableFontAxes copies each axis or the custom map and can clear only registered axes', () {
    const VariableFontAxes value = VariableFontAxes(
      weight: 500,
      width: 100,
      slant: -10,
      italic: 1,
      opticalSize: 14,
      custom: <FontAxisTag, double>{FontAxisTag('GRAD'): 20},
    );
    _checkClearable(
      value,
      value.copyWith(),
      VariableFontAxesField.values,
      (clear) => value.copyWith(clear: clear),
      <VariableFontAxesField, _Field<VariableFontAxes>>{
        .weight: ((v) => v.weight, value.copyWith(weight: 600), 600),
        .width: ((v) => v.width, value.copyWith(width: 80), 80),
        .slant: ((v) => v.slant, value.copyWith(slant: 0), 0),
        .italic: ((v) => v.italic, value.copyWith(italic: 0), 0),
        .opticalSize: ((v) => v.opticalSize, value.copyWith(opticalSize: 20), 20),
      },
      other: <String, _Field<VariableFontAxes>>{
        'custom': ((v) => v.custom, value.copyWith(custom: const {}), const <FontAxisTag, double>{}),
      },
    );
  });

  test('Stroke copies each field and can clear only the side weights', () {
    const Stroke value = Stroke.color(HexColor(0x000000), position: .inside, weight: 2, sides: StrokeSides(top: 3));
    const List<Fill> fill = <Fill>[.solid(HexColor(0xFFFFFF))];
    _checkClearable(
      value,
      value.copyWith(),
      StrokeField.values,
      (clear) => value.copyWith(clear: clear),
      <StrokeField, _Field<Stroke>>{
        .sides: ((v) => v.sides, value.copyWith(sides: const StrokeSides(left: 4)), const StrokeSides(left: 4)),
      },
      other: <String, _Field<Stroke>>{
        'fill': ((v) => v.fill, value.copyWith(fill: fill), fill),
        'position': ((v) => v.position, value.copyWith(position: .outside), StrokePosition.outside),
        'weight': ((v) => v.weight, value.copyWith(weight: 0), 0),
        'settings': (
          (v) => v.settings,
          value.copyWith(settings: const StrokeSettings.dynamic(wiggle: 40)),
          const StrokeSettings.dynamic(wiggle: 40),
        ),
      },
    );
  });

  test('BrushStrokeSettings copies each setting and clears only the brush-dependent values', () {
    const BrushStrokeSettings value = BrushStrokeSettings(
      brush: .heist,
      gap: 30,
      wiggle: 25,
      sizeJitter: 15,
      angularJitter: 10,
      rotation: 90,
    );
    _checkClearable(
      value,
      value.copyWith(),
      BrushStrokeSettingsField.values,
      (clear) => value.copyWith(clear: clear),
      <BrushStrokeSettingsField, _Field<BrushStrokeSettings>>{
        .gap: ((v) => v.gap, value.copyWith(gap: 50), 50),
        .wiggle: ((v) => v.wiggle, value.copyWith(wiggle: 0), 0),
        .sizeJitter: ((v) => v.sizeJitter, value.copyWith(sizeJitter: 0), 0),
        .angularJitter: ((v) => v.angularJitter, value.copyWith(angularJitter: 0), 0),
        .rotation: ((v) => v.rotation, value.copyWith(rotation: -30), -30),
      },
      other: <String, _Field<BrushStrokeSettings>>{
        'brush': ((v) => v.brush, value.copyWith(brush: .blockbuster), StrokeBrush.blockbuster),
        'direction': ((v) => v.direction, value.copyWith(direction: .backward), BrushDirection.backward),
        'widthProfile': ((v) => v.widthProfile, value.copyWith(widthProfile: .taper), StrokeWidthProfile.taper),
      },
    );
  });

  test('LinearGradientFill copies each property and can clear only the third handle', () {
    const LinearGradientFill value = LinearGradientFill(
      stops: <GradientStop>[GradientStop(0, HexColor(0x000000)), GradientStop(100, HexColor(0xFFFFFF))],
      width: GradientHandle(0, 0),
    );
    const List<GradientStop> stops = <GradientStop>[
      GradientStop(0, HexColor(0x222222)),
      GradientStop(100, HexColor(0xEEEEEE)),
    ];
    _checkClearable(
      value,
      value.copyWith(),
      LinearGradientFillField.values,
      (clear) => value.copyWith(clear: clear),
      <LinearGradientFillField, _Field<LinearGradientFill>>{
        .width: ((v) => v.width, value.copyWith(width: const GradientHandle(1, 1)), const GradientHandle(1, 1)),
      },
      other: <String, _Field<LinearGradientFill>>{
        'stops': ((v) => v.stops, value.copyWith(stops: stops), stops),
        'begin': ((v) => v.begin, value.copyWith(begin: const GradientHandle(0, 0)), const GradientHandle(0, 0)),
        'end': ((v) => v.end, value.copyWith(end: const GradientHandle(0, 1)), const GradientHandle(0, 1)),
        'opacity': ((v) => v.opacity, value.copyWith(opacity: 50), 50),
        'blendMode': ((v) => v.blendMode, value.copyWith(blendMode: .multiply), PaintBlendMode.multiply),
      },
    );
  });

  test('DesignTexture copies each property and can clear only the seed', () {
    const DesignTexture value = DesignTexture(seed: 12);
    _checkClearable(
      value,
      value.copyWith(),
      DesignTextureField.values,
      (clear) => value.copyWith(clear: clear),
      <DesignTextureField, _Field<DesignTexture>>{.seed: ((v) => v.seed, value.copyWith(seed: 0), 0)},
      other: <String, _Field<DesignTexture>>{
        'size': ((v) => v.size, value.copyWith(size: const NoiseSize(2, 3)), const NoiseSize(2, 3)),
        'radius': ((v) => v.radius, value.copyWith(radius: 7), 7),
        'clipToShape': ((v) => v.clipToShape, value.copyWith(clipToShape: true), true),
      },
    );
  });

  test('Noise copies keep their variant and can clear only the seed', () {
    const MonoNoise mono = MonoNoise(seed: 12);
    const DuoNoise duo = DuoNoise(seed: 12, color: HexColor(0x000000), secondaryColor: HexColor(0xFFFFFF));
    const MultiNoise multi = MultiNoise(seed: 12, opacity: 65);
    const HexColor red = HexColor(0xFF0000);
    _checkClearable<MonoNoise, NoiseField>(
      mono,
      mono.copyWith(),
      NoiseField.values,
      (clear) => mono.copyWith(clear: clear),
      {.seed: ((v) => v.seed, mono.copyWith(seed: 0), 0)},
      other: {
        'size': ((v) => v.size, mono.copyWith(size: const NoiseSize(2, 3)), const NoiseSize(2, 3)),
        'density': ((v) => v.density, mono.copyWith(density: 50), 50),
        'blendMode': ((v) => v.blendMode, mono.copyWith(blendMode: .multiply), PaintBlendMode.multiply),
        'color': ((v) => v.color, mono.copyWith(color: red), red),
      },
    );
    _checkClearable<DuoNoise, NoiseField>(
      duo,
      duo.copyWith(),
      NoiseField.values,
      (clear) => duo.copyWith(clear: clear),
      {.seed: ((v) => v.seed, duo.copyWith(seed: 0), 0)},
      other: {
        'size': ((v) => v.size, duo.copyWith(size: const NoiseSize(2, 3)), const NoiseSize(2, 3)),
        'density': ((v) => v.density, duo.copyWith(density: 50), 50),
        'blendMode': ((v) => v.blendMode, duo.copyWith(blendMode: .multiply), PaintBlendMode.multiply),
        'color': ((v) => v.color, duo.copyWith(color: red), red),
        'secondaryColor': ((v) => v.secondaryColor, duo.copyWith(secondaryColor: red), red),
      },
    );
    _checkClearable<MultiNoise, NoiseField>(
      multi,
      multi.copyWith(),
      NoiseField.values,
      (clear) => multi.copyWith(clear: clear),
      {.seed: ((v) => v.seed, multi.copyWith(seed: 0), 0)},
      other: {
        'size': ((v) => v.size, multi.copyWith(size: const NoiseSize(2, 3)), const NoiseSize(2, 3)),
        'density': ((v) => v.density, multi.copyWith(density: 50), 50),
        'blendMode': ((v) => v.blendMode, multi.copyWith(blendMode: .multiply), PaintBlendMode.multiply),
        'opacity': ((v) => v.opacity, multi.copyWith(opacity: 0), 0),
      },
    );
  });

  test('AutoLayout copies each setting and can clear only automatic spacing', () {
    const AutoLayout value = AutoLayout(direction: .horizontal, autoSpacing: .between);
    _checkClearable(
      value,
      value.copyWith(),
      AutoLayoutField.values,
      (clear) => value.copyWith(clear: clear),
      <AutoLayoutField, _Field<AutoLayout>>{
        .autoSpacing: ((v) => v.autoSpacing, value.copyWith(autoSpacing: .around), AutoSpacing.around),
      },
      other: <String, _Field<AutoLayout>>{
        'direction': ((v) => v.direction, value.copyWith(direction: .vertical), AutoLayoutDirection.vertical),
        'wrap': ((v) => v.wrap, value.copyWith(wrap: true), true),
        'gap': ((v) => v.gap, value.copyWith(gap: -4), -4),
        'gapBetweenRows': ((v) => v.gapBetweenRows, value.copyWith(gapBetweenRows: 7), 7),
        'autoGapBetweenRows': ((v) => v.autoGapBetweenRows, value.copyWith(autoGapBetweenRows: true), true),
        'leftPadding': ((v) => v.leftPadding, value.copyWith(leftPadding: 1), 1),
        'topPadding': ((v) => v.topPadding, value.copyWith(topPadding: 2), 2),
        'rightPadding': ((v) => v.rightPadding, value.copyWith(rightPadding: 3), 3),
        'bottomPadding': ((v) => v.bottomPadding, value.copyWith(bottomPadding: 4), 4),
        'alignment': ((v) => v.alignment, value.copyWith(alignment: .bottomLeft), AutoLayoutAlignment.bottomLeft),
        'horizontalResizing': ((v) => v.horizontalResizing, value.copyWith(horizontalResizing: .fixed), Resizing.fixed),
        'verticalResizing': ((v) => v.verticalResizing, value.copyWith(verticalResizing: .fixed), Resizing.fixed),
        'insideStroke': ((v) => v.insideStroke, value.copyWith(insideStroke: .excluded), InsideStroke.excluded),
        'canvasStacking': (
          (v) => v.canvasStacking,
          value.copyWith(canvasStacking: .firstOnTop),
          CanvasStacking.firstOnTop,
        ),
        'alignTextBaseline': ((v) => v.alignTextBaseline, value.copyWith(alignTextBaseline: true), true),
      },
    );
  });

  test('GridPlacement copies each setting and can clear only the starting coordinates', () {
    const GridPlacement value = GridPlacement(row: 2, column: 3);
    _checkClearable(
      value,
      value.copyWith(),
      GridPlacementField.values,
      (clear) => value.copyWith(clear: clear),
      <GridPlacementField, _Field<GridPlacement>>{
        .row: ((v) => v.row, value.copyWith(row: 0), 0),
        .column: ((v) => v.column, value.copyWith(column: 0), 0),
      },
      other: <String, _Field<GridPlacement>>{
        'rowSpan': ((v) => v.rowSpan, value.copyWith(rowSpan: 2), 2),
        'columnSpan': ((v) => v.columnSpan, value.copyWith(columnSpan: 3), 3),
        'horizontalAlign': (
          (v) => v.horizontalAlign,
          value.copyWith(horizontalAlign: .right),
          HorizontalGridAlign.right,
        ),
        'verticalAlign': ((v) => v.verticalAlign, value.copyWith(verticalAlign: .bottom), VerticalGridAlign.bottom),
      },
    );
  });

  test('GradientHandle copies each coordinate', () {
    const GradientHandle handle = GradientHandle(1, 2);
    expect(handle.copyWith(), handle);
    expect(handle.copyWith(x: 3), const GradientHandle(3, 2));
    expect(handle.copyWith(y: 4), const GradientHandle(1, 4));
  });

  test('TextResizing copies each dimension and keeps its kind', () {
    const TextResizing autoWidth = TextResizing.autoWidth;
    const TextAutoHeight autoHeight = TextAutoHeight(width: 10);
    const TextFixedSize fixed = TextFixedSize(width: 10, height: 20);
    expect(autoWidth.copyWith(), autoWidth);
    expect(autoHeight.copyWith(), autoHeight);
    expect(autoHeight.copyWith(width: 30), const TextAutoHeight(width: 30));
    expect(fixed.copyWith(), fixed);
    expect(fixed.copyWith(width: 30), const TextFixedSize(width: 30, height: 20));
    expect(fixed.copyWith(height: 40), const TextFixedSize(width: 10, height: 40));
  });

  test('UniformBlur, LayerBlur and BackgroundBlur copy their blur', () {
    const UniformBlur blur = UniformBlur(2);
    const LayerBlur layer = LayerBlur(blur);
    const BackgroundBlur background = BackgroundBlur(blur);
    const ProgressiveBlur other = ProgressiveBlur(end: 6);
    expect(blur.copyWith(), blur);
    expect(blur.copyWith(blur: 3), const UniformBlur(3));
    expect(layer.copyWith(), layer);
    expect(layer.copyWith(blur: other), const LayerBlur(other));
    expect(background.copyWith(), background);
    expect(background.copyWith(blur: other), const BackgroundBlur(other));
  });

  test('StrokeWidthProfile and StrokeWidthPoint copy each property', () {
    const StrokeWidthPoint point = StrokeWidthPoint(0.5, 0.75);
    const StrokeWidthProfile profile = StrokeWidthProfile(<StrokeWidthPoint>[point]);
    expect(point.copyWith(), point);
    expect(point.copyWith(position: 0.25), const StrokeWidthPoint(0.25, 0.75));
    expect(point.copyWith(width: 0.25), const StrokeWidthPoint(0.5, 0.25));
    expect(profile.copyWith(), profile);
    expect(profile.copyWith(points: const <StrokeWidthPoint>[]), StrokeWidthProfile.uniform);
  });

  test('DashedStrokeStyle and CustomStrokeStyle copy their dash and gap lengths', () {
    const DashedStrokeStyle dashed = DashedStrokeStyle(dash: 5, gap: 7);
    const CustomStrokeStyle custom = CustomStrokeStyle(<double>[5, 7, 2, 3]);
    expect(dashed.copyWith(), dashed);
    expect(dashed.copyWith(dash: 9), const DashedStrokeStyle(dash: 9, gap: 7));
    expect(dashed.copyWith(gap: 9), const DashedStrokeStyle(dash: 5, gap: 9));
    expect(custom.copyWith(), custom);
    expect(custom.copyWith(dashes: const <double>[3, 4]), const CustomStrokeStyle(<double>[3, 4]));
  });

  test('GridTrack copies its size or fraction and keeps its sizing mode', () {
    const GridTrack hugContents = GridTrack.hugContents();
    const FixedGridTrack fixed = FixedGridTrack(10);
    const FillContainerGridTrack fill = FillContainerGridTrack(2);
    expect(hugContents.copyWith(), hugContents);
    expect(fixed.copyWith(), fixed);
    expect(fixed.copyWith(size: 20), const FixedGridTrack(20));
    expect(fill.copyWith(), fill);
    expect(fill.copyWith(fraction: 3), const FillContainerGridTrack(3));
  });
}
