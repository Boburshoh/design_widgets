import 'dart:io';
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';

/// The bytes of the font [file] in `test/fonts`.
Uint8List testFontBytes(String file) => File('test/fonts/$file').readAsBytesSync();

/// Adds the font [file] in `test/fonts` to [registry], or to [DesignFonts.registry] when none is given.
Future<FontName> addTestFont(String file, {FontRegistry? registry}) =>
    (registry ?? DesignFonts.registry).add(testFontBytes(file));
