import 'font_outlines.dart';
import 'loaded_font.dart';
import 'open_type_tables.dart';

/// How a superscript or subscript is drawn when the font hasn't such a form of every one of its letters: the letters'
/// size, by the text's; how much heavier; the space added between them, by their size; and how far up or down they
/// move, by the text's size.
abstract final class SynthesizedPosition {
  /// The letters' size, by the text's.
  static const double scale = 0.6;

  /// How much heavier the letters are, on a variable font's weight axis.
  static const double weight = 100;

  /// The space added between the letters, by their size.
  static const double spacing = 0.03;

  /// How far up a superscript's letters move, by the text's size.
  static const double superscriptRise = 0.333;

  /// How far down a subscript's letters move, by the text's size.
  static const double subscriptDrop = 0.2;

  /// How far above the baseline the letters of the [tag] feature (`sups` or `subs`) are moved, at a text's
  /// [fontSize]: below, for a subscript.
  static double rise(String tag, double fontSize) =>
      tag == 'sups' ? superscriptRise * fontSize : -subscriptDrop * fontSize;

  /// Whether a character of [text] but a space has no form of its own in [font]'s [tag] feature (`sups` or `subs`).
  static bool lacksForms(LoadedFont font, String text, String tag) {
    final FontOutlines? outlines = font.outlines;
    if (outlines == null) return false;
    for (final int c in text.runes) {
      if (String.fromCharCode(c).trim().isEmpty) continue;
      if (!font.face.featureCoverage.covers(tag, outlines.glyphOf(c))) {
        return true;
      }
    }
    return false;
  }
}
