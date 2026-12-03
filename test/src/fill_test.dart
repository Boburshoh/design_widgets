import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show FillRendering, paintFor;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ImageFill', () {
    const AssetImage asset = AssetImage('picture.png');

    test('the factory uses the provider and the defaults', () {
      const Fill fill = Fill.image(asset);
      expect(fill, const ImageFill(asset));
      final ImageFill image = fill as ImageFill;
      expect(image.image, asset);
      expect((image.scaleMode, image.rotation, image.scalingFactor), (ImageScaleMode.fill, 0, 100.0));
      expect((image.opacity, image.blendMode), (100.0, PaintBlendMode.normal));
      expect(image.imageTransform, const ImageTransform(m00: 1, m11: 1));
      expect(image.filters, const ImageFilters());
    });

    test('image fills, adjustments and transforms compare by value', () {
      const ImageFill original = ImageFill(
        asset,
        scaleMode: .crop,
        rotation: 90,
        scalingFactor: 55.5,
        imageTransform: ImageTransform(m00: 0.5, m02: 0.25, m11: 0.5, m12: 0.25),
        filters: ImageFilters(exposure: 0.4, contrast: -0.1),
        opacity: 40,
        blendMode: .multiply,
      );
      final ImageFill equal = original.copyWith(
        image: AssetImage(asset.assetName),
        imageTransform: original.imageTransform.copyWith(),
        filters: original.filters.copyWith(),
      );
      expect(equal, original);
      expect(equal.hashCode, original.hashCode);
      expect(equal.imageTransform.hashCode, original.imageTransform.hashCode);
      expect(equal.filters.hashCode, original.filters.hashCode);
      for (final ImageFill different in <ImageFill>[
        equal.copyWith(image: const AssetImage('other.png')),
        equal.copyWith(scaleMode: .fit),
        equal.copyWith(rotation: 180),
        equal.copyWith(scalingFactor: 56),
        equal.copyWith(imageTransform: equal.imageTransform.copyWith(m01: -1)),
        equal.copyWith(filters: equal.filters.copyWith(shadows: 0.2)),
        equal.copyWith(opacity: 41),
        equal.copyWith(blendMode: .normal),
      ]) {
        expect(different, isNot(equal));
      }
    });

    test('rotation is a clockwise quarter turn and the two percents retain their precision', () {
      for (final int angle in <int>[0, 90, 180, 270]) {
        expect(ImageFill(asset, rotation: angle).rotation, angle);
      }
      for (final int angle in <int>[-90, 45, 360]) {
        expect(() => ImageFill(asset, rotation: angle), throwsAssertionError);
      }
      for (final double factor in <double>[1, 12.3456, 10000]) {
        expect(ImageFill(asset, scalingFactor: factor).scalingFactor, factor);
      }
      for (final double factor in <double>[0.999, 10001, double.nan]) {
        expect(() => ImageFill(asset, scalingFactor: factor), throwsAssertionError);
      }
      for (final double opacity in <double>[0, 27.35, 100]) {
        expect(ImageFill(asset, opacity: opacity).opacity, opacity);
      }
      for (final double opacity in <double>[-0.01, 100.01, double.nan]) {
        expect(() => ImageFill(asset, opacity: opacity), throwsAssertionError);
      }
    });

    test('outside paint, an image shows at 50% opacity and does not show at 0%', () {
      expect(const ImageFill(asset, opacity: 50).shows, isTrue);
      expect(const ImageFill(asset, opacity: 0).shows, isFalse);
    });

    test('an unresolved image does not contribute paint', () {
      const Fill fill = Fill.image(asset);
      final Paint paint = paintFor(fill, const Rect.fromLTWH(0, 0, 20, 20));
      expect(paint.color.a, 0);
      expect(paint.shader, isNull);
    });
  });

  test('all seven image adjustments accept both ends and reject values outside the range', () {
    final List<ImageFilters Function(double)> make = <ImageFilters Function(double)>[
      (v) => ImageFilters(exposure: v),
      (v) => ImageFilters(contrast: v),
      (v) => ImageFilters(saturation: v),
      (v) => ImageFilters(temperature: v),
      (v) => ImageFilters(tint: v),
      (v) => ImageFilters(highlights: v),
      (v) => ImageFilters(shadows: v),
    ];
    for (final ImageFilters Function(double) adjustment in make) {
      expect(adjustment(-1), isNot(adjustment(1)));
      expect(adjustment(0), const ImageFilters());
      for (final double invalid in <double>[-1.001, 1.001, double.nan]) {
        expect(() => adjustment(invalid), throwsAssertionError);
      }
    }
  });

  test('crop coefficients can be negative or outside the unit interval and must be finite', () {
    const ImageTransform transform = ImageTransform(m01: -2, m02: 3, m10: 1.5);
    expect((transform.m01, transform.m02, transform.m10), (-2.0, 3.0, 1.5));
    for (final double invalid in <double>[double.nan, double.infinity, double.negativeInfinity]) {
      expect(() => ImageTransform(m00: invalid), throwsAssertionError);
      expect(() => ImageTransform(m01: invalid), throwsAssertionError);
      expect(() => ImageTransform(m02: invalid), throwsAssertionError);
      expect(() => ImageTransform(m10: invalid), throwsAssertionError);
      expect(() => ImageTransform(m11: invalid), throwsAssertionError);
      expect(() => ImageTransform(m12: invalid), throwsAssertionError);
    }
  });

  group('copyWith', () {
    const List<GradientStop> stops = <GradientStop>[
      GradientStop(0, HexColor(0xFF0000)),
      GradientStop(100, HexColor(0x0000FF)),
    ];

    test('a solid and a stop change only what is given', () {
      expect(
        const SolidFill(HexColor(0xFF0000)).copyWith(blendMode: .multiply),
        const SolidFill(HexColor(0xFF0000), blendMode: .multiply),
      );
      expect(
        const GradientStop(20, HexColor(0xFF0000)).copyWith(position: 40),
        const GradientStop(40, HexColor(0xFF0000)),
      );
    });

    test('a linear gradient sets its third handle, or takes it away', () {
      const LinearGradientFill linear = LinearGradientFill(stops: stops, width: GradientHandle(0, 0));
      expect(linear.copyWith(), linear);
      expect(linear.copyWith(opacity: 50, clear: {.width}), const LinearGradientFill(stops: stops, opacity: 50));
      expect(
        linear.copyWith(width: const GradientHandle(1, 1)),
        const LinearGradientFill(stops: stops, width: GradientHandle(1, 1)),
      );
    });

    test('a centered gradient keeps its kind', () {
      const GradientFill angular = AngularGradientFill(stops: stops);
      expect(angular.copyWith(opacity: 40), const AngularGradientFill(stops: stops, opacity: 40));
      expect(
        const DiamondGradientFill(stops: stops).copyWith(center: const GradientHandle(0, 0)),
        const DiamondGradientFill(stops: stops, center: GradientHandle(0, 0)),
      );
      expect(const RadialGradientFill(stops: stops).copyWith(stops: stops.reversed.toList()).stops.first.position, 100);
    });
  });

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
        (CenteredGradientFill.defaultCenter, CenteredGradientFill.defaultEnd, CenteredGradientFill.defaultWidth),
      );
    });

    test('a handle comes from an Offset', () {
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

    test('a stop position is a percent kept as finely as given', () {
      const GradientStop stop = GradientStop(22.596, HexColor(0xFFFFFF));
      expect(stop.position, 22.596);
      expect(() => GradientStop(101, const HexColor(0xFFFFFF)), throwsAssertionError);
      expect(() => GradientStop(-1, const HexColor(0xFFFFFF)), throwsAssertionError);
    });

    test('radial, angular and diamond gradients with the same handles and stops are different paints', () {
      const List<GradientStop> stops = [GradientStop(0, HexColor(0xFFFFFF)), GradientStop(100, HexColor(0x000000))];
      const Fill radial = .radialGradient(stops: stops);
      const Fill angular = .angularGradient(stops: stops);
      const Fill diamond = .diamondGradient(stops: stops);
      expect(radial, isNot(angular));
      expect(angular, isNot(diamond));
      expect(angular, const AngularGradientFill(stops: stops));
      expect(angular.hashCode, const AngularGradientFill(stops: stops).hashCode);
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
