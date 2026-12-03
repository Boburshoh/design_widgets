import 'package:flutter/services.dart' show AssetBundle;

import 'design_fonts.dart';
import 'design_shaders.dart';

/// What the design widgets need before they draw: the app's fonts and the package's shaders.
abstract final class DesignWidgets {
  /// Loads the fonts the pubspec declares ([DesignFonts.load], from [bundle] when given) and the shaders
  /// ([DesignShaders.load]) together.
  static Future<void> load({AssetBundle? bundle}) async {
    await Future.wait(<Future<void>>[DesignFonts.load(bundle: bundle), DesignShaders.load()]);
  }
}
