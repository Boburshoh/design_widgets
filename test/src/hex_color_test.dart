import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HexColor', () {
    test('resolves hex and opacity to a Color', () {
      expect(const HexColor(0xE7EEFF).toColor(), const Color(0xFFE7EEFF));
      expect(const HexColor(0x000000, opacity: 20).toColor(), const Color(0x33000000));
    });

    test('converts from a framework Color and back', () {
      expect(HexColor.fromColor(const Color(0xFFE7EEFF)), const HexColor(0xE7EEFF));
      expect(HexColor.fromColor(const Color(0x80000000)).opacity, closeTo(50.2, 0.01));
      expect(HexColor.fromColor(const Color(0x333B5BDB)).toColor(), const Color(0x333B5BDB));
    });

    test('is a value type', () {
      expect(const HexColor(0xD46060, opacity: 20), const HexColor(0xD46060, opacity: 20));
      expect(const HexColor(0xD46060, opacity: 20), isNot(const HexColor(0xD46060)));
    });

    test('shows its hex as six upper-case digits', () {
      expect(const HexColor(0xE7EEFF).hexString, 'E7EEFF');
      expect(const HexColor(0x00000A).hexString, '00000A');
    });
  });
}
