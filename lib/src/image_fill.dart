part of 'fill.dart';

/// How a picture is placed in a layer's box.
enum ImageScaleMode {
  /// Centers the picture and scales it to cover the box.
  fill,

  /// Centers the picture and scales it to fit inside the box.
  fit,

  /// Places the picture by an affine transform.
  crop,

  /// Repeats the scaled picture from the top-left corner.
  tile,
}

/// A picture painted in a fill or stroke.
final class ImageFill extends Fill {
  /// Creates a picture paint.
  const ImageFill(
    this.image, {
    this.scaleMode = .fill,
    this.rotation = 0,
    this.scalingFactor = 100,
    this.imageTransform = const ImageTransform(),
    this.filters = const ImageFilters(),
    this.opacity = 100,
    super.blendMode,
  }) : assert(rotation == 0 || rotation == 90 || rotation == 180 || rotation == 270, 'rotation must be a quarter turn'),
       assert(scalingFactor >= 1 && scalingFactor <= 10000, 'scalingFactor must be 1–10000'),
       assert(opacity >= 0 && opacity <= 100, 'opacity must be 0–100');

  /// The provider that supplies the picture.
  final ImageProvider<Object> image;

  /// The placement of the picture within the layer.
  final ImageScaleMode scaleMode;

  /// The clockwise turn in degrees for Fill, Fit, and Tile.
  final int rotation;

  /// The tile size as a percentage of the picture's size, from 1 to 10,000.
  final double scalingFactor;

  /// The mapping from normalized layer coordinates to normalized picture coordinates in Crop.
  final ImageTransform imageTransform;

  /// The picture's color and tone adjustments.
  final ImageFilters filters;

  /// The strength of the paint, from 0 to 100 percent.
  final double opacity;

  /// Copies this paint with the supplied fields changed.
  @override
  ImageFill copyWith({
    ImageProvider<Object>? image,
    ImageScaleMode? scaleMode,
    int? rotation,
    double? scalingFactor,
    ImageTransform? imageTransform,
    ImageFilters? filters,
    double? opacity,
    PaintBlendMode? blendMode,
  }) => ImageFill(
    image ?? this.image,
    scaleMode: scaleMode ?? this.scaleMode,
    rotation: rotation ?? this.rotation,
    scalingFactor: scalingFactor ?? this.scalingFactor,
    imageTransform: imageTransform ?? this.imageTransform,
    filters: filters ?? this.filters,
    opacity: opacity ?? this.opacity,
    blendMode: blendMode ?? this.blendMode,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImageFill &&
          other.image == image &&
          other.scaleMode == scaleMode &&
          other.rotation == rotation &&
          other.scalingFactor == scalingFactor &&
          other.imageTransform == imageTransform &&
          other.filters == filters &&
          other.opacity == opacity &&
          other.blendMode == blendMode;

  @override
  int get hashCode =>
      Object.hash(image, scaleMode, rotation, scalingFactor, imageTransform, filters, opacity, blendMode);

  @override
  String toString() {
    final List<String> arguments = <String>[
      _providerCode(image),
      if (scaleMode != .fill) 'scaleMode: ${dartLiteral(scaleMode)}',
      if (rotation != 0) 'rotation: $rotation',
      if (scalingFactor != 100) 'scalingFactor: ${dartLiteral(scalingFactor)}',
      if (imageTransform != const ImageTransform()) 'imageTransform: $imageTransform',
      if (filters != const ImageFilters()) 'filters: $filters',
      if (opacity != 100) 'opacity: ${dartLiteral(opacity)}',
      if (blendMode != .normal) 'blendMode: ${dartLiteral(blendMode)}',
    ];
    return 'Fill.image(${arguments.join(', ')})';
  }
}

String _providerCode(ImageProvider<Object> image) => switch (image) {
  AssetImage(:final assetName, :final package) => dartConstructor(
    'AssetImage',
    positional: <Object?>[assetName],
    named: <String, Object?>{'package': package},
  ),
  NetworkImage(:final url, :final scale, :final headers, :final webHtmlElementStrategy) => dartConstructor(
    'NetworkImage',
    positional: <Object?>[url],
    named: <String, Object?>{
      if (scale != 1) 'scale': scale,
      'headers': headers,
      if (webHtmlElementStrategy != WebHtmlElementStrategy.never) 'webHtmlElementStrategy': webHtmlElementStrategy,
    },
  ),
  ExactAssetImage(:final assetName, :final scale, :final package) => dartConstructor(
    'ExactAssetImage',
    positional: <Object?>[assetName],
    named: <String, Object?>{if (scale != 1) 'scale': scale, 'package': package},
  ),
  _ => image.toString(),
};

/// An affine mapping from the layer's normalized coordinates to the picture's normalized coordinates.
///
/// The two rows map a point `(u, v)` to `(m00*u + m01*v + m02, m10*u + m11*v + m12)`.
@immutable
final class ImageTransform {
  /// Creates a crop transform, with the identity mapping as the default.
  const ImageTransform({this.m00 = 1, this.m01 = 0, this.m02 = 0, this.m10 = 0, this.m11 = 1, this.m12 = 0})
    : assert(m00 > double.negativeInfinity && m00 < double.infinity, 'm00 must be finite'),
      assert(m01 > double.negativeInfinity && m01 < double.infinity, 'm01 must be finite'),
      assert(m02 > double.negativeInfinity && m02 < double.infinity, 'm02 must be finite'),
      assert(m10 > double.negativeInfinity && m10 < double.infinity, 'm10 must be finite'),
      assert(m11 > double.negativeInfinity && m11 < double.infinity, 'm11 must be finite'),
      assert(m12 > double.negativeInfinity && m12 < double.infinity, 'm12 must be finite');

  /// The layer's horizontal contribution to the picture's horizontal coordinate.
  final double m00;

  /// The layer's vertical contribution to the picture's horizontal coordinate.
  final double m01;

  /// The horizontal translation in normalized picture units.
  final double m02;

  /// The layer's horizontal contribution to the picture's vertical coordinate.
  final double m10;

  /// The layer's vertical contribution to the picture's vertical coordinate.
  final double m11;

  /// The vertical translation in normalized picture units.
  final double m12;

  /// Copies this transform with the supplied coefficients changed.
  ImageTransform copyWith({double? m00, double? m01, double? m02, double? m10, double? m11, double? m12}) =>
      ImageTransform(
        m00: m00 ?? this.m00,
        m01: m01 ?? this.m01,
        m02: m02 ?? this.m02,
        m10: m10 ?? this.m10,
        m11: m11 ?? this.m11,
        m12: m12 ?? this.m12,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImageTransform &&
          other.m00 == m00 &&
          other.m01 == m01 &&
          other.m02 == m02 &&
          other.m10 == m10 &&
          other.m11 == m11 &&
          other.m12 == m12;

  @override
  int get hashCode => Object.hash(m00, m01, m02, m10, m11, m12);

  @override
  String toString() => dartConstructor(
    'ImageTransform',
    named: <String, Object?>{
      if (m00 != 1) 'm00': m00,
      if (m01 != 0) 'm01': m01,
      if (m02 != 0) 'm02': m02,
      if (m10 != 0) 'm10': m10,
      if (m11 != 1) 'm11': m11,
      if (m12 != 0) 'm12': m12,
    },
  );
}

/// Tone and color adjustments to a picture, each from −1 to 1.
@immutable
final class ImageFilters {
  /// Creates picture adjustments, with zero as the neutral value for each.
  const ImageFilters({
    this.exposure = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.temperature = 0,
    this.tint = 0,
    this.highlights = 0,
    this.shadows = 0,
  }) : assert(exposure >= -1 && exposure <= 1, 'exposure must be −1–1'),
       assert(contrast >= -1 && contrast <= 1, 'contrast must be −1–1'),
       assert(saturation >= -1 && saturation <= 1, 'saturation must be −1–1'),
       assert(temperature >= -1 && temperature <= 1, 'temperature must be −1–1'),
       assert(tint >= -1 && tint <= 1, 'tint must be −1–1'),
       assert(highlights >= -1 && highlights <= 1, 'highlights must be −1–1'),
       assert(shadows >= -1 && shadows <= 1, 'shadows must be −1–1');

  /// The overall exposure adjustment.
  final double exposure;

  /// The lightness contrast adjustment.
  final double contrast;

  /// The intensity of the picture's colors.
  final double saturation;

  /// The shift along the blue-to-yellow axis.
  final double temperature;

  /// The shift along the green-to-magenta axis.
  final double tint;

  /// The exposure adjustment for lighter pixels.
  final double highlights;

  /// The exposure adjustment for darker pixels.
  final double shadows;

  /// Copies these adjustments with the supplied values changed.
  ImageFilters copyWith({
    double? exposure,
    double? contrast,
    double? saturation,
    double? temperature,
    double? tint,
    double? highlights,
    double? shadows,
  }) => ImageFilters(
    exposure: exposure ?? this.exposure,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    temperature: temperature ?? this.temperature,
    tint: tint ?? this.tint,
    highlights: highlights ?? this.highlights,
    shadows: shadows ?? this.shadows,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImageFilters &&
          other.exposure == exposure &&
          other.contrast == contrast &&
          other.saturation == saturation &&
          other.temperature == temperature &&
          other.tint == tint &&
          other.highlights == highlights &&
          other.shadows == shadows;

  @override
  int get hashCode => Object.hash(exposure, contrast, saturation, temperature, tint, highlights, shadows);

  @override
  String toString() => dartConstructor(
    'ImageFilters',
    named: <String, Object?>{
      if (exposure != 0) 'exposure': exposure,
      if (contrast != 0) 'contrast': contrast,
      if (saturation != 0) 'saturation': saturation,
      if (temperature != 0) 'temperature': temperature,
      if (tint != 0) 'tint': tint,
      if (highlights != 0) 'highlights': highlights,
      if (shadows != 0) 'shadows': shadows,
    },
  );
}
