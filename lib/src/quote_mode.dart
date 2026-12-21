/// Defines how fields are quoted in the CSV.
///
/// Regardless of the mode, a row whose only field is empty (`''` or `null`) is
/// written as a quoted empty field (`""`). Otherwise the row would be an empty
/// line, which is lost when decoding.
enum QuoteMode {
  /// Only quote fields when they contain a delimiter, newline, or quote character.
  necessary,

  /// Always quote all fields, regardless of their content.
  /// Nulls are written as empty, unquoted fields.
  always,

  /// Only quote fields that are of type [String].
  /// Numbers, booleans, and nulls will remain unquoted (except for a `null`
  /// that is the only field of its row, see [QuoteMode]).
  strings,
}
