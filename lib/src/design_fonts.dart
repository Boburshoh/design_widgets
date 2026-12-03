import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle;

import 'font_name.dart';
import 'font_registry.dart';
import 'loaded_font.dart';

final FontRegistry _defaultRegistry = FontRegistryUse.defaultRegistry();

/// Loads and finds fonts in the default registry.
abstract final class DesignFonts {
  /// The fonts used by texts outside a font scope.
  static FontRegistry get registry => _defaultRegistry;

  /// The default registry's font family for emoji pictures. Defaults to `'Apple Color Emoji'`.
  ///
  /// Set this to a platform font's name or the family of a font the app declares
  /// or passes to [add]. This package bundles no emoji font.
  static String get emojiFamily => registry.emojiFamily;
  static set emojiFamily(String family) => registry.emojiFamily = family;

  /// Loads the declared fonts. The first file with each name wins.
  static Future<void> load({AssetBundle? bundle}) => registry.load(bundle: bundle);

  /// Registers [bytes], replacing any earlier file with the same name.
  static Future<FontName> add(Uint8List bytes) => registry.add(bytes);

  /// The loaded font named [name], or null when the registry has none.
  static LoadedFont? of(FontName name) => registry.of(name);

  /// Why [name] can't be drawn as named, or null when it can.
  static String? problemWith(FontName name) => registry.problemWith(name);
}
