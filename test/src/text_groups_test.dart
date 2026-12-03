import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// Tests typography, paragraph, decoration, type details and text alignment.
void main() {
  const FontName roboto = FontName('Roboto', 'Regular');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await addTestFont('Roboto-Regular.ttf');
  });

  double width(DesignText text) {
    final RenderDesignText render = text.toRenderObject();
    try {
      return render.getDryLayout(const BoxConstraints()).width;
    } finally {
      render.dispose();
    }
  }

  test('each TypeDetails property sets its feature, and a features map sorts back into the properties', () {
    const TypeDetails details = TypeDetails(
      petiteCapitals: true,
      caseSensitiveForms: true,
      capitalSpacing: true,
      titling: true,
      alternativeFractions: true,
      slashedZero: true,
      ligatures: false,
      rareLigatures: true,
      historicalLigatures: true,
      contextualAlternates: false,
      requiredContextualAlternates: false,
      ordinals: true,
      swash: true,
      requiredVariationAlternates: true,
      historicalForms: true,
      ornaments: true,
      stylisticAlternates: true,
      stylisticSets: <int, bool>{1: true, 20: true},
      characterVariants: <int, bool>{5: true, 99: false},
      mathematicalGreek: true,
      kerningPairs: false,
      fractionDenominators: true,
      fractionNumerators: true,
      scientificInferiors: true,
      cursivePositioning: false,
      terminalForms: true,
      initialForms: true,
      isolatedForms: true,
      medialForms: true,
      moreFeatures: <OpenTypeFeature, bool>{.aalt: true},
    );
    expect(
      details.openTypeFeatures.map((OpenTypeFeature f, bool on) => MapEntry<String, bool>(f.tag, on)),
      <String, bool>{
        'PCAP': true,
        'CASE': true,
        'CPSP': true,
        'TITL': true,
        'AFRC': true,
        'ZERO': true,
        'LIGA': false,
        'DLIG': true,
        'HLIG': true,
        'CALT': false,
        'RCLT': false,
        'ORDN': true,
        'SWSH': true,
        'RVRN': true,
        'HIST': true,
        'ORNM': true,
        'SALT': true,
        'SS01': true,
        'SS20': true,
        'CV05': true,
        'CV99': false,
        'MGRK': true,
        'KERN': false,
        'DNOM': true,
        'NUMR': true,
        'SINF': true,
        'CURS': false,
        'FINA': true,
        'INIT': true,
        'ISOL': true,
        'MEDI': true,
        'AALT': true,
      },
    );
    expect(TypeDetails.fromOpenTypeFeatures(details.openTypeFeatures), details);
    expect(
      const TypeDetails(numberStyle: .monospaceLining, position: .superscript, fractions: true).openTypeFeatures,
      isEmpty,
    );
    expect(const TypeDetails().isEmpty, isTrue);
  });

  test('a row set beside its feature in moreFeatures wins', () {
    const TypeDetails details = TypeDetails(kerningPairs: true, moreFeatures: <OpenTypeFeature, bool>{.kern: false});
    expect(details.openTypeFeatures, <OpenTypeFeature, bool>{.kern: true});
  });

  test('the groups compare by value', () {
    expect(
      const DesignTypography(
        fontName: roboto,
        fontSize: 12,
        decoration: .underline,
        underlineDetails: UnderlineDetails(style: .wavy),
      ),
      DesignTypography(
        fontName: roboto,
        fontSize: 12,
        decoration: TextDecorationLine.values[1],
        underlineDetails: UnderlineDetails(style: UnderlineStyle.values[2]),
      ),
    );
    expect(const DesignTypography(fontSize: 12), isNot(const DesignTypography(fontSize: 13)));
    expect(
      const TypeDetails(stylisticSets: <int, bool>{1: true}),
      const TypeDetails(stylisticSets: <int, bool>{1: true}),
    );
    expect(
      const TypeDetails(stylisticSets: <int, bool>{1: true}).hashCode,
      const TypeDetails(stylisticSets: <int, bool>{1: true}).hashCode,
    );
    expect(
      const DesignParagraph(listStyle: .bulleted, listSpacing: 4),
      const DesignParagraph(listStyle: .bulleted, listSpacing: 4),
    );
    expect(const DesignParagraph(paragraphIndent: 4), isNot(const DesignParagraph(paragraphSpacing: 4)));
    expect(const TextAlignment(), const TextAlignment(horizontal: .left, vertical: .top));
    expect(
      const StyledTextSegment('a', typography: DesignTypography(fontSize: 2)),
      const StyledTextSegment('a', typography: DesignTypography(fontSize: 2)),
    );
  });

  test('a segment setting only its paragraphs is plain characters; an empty Typography sets nothing', () {
    expect(const StyledTextSegment('a', paragraph: DesignParagraph(listStyle: .bulleted)).isPlainCharacters, isTrue);
    expect(const StyledTextSegment('a', typography: DesignTypography()).isPlainCharacters, isTrue);
    expect(
      const StyledTextSegment('a', typography: DesignTypography(details: TypeDetails())).isPlainCharacters,
      isFalse,
    );
  });

  test('a segment inherits type details it leaves unset', () {
    const DesignTypography noKerning = DesignTypography(
      fontName: roboto,
      fontSize: 40,
      details: TypeDetails(kerningPairs: false),
    );
    final double unkerned = width(const DesignText('AVAV', typography: noKerning));
    expect(
      unkerned,
      greaterThan(width(const DesignText('AVAV', typography: DesignTypography(fontName: roboto, fontSize: 40)))),
    );
    expect(
      width(
        const DesignText.segments(<StyledTextSegment>[
          StyledTextSegment('AVAV', typography: DesignTypography(details: TypeDetails(slashedZero: true))),
        ], typography: noKerning),
      ),
      unkerned,
    );
  });
}
