# 9.0.1
- Reject a `fieldDelimiter` that is equal to the `quoteCharacter` or the `lineDelimiter` with an `ArgumentError` instead of silently returning wrong rows when decoding the output (#103).
- Fix delimiter auto-detection choosing the `quoteCharacter` as delimiter, e.g. with `quoteCharacter: '|'`. A `sep=` line naming the `quoteCharacter` is now treated as data (#103).
- Format the code with `dart format` and check it in CI (#102).

# 9.0.0
**Breaking changes** (no API was removed or renamed):
- `dynamicTyping` no longer converts values if that loses information (#94). These now remain strings:
  - integers that do not fit into an `int`, such as `12345678901234567890` (previously a `double` with lost digits). When compiled to JavaScript, this applies to integers beyond 2^53 - 1.
  - hexadecimal numbers such as `0x1F`
  - `NaN`, `Infinity` and numbers that overflow, such as `1e999`

  Parse such values in a `fieldTransform`/`decoderTransform` if you relied on the conversion.
- `Csv` now uses a custom `fieldDelimiter` such as `::` when decoding, even if `autoDetect` is on (#95). Previously it was ignored in favor of `,`, `;`, tab or `|`, so `Csv` could not decode its own output. With such a delimiter a `sep=` line is now treated as data.
  Nothing changes if `fieldDelimiter` is `,`, `;`, tab or `|`. To keep detecting the delimiter when decoding, use a separate `Csv()` (or `CsvDecoder()`) without a custom `fieldDelimiter`.

# 8.2.0
- Fix a field ending in the start of a multi-character delimiter (e.g. `b|` with `||`) being split in the wrong place when decoded: `QuoteMode.necessary` now quotes it (#89). (Thanks https://github.com/Vermasaiyam)
- Fix `QuoteMode.strings` producing malformed CSV for non-string fields (e.g. `Uri`, `List`) that contain a delimiter, quote or newline: they are now quoted when necessary (#92).
- Fix streams losing rows, or never being done, after an exception in a `fieldTransform`: the error now only replaces the affected row and decoding continues. When encoding, an exception in the first row no longer drops the BOM (#91).
- Fix an extra empty row (with `skipEmptyLines: false`) when a `\r\n` after a quoted field is split between two chunks, and fix `addSlice()` with multi-character delimiters and for a last slice without data (#90).
- Fix `dynamicTyping` changing header names such as `007` or `1.50` (#93).
- Fix `asCodec().encoder` throwing when used as a stream transformer, and add `CsvEncoder.startChunkedConversion` (#96).
- Decode unquoted fields faster, and fix encoding of `CsvRow`s being quadratic in the number of columns (#98).
- `README.md`: correct the field transformation example and add a section about formula injection (#97).

# 8.1.1
- Fix rows with a single empty field (`''` or `null`) being lost when encoding and then decoding: such a field is now written as `""` instead of an empty line, in every `QuoteMode` (#87). (Thanks https://github.com/quant-1729)
  Rows with two or more fields are encoded as before.

# 8.1.0
- `skipEmptyLines` no longer drops records made entirely of empty fields: only truly empty lines are skipped, while delimiter-only lines such as `,` or `,,` are kept as rows of empty fields (matching PapaParse's `skipEmptyLines: true`) (#84). (Thanks https://github.com/amalsaidov)
  **Behavior change:** if your input contains delimiter-only rows (common in spreadsheet exports) that you relied on being dropped, use the new `skipEmptyLinesGreedy` option.
- Add `skipEmptyLinesGreedy` to `CsvDecoder` and `Csv` (PapaParse's `skipEmptyLines: 'greedy'`): skips every row whose fields are all empty or whitespace-only, quoted or not.
- Decide whether a line is empty from the raw field values instead of the `fieldTransform`/`decoderTransform` result. A transform that maps `''` to e.g. `null` no longer prevents blank lines from being skipped, and skipped rows are no longer passed to the transform.

# 8.0.2
- Fix custom `escapeCharacter` handling when encoding and decoding embedded or trailing escape characters (e.g., `\\` when `escapeCharacter: r'\'`).
- Defer trailing quotes at non-final chunk boundaries when `escapeCharacter != quoteCharacter` instead of treating chunk ends as EOF, and avoid splitting chunks that end on a complete multi-character delimiter (e.g., `a::`).
- Make delimiter auto-detection quote-aware and preserve whitespace delimiters such as `sep=\t` in header hints.
- Preserve single quoted empty fields (`""`) at end of input and across rows.
- Quote fields containing custom `lineDelimiter` values under `QuoteMode.necessary`.
- Clarify the line-endings note in `README.md` regarding `dart:io` vs external text-mode channels (#30).

# 8.0.1
- Reject empty `fieldDelimiter` and `lineDelimiter` across `CsvDecoder`, `CsvEncoder`, and `Csv` with `ArgumentError` instead of hanging or producing malformed output (#80). (Thanks https://github.com/zezo12322)
- Preserve deferred trailing characters (partial multi-character delimiters, quotes/escapes, and CR) at end of input and across stacked chunk-boundary deferrals (#79). (Thanks https://github.com/zezo12322)

# 8.0.0
Fix stream nesting issue (#77): `stream.transform(csv.decoder).toList()` now
correctly returns `List<List<dynamic>>` instead of `List<List<List<dynamic>>>`.

**Breaking changes:**
- `CsvCodec` has been renamed to `Csv`. A deprecated `CsvCodec` typedef is
  provided for migration.
- `Csv` does not extend `dart:convert`'s `Codec`. Use `asCodec()` if you
  need a `Codec` (e.g., for `.fuse()`).
- `CsvDecoder` is now a `StreamTransformerBase<String, List<dynamic>>` instead of
  a `Converter<String, List<List<dynamic>>>`. Each stream event is a single row.
- `CsvEncoder` is now a `StreamTransformerBase<List<dynamic>, String>` instead of
  a `Converter<List<List<dynamic>>, String>`. Each stream event is a single row.
- `csv.decoder.fuse(...)` → use `csv.asCodec().decoder.fuse(...)` instead.

See the "The Codec Problem" section in the README for a detailed explanation.

# 7.2.0
Document CsvRow map-like access and necessary casts.
Add decodeWithHeaders() helper function.

# 7.1.0
Implement dynamic typing for CSV.

# 7.0.0
Complete rewrite of the library, now compatible with `dart:convert`.
Automatic delimiter detection and BOM support.
Optimized for performance and memory usage.
If you need compatibility with the older API, please continue using version 6.

# 6.0.0
If inside an unquoted string, text-delimiters are ignored instead of swallowed.  
This (partially?) fixes issue #70.  
Example: `"A B", "C, D"` will now produce `[["A B",' "C',' D"']]` instead of `[["A B",' C',' D']]`.

# 5.1.1
Fix warnings.  (Thanks https://github.com/thumbert for the bug report)

# 5.1.0

Implement feature request #29. It is now possible to specify a value for empty fields (CSV to List) and
a value for `null` (List to CSV).

# 5.0.2

fix bug #61 "Unexpected Error: The text end delimiter (") for the last field is missing."  
thanks https://github.com/liam7800

Improve nullsafety code.

# 5.0.1

fix bug #26 "A value of type 'dynamic' can't be assigned to a variable of type 'String'."  
thanks https://github.com/lil5

# 5.0.0

nullsafety
updating dependencies to released nullsafety version
Removing unnecessary const and new keywords

Thanks to: https://github.com/arnaudelub

# 5.0.0-nullsafety.0

nullsafety  
Thanks to: https://github.com/darwingr

# 4.1.0

Add `returnString` option to work around a major performance bug.  
Thanks: @boukeversteegh

# 4.0.3

Remove codec documentation in README

# 4.0.2

Fix analysis errors. No new functionality. No bug fix.

# 4.0.1

update dependencies for dart sdk 2.1
