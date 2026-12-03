import 'font_outlines.dart';
import 'font_registry.dart';
import 'loaded_font.dart';
import 'paragraph_breaks.dart';
import 'text_paragraphs.dart';

/// Which edge of a line its list marker or hanging punctuation extends past, and by how much.
final class TextHanging {
  /// What hangs in [paragraphs] while [hanging], in [font] at [fontSize], [letterSpacing] after each letter, the lines
  /// aligned at [alignment] (0 left, 0.5 centre, 1 right).
  TextHanging({
    required this._fonts,
    required this._paragraphs,
    required this._font,
    required this._fontSize,
    required this._letterSpacing,
    required this._alignment,
    required this._hanging,
  });

  final FontRegistry _fonts;
  final TextParagraphs _paragraphs;
  final LoadedFont? _font;
  final double _fontSize;
  final double _letterSpacing;
  final double _alignment;
  final bool _hanging;

  String get _text => _paragraphs.text;

  /// Whether the list marker and its indent sit on the right of the line starting at [start].
  /// Hanging lists share the first paragraph's side; other lists follow their own paragraph.
  bool listOnRight(int start) => _paragraphs.hangingList ? _paragraphs.rightToLeft : _paragraphs.rightToLeftAt(start);

  /// The punctuation that hangs: quotes, brackets, parentheses and guillemets.
  static final RegExp hangs = RegExp(r'^[\p{Ps}\p{Pe}\p{Pi}\p{Pf}"\x27]$', unicode: true);

  /// The quote or bracket starting each paragraph that hangs before its line, by where it is: its advance. Laid out
  /// spaced back by it, so the line keeps the room; drawn that far before the letters after it. Centered lines keep
  /// theirs. A paragraph running right to left hangs the character it ends with, which is drawn at its line's left.
  late final Map<int, double> starts = _hungAt(<int>[
    for (final (int i, int p) in _paragraphs.starts.indexed)
      if (p < _text.length && _paragraphs.styleOf(i).list == .none)
        _paragraphs.styleOf(i).rightToLeft ? _paragraphs.endOf(i) - 1 : p,
  ]);

  /// The quote or bracket ending each paragraph that hangs after its right-aligned line, by where it is: its advance.
  late final Map<int, double> ends = _alignment != 1
      ? const <int, double>{}
      : _hungAt(<int>[
          for (int i = 0; i + 1 < _paragraphs.starts.length; i++)
            if (_paragraphs.styleOf(i).list == .none && !_paragraphs.styleOf(i).rightToLeft) _paragraphs.endOf(i) - 1,
          if (_text.isNotEmpty &&
              !textLineBreaks.contains(_text.codeUnitAt(_text.length - 1)) &&
              !_paragraphs.styleOf(_paragraphs.starts.length - 1).rightToLeft)
            _text.length - 1,
          for (final (int i, int p) in _paragraphs.starts.indexed)
            if (_paragraphs.styleOf(i).list == .none && _paragraphs.styleOf(i).rightToLeft && p < _text.length) p,
        ]);

  Map<int, double> _hungAt(List<int> at) {
    final LoadedFont? font = _font;
    if (!_hanging || _alignment == 0.5 || font?.outlines == null) return const <int, double>{};
    final Map<int, double> hung = <int, double>{};
    for (final int i in at) {
      if (i < 0 || i >= _text.length || !hangs.hasMatch(_text[i])) continue;
      // A bracket the text's font lacks hangs by the advance of the font it falls back to.
      final FontOutlines? outlines = _fonts.fallbacks.drawing(_text.codeUnitAt(i), font!).outlines;
      if (outlines == null) continue;
      final int glyph = outlines.glyphOf(_text.codeUnitAt(i));
      if (glyph != 0) hung[i] = outlines.advance(glyph) * _fontSize / outlines.unitsPerEm;
    }
    return hung;
  }

  /// How far before where it's laid out the hanging quote or bracket at [i] is drawn: its advance and the spacing
  /// after it, which it's laid out without; 0 for any other character.
  double before(int i) => switch (starts[i]) {
    final double advance => advance + _letterSpacing,
    null => 0,
  };

  /// How much wider than laid out a paragraph [line] of a text laid out unbounded is, as an Auto width box takes it:
  /// right-aligned, with its hanging start, and without its hanging end. Left-aligned, its hanging start is left out
  /// as it's laid out.
  double widthChangeOf(int line) {
    if (_alignment != 1 || line >= _paragraphs.starts.length) return 0;
    final int start = _paragraphs.starts[line];
    final int end = line + 1 < _paragraphs.starts.length ? _paragraphs.starts[line + 1] : _text.length;
    return (starts[start] ?? 0) -
        ends.entries
            .where((MapEntry<int, double> e) => e.key >= start && e.key < end)
            .fold<double>(0, (a, e) => a + e.value);
  }
}
