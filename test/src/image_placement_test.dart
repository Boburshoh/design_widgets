import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show ImageFillRendering;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const Size picture = Size(40, 20);
  const AssetImage provider = AssetImage('picture');

  test('Fill and Fit center the picture in wide, tall, and proportional boxes', () {
    for (final (Size size, Rect fill, Rect fit) in <(Size, Rect, Rect)>[
      (const Size(130, 42), const Rect.fromLTWH(0, -11.5, 130, 65), const Rect.fromLTWH(23, 0, 84, 42)),
      (const Size(40, 90), const Rect.fromLTWH(-70, 0, 180, 90), const Rect.fromLTWH(0, 35, 40, 20)),
      (const Size(100, 50), const Rect.fromLTWH(0, 0, 100, 50), const Rect.fromLTWH(0, 0, 100, 50)),
    ]) {
      final Rect box = Offset.zero & size;
      expect(_placed(const ImageFill(provider), box, picture), fill);
      expect(_placed(const ImageFill(provider, scaleMode: .fit), box, picture), fit);
    }
  });

  test('Crop maps both translated picture axes and incorporates its own turn', () {
    const Rect box = Rect.fromLTWH(0, 0, 100, 60);
    const ImageFill crop = ImageFill(
      provider,
      scaleMode: .crop,
      imageTransform: ImageTransform(m00: 1.25, m02: -0.125, m11: 1.5, m12: -0.25),
    );
    final Rect placed = _placed(crop, box, picture);
    expect(placed.left, closeTo(10, 1e-9));
    expect(placed.top, closeTo(10, 1e-9));
    expect(placed.width, closeTo(80, 1e-9));
    expect(placed.height, closeTo(40, 1e-9));
    const ImageFill turned = ImageFill(
      provider,
      scaleMode: .crop,
      rotation: 180,
      imageTransform: ImageTransform(m00: 0, m01: 1, m10: -5 / 6, m11: 0, m12: 11 / 12),
    );
    final Matrix4 matrix = turned.placementIn(box, picture)!;
    final Rect extent = MatrixUtils.transformRect(matrix, Offset.zero & picture);
    expect(extent.left, closeTo(-10, 1e-9));
    expect(extent.width, closeTo(120, 1e-9));
    expect(extent.height, 60);
    final Offset oldBottomLeft = MatrixUtils.transformPoint(matrix, const Offset(0, 20));
    expect(oldBottomLeft.dx, closeTo(-10, 1e-9));
    expect(oldBottomLeft.dy, 0);
  });

  test('Tile uses the same top left at 50%, 200%, and after a turn', () {
    const Rect box = Rect.fromLTWH(12, 8, 100, 60);
    const ImageFill tile = ImageFill(provider, scaleMode: .tile);
    expect(_placed(tile.copyWith(scalingFactor: 50), box, picture), const Rect.fromLTWH(12, 8, 20, 10));
    expect(_placed(tile.copyWith(scalingFactor: 200), box, picture), const Rect.fromLTWH(12, 8, 80, 40));
    expect(_placed(tile.copyWith(rotation: 90), box, picture), const Rect.fromLTWH(12, 8, 20, 40));
  });

  test('Placement is empty for an empty box, empty picture or singular crop', () {
    const ImageFill fill = ImageFill(provider);
    const Rect box = Rect.fromLTWH(12, 8, 100, 60);
    expect(fill.placementIn(Rect.zero, picture), isNull);
    expect(fill.placementIn(box, Size.zero), isNull);
    expect(
      fill.copyWith(scaleMode: .crop, imageTransform: const ImageTransform(m00: 0)).placementIn(box, picture),
      isNull,
    );
  });
}

Rect _placed(ImageFill fill, Rect box, Size picture) =>
    MatrixUtils.transformRect(fill.placementIn(box, picture)!, Offset.zero & picture);
