import 'dart:convert';
import 'dart:ui' as ui;

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:design_widgets/src/font_registry.dart' show FontRegistryUse;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show CachingAssetBundle, ByteData, Uint8List;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import 'font_broken_test.dart' show replaceTable;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const FontName name = FontName('Roboto', 'Regular');
  const DesignTypography typography = DesignTypography(fontName: name, fontSize: 40);
  const List<Fill> fill = <Fill>[.solid(HexColor(0x000000))];
  final Uint8List regular = testFontBytes('Roboto-Regular.ttf');
  final Uint8List bold = testFontBytes('Roboto-Bold.ttf');
  final Uint8List sameNameBold = replaceTable(bold, 'name', _names(regular));

  test('the emoji family resolves a declared face and otherwise uses the platform name', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    expect(fonts.emojiFamily, 'Apple Color Emoji');
    expect(fonts.flutterEmojiFamily, fonts.emojiFamily);
    fonts.emojiFamily = name.family;
    expect(fonts.flutterEmojiFamily, name.family);
    await fonts.load(bundle: _FontBundle(<String, Uint8List>{'regular': regular}));
    expect(fonts.flutterEmojiFamily, fonts.of(name)!.flutterFamily);
    expect(fonts.flutterEmojiFamily, isNot(name.family));
  });

  test('changing the emoji family disposes cached images and setting the same name keeps them', () async {
    final FontRegistry fonts = FontRegistry();
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const Color(0xffffffff), BlendMode.src);
    final ui.Picture picture = recorder.endRecording();
    addTearDown(picture.dispose);
    ui.Image bitmap() => picture.toImageSync(1, 1);

    final ui.Image first = fonts.emojiImage('smile', bitmap);
    final ui.Image second = fonts.emojiImage('flag', bitmap);
    fonts.emojiFamily = fonts.emojiFamily;
    expect(fonts.emojiImage('smile', bitmap), same(first));
    expect(first.debugDisposed, isFalse);
    expect(second.debugDisposed, isFalse);

    fonts.emojiFamily = name.family;
    expect(first.debugDisposed, isTrue);
    expect(second.debugDisposed, isTrue);
    final ui.Image fallback = fonts.emojiImage('smile', bitmap);
    expect(fallback, isNot(same(first)));
    await fonts.add(regular);
    expect(fallback.debugDisposed, isTrue);
    expect(fonts.flutterEmojiFamily, fonts.of(name)!.flutterFamily);
    final ui.Image loaded = fonts.emojiImage('smile', bitmap);
    fonts.dispose();
    expect(loaded.debugDisposed, isTrue);
    expect(() => fonts.emojiFamily, throwsStateError);
    expect(() => fonts.emojiFamily = name.family, throwsStateError);
  });

  testWidgets('only emoji using the changed registry lay out and paint again', (WidgetTester tester) async {
    final FontRegistry fonts = FontRegistry()..emojiFamily = name.family;
    addTearDown(fonts.dispose);
    await tester.runAsync(() async {
      await fonts.add(regular);
      await DesignFonts.add(regular);
    });
    final String defaultFamily = DesignFonts.emojiFamily;
    const Key emoji = ValueKey<String>('scoped emoji');
    const Key plain = ValueKey<String>('scoped plain');
    const Key outside = ValueKey<String>('default emoji');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            DesignFontScope(
              fonts: fonts,
              child: const Column(
                children: <Widget>[
                  RepaintBoundary(
                    child: DesignText('A😀B', key: emoji, typography: typography, fill: fill),
                  ),
                  RepaintBoundary(
                    child: DesignText('Plain', key: plain, typography: typography, fill: fill),
                  ),
                ],
              ),
            ),
            const RepaintBoundary(
              child: DesignText('A😀B', key: outside, typography: typography, fill: fill),
            ),
          ],
        ),
      ),
    );
    final RenderWorkCounts counts = debugRenderWorkCounts;
    final int layouts = counts.textLayouts, paints = counts.textPaintPlans;
    final RenderDesignText scoped = tester.renderObject<RenderDesignText>(find.byKey(emoji));
    expect(scoped.drawn.emojiPointsAt(1), <int>[0x1F600]);
    fonts.emojiFamily = 'Demo99';
    expect(scoped.debugNeedsLayout, isTrue);
    expect(tester.renderObject<RenderDesignText>(find.byKey(plain)).debugNeedsLayout, isFalse);
    expect(tester.renderObject<RenderDesignText>(find.byKey(outside)).debugNeedsLayout, isFalse);
    await tester.pump();
    expect(DesignFonts.emojiFamily, defaultFamily);
    expect((counts.textLayouts - layouts, counts.textPaintPlans - paints), (1, 1));
    fonts.emojiFamily = 'Demo99';
    await tester.pump();
    expect((counts.textLayouts - layouts, counts.textPaintPlans - paints), (1, 1));
    fonts.emojiFamily = name.family;
    await tester.pump();
    expect((counts.textLayouts - layouts, counts.textPaintPlans - paints), (2, 2));
  });

  test('load keeps the first file with a name', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    await fonts.load(bundle: _FontBundle(<String, Uint8List>{'regular': regular, 'bold': sameNameBold}));
    expect(fonts.of(name)!.bytes, regular);
  });

  test('add replaces an earlier file with the same name', () async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    expect(await fonts.add(regular), name);
    expect(await fonts.add(sameNameBold), name);
    expect(fonts.of(name)!.bytes, same(sameNameBold));
  });

  testWidgets('two scopes draw their own fonts under the same name', (WidgetTester tester) async {
    final FontRegistry light = FontRegistry(), heavy = FontRegistry();
    addTearDown(light.dispose);
    addTearDown(heavy.dispose);
    await tester.runAsync(() async {
      await light.add(regular);
      await heavy.add(sameNameBold);
    });
    expect(light.of(name)!.flutterFamily, isNot(heavy.of(name)!.flutterFamily));
    const Key first = ValueKey<String>('first'), second = ValueKey<String>('second');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            DesignFontScope(
              fonts: light,
              child: const DesignText('WWWWWWWW', key: first, typography: typography, fill: fill),
            ),
            DesignFontScope(
              fonts: heavy,
              child: const DesignText('WWWWWWWW', key: second, typography: typography, fill: fill),
            ),
          ],
        ),
      ),
    );
    final RenderDesignText lightText = tester.renderObject<RenderDesignText>(find.byKey(first));
    final RenderDesignText heavyText = tester.renderObject<RenderDesignText>(find.byKey(second));
    expect(lightText.fonts, same(light));
    expect(heavyText.fonts, same(heavy));
    expect(lightText.size.width, isNot(heavyText.size.width));
    expect(lightText.drawn.glyphsIn(lightText.size), hasLength(8));
    expect(heavyText.drawn.glyphsIn(heavyText.size), hasLength(8));
  });

  for (final bool missing in <bool>[false, true]) {
    testWidgets(missing ? 'the arriving face lays out the text once' : 'twenty unrelated families do not lay it out', (
      WidgetTester tester,
    ) async {
      final FontRegistry fonts = FontRegistry();
      addTearDown(fonts.dispose);
      if (!missing) await tester.runAsync(() => fonts.add(regular));
      int passes = 0;
      await tester.pumpWidget(
        _scope(
          fonts,
          _LayoutCount(
            onLayout: () => passes++,
            child: const DesignText('Ready', typography: typography),
          ),
        ),
      );
      expect(tester.takeException(), missing ? isA<FlutterError>() : isNull);
      expect(passes, 1);
      await tester.runAsync(() async {
        if (missing) {
          await fonts.add(regular);
        } else {
          final Set<String> added = <String>{};
          for (int i = 0; i < 20; i++) {
            final String family = 'Demo${i.toString().padLeft(2, '0')}';
            added.add((await fonts.add(_renameRoboto(regular, family))).family);
          }
          expect(added, hasLength(20));
          expect(added, isNot(contains(name.family)));
        }
      });
      await tester.pump();
      await tester.pump();
      expect(passes, missing ? 2 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a missing segment reports the registry error once', (WidgetTester tester) async {
    final FontRegistry fonts = FontRegistry();
    addTearDown(fonts.dispose);
    await tester.runAsync(() => fonts.add(regular));
    const FontName missing = FontName('Missing face', 'Regular');
    Widget text(String value) => _scope(
      fonts,
      DesignText.segments(<StyledTextSegment>[
        const StyledTextSegment('Regular '),
        StyledTextSegment(value, typography: const DesignTypography(fontName: missing)),
      ], typography: typography),
    );
    await tester.pumpWidget(text('fallback'));
    final Object? error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect(error.toString(), contains(fonts.problemWith(missing)!));
    expect(tester.getSize(find.byType(DesignText)).width, greaterThan(0));
    await tester.pumpWidget(text('fallback again'));
    expect(tester.takeException(), isNull);
  });
}

Widget _scope(FontRegistry fonts, Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: DesignFontScope(fonts: fonts, child: child),
  ),
);

ByteData _names(Uint8List bytes) {
  final (int offset, int length) = FontFace.read(bytes).tables['name']!;
  return ByteData.sublistView(bytes, offset, offset + length);
}

Uint8List _renameRoboto(Uint8List bytes, String family) {
  final Uint8List names = Uint8List.fromList(Uint8List.sublistView(_names(bytes)));
  for (final bool wide in <bool>[false, true]) {
    List<int> encode(String name) => <int>[
      for (final int unit in name.codeUnits) ...<int>[if (wide) 0, unit],
    ];
    final List<int> from = encode('Roboto'), to = encode(family);
    for (int start = 0; start <= names.length - from.length; start++) {
      if (from.indexed.every(((int, int) entry) => names[start + entry.$1] == entry.$2)) {
        names.setRange(start, start + to.length, to);
        start += to.length - 1;
      }
    }
  }
  return replaceTable(bytes, 'name', ByteData.sublistView(names));
}

final class _FontBundle extends CachingAssetBundle {
  _FontBundle(this.files);

  final Map<String, Uint8List> files;

  @override
  Future<ByteData> load(String key) async {
    if (key != 'FontManifest.json') return ByteData.sublistView(files[key]!);
    final String manifest = jsonEncode(<Object?>[
      for (final String path in files.keys)
        <String, Object?>{
          'family': path,
          'fonts': <Object?>[
            <String, Object?>{'asset': path},
          ],
        },
    ]);
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(manifest)));
  }
}

final class _LayoutCount extends SingleChildRenderObjectWidget {
  const _LayoutCount({required this.onLayout, required super.child});

  final VoidCallback onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) => _CountLayouts(onLayout);
}

final class _CountLayouts extends RenderProxyBox {
  _CountLayouts(this.onLayout);

  final VoidCallback onLayout;

  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}
