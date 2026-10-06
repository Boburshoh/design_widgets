import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:ui' show FontStyle;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'font_file.dart';
import 'font_name.dart';

/// The fonts [DesignText] draws, known by the names inside their files; call [load] once before `runApp`.
abstract final class DesignFonts {
  static final Map<(String, String), LoadedFont> _fonts = <(String, String), LoadedFont>{};
  static bool _ready = false;
  static int _added = 0;

  /// The pubspec's font files that aren't fonts, so no name finds them.
  static final List<String> _unreadable = <String>[];

  /// Reads each font the pubspec declares, so `FontName('Inter', 'Black')` finds the file named so inside,
  /// whatever family and weight the pubspec gives it. Non-font files are skipped; [problemWith] names them.
  static Future<void> load({AssetBundle? bundle}) async {
    final AssetBundle assets = bundle ?? rootBundle;
    final List<Object?> manifest = json.decode(await assets.loadString('FontManifest.json')) as List<Object?>;

    Future<LoadedFont?> read(String flutterFamily, Map<String, Object?> asset) async {
      final String path = asset['asset']! as String;
      final ByteData data = await assets.load(path);
      final FontFile file;
      try {
        file = FontFile.read(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)).first;
      } on FormatException {
        _unreadable.add(path);
        return null;
      }
      return LoadedFont._(
        file,
        flutterFamily,
        FontWeight((asset['weight'] as num?)?.toInt() ?? 400),
        asset['style'] == 'italic' ? FontStyle.italic : FontStyle.normal,
        path,
      );
    }

    final List<List<LoadedFont?>> families = await Future.wait(<Future<List<LoadedFont?>>>[
      for (final Object? entry in manifest)
        if (entry case {'family': final String flutterFamily, 'fonts': final List<Object?> fonts})
          // Icon fonts hold no text.
          if (flutterFamily != 'MaterialIcons' && !flutterFamily.contains('cupertino_icons'))
            Future.wait(<Future<LoadedFont?>>[
              for (final Object? font in fonts) read(flutterFamily, font! as Map<String, Object?>),
            ]),
    ]);
    for (final List<LoadedFont> declared in families.map((List<LoadedFont?> fonts) => fonts.nonNulls.toList())) {
      for (final LoadedFont font in declared) {
        // Flutter picks a file by the weight and style the pubspec gives it; two alike can't both be picked.
        final List<LoadedFont> alike = <LoadedFont>[
          for (final LoadedFont other in declared)
            if (other.weight == font.weight && other.style == font.style) other,
        ];
        if (alike.length > 1) font._alike = alike;
        _fonts.putIfAbsent((font.file.family, font.file.style), () => font);
      }
    }
    _ready = true;
  }

  /// Registers font [bytes] with Flutter and returns the added face's names (only a collection's first face).
  static Future<FontName> add(Uint8List bytes) async {
    final FontFile file = FontFile.read(bytes).first;
    final String flutterFamily = 'DesignFonts ${_added++}';
    await ui.loadFontFromList(bytes, fontFamily: flutterFamily);
    final LoadedFont font = LoadedFont._(
      file,
      flutterFamily,
      FontWeight(file.weight.clamp(1, 1000)),
      file.italic ? FontStyle.italic : FontStyle.normal,
      null,
    );
    _fonts[(file.family, file.style)] = font;
    _ready = true;
    return FontName(file.family, file.style);
  }

  /// Every font that can be drawn.
  static Iterable<FontName> get names => _fonts.keys.map(((String, String) key) => FontName(key.$1, key.$2));

  /// The loaded font named [name], or `null` when there is none.
  static LoadedFont? of(FontName name) => _fonts[(name.family, name.style)];

  /// Why [name] can't be drawn as named, or `null` when it can.
  static String? problemWith(FontName name) {
    final LoadedFont? font = of(name);
    if (font == null) {
      if (!_ready) return 'DesignFonts.load() hasn\'t run: call `await DesignFonts.load();` before runApp.';
      final String unreadable = _unreadable.isEmpty ? '' : ' These aren\'t font files: ${_unreadable.join(', ')}.';
      return 'No font file is named “${name.family} ${name.style}” inside: '
          'add it to the pubspec\'s fonts.$unreadable';
    }
    final List<LoadedFont>? alike = font._alike;
    if (alike == null) return null;
    return 'Flutter can\'t pick “${name.family} ${name.style}”: the pubspec declares '
        '${alike.map((LoadedFont f) => f.asset).join(', ')} alike in the family “${font.flutterFamily}”, all '
        '${font.style == FontStyle.italic ? 'italic ' : ''}weight ${font.weight.value}. Give each its own weight.';
  }

  /// Forgets every font, for tests.
  @visibleForTesting
  static void reset() {
    _fonts.clear();
    _unreadable.clear();
    _ready = false;
  }
}

/// A font [DesignFonts] can draw: its file's measures and how Flutter picks it.
final class LoadedFont {
  LoadedFont._(this.file, this.flutterFamily, this.weight, this.style, this.asset);

  /// What the file says about itself.
  final FontFile file;

  /// The family Flutter knows the file by.
  final String flutterFamily;

  /// The weight Flutter picks the file by.
  final FontWeight weight;

  /// The style Flutter picks the file by.
  final FontStyle style;

  /// The asset it was loaded from, or `null` when added from bytes.
  final String? asset;

  /// Whether Flutter can pick its file by [weight] and [style]: no other file of its family is declared alike.
  bool get isPickable => _alike == null;

  List<LoadedFont>? _alike;
}
