import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CornerRadius', () {
    test('all() and only() with equal corners are equal', () {
      expect(
        const CornerRadius.all(22),
        const CornerRadius.only(topLeft: 22, topRight: 22, bottomRight: 22, bottomLeft: 22),
      );
    });

    test('expand grows and clamps at zero', () {
      expect(const CornerRadius.all(22).expand(4), const CornerRadius.all(26));
      expect(const CornerRadius.only(topLeft: 3).expand(-5), CornerRadius.zero);
    });

    test('radii that do not fit are scaled down', () {
      final RRect rrect = const CornerRadius.all(50).toRRect(const .fromLTWH(0, 0, 40, 40));
      expect(rrect.tlRadiusX, 20);
    });

    test('is uniform only when every corner is alike', () {
      expect(const CornerRadius.all(8).isUniform, isTrue);
      expect(CornerRadius.zero.isUniform, isTrue);
      expect(const CornerRadius.only(topLeft: 8).isUniform, isFalse);
    });

    test('map passes every corner through', () {
      expect(
        const CornerRadius.only(topLeft: 1, topRight: 2, bottomRight: 3, bottomLeft: 4).map((double r) => r * 10),
        const CornerRadius.only(topLeft: 10, topRight: 20, bottomRight: 30, bottomLeft: 40),
      );
    });
  });
}
