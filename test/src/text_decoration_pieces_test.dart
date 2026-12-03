import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/text_decorations.dart';
import 'package:flutter_test/flutter_test.dart';

/// An underline that skips ink, broken where letters cross it. The README: "An underline … breaks where a letter
/// reaches down through it, as far again either side as it is thick (at most 6.5)", and "Dotted and wavy underlines
/// run along the same pieces (0.6 as much room left at letters)". The expected values were read from the decoration's
/// drawing before its piece geometry moved out of it (2026-11-13).
void main() {
  /// The pieces of a band from 0 to 100 across, its top at 20, [thickness] thick, that letters cross at [crossings].
  List<List<double>> pieces(double thickness, UnderlineStyle style, List<(double, double)> crossings) => <List<double>>[
    for (final Rect r in underlinePieces(
      Rect.fromLTRB(0, 20, 100, 20 + thickness),
      crossings,
      pad: skipInkPad(thickness, style),
      thickness: thickness,
    ))
      <double>[r.left, r.top, r.right, r.bottom],
  ];

  test('a solid underline leaves as much room either side of a letter as it is thick, gaps that meet merging', () {
    expect(pieces(2, .solid, <(double, double)>[(30, 35), (10, 12), (33, 40), (98, 99)]), <List<double>>[
      <double>[0, 20, 8, 22],
      <double>[14, 20, 28, 22],
      <double>[42, 20, 96, 22],
    ]);
  });

  test('a dotted or wavy one leaves 0.6 as much', () {
    expect(pieces(2, .dotted, <(double, double)>[(30, 35), (10, 12)]), <List<double>>[
      <double>[0, 20, 8.8, 22],
      <double>[13.2, 20, 28.8, 22],
      <double>[36.2, 20, 100, 22],
    ]);
    expect(skipInkPad(2, .wavy), skipInkPad(2, .dotted));
  });

  test('a thick one leaves at most 6.5', () {
    expect(skipInkPad(10, .solid), 6.5);
    expect(pieces(10, .wavy, <(double, double)>[(30, 35), (50, 52)]), <List<double>>[
      <double>[0, 20, 23.5, 30],
      <double>[58.5, 20, 100, 30],
    ]);
  });

  test('a piece narrower than half the line is thick is left out', () {
    expect(pieces(4, .solid, <(double, double)>[(0, 50), (55.5, 95)]), isEmpty);
  });
}
