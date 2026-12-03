import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart'
    show StrokeRendering, TextGlyphDraw, TextGlyphs, TextPaintPlan, TextParts;
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('opaque noise changes the paint without increasing glyph edge coverage', () async {
    await DesignShaders.load();
    Future<Uint8List> draw(List<TextEffect> effects) async => (await drawingPixels(
      32,
      32,
      (ui.Canvas canvas) => TextPaintPlan(
        box: const ui.Size(32, 32),
        at: ui.Offset.zero,
        ink: const ui.Rect.fromLTWH(2, 2, 28, 28),
        fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
        stroke: null,
        effects: effects,
      ).paint(canvas, _Glyphs(), ui.Offset.zero),
    )).rgba;

    final Uint8List plain = await draw(const <TextEffect>[]);
    final Uint8List noisy = await draw(const <TextEffect>[
      .noise(.mono(size: NoiseSize(4, 4), color: HexColor(0x000000), seed: 4251)),
    ]);
    int antialiased = 0;
    int changed = 0;
    for (int i = 0; i < plain.length; i += 4) {
      expect(noisy[i + 3], plain[i + 3], reason: 'coverage at pixel ${i ~/ 4}');
      if (plain[i + 3] > 0 && plain[i + 3] < 255) antialiased++;
      if (plain[i] != noisy[i]) changed++;
    }
    expect(antialiased, greaterThan(20));
    expect(changed, greaterThan(20));
  });

  test('an outside decoration stroke loses its fill knockout within the preceding letter-stroke bounds', () async {
    final Pixels pixels = await drawingPixels(
      24,
      16,
      (ui.Canvas canvas) => TextPaintPlan(
        box: const ui.Size(24, 16),
        at: ui.Offset.zero,
        ink: const ui.Rect.fromLTWH(0, 4, 24, 10),
        fill: const <Fill>[.solid(HexColor(0xFF0000))],
        stroke: const Stroke.color(HexColor(0x000000), position: .outside),
        effects: const <TextEffect>[],
      ).paint(canvas, _DecoratedGlyphs(), ui.Offset.zero),
    );
    List<int> pixel(int x, int y) => pixels.pixelAt(x, y);
    expect(pixel(12, 10), <int>[0, 0, 0, 255], reason: 'the decoration resolves after the letters');
    expect(pixel(1, 10), <int>[255, 0, 0, 255], reason: 'the fill knockout survives outside their bounds');
    expect(pixel(5, 6), <int>[255, 0, 0, 255], reason: 'the letter stroke keeps its own fill knockout');
  });
}

final class _DecoratedGlyphs implements TextGlyphs {
  final ui.Path _letters = ui.Path()
    ..addRect(const ui.Rect.fromLTWH(4, 4, 4, 8))
    ..addRect(const ui.Rect.fromLTWH(16, 4, 4, 8));
  final ui.Path _decoration = ui.Path()..addRect(const ui.Rect.fromLTWH(0, 10, 24, 4));

  ui.Path _path(TextParts parts) => switch (parts) {
    .letterOutlines || .letters => _letters,
    .decoration => _decoration,
    .all => ui.Path.combine(.union, _letters, _decoration),
  };

  @override
  ui.Rect boundsOf({Stroke? stroke, TextParts parts = .all}) => _path(parts).getBounds().inflate(stroke?.outset ?? 0);

  @override
  bool get hasIntrinsicColors => false;

  @override
  TextGlyphs get outlineGlyphs => this;

  @override
  TextGlyphs? get imageGlyphs => null;

  @override
  void draw(ui.Canvas canvas, TextGlyphDraw drawing) =>
      canvas.drawPath(_path(drawing.parts).shift(drawing.at), drawing.paint);
}

final class _Glyphs implements TextGlyphs {
  @override
  ui.Rect boundsOf({Stroke? stroke, TextParts parts = .all}) =>
      parts == .decoration ? ui.Rect.zero : _path.getBounds().inflate(stroke?.outset ?? 0);

  @override
  bool get hasIntrinsicColors => false;

  @override
  TextGlyphs get outlineGlyphs => this;

  @override
  TextGlyphs? get imageGlyphs => null;

  final ui.Path _path = ui.Path()
    ..moveTo(3.3, 2.6)
    ..lineTo(29.1, 10.2)
    ..lineTo(9.7, 29.4)
    ..close();

  @override
  void draw(ui.Canvas canvas, TextGlyphDraw drawing) => canvas.drawPath(_path.shift(drawing.at), drawing.paint);
}
