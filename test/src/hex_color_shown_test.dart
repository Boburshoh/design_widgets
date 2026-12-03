import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A color between hex levels shows as the hex of each channel's nearest level, taken from the 32-bit float it's
/// kept as.
void main() {
  test('each channel at its nearest level from its 32-bit float: 0.9 is E5, 0.5 is 80', () {
    expect(const HexColor.fractions(0.9, 0.5, 0.1).hexString, 'E5801A');
    expect(const HexColor.fractions(0.7, 0.3, 0.05).hexString, 'B24D0D');
    expect(const HexColor.fractions(0.002, 0.998, 0.502).hexString, '01FE80');
    expect(const HexColor.fractions(0.45935884, 0.5278738, 0.66490376).hexString, '7587AA');
    expect(const HexColor.fractions(0.5, 0.5019608, 0.4980392).hexString, '80807F');
  });

  test('copyWith preserves exact channels until hex is replaced', () {
    const HexColor fine = HexColor.fractions(0.9, 0.5, 0.1, opacity: 75);
    expect(fine.copyWith(), fine);
    expect(fine.copyWith(opacity: 0), const HexColor.fractions(0.9, 0.5, 0.1, opacity: 0));
    expect(fine.copyWith(hex: fine.hex), const HexColor(0xE5801A, opacity: 75));
    expect(fine.copyWith(hex: 0, opacity: 50), const HexColor(0, opacity: 50));
    expect(const HexColor(0x3B5BDB).copyWith(opacity: 50), const HexColor(0x3B5BDB, opacity: 50));
  });

  test('toString preserves the color in pasteable Dart', () {
    expect(const HexColor(0x3B5BDB).toString(), 'HexColor(0x3B5BDB)');
    expect(const HexColor(0x3B5BDB, opacity: 12.5).toString(), 'HexColor(0x3B5BDB, opacity: 12.5)');
    expect(const HexColor.fractions(1, 0, 0).toString(), 'HexColor(0xFF0000)');
    expect(const HexColor.fractions(0.9, 0.5, 0.1).toString(), 'HexColor.fractions(0.9, 0.5, 0.1)');
    expect(
      const HexColor.fractions(0.9, 0.5, 0.1, opacity: 12.5).toString(),
      'HexColor.fractions(0.9, 0.5, 0.1, opacity: 12.5)',
    );
  });
}
