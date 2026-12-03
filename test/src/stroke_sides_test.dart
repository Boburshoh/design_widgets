import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show StrokeRendering, StrokeSidesRendering;
import 'package:design_widgets/src/rectangle_stroke_sides.dart';
import 'package:design_widgets/src/sided_outline.dart';
import 'package:flutter_test/flutter_test.dart';

/// A stroke whose sides are set apart, each its own weight.
void main() {
  test('copyWith changes only the sides given', () {
    expect(const StrokeSides.all(2).copyWith(left: 0), const StrokeSides(top: 2, right: 2, bottom: 2));
    expect(const StrokeSides(top: 1).copyWith(), const StrokeSides(top: 1));
  });

  const Stroke mixed = Stroke(
    fill: <Fill>[.solid(HexColor(0))],
    weight: 9,
    position: .outside,
    sides: StrokeSides(top: 1, right: 9, bottom: 3, left: 2),
  );

  test('each side reaches out by its own weight; the furthest is the outset', () {
    expect(outerOffsets(mixed), (top: 1.0, right: 9.0, bottom: 3.0, left: 2.0));
    expect(mixed.outset, 9);
    expect(const StrokeSides(top: 2, right: 2, bottom: 2, left: 2).even, isTrue);
    expect(const Stroke(fill: <Fill>[], weight: 0, position: .inside, sides: StrokeSides(left: 1)).shows, isFalse);
  });

  test('moved out, a rounded corner stays round, grown by the nearer side; moved in, it turns elliptical', () {
    const Rect box = Rect.fromLTWH(0, 0, 100, 60);
    final Path out = sidedOutline(box, const .all(16), outerOffsets(mixed), .miter);
    expect(out.getBounds(), const Rect.fromLTRB(-2, -1, 109, 63));
    // The top-right corner: radius 16 + 1, the top's offset, nearer than the right's 9.
    expect(out.contains(const Offset(109 - 17 + 12.1, -1 + 17 - 12.1)), isFalse);
    expect(out.contains(const Offset(109 - 17 + 11.9, -1 + 17 - 11.9)), isTrue);
    final Path inner = sidedOutline(box, const .all(16), innerOffsets(mixed), .miter);
    expect(inner.getBounds(), box);
  });

  test('a sharp corner moved out is cut across by a bevel, rounded by a round join, square by a miter', () {
    const Rect box = Rect.fromLTWH(0, 0, 100, 60);
    const SideOffsets by = (top: 1, right: 9, bottom: 3, left: 2);
    // The bottom-right corner's outermost point.
    const Offset corner = Offset(108.9, 62.9);
    expect(sidedOutline(box, .zero, by, .miter).contains(corner), isTrue);
    expect(sidedOutline(box, .zero, by, .bevel).contains(corner), isFalse);
    expect(sidedOutline(box, .zero, by, .round).contains(corner), isFalse);
    expect(sidedOutline(box, .zero, by, .round).contains(const Offset(106, 61)), isTrue);
  });
}
