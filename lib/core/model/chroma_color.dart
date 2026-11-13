/// The five block colors (BUILD_PLAN §2.2).
///
/// **The declaration order is part of the rules**: it breaks every color tie
/// (dominant color of a line §2.4 step 5, Prism recolor §2.6). Never reorder.
enum ChromaColor {
  ember('R'),
  amber('A'),
  verdant('V'),
  tide('T'),
  orchid('O');

  const ChromaColor(this.asciiLetter);

  /// Upper-case letter used by `BoardState.toAscii` for a `block` of this
  /// color; the lower-case form marks a `gem`.
  final String asciiLetter;

  /// Looks up a color by its [name] (as written by `toJson`).
  static ChromaColor fromName(String name) => ChromaColor.values.byName(name);

  /// Looks up a color by its ASCII letter, either case. Returns null when
  /// [letter] is not a color letter.
  static ChromaColor? fromAsciiLetter(String letter) {
    final upper = letter.toUpperCase();
    for (final color in ChromaColor.values) {
      if (color.asciiLetter == upper) return color;
    }
    return null;
  }
}
