import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the text drop-shadow factory forwards showing behind transparent areas', () {
    expect(
      const TextEffect.dropShadow(y: 0, blur: 0, color: HexColor(0), showBehind: true),
      const TextDropShadow(y: 0, blur: 0, color: HexColor(0), showBehind: true),
    );
  });
  group('copyWith', () {
    const HexColor black = HexColor(0x000000);
    const HexColor red = HexColor(0xFF0000);

    test('a shadow changes only what is given and keeps its kind', () {
      const DropShadow drop = DropShadow(y: 4, blur: 4, spread: 2, color: black, showBehind: true);
      expect(drop.copyWith(), drop);
      expect(
        drop.copyWith(blur: 8, blendMode: .multiply),
        const DropShadow(y: 4, blur: 8, spread: 2, color: black, blendMode: .multiply, showBehind: true),
      );
      expect(drop.copyWith(showBehind: false).showBehind, isFalse);
      const InnerShadow inner = InnerShadow(y: 0, blur: 3, spread: 1, color: black);
      expect(inner.copyWith(spread: -2), const InnerShadow(y: 0, blur: 3, spread: -2, color: black));
      const TextDropShadow textDrop = TextDropShadow(y: 0, blur: 2, color: black);
      expect(
        textDrop.copyWith(color: red, showBehind: true),
        const TextDropShadow(y: 0, blur: 2, color: red, showBehind: true),
      );
      const TextInnerShadow textInner = TextInnerShadow(y: 0, blur: 0, color: black);
      expect(textInner.copyWith(x: 1, y: -3), const TextInnerShadow(x: 1, y: -3, blur: 0, color: black));
      final ShadowEffect shadow = inner;
      expect(shadow.copyWith(color: red), isA<InnerShadow>());
    });

    test('a progressive blur changes its amounts and handles alone', () {
      const ProgressiveBlur blur = ProgressiveBlur(end: 8);
      expect(blur.copyWith(), blur);
      expect(
        blur.copyWith(start: 2, endHandle: const GradientHandle(1, 0.5)),
        const ProgressiveBlur(start: 2, end: 8, endHandle: GradientHandle(1, 0.5)),
      );
    });

    test('noise effects take nested Mono, Duo and Multi settings for shapes and texts', () {
      const List<ShapeEffect> shapes = <ShapeEffect>[
        .noise(.mono(color: black)),
        .noise(.duo(color: black, secondaryColor: red)),
        .noise(.multi(opacity: 25)),
      ];
      const List<TextEffect> texts = <TextEffect>[
        .noise(.mono(color: black)),
        .noise(.duo(color: black, secondaryColor: red)),
        .noise(.multi(opacity: 25)),
      ];
      expect(texts, shapes);
      expect((shapes[0] as NoiseEffect).noise, const Noise.mono(color: black));
      expect((shapes[1] as NoiseEffect).noise, const Noise.duo(color: black, secondaryColor: red));
      expect((shapes[2] as NoiseEffect).noise, const Noise.multi(opacity: 25));
      expect((shapes[0] as NoiseEffect).copyWith(noise: const Noise.multi(opacity: 25)), shapes[2]);
    });

    test('a noise seed belongs to each coloring and is kept or cleared explicitly', () {
      const Noise mono = .mono(color: black, seed: 4380);
      const Noise duo = .duo(color: black, secondaryColor: red, seed: 2987);
      const Noise multi = .multi(opacity: 55, seed: 4251);
      for (final Noise noise in <Noise>[mono, duo, multi]) {
        expect(noise.copyWith(density: 50).seed, noise.seed);
        expect(noise.copyWith(seed: 1).seed, 1);
        expect(noise.copyWith(clear: {.seed}).seed, isNull);
        expect(noise, isNot(noise.copyWith(seed: 2)));
        expect(noise, noise.copyWith());
        expect(noise.hashCode, noise.copyWith().hashCode);
      }
    });

    test('noise constructors expose each coloring separately', () {
      const DuoNoise duo = DuoNoise(color: black, secondaryColor: red);
      expect(duo.copyWith(density: 50), const Noise.duo(density: 50, color: black, secondaryColor: red));
      expect(duo.copyWith(secondaryColor: black), const Noise.duo(color: black, secondaryColor: black));
      expect(const Noise.multi(opacity: 25), const MultiNoise(opacity: 25));
      const MultiNoise multi = MultiNoise(opacity: 25);
      expect(multi.copyWith(opacity: 50, density: 40), const Noise.multi(opacity: 50, density: 40));
      expect(multi.copyWith(), multi);
      expect(multi.hashCode, const Noise.multi(opacity: 25).hashCode);
      expect(() => MultiNoise(opacity: -1), throwsAssertionError);
      expect(() => MultiNoise(opacity: 101), throwsAssertionError);
      expect(
        const Noise.mono(color: black).copyWith(size: const NoiseSize(0.5, 0.5).copyWith(y: 2)),
        const Noise.mono(size: NoiseSize(0.5, 2), color: black),
      );
    });

    test('a glass and its light change only what is given', () {
      const Glass glass = Glass();
      expect(glass.copyWith(), glass);
      expect(glass.copyWith(frost: Glass.maxFrost, depth: Glass.minDepth), const Glass(frost: 100, depth: 1));
      expect(
        glass.copyWith(light: glass.light.copyWith(angle: 90)),
        const Glass(light: GlassLight(angle: 90, intensity: 80)),
      );
    });
  });

  group('Effect', () {
    test('drop and inner shadows with identical values are not equal', () {
      const HexColor color = HexColor(0x000000);
      expect(const DropShadow(y: 0, blur: 4, color: color), const DropShadow(y: 0, blur: 4, color: color));
      expect(const DropShadow(y: 0, blur: 4, color: color), isNot(const InnerShadow(y: 0, blur: 4, color: color)));
    });

    test('new effects use the standard offset, blur, spread and color', () {
      const HexColor color = HexColor(0x000000, opacity: 25);
      expect(const ShapeEffect.dropShadow(), const DropShadow(x: 0, y: 4, blur: 4, spread: 0, color: color));
      expect(const ShapeEffect.innerShadow(), const InnerShadow(x: 0, y: 4, blur: 4, spread: 0, color: color));
      expect(const TextEffect.dropShadow(), const TextDropShadow(x: 0, y: 4, blur: 4, color: color));
      expect(const TextEffect.innerShadow(), const TextInnerShadow(x: 0, y: 4, blur: 4, color: color));
      expect(const Noise.mono(), const MonoNoise(color: color));
    });

    test('both coordinates take part in equality', () {
      expect(const InnerShadow(x: 1, y: 2), const InnerShadow(x: 1, y: 2));
      expect(const InnerShadow(x: 1, y: 2), isNot(const InnerShadow(x: 2, y: 2)));
      expect(const InnerShadow(x: 1, y: 2), isNot(const InnerShadow(x: 1, y: 3)));
    });
  });
}
