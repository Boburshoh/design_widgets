import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// A CFF2 font's glyphs, its outlines blended where on its weight axis it's drawn, against macOS's CoreText reading the
/// same file at the same weights. CoreText rounds a weight to the font's 1/16384 grid before `avar` bends it, which
/// `FontOutlines` doesn't for a TrueType font's `gvar` (its Inter at 550 matches the reference byte for byte
/// unrounded), so between the font's own weights the two are up to a hundredth of a unit apart.
void main() {
  final FontFace face = FontFace.read(testFontBytes('SourceSans3VF-Upright.otf'));
  final Map<String, Object?> reference =
      jsonDecode(File('test/fonts/SourceSans3VF-Upright.coretext.json').readAsStringSync()) as Map<String, Object?>;

  test('a CFF2 font has outlines', () {
    final FontOutlines outlines = FontOutlines.read(face)!;
    expect(outlines.unitsPerEm, 1000);
  });

  for (final Object? entry in reference['weights']! as List<Object?>) {
    final Map<String, Object?> weight = entry! as Map<String, Object?>;
    final double wght = (weight['wght']! as num).toDouble();
    test('at weight ${wght.round()} each glyph\'s contours and advance are CoreText\'s', () {
      final FontOutlines outlines = FontOutlines.read(face, coordinates: VariableFontAxes(weight: wght))!;
      final List<Object?> glyphs = weight['glyphs']! as List<Object?>;
      expect(glyphs, hasLength(61));
      for (final Object? g in glyphs) {
        final Map<String, Object?> glyph = g! as Map<String, Object?>;
        final int id = glyph['glyph']! as int;
        final _Recorded ours = _Recorded();
        outlines.writeOutline(id, ours);
        final _Recorded theirs = _Recorded();
        for (final Object? command in glyph['commands']! as List<Object?>) {
          final List<double> c = <double>[for (final Object? v in command! as List<Object?>) (v! as num).toDouble()];
          switch (c[0]) {
            case 1:
              theirs.moveTo(c[1], c[2]);
            case 2:
              theirs.lineTo(c[1], c[2]);
            case 4:
              theirs.cubicTo(c[1], c[2], c[3], c[4], c[5], c[6]);
            default:
              theirs.close();
          }
        }
        expect(ours.commands.length, theirs.commands.length, reason: 'glyph $id');
        for (final (int i, List<double> c) in ours.commands.indexed) {
          for (final (int k, double v) in c.indexed) {
            expect(v, closeTo(theirs.commands[i][k], 0.01), reason: 'glyph $id command $i');
          }
        }
        final double advance = outlines.advance(id);
        expect(advance, closeTo((glyph['advance']! as num).toDouble(), 0.01), reason: 'glyph $id advance');
      }
    });
  }
}

/// The commands, a line drawn back to the contour's start (within CoreText's rounding) just before its close left
/// out: the close draws it.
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
    if (commands.last case [2, final double x, final double y]
        when (x - _start[0]).abs() < 0.002 && (y - _start[1]).abs() < 0.002) {
      commands.removeLast();
    }
    commands.add(<double>[0]);
  }
}
