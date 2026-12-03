import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A CFF font's glyphs read as outlines, against macOS's CoreText reading the same file.
void main() {
  final FontFace face = FontFace.read(testFontBytes('NotoSerifYezidi-Regular.otf'));
  final FontOutlines outlines = FontOutlines.read(face)!;
  final Map<String, Object?> reference =
      jsonDecode(File('test/fonts/NotoSerifYezidi-Regular.coretext.json').readAsStringSync()) as Map<String, Object?>;

  test('a CFF font has outlines, its units per em its own', () {
    expect(outlines.unitsPerEm, 1000);
  });

  test('each glyph\'s contours are CoreText\'s: the same moves, lines and cubic curves', () {
    final List<Object?> glyphs = reference['glyphs']! as List<Object?>;
    expect(glyphs, hasLength(56));
    for (final Object? entry in glyphs) {
      final Map<String, Object?> glyph = entry! as Map<String, Object?>;
      final int id = glyph['glyph']! as int;
      final List<List<double>> want = <List<double>>[
        for (final Object? command in glyph['commands']! as List<Object?>)
          <double>[for (final Object? v in command! as List<Object?>) (v! as num).toDouble()],
      ];
      final _Recorded ours = _Recorded();
      outlines.writeOutline(id, ours);
      expect(ours.commands, want, reason: 'glyph $id');
    }
  });

  test('a glyph past the last draws nothing', () {
    final _Recorded ours = _Recorded();
    outlines.writeOutline(9999, ours);
    expect(ours.commands, isEmpty);
  });
}

/// The commands as CoreText lists them: a contour's close draws its line back to the start, so a line drawn to the
/// start just before it is left out.
final class _Recorded implements OutlineSink {
  final List<List<double>> commands = <List<double>>[];
  List<double> _start = const <double>[];

  @override
  void moveTo(double x, double y) {
    _start = <double>[x, y];
    commands.add(<double>[1, x, y]);
  }

  @override
  void lineTo(double x, double y) => commands.add(<double>[2, x, y]);

  @override
  void quadTo(double x1, double y1, double x, double y) => commands.add(<double>[3, x1, y1, x, y]);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x, double y) =>
      commands.add(<double>[4, x1, y1, x2, y2, x, y]);

  @override
  void close() {
    if (commands.last case [2, final double x, final double y] when x == _start[0] && y == _start[1]) {
      commands.removeLast();
    }
    commands.add(<double>[0]);
  }
}
