import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// How a text breaks a word too long for its line.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await addTestFont('Roboto-Regular.ttf');
  });

  List<String> linesOf(String text, double width, {double size = 18}) {
    final RenderDesignText render = DesignText(
      text,
      typography: DesignTypography(fontName: const FontName('Roboto', 'Regular'), fontSize: size),
      resizing: TextResizing.autoHeight(width: width),
    ).toRenderObject();
    try {
      render.layout(const BoxConstraints(), parentUsesSize: true);
      return <String>[for (final DrawnTextLine l in render.drawn.linesIn(render.size)) text.substring(l.start, l.end)];
    } finally {
      render.dispose();
    }
  }

  test('a word too long for a line starts a line of its own, though its first letters fit after the word before', () {
    expect(linesOf('Lorem ipsum dolor', 42.5), <String>['Lore', 'm ', 'ipsu', 'm ', 'dolor']);
    expect(linesOf('Auto layout wraps', 20, size: 12), <String>['Aut', 'o ', 'lay', 'out ', 'wra', 'ps']);
  });

  test('it stays on its own line when its break moves back to leave three letters', () {
    // "x xxxxx" and "xx xxxxxxxx" fit: the word would start on the first line again once its last piece is three.
    expect(linesOf('x xxxxxx', 32.75, size: 12), <String>['x ', 'xxx', 'xxx']);
    expect(linesOf('xx xxxxxxxxx', 50.62, size: 12), <String>['xx ', 'xxxxxx', 'xxx']);
  });

  test('a hyphen or a slash ends a line, a full stop or an underscore doesn\'t', () {
    expect(linesOf('xxxx-xxxxxx', 20.84, size: 12), <String>['xxx', 'x-', 'xxx', 'xxx']);
    expect(linesOf('xxxx/xxxxxx', 32.75, size: 12), <String>['xxxx/', 'xxx', 'xxx']);
    expect(linesOf('xxxx.xxxxxx', 20.84, size: 12), <String>['xxx', 'x.x', 'xxx', 'xx']);
    expect(linesOf('xxxx_xxxxxx', 50.62, size: 12), <String>['xxxx_xxx', 'xxx']);
    expect(linesOf('xxxxxxxxxx-x', 32.75, size: 12), <String>['xxxxx', 'xxxx', 'x-x']);
  });

  test('a slash before digits stays within the overlong word', () {
    expect(linesOf('xxxx/123456', 50.6175, size: 12), <String>['xxxx/123', '456']);
    expect(linesOf('xxxx/123456', 32.75, size: 12), <String>['xxxx/', '123', '456']);
  });

  test('a line fits its exact grid advances and breaks below them', () {
    final FontOutlines outlines = DesignFonts.of(const FontName('Roboto', 'Regular'))!.outlines!;
    const String prefix = 'xxxx%';
    for (final double size in <double>[12, 24]) {
      final double width = prefix.runes.fold<double>(0, (double sum, int c) {
        final int glyph = outlines.glyphOf(c);
        return sum + (outlines.advance(glyph) + outlines.gridAdvanceDelta(glyph)) * size / outlines.unitsPerEm;
      });
      expect(linesOf('${prefix}xxxxxx', width, size: size).first, prefix);
      expect(linesOf('${prefix}xxxxxx', width - width / 67108864, size: size).first, prefix);
      expect(linesOf('${prefix}xxxxxx', width - 0.0001, size: size).first, 'xxxx');
    }
  });

  test('a letter wider than the box stands alone on its line', () {
    expect(linesOf('Lorem', 14), <String>['L', 'o', 'r', 'e', 'm']);
    expect(linesOf('ipsum', 14), <String>['i', 'p', 's', 'u', 'm']);
  });
}
