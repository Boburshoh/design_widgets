// Follows HarfBuzz's fallback mark placement; see NOTICE.

part of 'font_shaping.dart';

Iterable<ShapedGlyph> _fallbackMarkPositions(
  FontOutlines outlines,
  List<ShapingGlyph> glyphs,
  List<double> advances, {
  required bool rightToLeft,
}) sync* {
  _MarkStack? stack;
  int pen = 0;
  for (final (int index, ShapingGlyph glyph) in glyphs.indexed) {
    final int combining = _attachmentClass(glyph.code);
    double advance = advances[index];
    (int x, int y) offset = (0, 0);
    if (!glyph.isDefaultIgnorable && !_isMark(glyph.code)) {
      stack = null;
      if (index + 1 < glyphs.length && _isMark(glyphs[index + 1].code)) {
        final bounds = outlines.outline(glyph.glyph).getBounds();
        stack = _MarkStack(advance.round(), bounds.bottom.round(), bounds.top.round(), outlines.unitsPerEm ~/ 16);
      }
      pen = rightToLeft ? 0 : -advance.round();
    } else if (combining != 0 && stack != null) {
      final bounds = outlines.outline(glyph.glyph).getBounds();
      final (int x, int y) = stack.place(
        combining,
        bounds.left.round(),
        bounds.width.round(),
        bounds.bottom.round(),
        bounds.top.round(),
        rightToLeft: rightToLeft,
      );
      offset = (x + pen, y);
      advance = 0;
    } else {
      pen += rightToLeft ? advance.round() : -advance.round();
    }
    yield ShapedGlyph(
      glyph: glyph.glyph,
      cluster: glyph.cluster,
      xAdvance: advance,
      xOffset: offset.$1.toDouble(),
      yOffset: offset.$2.toDouble(),
    );
  }
}

int _attachmentClass(int code) => switch (_combiningClass(code)) {
  >= 10 && <= 18 || 20 || 22 || 29 || 32 || 118 || 129 || 132 => 220,
  23 => 214,
  24 || 107 => 232,
  25 || 19 => 228,
  26 || 27 || 28 || 30 || 31 || >= 33 && <= 36 || 122 || 130 => 230,
  103 => 222,
  final int value => value,
};

final class _MarkStack {
  _MarkStack(this.width, this.baseTop, this.baseBottom, this.gap);

  final int width, baseTop, baseBottom, gap;
  int? _lastClass;
  late int _top, _bottom;

  (int, int) place(int combining, int left, int markWidth, int top, int bottom, {required bool rightToLeft}) {
    if (_lastClass != combining) {
      _top = baseTop;
      _bottom = baseBottom;
      _lastClass = combining;
    }
    final int x = switch (combining) {
      233 || 234 => (rightToLeft ? 0 : width) - markWidth ~/ 2 - left,
      200 || 218 || 228 => -left,
      216 || 222 || 232 => width - markWidth - left,
      _ => (width - markWidth) ~/ 2 - left,
    };
    final int height = top - bottom;
    int y = 0;
    switch (combining) {
      case 200 || 202 || 218 || 220 || 222 || 233:
        if (combining >= 218) _bottom -= gap;
        y = _bottom - top;
        if (y > 0) {
          _bottom -= y;
          y = 0;
        }
        _bottom -= height;
      case 214 || 216 || 228 || 230 || 232 || 234:
        if (combining >= 228) _top += gap;
        y = _top - bottom;
        if (y < 0) {
          final int correction = -y ~/ 2;
          _top += correction;
          y += correction;
        }
        _top += height;
    }
    return (x, y);
  }
}
