part of 'font_shaping.dart';

enum _FontScript {
  latin(<String>['latn', 'DFLT']),
  greek(<String>['grek', 'latn', 'DFLT']),
  cyrillic(<String>['cyrl', 'latn', 'DFLT']),
  hebrew(<String>['hebr', 'DFLT'], rightToLeft: true, requiredGposTag: 'hebr'),
  arabic(<String>['arab', 'DFLT'], rightToLeft: true),
  syriac(<String>['syrc', 'DFLT'], rightToLeft: true),
  thaana(<String>['thaa', 'DFLT'], rightToLeft: true),
  nko(<String>['nko ', 'DFLT'], rightToLeft: true),
  samaritan(<String>['samr', 'DFLT'], rightToLeft: true),
  mandaic(<String>['mand', 'DFLT'], rightToLeft: true),
  devanagari(<String>['dev2', 'deva', 'latn', 'DFLT']),
  bengali(<String>['bng2', 'beng', 'latn', 'DFLT']),
  gurmukhi(<String>['gur2', 'guru', 'latn', 'DFLT']),
  gujarati(<String>['gjr2', 'gujr', 'latn', 'DFLT']),
  odia(<String>['ory2', 'orya', 'latn', 'DFLT']),
  tamil(<String>['tml2', 'taml', 'latn', 'DFLT']),
  telugu(<String>['tel2', 'telu', 'latn', 'DFLT']),
  kannada(<String>['knd2', 'knda', 'latn', 'DFLT']),
  malayalam(<String>['mlm2', 'mlym', 'latn', 'DFLT']),
  sinhala(<String>['sinh', 'latn', 'DFLT']),
  thai(<String>['thai', 'DFLT']),
  lao(<String>['lao ', 'DFLT']),
  mongolian(<String>['mong', 'DFLT']),
  khmer(<String>['khmr', 'latn', 'DFLT']),
  hanifiRohingya(<String>['rohg', 'DFLT'], rightToLeft: true),
  adlam(<String>['adlm', 'DFLT'], rightToLeft: true);

  const _FontScript(this.tags, {this.rightToLeft = false, this.requiredGposTag});

  /// The font's preferred script tags, with fallbacks in lookup order.
  final List<String> tags;

  /// The direction of placement adjustments in the font's glyph order.
  final bool rightToLeft;

  /// A script whose fallback positioning takes precedence over a different GPOS script.
  final String? requiredGposTag;

  bool get usesIndicGlyphs => nativeSyllableTags.contains(tags.first);

  bool get needsSyllabicEngine => this == .gurmukhi || this == .odia || this == .sinhala;

  IndicScript? get indicScript => switch (this) {
    .devanagari => .devanagari,
    .bengali => .bengali,
    .gujarati => .gujarati,
    .tamil => .tamil,
    .telugu => .telugu,
    .kannada => .kannada,
    .malayalam => .malayalam,
    _ => null,
  };

  static _FontScript withTag(String tag) =>
      values.firstWhere((_FontScript script) => script.tags.first == tag, orElse: () => .latin);
}

/// Script ranges used for shaping and positioning; other letters use the default Latin plan.
_FontScript _fontScriptAt(int code) => switch (code) {
  >= 0x0370 && <= 0x03FF || >= 0x1F00 && <= 0x1FFF => .greek,
  >= 0x0400 && <= 0x052F || >= 0xA640 && <= 0xA69F || >= 0x1C80 && <= 0x1C8F => .cyrillic,
  >= 0x0590 && <= 0x05FF || >= 0xFB1D && <= 0xFB4F => .hebrew,
  >= 0x0600 && <= 0x06FF ||
  >= 0x0750 && <= 0x077F ||
  >= 0x0870 && <= 0x08FF ||
  >= 0xFB50 && <= 0xFDFF ||
  >= 0xFE70 && <= 0xFEFF => .arabic,
  >= 0x0700 && <= 0x074F || >= 0x0860 && <= 0x086F => .syriac,
  >= 0x0780 && <= 0x07BF => .thaana,
  >= 0x07C0 && <= 0x07FF => .nko,
  >= 0x0800 && <= 0x083F => .samaritan,
  >= 0x0840 && <= 0x085F => .mandaic,
  >= 0x0900 && <= 0x097F || >= 0x1CD0 && <= 0x1CFF || >= 0xA8E0 && <= 0xA8FF => .devanagari,
  >= 0x0980 && <= 0x09FF => .bengali,
  >= 0x0A00 && <= 0x0A7F => .gurmukhi,
  >= 0x0A80 && <= 0x0AFF => .gujarati,
  >= 0x0B00 && <= 0x0B7F => .odia,
  >= 0x0B80 && <= 0x0BFF => .tamil,
  >= 0x0C00 && <= 0x0C7F => .telugu,
  >= 0x0C80 && <= 0x0CFF => .kannada,
  >= 0x0D00 && <= 0x0D7F => .malayalam,
  >= 0x0D80 && <= 0x0DFF => .sinhala,
  >= 0x0E00 && <= 0x0E7F => .thai,
  >= 0x0E80 && <= 0x0EFF => .lao,
  >= 0x1780 && <= 0x17FF || >= 0x19E0 && <= 0x19FF => .khmer,
  >= 0x1800 && <= 0x18AF => .mongolian,
  >= 0x10D00 && <= 0x10D3F => .hanifiRohingya,
  >= 0x1E900 && <= 0x1E95F => .adlam,
  _ => .latin,
};

bool _sharedIndicCharacter(int code) =>
    code == 0x0951 || code == 0x0952 || code >= 0x1CD0 && code <= 0x1CFF || code >= 0xA8E0 && code <= 0xA8F7;

/// Whether [code] uses a shaped right-to-left advance, since box direction also covers neutral glyphs and extenders.
bool usesShapedRightToLeftAdvance(int code) => _fontScriptAt(code).rightToLeft && _joiningType(code) != .causing;

/// Whether the code point belongs to a script with a syllabic outline shaper.
bool isSyllabicShapingCharacter(int code) => _fontScriptAt(code).usesIndicGlyphs;

final RegExp _scriptLetter = RegExp(r'\p{L}', unicode: true);

bool _setsFontScript(int code) => _scriptLetter.hasMatch(String.fromCharCode(code));

/// The first letter determines the leading stretch. A number or mark on its own can still identify its script.
_FontScript _leadingScript(Iterable<int> characters) {
  _FontScript nonLetter = .latin;
  for (final int code in characters) {
    final _FontScript script = _fontScriptAt(code);
    if (_setsFontScript(code)) return script;
    if (nonLetter == .latin) nonLetter = script;
  }
  return nonLetter;
}

/// A font lookup never carries anchors or context across a change of script.
Iterable<(int, int, _FontScript)> _scriptStretches(List<ShapingGlyph> glyphs, String? script) sync* {
  if (script != null) {
    yield (0, glyphs.length, _FontScript.withTag(script));
    return;
  }
  _FontScript current = _leadingScript(glyphs.map((ShapingGlyph glyph) => glyph.code));
  int start = 0;
  for (final (int index, ShapingGlyph glyph) in glyphs.indexed) {
    final int code = glyph.code;
    if (!_setsFontScript(code)) continue;
    final _FontScript next = _fontScriptAt(code);
    if (next == current) continue;
    yield (start, index, current);
    start = index;
    current = next;
  }
  yield (start, glyphs.length, current);
}
