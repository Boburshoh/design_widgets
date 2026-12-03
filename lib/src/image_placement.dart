import 'dart:math' as math;

import 'package:flutter/rendering.dart' show Matrix4, Offset, Rect, Size;

import 'fill.dart';

/// The geometry of an image fill's placement.
extension ImageFillRendering on ImageFill {
  /// Maps [picture]'s pixels into the layer at [box].
  ///
  /// The matrix positions one tile in Tile mode and treats each source pixel as one unit before scaling.
  /// Returns `null` for an empty box, an empty picture, or a crop with no inverse.
  Matrix4? placementIn(Rect box, Size picture) => _imageToLayer(this, box, picture, density: 1);
}

Matrix4? _imageToLayer(ImageFill fill, Rect box, Size picture, {required double density}) {
  if (box.isEmpty || picture.isEmpty) return null;
  final bool quarterTurn = fill.rotation == 90 || fill.rotation == 270;
  final Size turned = quarterTurn ? Size(picture.height, picture.width) : picture;
  return switch (fill.scaleMode) {
    .fill => _fill(box, picture, turned, fill.rotation),
    .fit => _fit(box, picture, turned, fill.rotation),
    .crop => _crop(box, picture, fill.imageTransform),
    .tile => _tile(box, picture, fill.rotation, fill.scalingFactor / 100 / density),
  };
}

/// Maps the layer into normalized picture coordinates.
Matrix4? layerToPicture(ImageFill fill, Rect box, Size picture, {required double density}) {
  if (box.isEmpty || picture.isEmpty) return null;
  if (fill.scaleMode == .crop) {
    final ImageTransform crop = fill.imageTransform;
    return _affine(crop.m00, crop.m10, crop.m01, crop.m11, crop.m02, crop.m12)
      ..scaleByDouble(1 / box.width, 1 / box.height, 1, 1)
      ..translateByDouble(-box.left, -box.top, 0, 1);
  }
  final Matrix4? inverse = Matrix4.tryInvert(_imageToLayer(fill, box, picture, density: density)!);
  if (inverse == null) return null;
  return Matrix4.diagonal3Values(1 / picture.width, 1 / picture.height, 1)..multiply(inverse);
}

Matrix4 _fill(Rect box, Size picture, Size turned, int rotation) =>
    _centered(box, picture, turned, rotation, math.max(box.width / turned.width, box.height / turned.height));

Matrix4 _fit(Rect box, Size picture, Size turned, int rotation) =>
    _centered(box, picture, turned, rotation, math.min(box.width / turned.width, box.height / turned.height));

Matrix4 _centered(Rect box, Size picture, Size turned, int rotation, double scale) =>
    _placed(box.center - Offset(turned.width * scale, turned.height * scale) / 2, picture, rotation, scale);

Matrix4? _crop(Rect box, Size picture, ImageTransform crop) {
  final Matrix4? toLayer = Matrix4.tryInvert(_affine(crop.m00, crop.m10, crop.m01, crop.m11, crop.m02, crop.m12));
  if (toLayer == null) return null;
  return Matrix4.translationValues(box.left, box.top, 0)
    ..scaleByDouble(box.width, box.height, 1, 1)
    ..multiply(toLayer)
    ..scaleByDouble(1 / picture.width, 1 / picture.height, 1, 1);
}

Matrix4 _tile(Rect box, Size picture, int rotation, double scale) => _placed(box.topLeft, picture, rotation, scale);

Matrix4 _placed(Offset at, Size picture, int rotation, double scale) => Matrix4.translationValues(at.dx, at.dy, 0)
  ..scaleByDouble(scale, scale, 1, 1)
  ..multiply(switch (rotation) {
    90 => _affine(0, 1, -1, 0, picture.height, 0),
    180 => _affine(-1, 0, 0, -1, picture.width, picture.height),
    270 => _affine(0, -1, 1, 0, 0, picture.width),
    _ => Matrix4.identity(),
  });

Matrix4 _affine(double xx, double xy, double yx, double yy, double dx, double dy) =>
    Matrix4(xx, xy, 0, 0, yx, yy, 0, 0, 0, 0, 1, 0, dx, dy, 0, 1);
