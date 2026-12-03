import 'dart:ui' show FontStyle;

import 'loaded_font.dart';
import 'variable_font_axes.dart';

/// The scripts that have a font of their own to draw a letter the text's font lacks.
enum FallbackScript {
  /// Hebrew.
  hebrew,

  /// Arabic, Persian too.
  arabic,

  /// Devanagari.
  devanagari,

  /// Bengali.
  bengali,

  /// Gujarati.
  gujarati,

  /// Tamil.
  tamil,

  /// Telugu.
  telugu,

  /// Kannada.
  kannada,

  /// Malayalam.
  malayalam,

  /// Thai.
  thai,

  /// Lao.
  lao,

  /// Georgian.
  georgian,

  /// Khmer.
  khmer,

  /// Han, Hiragana and Katakana, and the CJK marks.
  japanese,

  /// Hangul.
  korean,
}

/// Where a letter its text's font has no glyph for is drawn: the font of the letter's script, or else the first of the
/// [defaults] that has it, at the text's weight. The registry supplies the loaded faces; a letter none of them has
/// keeps the text's font and its empty box.
final class FontFallbacks {
  /// Chooses fallbacks from [_facesOf], which returns the loaded faces of a family.
  const FontFallbacks(this._facesOf);

  final Iterable<LoadedFont> Function(String family) _facesOf;

  /// The family each script's letters are drawn in, by the names inside their font files.
  static const Map<FallbackScript, String> families = <FallbackScript, String>{
    .hebrew: 'Arimo',
    .arabic: 'Noto Sans Arabic',
    .devanagari: 'Noto Sans Devanagari',
    .bengali: 'Noto Sans Bengali',
    .gujarati: 'Noto Sans Gujarati',
    .tamil: 'Noto Sans Tamil',
    .telugu: 'Noto Sans Telugu',
    .kannada: 'Noto Sans Kannada',
    .malayalam: 'Noto Sans Malayalam',
    .thai: 'Noto Sans Thai',
    .lao: 'Noto Sans Lao',
    .georgian: 'Noto Sans Georgian',
    .khmer: 'Noto Sans Khmer',
    .japanese: 'Noto Sans JP',
    .korean: 'Noto Sans KR',
  };

  /// The families tried in turn for a letter of any other script.
  static const List<String> defaults = <String>[
    'Noto Sans',
    'Noto Sans Symbols',
    'Noto Sans Symbols2',
    'Noto Sans Math',
  ];

  static const List<(int, int, FallbackScript)> _ranges = <(int, int, FallbackScript)>[
    (0x0590, 0x05FF, .hebrew),
    (0x0600, 0x06FF, .arabic),
    (0x0750, 0x077F, .arabic),
    (0x0870, 0x08FF, .arabic),
    (0x0900, 0x097F, .devanagari),
    (0x0980, 0x09FF, .bengali),
    (0x0A80, 0x0AFF, .gujarati),
    (0x0B80, 0x0BFF, .tamil),
    (0x0C00, 0x0C7F, .telugu),
    (0x0C80, 0x0CFF, .kannada),
    (0x0D00, 0x0D7F, .malayalam),
    (0x0E00, 0x0E7F, .thai),
    (0x0E80, 0x0EFF, .lao),
    (0x10A0, 0x10FF, .georgian),
    (0x1100, 0x11FF, .korean),
    (0x1780, 0x17FF, .khmer),
    (0x19E0, 0x19FF, .khmer),
    (0x1C90, 0x1CBF, .georgian),
    (0x2D00, 0x2D2F, .georgian),
    (0x2E80, 0x2FDF, .japanese),
    (0x3000, 0x30FF, .japanese),
    (0x3130, 0x318F, .korean),
    (0x31F0, 0x31FF, .japanese),
    (0x3400, 0x4DBF, .japanese),
    (0x4E00, 0x9FFF, .japanese),
    (0xA8E0, 0xA8FF, .devanagari),
    (0xA960, 0xA97F, .korean),
    (0xAC00, 0xD7FF, .korean),
    (0xF900, 0xFAFF, .japanese),
    (0xFB1D, 0xFB4F, .hebrew),
    (0xFB50, 0xFDFF, .arabic),
    (0xFE70, 0xFEFF, .arabic),
    (0xFF65, 0xFF9F, .japanese),
    (0x20000, 0x3134F, .japanese),
  ];

  /// The script among [FallbackScript] that [codePoint] is a letter of, or null.
  static FallbackScript? scriptOf(int codePoint) {
    for (final (int start, int end, FallbackScript script) in _ranges) {
      if (codePoint < start) return null;
      if (codePoint <= end) return script;
    }
    return null;
  }

  /// The loaded font [codePoint] is drawn in for a text of [weight], italic or not, when the text's font lacks it; null
  /// when none of the fonts loaded has it.
  LoadedFont? fontFor(int codePoint, {required double weight, required bool italic}) {
    final double snapped = _snapped(weight);
    if (scriptOf(codePoint) case final FallbackScript script) {
      final LoadedFont? font = _face(families[script]!, snapped, italic);
      return font != null && _has(font, codePoint) ? font : null;
    }
    for (final String family in defaults) {
      final LoadedFont? font = _face(family, snapped, italic);
      if (font != null && _has(font, codePoint)) return font;
    }
    return null;
  }

  /// The loaded font [codePoint] is drawn in for a text in [font]: [font] when it has it, else the fallback at [font]'s
  /// weight, italic or not; [font] when none has it.
  LoadedFont drawing(int codePoint, LoadedFont font) {
    if (_has(font, codePoint)) return font;
    final double weight = font.variations.weight ?? font.file.weight.toDouble();
    final bool italic =
        flutterFontStyle(font) == FontStyle.italic ||
        font.file.italic ||
        (font.variations.italic ?? 0) > 0 ||
        (font.variations.slant ?? 0) != 0;
    return fontFor(codePoint, weight: weight, italic: italic) ?? font;
  }

  /// The starting weights for fallback selection. Thin through Light start at Light, Extra Bold at Black.
  static const List<double> _weights = <double>[300, 400, 500, 600, 700, 900];

  static double _snapped(double weight) {
    double best = _weights.first;
    for (final double w in _weights.skip(1)) {
      if (_isNearer(w, best, weight)) best = w;
    }
    return best;
  }

  static bool _has(LoadedFont font, int codePoint) => (font.outlines?.glyphOf(codePoint) ?? 0) != 0;

  static bool _isNearer(double candidate, double current, double target) {
    final double distance = (candidate - target).abs();
    final double best = (current - target).abs();
    return distance < best || distance == best && candidate > current;
  }

  static double _instanceWeight(List<FontInstance> instances, double target) {
    double? nearest;
    for (final FontInstance instance in instances) {
      final double? weight = instance.coordinates.weight;
      if (weight != null && (nearest == null || _isNearer(weight, nearest, target))) nearest = weight;
    }
    return nearest ?? target;
  }

  /// [family]'s face for [weight], preferring its italic file for italic text. Takes the nearest named weight
  /// or static file, the heavier of two as near. An unnamed weight axis clamps [weight] to its range.
  LoadedFont? _face(String family, double weight, bool italic) {
    final List<LoadedFont> faces = _facesOf(family).toList();
    if (faces.isEmpty) return null;
    final List<LoadedFont> slanted = <LoadedFont>[
      for (final LoadedFont f in faces)
        if ((flutterFontStyle(f) == FontStyle.italic) == italic) f,
    ];
    final List<LoadedFont> pick = slanted.isEmpty
        ? <LoadedFont>[
            for (final LoadedFont f in faces)
              if (flutterFontStyle(f) == FontStyle.normal) f,
          ]
        : slanted;
    if (pick.isEmpty) return null;
    for (final LoadedFont f in pick) {
      if (f.file.axes.any((FontAxis a) => a.tag == FontAxisTag.weight)) {
        return f.varied(VariableFontAxes(weight: _instanceWeight(f.file.instances, weight)));
      }
    }
    LoadedFont nearest = pick.first;
    for (final LoadedFont f in pick.skip(1)) {
      if (_isNearer(f.file.weight.toDouble(), nearest.file.weight.toDouble(), weight)) nearest = f;
    }
    return nearest;
  }
}
