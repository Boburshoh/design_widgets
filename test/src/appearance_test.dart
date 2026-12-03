import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('copyWith', () {
    test('each appearance changes only what is given', () {
      const ShapeAppearance shape = ShapeAppearance(opacity: 50, cornerRadius: .all(4), cornerSmoothing: 60);
      expect(shape.copyWith(), shape);
      expect(
        shape.copyWith(blendMode: .multiply, cornerRadius: const CornerRadius.all(8)),
        const ShapeAppearance(opacity: 50, cornerRadius: .all(8), cornerSmoothing: 60, blendMode: .multiply),
      );
      expect(const TextAppearance().copyWith(opacity: 20), const TextAppearance(opacity: 20));
      expect(
        const GroupAppearance(opacity: 20).copyWith(blendMode: .normal),
        const GroupAppearance(opacity: 20, blendMode: .normal),
      );
      final Appearance appearance = shape;
      expect(appearance.copyWith(opacity: 10), isA<ShapeAppearance>());
    });
  });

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
