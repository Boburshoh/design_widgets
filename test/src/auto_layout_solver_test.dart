import 'dart:ui';

import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('auto layout solver steps', () {
    test('breaks the lines by the lengths the layers have before they grow', () {
      // Grown, the last three are each 50 / 3 long, and summed along the line they pass its 88 by a rounding: breaking
      // on those lengths would put the last one on a second line.
      final result = layOutAutoLayout(
        const AutoLayoutAxes(direction: .horizontal, wrap: true, gap: 3, gapBetweenRows: 3, hugsAcross: true),
        const <AutoLayoutItem>[
          AutoLayoutItem(size: Size(17, 10)),
          AutoLayoutItem(size: Size(3, 7), fillsAlong: true, limits: SizeLimits(maxWidth: 9)),
          AutoLayoutItem(size: Size(3, 8), fillsAlong: true),
          AutoLayoutItem(size: Size(3, 8), fillsAlong: true),
          AutoLayoutItem(size: Size(3, 8), fillsAlong: true),
        ],
        size: const Size(88, 0),
      );

      expect(17 + 3 + 9 + 3 + 50 / 3 + 3 + 50 / 3 + 3 + 50 / 3, greaterThan(88));
      expect((result.width, result.height), (88, 10));
      expect(result.placed.map((AutoLayoutPlace? place) => place!.room.top), everyElement(0));
      expect(result.placed.map((AutoLayoutPlace? place) => place!.size.width), <double>[17, 9, 50 / 3, 50 / 3, 50 / 3]);
    });

    test('gives the space a capped layer leaves to the others on its line', () {
      final result = layOutAutoLayout(
        const AutoLayoutAxes(direction: .horizontal, wrap: true, gap: 6, gapBetweenRows: 3, hugsAcross: true),
        const <AutoLayoutItem>[
          AutoLayoutItem(size: Size(31, 10)),
          AutoLayoutItem(size: Size(3, 7), fillsAlong: true, limits: SizeLimits(maxWidth: 14)),
          AutoLayoutItem(size: Size(3, 8), fillsAlong: true, limits: SizeLimits(minWidth: 4)),
          AutoLayoutItem(size: Size(40, 12)),
        ],
        size: const Size(79, 0),
      );

      expect((result.width, result.height), (79, 25));
      expect(result.placed.map((AutoLayoutPlace? place) => place!.room), const <Rect>[
        Rect.fromLTWH(0, 0, 31, 10),
        Rect.fromLTWH(37, 0, 14, 7),
        Rect.fromLTWH(57, 0, 22, 8),
        Rect.fromLTWH(0, 13, 40, 12),
      ]);
      expect(result.placed.map((AutoLayoutPlace? place) => place!.widthSet), <bool>[false, true, true, false]);
    });

    test('stretches text before hugging its rewrapped height down a column', () {
      final List<double> asked = <double>[];
      final result = layOutAutoLayout(
        const AutoLayoutAxes(direction: .vertical, hugsAlong: true, gap: 3),
        <AutoLayoutItem>[
          AutoLayoutItem(
            size: const Size(30, 12),
            fillsAlong: true,
            fillsAcross: true,
            text: true,
            rewrap: (double width) {
              asked.add(width);
              return (height: width == 80 ? 36 : 12, baseline: null);
            },
          ),
          const AutoLayoutItem(size: Size(14, 9)),
        ],
        size: const Size(80, 0),
      );

      expect(asked, <double>[80]);
      expect((result.width, result.height), (80, 48));
      expect(result.placed.first!.size, const Size(80, 36));
      expect(result.placed.first!.widthSet, isTrue);
      expect(result.placed.first!.heightSet, isFalse);
      expect(result.placed.last!.offset, const Offset(0, 39));
    });
  });
}
