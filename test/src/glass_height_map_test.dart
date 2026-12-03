import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/glass_drawing.dart';
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/rendering.dart' show Matrix4;
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

const int _width = 248;
const int _height = 176;
const ui.Rect _bar = ui.Rect.fromLTRB(56, 27, 184, 149);
const ui.Rect _box = ui.Rect.fromLTRB(24, 12, 216, 164);
const Glass _still = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0);

void _ramp(ui.Canvas canvas) {
  const ui.Rect field = ui.Rect.fromLTWH(-8, -8, _width + 16, _height + 16);
  canvas.drawRect(
    field,
    ui.Paint()
      ..shader = ui.Gradient.linear(ui.Offset.zero, const ui.Offset(248, 0), const <ui.Color>[
        ui.Color(0xFF000000),
        ui.Color(0xFFFF0000),
      ]),
  );
  canvas.drawRect(
    field,
    ui.Paint()
      ..blendMode = .screen
      ..shader = ui.Gradient.linear(ui.Offset.zero, const ui.Offset(0, 176), const <ui.Color>[
        ui.Color(0xFF000000),
        ui.Color(0xFF00FF00),
      ]),
  );
}

Future<Pixels> _glass(Glass glass, {void Function(ui.Canvas canvas) below = _ramp, ui.Rect coverage = _bar}) =>
    drawingPixels(_width, _height, (ui.Canvas canvas) {
      below(canvas);
      paintGlass(
        canvas,
        glass,
        box: _box,
        cornerRadius: const CornerRadius.all(0),
        below: below,
        pixel: 1,
        transform: Matrix4.identity(),
        paintCoverage: (ui.Canvas canvas) => canvas.drawRect(coverage, ui.Paint()..color = const ui.Color(0xFFFFFFFF)),
        coverageBounds: coverage,
      );
    });

ui.Image _mask({required int width, required int height, required ui.Rect filled}) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(filled, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  final ui.Picture picture = recorder.endRecording();
  try {
    return picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
}

double _decoded(Pixels pixels, int x, int y) {
  final List<int> rgba = pixels.pixelAt(x, y);
  return rgba[0] / 255 + rgba[1] / 65025 + rgba[2] / 16581375 + rgba[3] / 4228250625;
}

double _heightAt(double x, double radius) {
  double cdf(double at) {
    final double t = (at / radius).clamp(-1.0, 1.0);
    return t < 0 ? (1 + t) * (1 + t) / 2 : 1 - (1 - t) * (1 - t) / 2;
  }

  return cdf(x - _bar.left) - cdf(x - _bar.right);
}

double _barBend(double x, double depth) {
  final double step = depth.clamp(1.0, 6.0);
  final double derivative = (_heightAt(x + step, depth / 2) - _heightAt(x - step, depth / 2)) / (2 * step);
  final double slope = derivative * (depth - 1) / 2;
  return (slope.sign * math.pow(slope.abs(), 1.4) * 0.8 * depth).clamp(-0.999 * depth, 0.999 * depth);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(DesignShaders.load);

  test('the packed height survives both passes within one part in 65,025', () async {
    const double count = 2.5;
    final ui.Image mask = _mask(width: 11, height: 11, filled: const ui.Rect.fromLTWH(5, 0, 1, 11));
    addTearDown(mask.dispose);
    final ui.Image across = blurGlassHeight(mask, count: count, step: const ui.Offset(1, 0), packed: false);
    addTearDown(across.dispose);
    final ui.Image down = blurGlassHeight(across, count: count, step: const ui.Offset(0, 1), packed: true);
    addTearDown(down.dispose);
    const double center = count / (count + 2 * (1.5 + 0.5));
    for (final ui.Image image in <ui.Image>[across, down]) {
      final Pixels pixels = await imagePixels(image, premultiplied: true);
      expect(_decoded(pixels, 5, 5), closeTo(center, 1 / 65025));
    }
  });

  test('a white square keeps height one at its middle and falls to zero across its edge', () async {
    final ui.Image square = _mask(width: 40, height: 40, filled: const ui.Rect.fromLTWH(10, 10, 20, 20));
    addTearDown(square.dispose);
    final ui.Image across = blurGlassHeight(square, count: 4, step: const ui.Offset(1, 0), packed: false);
    addTearDown(across.dispose);
    final ui.Image down = blurGlassHeight(across, count: 4, step: const ui.Offset(0, 1), packed: true);
    addTearDown(down.dispose);
    final Pixels pixels = await imagePixels(down, premultiplied: true);
    expect(_decoded(pixels, 20, 20), closeTo(1, 1 / 65025));
    for (final (int x, double height) in const <(int, double)>[
      (6, 0),
      (7, 1 / 16),
      (8, 3 / 16),
      (9, 6 / 16),
      (10, 10 / 16),
      (11, 13 / 16),
      (12, 15 / 16),
      (13, 1),
    ]) {
      expect(_decoded(pixels, x, 20), closeTo(height, 1 / 65025), reason: 'height at x $x');
    }
  });

  for (final double depth in <double>[5, 20, 50]) {
    test('the bend at depth ${depth.toInt()} follows the height difference across the bar', () async {
      final Pixels pixels = await _glass(_still.copyWith(depth: depth, refraction: 80));
      for (final int x in <int>[58, 61, 64, 70, 87, 120, 153, 169, 175, 178, 181]) {
        final double at = x + 0.5;
        final List<int> color = pixels.pixelAt(x, 87);
        expect(color[0], closeTo(254 * (at + _barBend(at, depth)) / _width, 2), reason: 'red at x $x');
        expect(color[1], closeTo(254 * 87.5 / _height, 1), reason: 'green at x $x');
      }
    });
  }

  test('opposite rims have the facing strength and 0.6 of it', () async {
    // Center the edges on the bevel's sampling grid to compare their light at mirrored samples.
    const ui.Rect rimBar = ui.Rect.fromLTRB(56, 27, 200, 149);
    final Pixels pixels = await _glass(
      _still.copyWith(light: const GlassLight(angle: -90, intensity: 75)),
      below: (ui.Canvas canvas) => canvas.drawColor(const ui.Color(0xFF000000), .src),
      coverage: rimBar,
    );
    final int near = pixels.pixelAt(199, 88)[0];
    final int away = pixels.pixelAt(56, 88)[0];
    expect(near, greaterThan(40));
    expect(away, closeTo(0.6 * near, 2));
    expect(pixels.pixelAt(120, 88)[0], 0, reason: 'light only draws the rim');
  });

  test('with all optics at zero, covered pixels show 254/255 of what is below', () async {
    final int before = debugRenderWorkCounts.offscreenPictures;
    final Pixels pixels = await _glass(
      _still,
      below: (ui.Canvas canvas) => canvas.drawColor(const ui.Color(0xFF80C0FF), .src),
    );
    expect(pixels.pixelAt(120, 88), <int>[127, 191, 254, 255]);
    expect(pixels.pixelAt(22, 88), <int>[128, 192, 255, 255]);
    expect(debugRenderWorkCounts.offscreenPictures - before, 20);
  });
}
