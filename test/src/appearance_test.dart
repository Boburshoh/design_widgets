import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Appearance', () {
    test('defaults to fully opaque, sharp corners and no smoothing', () {
      const ShapeAppearance appearance = ShapeAppearance();
      expect(appearance.opacity, 100);
      expect(appearance.cornerRadius, CornerRadius.zero);
      expect(appearance.cornerSmoothing, 0);
      expect(const TextAppearance().opacity, 100);
    });

    test('smoothing and opacity take part in equality', () {
      expect(
        const ShapeAppearance(cornerRadius: .all(22)),
        isNot(const ShapeAppearance(cornerRadius: .all(22), cornerSmoothing: 60)),
      );
      expect(const ShapeAppearance(opacity: 50), isNot(const ShapeAppearance()));
      expect(const ShapeAppearance(blendMode: .multiply), isNot(const ShapeAppearance()));
      expect(const ShapeAppearance().blendMode, LayerBlendMode.passThrough);
      expect(const ShapeAppearance(blendMode: .normal), isNot(const ShapeAppearance()));
      expect(const TextAppearance(opacity: 50), const TextAppearance(opacity: 50));
      expect(const TextAppearance(opacity: 50), isNot(const TextAppearance()));
    });

    test('opacity is a percent', () {
      expect(() => TextAppearance(opacity: 101), throwsAssertionError);
      expect(() => ShapeAppearance(opacity: -1), throwsAssertionError);
    });
  });
}
