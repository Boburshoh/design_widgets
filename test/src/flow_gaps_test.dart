import 'package:design_widgets/src/auto_layout_axes.dart' show flowGap;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a gap of 0 or more stays as it is', () {
    expect(flowGap(5, <double?>[40, 1, 30], room: 100), 5);
    expect(flowGap(0, <double?>[40, null], room: 100), 0);
    expect(flowGap(5, <double?>[40], room: 100), 5);
  });

  test('a negative gap takes back no more than the shortest layer of the line', () {
    expect(flowGap(-60, <double?>[40, 10, 30, 50], room: 200), -10);
    expect(flowGap(-60, <double?>[30, 50, 20, 40], room: 200), -20);
    expect(flowGap(-15, <double?>[30, 50, 20, 40], room: 200), -15);
  });

  test('a layer filling along holds nothing back', () {
    expect(flowGap(-300, <double?>[100, null, 100], room: 200), -100);
    expect(flowGap(-60, <double?>[null, 30], room: 200), -30);
    expect(flowGap(-50, <double?>[80, null, null, 80], room: 100), -50);
    expect(flowGap(-60, <double?>[30, null, 50], room: 100), -30);
  });

  test('between layers that all fill it overlaps them no further than the room', () {
    expect(flowGap(-150, <double?>[null, null], room: 200), -150);
    expect(flowGap(-300, <double?>[null, null], room: 200), -200);
    expect(flowGap(-300, <double?>[null, null, null], room: 200), -200);
    expect(flowGap(-300, <double?>[null, null], room: 100), -100);
  });
}
