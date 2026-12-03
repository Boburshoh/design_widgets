import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show LoadedFontReading;
import 'package:design_widgets/src/font_fallbacks.dart' show FallbackScript, FontFallbacks;
import 'package:design_widgets/src/font_registry.dart' show FontRegistryUse;
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// Where a letter its text's font lacks is drawn: its script's font, at the text's weight taken to the nearest of the
/// fallbacks', with Noto Sans Lao (two static files) and Noto Sans Thai (a variable one) loaded.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const int lao = 0x0EA5, thai = 0x0E2A, armenian = 0x0532, latin = 0x41, cyrillicSupplement = 0x0510;

  Future<LoadedFont> add(FontRegistry fonts, String file) async => fonts.of(await addTestFont(file, registry: fonts))!;

  group('FontFallbacks.scriptOf', () {
    test('a letter of a script with a font of its own is of that script, to its block\'s ends', () {
      final Map<int, FallbackScript?> scripts = <int, FallbackScript?>{
        0x058F: null,
        0x0590: .hebrew,
        0x05E9: .hebrew,
        0x05FF: .hebrew,
        0x0600: .arabic,
        0x0633: .arabic,
        0x0700: null,
        0x0915: .devanagari,
        0x0E2A: .thai,
        0x0EA5: .lao,
        0x10D0: .georgian,
        0x1780: .khmer,
        0x3042: .japanese,
        0x4E16: .japanese,
        0xAC00: .korean,
        0xD7FF: .korean,
        0xFB1D: .hebrew,
        0xFE70: .arabic,
        0x20000: .japanese,
        0x3134F: .japanese,
        0x31350: null,
        latin: null,
        armenian: null,
      };
      expect(<int, FallbackScript?>{for (final int c in scripts.keys) c: FontFallbacks.scriptOf(c)}, scripts);
    });

    test('every script has its family, and any other letter tries Noto Sans and the symbols', () {
      expect(FontFallbacks.families.keys.toSet(), FallbackScript.values.toSet());
      expect(FontFallbacks.families[FallbackScript.hebrew], 'Arimo');
      expect(FontFallbacks.families[FallbackScript.lao], 'Noto Sans Lao');
      expect(FontFallbacks.defaults, <String>[
        'Noto Sans',
        'Noto Sans Symbols',
        'Noto Sans Symbols2',
        'Noto Sans Math',
      ]);
    });
  });

  group('FontFallbacks.fontFor and drawing', () {
    test('a letter none of the loaded fonts has has no fallback, and keeps the text\'s font', () async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      final LoadedFont roboto = await add(fonts, 'Roboto-Regular.ttf');
      expect(
        fonts.fallbacks.fontFor(lao, weight: 400, italic: false),
        isNull,
        reason: 'Noto Sans Lao isn\'t loaded yet',
      );
      expect(fonts.fallbacks.fontFor(cyrillicSupplement, weight: 400, italic: false), isNull, reason: 'no Noto Sans');
      expect(fonts.fallbacks.drawing(lao, roboto), same(roboto));
      expect(fonts.fallbacks.drawing(latin, roboto), same(roboto), reason: 'Roboto has it');
    });

    group('with the fallbacks loaded', () {
      final FontRegistry fonts = FontRegistry();
      late LoadedFont roboto, robotoBold, laoRegular, laoBold, thaiFont;
      tearDownAll(fonts.dispose);

      setUpAll(() async {
        roboto = await add(fonts, 'Roboto-Regular.ttf');
        robotoBold = await add(fonts, 'Roboto-Bold.ttf');
        laoRegular = await add(fonts, 'NotoSansLao-Regular.ttf');
        laoBold = await add(fonts, 'NotoSansLao-Bold.ttf');
        thaiFont = await add(fonts, 'NotoSansThai-VF.ttf');
      });

      test('a letter goes to its script\'s font, which keeps it even when the letter isn\'t in it', () {
        expect(laoRegular.file.family, 'Noto Sans Lao');
        expect(fonts.fallbacks.fontFor(lao, weight: 400, italic: false), same(laoRegular));
        expect(fonts.fallbacks.fontFor(0x0E80, weight: 400, italic: false), isNull, reason: 'a Lao point Lao lacks');
        expect(fonts.fallbacks.fontFor(armenian, weight: 400, italic: false), isNull, reason: 'Armenian: none has it');
      });

      test('a static family\'s file is the one nearest the text\'s weight taken to the fallbacks\' weights', () {
        // The weight goes to the nearest of 300, 400, 500, 600, 700 and 900, the heavier of two as near; then the file
        // nearest it, the heavier of two as near.
        final Map<double, LoadedFont> files = <double, LoadedFont>{
          100: laoRegular,
          300: laoRegular,
          450: laoRegular,
          500: laoRegular,
          550: laoBold,
          650: laoBold,
          800: laoBold,
          1000: laoBold,
        };
        for (final MapEntry<double, LoadedFont>(key: double weight, value: LoadedFont file) in files.entries) {
          expect(fonts.fallbacks.fontFor(lao, weight: weight, italic: false), same(file), reason: 'at $weight');
        }
      });

      test('a variable family is drawn at the text\'s weight taken to the fallbacks\' weights', () {
        expect(thaiFont.file.family, 'Noto Sans Thai');
        expect(
          fonts.fallbacks.fontFor(thai, weight: 100, italic: false)?.variations.weight,
          300,
          reason: 'Thin as Light',
        );
        expect(fonts.fallbacks.fontFor(thai, weight: 400, italic: false)?.variations.weight, 400);
        expect(fonts.fallbacks.fontFor(thai, weight: 800, italic: false)?.variations.weight, 900, reason: 'as Black');
        expect(
          fonts.fallbacks.fontFor(thai, weight: 650, italic: false),
          same(fonts.fallbacks.fontFor(thai, weight: 700, italic: false)),
        );
      });

      test('a variable face takes the closest named weight to each fallback weight', () async {
        final FontRegistry faces = FontRegistry();
        addTearDown(faces.dispose);
        await add(faces, 'Arimo-VF.ttf');
        await add(faces, 'NotoSansThai-VF.ttf');
        const List<double> weights = <double>[300, 400, 500, 600, 700, 900];

        List<double?> chosen(int codePoint) => <double?>[
          for (final double weight in weights)
            faces.fallbacks.fontFor(codePoint, weight: weight, italic: false)?.variations.weight,
        ];

        expect(chosen(0x05E9), <double>[400, 400, 400, 700, 700, 700]);
        expect(chosen(thai), weights);
      });

      test('an italic text without an italic fallback takes the upright one', () {
        expect(fonts.fallbacks.fontFor(lao, weight: 400, italic: true), same(laoRegular));
      });

      test('a text\'s letter its font lacks is drawn in the fallback at the font\'s weight; one it has stays', () {
        expect(fonts.fallbacks.drawing(lao, roboto), same(laoRegular));
        expect(fonts.fallbacks.drawing(lao, robotoBold), same(laoBold));
        expect(fonts.fallbacks.drawing(latin, robotoBold), same(robotoBold));
        expect(fonts.fallbacks.drawing(armenian, robotoBold), same(robotoBold), reason: 'none has it');
        expect(
          fonts.fallbacks.drawing(thai, roboto.varied(const VariableFontAxes(weight: 900))).variations.weight,
          400,
          reason: 'Roboto has no weight axis: it stays at its file\'s weight',
        );
      });
    });
  });
}
