import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'dart:ui' show FontStyle;

import 'package:flutter/services.dart';

import 'awaited_resource.dart';
import 'font_fallbacks.dart';
import 'font_file.dart';
import 'font_ligatures.dart';
import 'font_name.dart';
import 'font_read_status.dart';
import 'loaded_font.dart';
import 'open_type_tables.dart';

/// The default family for emoji pictures.
const String defaultEmojiFamily = 'Apple Color Emoji';

/// A set of fonts that can be shared by the texts that draw with it.
final class FontRegistry {
  /// Creates an independent registry.
  FontRegistry() : this._(_scopedFamilyPrefix(), useManifestFamilies: false);

  FontRegistry._(this._familyPrefix, {required this._useManifestFamilies});

  final String _familyPrefix;
  final bool _useManifestFamilies;

  static String _scopedFamilyPrefix() {
    final Random random = Random.secure();
    final String id = List<String>.generate(
      4,
      (_) => random.nextInt(0x100000000).toRadixString(16).padLeft(8, '0'),
    ).join();
    return 'DesignFonts scope $id';
  }

  String _nextFamily() => '$_familyPrefix ${_addedCount++}';

  final Map<(String, String), LoadedFont> _fonts = <(String, String), LoadedFont>{};
  bool _ready = false;
  bool _disposed = false;
  int _addedCount = 0;
  final Map<String, _FontFamily> _families = <String, _FontFamily>{};
  late final FontFallbacks _fallbacks = FontFallbacks(_facesOf);
  String _emojiFamily = defaultEmojiFamily;
  final _EmojiFamilyChoice _emojiFamilyChoice = _EmojiFamilyChoice();
  final Map<Object, ui.Image> _emojiImages = <Object, ui.Image>{};
  static const int _emojiImageLimit = 64;

  /// The pubspec's font files that aren't fonts, so no name finds them.
  final List<String> _unreadable = <String>[];

  /// Reads each font the pubspec declares, so `FontName('Inter', 'Black')` finds the file named so inside,
  /// whatever family and weight the pubspec gives it. The first file of a name wins. Non-font files are skipped and
  /// [problemWith] names them.
  Future<void> load({AssetBundle? bundle}) async {
    _checkOpen();
    final AssetBundle assets = bundle ?? rootBundle;
    final List<Object?> manifest = json.decode(await assets.loadString('FontManifest.json')) as List<Object?>;

    Future<List<LoadedFont>> read(String flutterFamily, Map<String, Object?> asset) async {
      final String path = asset['asset']! as String;
      final ByteData data = await assets.load(path);
      final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      try {
        return await _readFaces(
          bytes,
          flutterFamily,
          path: path,
          weight: FontWeight((asset['weight'] as num?)?.toInt() ?? 400),
          style: asset['style'] == 'italic' ? FontStyle.italic : FontStyle.normal,
        );
      } on FormatException {
        if (!_disposed) _unreadable.add(path);
        return const <LoadedFont>[];
      }
    }

    final List<List<List<LoadedFont>>> families = await Future.wait(<Future<List<List<LoadedFont>>>>[
      for (final Object? entry in manifest)
        if (entry case {'family': final String flutterFamily, 'fonts': final List<Object?> fonts})
          // Icon fonts hold no text.
          if (flutterFamily != 'MaterialIcons' && !flutterFamily.contains('cupertino_icons'))
            Future.wait(<Future<List<LoadedFont>>>[
              for (final Object? font in fonts) read(flutterFamily, font! as Map<String, Object?>),
            ]),
    ]);
    _checkOpen();
    final Set<String> arrived = <String>{};
    for (final List<List<LoadedFont>> assets in families) {
      final List<LoadedFont> declared = <LoadedFont>[for (final List<LoadedFont> faces in assets) ...faces];
      for (final LoadedFont font in declared) {
        // Flutter picks a file by the weight and style the pubspec gives it; two alike can't both be picked.
        final List<LoadedFont> alike = <LoadedFont>[
          for (final LoadedFont other in declared)
            if (other.flutterFamily == font.flutterFamily &&
                flutterFontWeight(other) == flutterFontWeight(font) &&
                flutterFontStyle(other) == flutterFontStyle(font))
              other,
        ];
        if (alike.length > 1) font.alike = alike;
        _fonts.putIfAbsent((font.file.family, font.file.style), () => font);
        arrived.add(font.file.family);
        for (final LoadedFont instance in font.registeredInstances()) {
          _fonts.putIfAbsent((font.file.family, instance.styleName), () => instance);
        }
      }
    }
    _ready = true;
    _arrived(arrived);
  }

  /// Registers every face in [bytes] with Flutter and returns the first face's names.
  /// An added file replaces an earlier file with the same name.
  Future<FontName> add(Uint8List bytes) async {
    _checkOpen();
    final List<LoadedFont> fonts = await _readFaces(bytes, _nextFamily());
    _checkOpen();
    for (final LoadedFont font in fonts) {
      _fonts[(font.file.family, font.file.style)] = font;
      for (final LoadedFont instance in font.registeredInstances()) {
        _fonts[(font.file.family, instance.styleName)] = instance;
      }
    }
    _ready = true;
    _arrived(<String>{for (final LoadedFont font in fonts) font.file.family});
    final FontFile file = fonts.first.file;
    return FontName(file.family, file.style);
  }

  Future<List<LoadedFont>> _readFaces(
    Uint8List bytes,
    String family, {
    String? path,
    FontWeight? weight,
    FontStyle? style,
  }) async {
    final List<(FontFace, FontFile, FontReadStatus)> faces = <(FontFace, FontFile, FontReadStatus)>[];
    try {
      ByteData at(int offset, int length) => ByteData.sublistView(bytes, offset, offset + length);
      for (final FontFace face in FontFace.readFrom(at)) {
        final (FontFile file, FontReadStatus status) = readRegisteredFontFace(face, family);
        faces.add((face, file, status));
      }
    } on RangeError {
      throw const FormatException('not a font file');
    }
    if (faces.isEmpty) throw const FormatException('font collection has no faces');

    final List<LoadedFont> fonts = <LoadedFont>[];
    for (final (FontFace face, FontFile file, FontReadStatus status) in faces) {
      final bool collection = face.isCollection;
      final String flutterFamily = collection || (path != null && (!_useManifestFamilies || status.problem != null))
          ? _nextFamily()
          : family;
      if (path == null || collection || !_useManifestFamilies) {
        final Uint8List? native = collection ? status.read('collection face', () => face.standalone(bytes)) : bytes;
        if (native != null && status.problem == null) {
          await ui.loadFontFromList(native, fontFamily: flutterFamily);
        }
      }
      fonts.add(
        LoadedFontRegistration.create(
          file,
          face,
          bytes,
          status.problem == null ? FontLigatures.read(face) : FontLigatures.none,
          flutterFamily,
          collection ? FontWeight(file.weight.clamp(1, 1000)) : weight ?? FontWeight(file.weight.clamp(1, 1000)),
          collection ? (file.italic ? .italic : .normal) : style ?? (file.italic ? .italic : .normal),
          path,
          status,
        ),
      );
    }
    return fonts;
  }

  /// The loaded font named [name], or `null` when there is none.
  LoadedFont? of(FontName name) {
    _observe(name.family);
    return _fonts[(name.family, name.style)];
  }

  void _observe(String family) {
    if (!_disposed) AwaitedResource.readUnready(_families.putIfAbsent(family, _FontFamily.new));
  }

  void _arrived(Set<String> families) {
    if (families.contains(_emojiFamily)) _clearEmojiImages();
    for (final String family in families) {
      _families.remove(family)?.arrive();
    }
  }

  /// The family used to draw emoji pictures. Defaults to `'Apple Color Emoji'`.
  ///
  /// Use a platform font's name or the family of a font the app declares or passes
  /// to [add]. This package bundles no emoji font.
  String get emojiFamily {
    _checkOpen();
    return _emojiFamily;
  }

  set emojiFamily(String family) {
    _checkOpen();
    if (family == _emojiFamily) return;
    _emojiFamily = family;
    _clearEmojiImages();
    _emojiFamilyChoice.arrivals.notify();
  }

  Iterable<LoadedFont> _facesOf(String family) {
    _observe(family);
    return _fonts.entries
        .where(
          (MapEntry<(String, String), LoadedFont> e) => e.key.$1 == family && e.value.styleName == e.value.file.style,
        )
        .map((MapEntry<(String, String), LoadedFont> e) => e.value);
  }

  /// Why [name] can't be drawn as named, or `null` when it can.
  String? problemWith(FontName name) {
    final LoadedFont? font = of(name);
    if (font == null) {
      if (!_ready) {
        return _useManifestFamilies
            ? 'DesignFonts.load() hasn\'t run: call `await DesignFonts.load();` before runApp.'
            : 'This font registry has not loaded a font. Load or add “${name.family} ${name.style}” to this registry.';
      }
      final String unreadable = _unreadable.isEmpty ? '' : ' These aren\'t font files: ${_unreadable.join(', ')}.';
      return 'No font file is named “${name.family} ${name.style}” inside: '
          'add it to the pubspec\'s fonts.$unreadable';
    }
    if (font.readProblem case final String problem) {
      return 'Couldn\'t read “${name.family} ${name.style}”: $problem.';
    }
    final List<LoadedFont>? alike = font.alike;
    if (alike == null) return null;
    return 'Flutter can\'t pick “${name.family} ${name.style}”: the pubspec declares '
        '${alike.map(flutterFontAsset).join(', ')} alike in the family “${font.flutterFamily}”, all '
        '${flutterFontStyle(font) == FontStyle.italic ? 'italic ' : ''}weight ${flutterFontWeight(font).value}. Give each its own weight.';
  }

  void _checkOpen() {
    if (_disposed) throw StateError('FontRegistry was disposed');
  }

  void _clearEmojiImages() {
    for (final ui.Image image in _emojiImages.values) {
      image.dispose();
    }
    _emojiImages.clear();
  }

  /// Releases the emoji bitmaps kept by this registry and clears its registered faces.
  void dispose() {
    _disposed = true;
    _clearEmojiImages();
    _fonts.clear();
    _families.clear();
    _unreadable.clear();
    _ready = false;
  }
}

/// The package's access to fonts and bitmaps for rendering.
extension FontRegistryUse on FontRegistry {
  /// Creates the default registry using the Flutter families from the app manifest.
  static FontRegistry defaultRegistry() => FontRegistry._('DesignFonts', useManifestFamilies: true);

  /// Records that a layout read this registry's emoji family.
  void observeEmojiFamily() {
    AwaitedResource.readChanging(_emojiFamilyChoice);
    _observe(emojiFamily);
  }

  /// The family Flutter uses to paint the emoji artwork.
  String get flutterEmojiFamily => _facesOf(emojiFamily).firstOrNull?.flutterFamily ?? emojiFamily;

  /// Chooses fallbacks from this registry's families.
  FontFallbacks get fallbacks => _fallbacks;

  /// Keeps [create]'s bitmap for [key] until it is least recently used or the emoji font changes.
  ui.Image emojiImage(Object key, ui.Image Function() create) {
    _checkOpen();
    final ui.Image? known = _emojiImages.remove(key);
    final ui.Image image = known ?? create();
    if (_emojiImages.length == FontRegistry._emojiImageLimit) {
      _emojiImages.remove(_emojiImages.keys.first)!.dispose();
    }
    _emojiImages[key] = image;
    return image;
  }
}

/// A registry's choice of family, observed only by texts with image glyphs.
final class _EmojiFamilyChoice implements ChangingResource {
  @override
  final ResourceArrivals arrivals = ResourceArrivals();

  @override
  bool get isReady => true;

  @override
  ResourceUse get use => .layout;

  @override
  void startLoading() {}
}

/// The arrival channel for a family that may gain or replace a face.
final class _FontFamily implements AwaitedResource {
  @override
  final ResourceArrivals arrivals = ResourceArrivals();

  @override
  bool get isReady => _arrived;
  bool _arrived = false;

  void arrive() {
    _arrived = true;
    arrivals.notify();
  }

  @override
  ResourceUse get use => .layout;

  /// Nothing: the fonts are the app's to load and add.
  @override
  void startLoading() {}
}
