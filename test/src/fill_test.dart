import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fill', () {
    test('gradients are Fills', () {
      const Fill fill = Fill.linearGradient(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect(fill, isA<GradientFill>());
      expect(fill, isA<LinearGradientFill>());
      expect(const Fill.solid(HexColor(0xFFFFFF)), isNot(isA<GradientFill>()));
    });

    test('a linear gradient defaults to top-center -> bottom-center', () {
      const LinearGradientFill gradient = LinearGradientFill(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect(gradient.begin, const GradientHandle(0.5, 0));
      expect(gradient.end, const GradientHandle(0.5, 1));
      expect(gradient.begin, GradientHandle.fromAlignment(Alignment.topCenter));
      expect(gradient.end, GradientHandle.fromAlignment(Alignment.bottomCenter));
      expect((gradient.begin, gradient.end), (LinearGradientFill.defaultBegin, LinearGradientFill.defaultEnd));
    });

    test('a radial gradient defaults to its named handles', () {
      const RadialGradientFill gradient = RadialGradientFill(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect(
        (gradient.center, gradient.end, gradient.width),
        (RadialGradientFill.defaultCenter, RadialGradientFill.defaultEnd, RadialGradientFill.defaultWidth),
      );
    });

    test('a handle goes to an Offset and back', () {
      expect(const GradientHandle(0.25, 0.75).toOffset(), const Offset(0.25, 0.75));
      expect(GradientHandle.fromOffset(const Offset(0.25, 0.75)), const GradientHandle(0.25, 0.75));
    });

    test('a gradient is fully opaque unless given an opacity, which counts in ==', () {
      const List<GradientStop> stops = [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))];
      const Fill full = Fill.linearGradient(stops: stops);
      expect((full as GradientFill).opacity, 100);
      expect(full, isNot(const Fill.linearGradient(stops: stops, opacity: 50)));
      expect(const Fill.radialGradient(stops: stops, opacity: 50), const RadialGradientFill(stops: stops, opacity: 50));
      expect(const Fill.radialGradient(stops: stops, opacity: 50), isNot(const Fill.radialGradient(stops: stops)));
    });

    test('the Fill.linearGradient factory carries the same defaults', () {
      const Fill fill = Fill.linearGradient(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect((fill as LinearGradientFill).begin, const GradientHandle(0.5, 0));
      expect(fill.end, const GradientHandle(0.5, 1));
    });

    test('a radial gradient defaults to a centred ellipse touching the edges', () {
      const Fill fill = Fill.radialGradient(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect(fill, isA<GradientFill>());
      expect((fill as RadialGradientFill).center, const GradientHandle(0.5, 0.5));
      expect(fill.end, const GradientHandle(0.5, 1));
      expect(fill.width, const GradientHandle(0, 0.5));
    });

    test('radial gradients compare by handles and stops', () {
      const List<GradientStop> stops = [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))];
      expect(
        const RadialGradientFill(stops: stops, end: GradientHandle(1, 0.5)),
        const RadialGradientFill(stops: stops, end: GradientHandle(1, 0.5)),
      );
      expect(
        const RadialGradientFill(stops: stops),
        isNot(const RadialGradientFill(stops: stops, width: GradientHandle(1, 0.5))),
      );
    });

    test('a stop position is whole percent', () {
      const GradientStop stop = GradientStop(40, HexColor(0xFFFFFF));
      expect(stop.position, isA<int>());
      expect(() => GradientStop(101, const HexColor(0xFFFFFF)), throwsAssertionError);
      expect(() => GradientStop(-1, const HexColor(0xFFFFFF)), throwsAssertionError);
    });

    test('stops live on the GradientFill base', () {
      const LinearGradientFill gradient = LinearGradientFill(
        stops: [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))],
      );
      expect(gradient.stops, hasLength(2));
      expect(gradient.stops.first.position, 0);
    });
  });

  group('GradientHandle.fromAlignment', () {
    test('maps every Alignment constant into 0..1 box space', () {
      expect(GradientHandle.fromAlignment(Alignment.topLeft), const GradientHandle(0, 0));
      expect(GradientHandle.fromAlignment(Alignment.topCenter), const GradientHandle(0.5, 0));
      expect(GradientHandle.fromAlignment(Alignment.topRight), const GradientHandle(1, 0));
      expect(GradientHandle.fromAlignment(Alignment.centerLeft), const GradientHandle(0, 0.5));
      expect(GradientHandle.fromAlignment(Alignment.center), const GradientHandle(0.5, 0.5));
      expect(GradientHandle.fromAlignment(Alignment.centerRight), const GradientHandle(1, 0.5));
      expect(GradientHandle.fromAlignment(Alignment.bottomLeft), const GradientHandle(0, 1));
      expect(GradientHandle.fromAlignment(Alignment.bottomCenter), const GradientHandle(0.5, 1));
      expect(GradientHandle.fromAlignment(Alignment.bottomRight), const GradientHandle(1, 1));
    });

    test('keeps values outside the box, like Alignment does', () {
      expect(GradientHandle.fromAlignment(const Alignment(-3, 1)), const GradientHandle(-1, 1));
    });
  });
}
