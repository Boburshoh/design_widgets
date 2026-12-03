import 'effect.dart';

/// One pixel more round the bounds worked out for a drawing: its antialiased edge lies just past them.
const double boundsSlack = 1;

/// How far a blur spreads what it blurs, in blurs: past that it adds nothing that shows.
const double _reachPerBlur = 1.5;

/// How far past the silhouette a shadow at [x] and [y], blurred by [blur] and grown by [spread], can paint.
double shadowReach(double x, double y, double blur, double spread) =>
    x.abs() + y.abs() + spread.abs() + blur * _reachPerBlur;

/// How far past the silhouette a layer blur of [blur] blurs.
double layerBlurReach(Blur blur) => blur.maxBlur * _reachPerBlur;

/// How far past the silhouette [effect] can paint, grown by [spread]: a shadow as far as it's moved, grown and
/// blurred, a layer blur as far as its blur.
double effectReach(Effect effect, {double spread = 0}) => switch (effect) {
  ShadowEffect(:final x, :final y, :final blur) => shadowReach(x, y, blur, spread),
  LayerBlur(:final blur) => layerBlurReach(blur),
  DesignTexture(:final double radius, :final bool clipToShape) => clipToShape ? 0 : radius,
  BackgroundBlur() || NoiseEffect() || Glass() => 0,
};

/// How far past the silhouette [effects] can paint together: the farthest shadow, with each shape shadow's spread
/// unless [spread] is false, then blurred further by the layer blurs.
double effectsReach(Iterable<Effect> effects, {bool spread = true}) {
  double shadows = 0;
  double blurs = 0;
  for (final Effect e in effects) {
    switch (e) {
      case ShapeShadow(spread: final double grown):
        final double r = effectReach(e, spread: spread ? grown : 0);
        if (r > shadows) shadows = r;
      case TextShadow():
        final double r = effectReach(e);
        if (r > shadows) shadows = r;
      case LayerBlur() || DesignTexture():
        blurs += effectReach(e);
      case BackgroundBlur() || NoiseEffect() || Glass():
        break;
    }
  }
  return shadows + blurs;
}
