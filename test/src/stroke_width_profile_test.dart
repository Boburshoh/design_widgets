import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart'
    show BasicStrokeSettingsRendering, OutlinePieces, ProfileContour, StrokeRendering, profiledGlyphs;
import 'package:design_widgets/src/stroke_profile_band.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  test('a stroke width point rejects positions outside 0 to 1', () {
    final Matcher invalid = throwsA(
      isA<AssertionError>().having((AssertionError e) => e.message, 'message', 'position must be 0 to 1'),
    );
    expect(() => StrokeWidthPoint(-0.1, 0.5), invalid);
    expect(() => StrokeWidthPoint(1.1, 0.5), invalid);
  });

  const Stroke stroke = Stroke(
    fill: <Fill>[.solid(HexColor(0))],
    weight: 8,
    position: .center,
    settings: .basic(widthProfile: .wedge),
  );
  List<ProfileContour> rectangle(double x) =>
      (OutlinePieces()
            ..moveTo(ui.Offset(x, 0))
            ..lineTo(ui.Offset(x + 100, 0))
            ..lineTo(ui.Offset(x + 100, 50))
            ..lineTo(ui.Offset(x, 50))
            ..close())
          .profileContours;

  ProfileContour circle(double radius, {bool reversed = false}) {
    final List<ui.Offset> points = <ui.Offset>[
      for (int i = 0; i < 160; i++)
        ui.Offset(32 + radius * math.cos(i * math.pi / 80), 32 + radius * math.sin(i * math.pi / 80)),
    ];
    return (points: reversed ? points.reversed.toList() : points, curved: List<bool>.filled(160, true), closed: true);
  }

  Future<Uint8List> draw(ui.Path band) async => (await drawingPixels(
    64,
    64,
    (ui.Canvas canvas) => canvas.drawPath(band, ui.Paint()..color = const ui.Color(0xFF000000)),
    premultiplied: true,
  )).rgba;

  test('an eye profile around a ring leaves its hole empty', () async {
    final ui.Path band = profiledGlyphs(<List<ProfileContour>>[
      <ProfileContour>[circle(20), circle(12, reversed: true)],
    ], stroke.copyWith(settings: const StrokeSettings.basic(widthProfile: .eye)));
    final Uint8List rgba = await draw(band);
    expect(rgba[(32 * 64 + 32) * 4 + 3], 0);
    expect(rgba[(32 * 64 + 12) * 4 + 3], 255);
  });

  test('a band wider than its circular contour resolves its own crossings', () async {
    final Stroke wide = stroke.copyWith(weight: 14, settings: const StrokeSettings.basic(widthProfile: .eye));
    final ui.Path band = profiledPath(<ProfileContour>[circle(4)], wide);
    final Uint8List rgba = await draw(band);
    expect(rgba[(32 * 64 + 32) * 4 + 3], 255);
    expect(rgba[(32 * 64 + 22) * 4 + 3], 255);
    expect(rgba[(32 * 64 + 20) * 4 + 3], 0);
    final ui.Path apart = profiledPath(<ProfileContour>[
      circle(4),
      (
        points: <ui.Offset>[for (final ui.Offset p in circle(4).points) p + const ui.Offset(100, 0)],
        curved: circle(4).curved,
        closed: true,
      ),
    ], wide);
    expect(apart.contains(const ui.Offset(32, 32)), isTrue);
    expect(apart.contains(const ui.Offset(132, 32)), isTrue);
  });

  test('every contour restarts the width profile', () {
    final List<ProfileContour> outline = <ProfileContour>[...rectangle(0), ...rectangle(200)];
    final ui.Path band = profiledPath(outline, stroke);
    expect(band.contains(const ui.Offset(10, -3.5)), isTrue);
    expect(band.contains(const ui.Offset(210, -3.5)), isTrue);
    expect(band.contains(const ui.Offset(-3.5, 10)), isFalse);
    expect(band.contains(const ui.Offset(196.5, 10)), isFalse);
  });

  test("the profile keeps a contour's original direction", () {
    final List<ProfileContour> reverse =
        (OutlinePieces()
              ..moveTo(const ui.Offset(0, 0))
              ..lineTo(const ui.Offset(0, 50))
              ..lineTo(const ui.Offset(100, 50))
              ..lineTo(const ui.Offset(100, 0))
              ..close())
            .profileContours;
    final ui.Path band = profiledPath(reverse, stroke);
    expect(band.contains(const ui.Offset(-3.5, 10)), isTrue);
    expect(band.contains(const ui.Offset(10, -3.5)), isFalse);
  });

  test('only the first contour of each glyph takes the profile', () {
    final List<ProfileContour> glyph = <ProfileContour>[...rectangle(0), ...rectangle(200)];
    final ui.Path band = profiledGlyphs(<List<ProfileContour>>[glyph], stroke);
    expect(band.contains(const ui.Offset(-3.5, 10)), isFalse);
    expect(band.contains(const ui.Offset(196.5, 10)), isTrue);
    final ui.Path restarted = profiledGlyphs(<List<ProfileContour>>[rectangle(0), rectangle(200)], stroke);
    expect(restarted.contains(const ui.Offset(196.5, 10)), isFalse);
  });

  test('a decoration keeps its start and profiles clockwise', () {
    final ui.Path band = profiledGlyphs(
      const <List<ProfileContour>>[],
      stroke,
      decorations: const <List<ui.Offset>>[
        <ui.Offset>[ui.Offset(0, 0), ui.Offset(0, 50), ui.Offset(100, 50), ui.Offset(100, 0)],
      ],
    );
    expect(band.contains(const ui.Offset(10, -3.5)), isTrue);
    expect(band.contains(const ui.Offset(-3.5, 10)), isFalse);
  });

  test('a stored profile keeps its pattern while overriding dashes for drawing', () {
    const Stroke both = Stroke(
      fill: <Fill>[.solid(HexColor(0))],
      position: .center,
      weight: 8,
      settings: .basic(style: .dashed(dash: 4, gap: 2), widthProfile: .wedge),
    );
    expect((both.settings as BasicStrokeSettings).dashes, const <double>[4, 2]);
    expect(both.drawnSettings.dashes, isEmpty);
    expect(both.profiled, isTrue);
  });
}
