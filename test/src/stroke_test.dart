import 'package:design_widgets/design_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stroke', () {
    test('outset depends on align', () {
      const List<Fill> fill = [.solid(HexColor(0x000000))];
      expect(const Stroke(fill: fill, weight: 4, align: .inside).outset, 0);
      expect(const Stroke(fill: fill, weight: 4, align: .center).outset, 2);
      expect(const Stroke(fill: fill, weight: 4, align: .outside).outset, 4);
    });

    test('each align gives the outset of any weight', () {
      expect(<double>[for (final StrokeAlign a in StrokeAlign.values) a.outset(6)], <double>[3, 0, 6]);
    });
  });
}
