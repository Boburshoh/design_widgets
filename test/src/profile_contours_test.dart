import 'dart:ui';

import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profiles retain original corners while dashes retain their contour direction', () {
    final OutlinePieces pieces = OutlinePieces()
      ..moveTo(Offset.zero)
      ..lineTo(const Offset(100, 0))
      ..lineTo(const Offset(100, 50))
      ..lineTo(const Offset(0, 50))
      ..close();
    final ProfileContour profile = pieces.profileContours.single;
    expect(profile.points, const <Offset>[Offset.zero, Offset(100, 0), Offset(100, 50), Offset(0, 50)]);
    expect(profile.curved, <bool>[false, false, false, false]);
    expect(profile.closed, isTrue);
    final PathMetric firstDash = pieces.contours.single.first.computeMetrics().single;
    expect(firstDash.getTangentForOffset(firstDash.length)!.position, const Offset(0, 50));
  });

  test('curve boundaries remain exact and only curve chords are marked curved', () {
    final OutlinePieces pieces = OutlinePieces()
      ..moveTo(Offset.zero)
      ..lineTo(const Offset(40, 0))
      ..quadTo(const Offset(50, 0), const Offset(50, 10))
      ..lineTo(const Offset(50, 50))
      ..close();
    final ProfileContour contour = pieces.profileContours.single;
    final int curve = contour.points.indexOf(const Offset(40, 0));
    final int straight = contour.points.indexOf(const Offset(50, 10));
    expect(curve, greaterThan(0));
    expect(straight, greaterThan(curve));
    expect(contour.curved[0], isFalse);
    expect(contour.curved.sublist(curve, straight), everyElement(isTrue));
    expect(contour.curved[straight], isFalse);
  });

  test('an open contour keeps its final point after an empty closed contour', () {
    final OutlinePieces pieces = OutlinePieces()
      ..moveTo(Offset.zero)
      ..close()
      ..moveTo(const Offset(10, 20))
      ..lineTo(const Offset(30, 40));
    final ProfileContour contour = pieces.profileContours.single;
    expect(contour.closed, isFalse);
    expect(contour.points, const <Offset>[Offset(10, 20), Offset(30, 40)]);
  });
}
