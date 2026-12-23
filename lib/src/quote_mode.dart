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

  /// Always quote fields that are of type [String].
  /// Numbers, booleans, and nulls will remain unquoted (except for a `null`
  /// that is the only field of its row, see [QuoteMode]) or
  /// contain special characters, in which case they are quoted as in
  /// [necessary] mode. The same applies to fields of any other type.
  strings,
}
