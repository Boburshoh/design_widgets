import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Effect', () {
    test('drop and inner shadows with identical values are not equal', () {
      const HexColor color = HexColor(0x000000);
      expect(const DropShadow(blur: 4, color: color), const DropShadow(blur: 4, color: color));
      expect(const DropShadow(blur: 4, color: color), isNot(const InnerShadow(blur: 4, color: color)));
    });

    test('a position is an Offset', () {
      expect(const Position(x: 2, y: -3).toOffset(), const Offset(2, -3));
    });

    test('position defaults to zero and takes part in equality', () {
      const HexColor color = HexColor(0x000000);
      expect(const DropShadow(color: color).position, Position.zero);
      expect(
        const InnerShadow(position: Position(x: 1, y: 2), color: color),
        const InnerShadow(position: Position(x: 1, y: 2), color: color),
      );
      expect(
        const InnerShadow(position: Position(y: 2), color: color),
        isNot(const InnerShadow(position: Position(x: 2), color: color)),
      );
    });
  });
}
