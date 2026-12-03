import 'dart:isolate';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final Uint8List regular = testFontBytes('Roboto-Regular.ttf');
  final Uint8List bold = testFontBytes('Roboto-Bold.ttf');

  late FontRegistry fonts;
  setUp(() => fonts = FontRegistry());
  tearDown(() => fonts.dispose());

  Future<String?> draw(
    WidgetTester tester,
    Uint8List bytes, {
    String sample = 'ABC',
    VariableFontAxes? axes,
    TextResizing resizing = TextResizing.autoWidth,
    String? damage,
  }) async {
    final FontName? name = await tester.runAsync(() => fonts.add(bytes));
    expect(tester.takeException(), isNull, reason: 'registration must complete ($damage)');
    expect(name, isNotNull, reason: damage);
    final FlutterExceptionHandler? report = FlutterError.onError;
    final List<String> diagnostics = <String>[];
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.library == 'design_widgets' && details.exception is FlutterError) {
        diagnostics.add(details.exceptionAsString());
      } else {
        report?.call(details);
      }
    };
    try {
      await tester.pumpWidget(
        Align(
          alignment: .topLeft,
          child: DesignFontScope(
            fonts: fonts,
            child: DesignText(
              key: ObjectKey(bytes),
              sample,
              typography: DesignTypography(fontName: name, fontSize: 32, variableFontAxes: axes),
              resizing: resizing,
              fill: const <Fill>[.solid(HexColor(0x000000))],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'layout and paint must complete ($damage)');
      final Finder text = find.byType(DesignText);
      final Size box = tester.getSize(text);
      final String? problem = fonts.problemWith(name!);
      expect(diagnostics, <String>[?problem], reason: damage);
      if (problem != null) {
        expect(problem, contains('“${name.family} ${name.style}”'), reason: damage);
        expect(tester.renderObject<RenderDesignText>(text).drawn.glyphsIn(box), isEmpty, reason: damage);
      }
      expect(box.width, greaterThan(0), reason: '$damage; diagnostic: $problem');
      return problem;
    } finally {
      FlutterError.onError = report;
    }
  }

  testWidgets('truncated TrueType outlines are reported and the text still paints', (WidgetTester tester) async {
    final Uint8List bytes = cutTable(bold, 'glyf', 64);
    expect(await draw(tester, bytes), contains('Roboto Bold'));
  });

  final fixtures = <({String file, Uint8List bytes, String sample, VariableFontAxes? axes})>[
    (file: 'Roboto-Bold.ttf', bytes: bold, sample: 'ABC', axes: null),
    (
      file: 'NotoSerifYezidi-Regular.otf',
      bytes: testFontBytes('NotoSerifYezidi-Regular.otf'),
      sample: '\u{10E80}\u{10E81}\u{10E82}',
      axes: null,
    ),
    (
      file: 'SourceSans3VF-Upright.otf',
      bytes: testFontBytes('SourceSans3VF-Upright.otf'),
      sample: 'ABC',
      axes: const VariableFontAxes(weight: 650),
    ),
  ];
  for (final fixture in fixtures) {
    // Keep a drawing area for the CFF cases even when damaged metrics give the text no natural width.
    final TextResizing resizing = fixture.bytes == bold
        ? TextResizing.autoWidth
        : const TextResizing.autoHeight(width: 160);
    final ByteData directory = ByteData.sublistView(fixture.bytes);
    for (int i = 0; i < directory.getUint16(4); i++) {
      final int entry = 12 + i * 16;
      final String tag = String.fromCharCodes(fixture.bytes.sublist(entry, entry + 4));
      final int start = directory.getUint32(entry + 8);
      final int length = directory.getUint32(entry + 12);
      testWidgets('${fixture.file} ${tag.trim()} draws at ten truncated lengths', (WidgetTester tester) async {
        for (int cut = 0; cut < 10; cut++) {
          final int shortened = length * cut ~/ 10;
          await draw(
            tester,
            cutTable(fixture.bytes, tag, shortened),
            sample: fixture.sample,
            axes: fixture.axes,
            resizing: resizing,
            damage: 'length $shortened of $length',
          );
        }
      });
      testWidgets('${fixture.file} ${tag.trim()} draws with ten separate byte overwrites', (WidgetTester tester) async {
        for (int change = 0; change < 10; change++) {
          // A short table can reuse an offset, but each trial uses a different replacement there.
          final int offset = (length - 1) * change ~/ 9;
          final Uint8List damaged = Uint8List.fromList(fixture.bytes);
          damaged[start + offset] ^= 0xFF - change;
          await draw(
            tester,
            damaged,
            sample: fixture.sample,
            axes: fixture.axes,
            resizing: const TextResizing.autoHeight(width: 160),
            damage: 'trial ${change + 1}, byte $offset of $length',
          );
        }
      });
    }
  }

  test('a format 12 group stops at the face’s last glyph', () async {
    final Uint8List bytes = replaceTable(bold, 'cmap', format12(0xFFFFFFFF));
    final ReceivePort result = ReceivePort();
    final Isolate reader = await Isolate.spawn(readCmap, (bytes, result.sendPort));
    try {
      expect(await result.first.timeout(const Duration(milliseconds: 250)), <int>[1, 0]);
    } finally {
      reader.kill(priority: Isolate.immediate);
      result.close();
    }
  });

  testWidgets('a lookup that names itself reports a broken font and still paints', (WidgetTester tester) async {
    final int glyph = FontOutlines.read(FontFace.read(bold))!.glyphOf(0x41);
    expect(await draw(tester, replaceTable(bold, 'GSUB', contextLookup(glyph))), contains('lookup'));
  });

  test('a font collection registers both named faces separately', () async {
    const FontName first = FontName('Roboto', 'Regular');
    const FontName second = FontName('Roboto', 'Bold');
    expect(await fonts.add(collection(<Uint8List>[regular, bold])), first);
    expect(fonts.of(first)?.outlines, isNotNull);
    expect(fonts.of(second)?.outlines, isNotNull);
    expect(fonts.of(second)?.flutterFamily, isNot(fonts.of(first)?.flutterFamily));
  });
}

int tableEntry(Uint8List bytes, String tag) {
  final ByteData header = ByteData.sublistView(bytes);
  for (int i = 0; i < header.getUint16(4); i++) {
    final int entry = 12 + i * 16;
    if (String.fromCharCodes(bytes.sublist(entry, entry + 4)) == tag) return entry;
  }
  throw StateError('No table $tag');
}

Uint8List cutTable(Uint8List bytes, String tag, int length) {
  final Uint8List cut = Uint8List.fromList(bytes);
  ByteData.sublistView(cut).setUint32(tableEntry(cut, tag) + 12, length);
  return cut;
}

Uint8List replaceTable(Uint8List bytes, String tag, ByteData table) {
  final int offset = (bytes.length + 3) & ~3;
  final Uint8List replaced = Uint8List(offset + table.lengthInBytes)
    ..setRange(0, bytes.length, bytes)
    ..setRange(offset, offset + table.lengthInBytes, Uint8List.sublistView(table));
  ByteData.sublistView(replaced)
    ..setUint32(tableEntry(replaced, tag) + 8, offset)
    ..setUint32(tableEntry(replaced, tag) + 12, table.lengthInBytes);
  return replaced;
}

ByteData format12(int last) => ByteData(40)
  ..setUint16(2, 1) // One cmap entry.
  ..setUint16(4, 3) // Windows, full Unicode.
  ..setUint16(6, 10)
  ..setUint32(8, 12)
  ..setUint16(12, 12)
  ..setUint32(16, 28)
  ..setUint32(24, 1) // One group, starting at code point zero with glyph one.
  ..setUint32(32, last)
  ..setUint32(36, 1);

void readCmap((Uint8List, SendPort) request) {
  final FontOutlines font = FontOutlines.read(FontFace.read(request.$1))!;
  request.$2.send(<int>[font.glyphOf(0), font.glyphOf(0x10FFFF)]);
}

ByteData contextLookup(int glyph) => words(<int>[
  1, 0, 10, 30, 44, // GSUB header.
  1, 0x6C61, 0x746E, 8, // Latin script.
  4, 0, 0, 0xFFFF, 1, 0, // Default language selects feature zero.
  1, 0x6C69, 0x6761, 8, // Ligature feature.
  0, 1, 0, // Feature selects lookup zero.
  1, 4, // One lookup.
  5, 0, 1, 8, // Contextual substitution.
  3, 1, 1, 12, 0, 0, // Match one glyph and apply lookup zero to it.
  1, 1, glyph, // Coverage.
]);

ByteData words(List<int> values) {
  final ByteData data = ByteData(values.length * 2);
  for (final (int i, int value) in values.indexed) {
    data.setUint16(i * 2, value);
  }
  return data;
}

Uint8List collection(List<Uint8List> faces) {
  final int headerSize = 12 + 4 * faces.length;
  final int length = faces.fold(headerSize, (int total, Uint8List face) => total + ((face.length + 3) & ~3));
  final Uint8List collection = Uint8List(length);
  final ByteData data = ByteData.sublistView(collection)
    ..setUint32(0, 0x74746366)
    ..setUint32(4, 0x00010000)
    ..setUint32(8, faces.length);
  int offset = headerSize;
  for (final (int index, Uint8List face) in faces.indexed) {
    data.setUint32(12 + 4 * index, offset);
    collection.setRange(offset, offset + face.length, face);
    final int count = data.getUint16(offset + 4);
    for (int i = 0; i < count; i++) {
      final int entry = offset + 12 + i * 16 + 8;
      data.setUint32(entry, data.getUint32(entry) + offset);
    }
    offset += (face.length + 3) & ~3;
  }
  return collection;
}
