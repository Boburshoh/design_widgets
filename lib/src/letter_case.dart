/// The case a text's letters are drawn in, whatever was typed.
enum TextCase {
  /// As typed.
  asTyped,

  /// Every letter a capital.
  uppercase,

  /// Every letter small.
  lowercase,

  /// Each word's first character a capital, the rest as typed; words start after a space or a hyphen.
  titleCase,

  /// The small letters drawn as the font's small capitals (its `smcp`), the capitals as typed.
  smallCaps,

  /// Every letter drawn as the font's small capitals, the capitals too (its `smcp` and `c2sc`).
  forcedSmallCaps,
}
