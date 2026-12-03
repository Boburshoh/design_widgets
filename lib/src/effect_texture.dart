part of 'effect.dart';

/// Fields that [DesignTexture.copyWith] can clear.
enum DesignTextureField {
  /// The noise field's seed.
  seed,
}

/// Displaces a layer's colors and alpha by a repeatable noise field.
final class DesignTexture extends Effect implements ShapeEffect, TextEffect {
  /// Creates a texture; [size] sets the grains across and down, and [radius] their displacement in pixels.
  const DesignTexture({this.size = const NoiseSize(4, 4), this.radius = 4, this.clipToShape = false, this.seed})
    : assert(radius >= 0 && radius <= maxRadius, 'radius must be within 0 and $maxRadius');

  /// The largest displacement radius the panel accepts.
  static const double maxRadius = 100;

  /// How big the noise field's grains are across and down.
  final NoiseSize size;

  /// How far the field displaces the content, in pixels.
  final double radius;

  /// Whether the displacement keeps the layer's original silhouette.
  final bool clipToShape;

  /// The repeatable field's seed; null uses the seedless field.
  final int? seed;

  /// This texture with the given properties changed. Include [DesignTextureField.seed] in [clear] to use the
  /// seedless field.
  DesignTexture copyWith({
    NoiseSize? size,
    double? radius,
    bool? clipToShape,
    int? seed,
    Set<DesignTextureField> clear = const {},
  }) => DesignTexture(
    size: size ?? this.size,
    radius: radius ?? this.radius,
    clipToShape: clipToShape ?? this.clipToShape,
    seed: clear.contains(DesignTextureField.seed) ? null : seed ?? this.seed,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DesignTexture &&
          other.size == size &&
          other.radius == radius &&
          other.clipToShape == clipToShape &&
          other.seed == seed;

  @override
  int get hashCode => Object.hash(DesignTexture, size, radius, clipToShape, seed);

  @override
  String toString() {
    const DesignTexture defaults = DesignTexture();
    return dartConstructor(
      'DesignTexture',
      named: <String, Object?>{
        if (size != defaults.size) 'size': size,
        if (radius != defaults.radius) 'radius': radius,
        if (clipToShape != defaults.clipToShape) 'clipToShape': clipToShape,
        'seed': seed,
      },
    );
  }
}
