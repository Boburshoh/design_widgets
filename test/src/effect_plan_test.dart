import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/effect_plan.dart';
import 'package:design_widgets/src/effect_reach.dart' show effectsReach;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const HexColor _black = HexColor(0x000000, opacity: 50);
const DropShadow _drop = DropShadow(x: 2, y: 3, blur: 4, spread: 1, color: _black);
const DropShadow _dropBehind = DropShadow(y: 0, blur: 2, color: _black, showBehind: true, blendMode: .multiply);
const InnerShadow _inner = InnerShadow(x: -1, y: 0, blur: 3, spread: 2, color: _black);
const TextDropShadow _textDrop = TextDropShadow(y: 2, blur: 1, color: _black, showBehind: true);
const TextInnerShadow _textInner = TextInnerShadow(y: 0, blur: 1, color: _black);
const LayerBlur _blur4 = LayerBlur(.uniform(4));
const LayerBlur _blur2 = LayerBlur(.uniform(2));
const BackgroundBlur _backgroundBlur = BackgroundBlur(.uniform(6));
const BackgroundBlur _otherBackgroundBlur = BackgroundBlur(.uniform(1));
const NoiseEffect _noise = NoiseEffect(Noise.mono(color: HexColor(0x000000)));
const NoiseEffect _otherNoise = NoiseEffect(Noise.mono(color: HexColor(0xFFFFFF)));
const Glass _glass = Glass();
const Glass _otherGlass = Glass(frost: 9);

/// One of every kind of shape effect, topmost first.
const List<ShapeEffect> _shapeEffects = <ShapeEffect>[
  _drop,
  _blur4,
  _inner,
  _backgroundBlur,
  _noise,
  _dropBehind,
  _glass,
  _blur2,
  _otherBackgroundBlur,
  _otherNoise,
  _otherGlass,
];

void main() {
  setUp(effectReports.forget);

  group('EffectPlan sorts effects by what draws them', () {
    test('a rectangle draws every kind', () {
      final EffectPlan<ShapeEffect> plan = EffectPlan(_shapeEffects, layer: .rectangle);
      // Shadows and noises paint the bottommost first; layer blurs are listed topmost first.
      expect(plan.dropShadows, <CastShadow>[
        CastShadow.of(_dropBehind, showBehind: true),
        CastShadow.of(_drop, spread: 1),
      ]);
      expect(plan.innerShadows, <CastShadow>[CastShadow.of(_inner, spread: 2)]);
      expect(plan.shadowEffects, const <ShapeEffect>[_drop, _inner, _dropBehind]);
      expect(plan.filters, const <EffectFilter>[BlurFilter(UniformBlur(4)), BlurFilter(UniformBlur(2))]);
      expect(plan.noises, <Noise>[_otherNoise.noise, _noise.noise]);
      // Only the topmost background blur and glass are drawn.
      expect(plan.backgroundBlur, _backgroundBlur);
      expect(plan.glass, _glass);
    });

    test('a text draws noise and glass', () {
      const List<TextEffect> effects = <TextEffect>[_textDrop, _noise, _textInner, _backgroundBlur, _glass, _blur2];
      final EffectPlan<TextEffect> plan = EffectPlan(effects, layer: .text);
      expect(plan.dropShadows, <CastShadow>[CastShadow.of(_textDrop, showBehind: true)]);
      expect(plan.innerShadows, <CastShadow>[CastShadow.of(_textInner)]);
      expect(plan.filters, const <EffectFilter>[BlurFilter(UniformBlur(2))]);
      expect(plan.backgroundBlur, _backgroundBlur);
      expect(plan.noises, <Noise>[_noise.noise]);
      expect(plan.glass, _glass);
    });

    test('a frame draws no noise yet', () {
      final EffectPlan<ShapeEffect> plan = EffectPlan(_shapeEffects, layer: .frame);
      expect(plan.dropShadows, hasLength(2));
      expect(plan.backgroundBlur, _backgroundBlur);
      expect(plan.glass, _glass);
      expect(plan.noises, isEmpty);
    });

    test('a group draws its shadows and layer blurs alone', () {
      final EffectPlan<ShapeEffect> plan = EffectPlan(_shapeEffects, layer: .group);
      expect(plan.dropShadows, hasLength(2));
      expect(plan.innerShadows, hasLength(1));
      expect(plan.filters, hasLength(2));
      expect(plan.backgroundBlur, isNull);
      expect(plan.glass, isNull);
      expect(plan.noises, isEmpty);
    });
  });

  test('a cast shadow keeps its effect\'s look, and a text\'s has no spread', () {
    final CastShadow shadow = EffectPlan(const <ShapeEffect>[_drop], layer: .rectangle).dropShadows.single;
    expect(
      (shadow.offset, shadow.blur, shadow.spread, shadow.color, shadow.blendMode),
      (const Offset(2, 3), 4, 1, _black, PaintBlendMode.normal),
    );
    expect(shadow.showBehind, isFalse);
    expect(shadow.sigma, 4 / 2.3548);
    expect(EffectPlan(const <TextEffect>[_textDrop], layer: .text).dropShadows.single.spread, 0);
  });

  test('its reach is the effects\' reach, without the shadows when asked', () {
    final EffectPlan<ShapeEffect> plan = EffectPlan(_shapeEffects, layer: .rectangle);
    expect(plan.reach(), effectsReach(_shapeEffects));
    expect(plan.reach(spread: false), effectsReach(_shapeEffects, spread: false));
    expect(plan.reach(shadows: false), 4 * 1.5 + 2 * 1.5);
  });

  test('it says whether it casts, blends or holds layer blurs alone', () {
    expect(EffectPlan(const <ShapeEffect>[_blur2, _blur4], layer: .rectangle).blursAlone, isTrue);
    expect(EffectPlan(const <ShapeEffect>[], layer: .rectangle).blursAlone, isTrue);
    expect(EffectPlan(const <ShapeEffect>[_blur2, _glass], layer: .rectangle).blursAlone, isFalse);
    expect(EffectPlan(const <ShapeEffect>[_blur2], layer: .rectangle).casts, isFalse);
    expect(EffectPlan(const <ShapeEffect>[_inner], layer: .rectangle).casts, isTrue);
    expect(EffectPlan(const <ShapeEffect>[_drop], layer: .rectangle).blends, isFalse);
    expect(EffectPlan(const <ShapeEffect>[_drop, _dropBehind], layer: .rectangle).blends, isTrue);
    expect(
      EffectPlan(const <TextEffect>[NoiseEffect(Noise.mono(color: _black, blendMode: .multiply))], layer: .text).blends,
      isTrue,
    );
  });

  test('plans of equal effects for one kind of layer are equal', () {
    expect(
      EffectPlan(<ShapeEffect>[_drop, _blur2], layer: .group),
      EffectPlan(const <ShapeEffect>[_drop, _blur2], layer: .group),
    );
    expect(
      EffectPlan(const <ShapeEffect>[_drop], layer: .group),
      isNot(EffectPlan(const <ShapeEffect>[_drop], layer: .frame)),
    );
  });

  group('effects a kind of layer doesn\'t draw yet', () {
    late List<String> printed;
    setUp(() {
      printed = <String>[];
      final DebugPrintCallback saved = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => printed.add(message!);
      addTearDown(() => debugPrint = saved);
    });

    test('are each reported once, by kind of effect and of layer', () {
      EffectPlan(_shapeEffects, layer: .frame);
      EffectPlan(_shapeEffects, layer: .frame);
      EffectPlan(const <TextEffect>[_noise, _glass], layer: .text);
      EffectPlan(const <TextEffect>[_otherNoise], layer: .text);
      expect(printed, <String>[
        'DesignFrame doesn\'t draw NoiseEffect yet: design_widgets draws the frame without it.',
      ]);
    });

    test('aren\'t reported where every effect is drawn', () {
      EffectPlan(_shapeEffects, layer: .rectangle);
      expect(printed, isEmpty);
    });
  });
}
