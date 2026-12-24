# csv

A high-quality, best-practice CSV library for Dart, inspired by PapaParse but built with Dart idioms in mind.

## Upgrading from Version 8
Version 9 does not remove or rename anything, but decodes some input differently:

- With `dynamicTyping`, integers too large for an `int`, hexadecimal numbers,
  `NaN` and `Infinity` remain strings.
- `Csv(fieldDelimiter: '::')` uses its delimiter for decoding, too. Previously
  any delimiter other than `,`, `;`, tab and `|` was ignored unless `autoDetect`
  was `false`.

See the [changelog](CHANGELOG.md) for details.

## Upgrading from Version 7
Version 8 fixes an issue where using `csv.decoder` as a stream transformer
produced an extra layer of nesting ([#77](https://github.com/close2/csv/issues/77)).

- `CsvCodec` has been renamed to `Csv`. A deprecated `CsvCodec` typedef is
  available for migration.
- `Csv` no longer extends `dart:convert`'s `Codec` class. If you need a `Codec`
  (e.g., for `.fuse()`), use [`asCodec()`](#the-codec-problem--ascodec).

If you rely on the version 6 API, please consult [doc/README-v6.md](doc/README-v6.md).

## Features

- **Stream-friendly**: `decoder` and `encoder` are proper `StreamTransformer`s — one row per stream event.
- **Easy Excel Compatibility**: Built-in support for Excel-compatible CSVs (UTF-8 BOM, `;` separator, `\r\n` line endings).
- **Auto-detection**: Smartly detects delimiters and line endings.
- **Robust Parsing**: Handles quoted fields, escaped quotes, and even malformed CSVs graciously (similar to PapaParse).
- **Performance**: Optimized for speed and low memory usage.
- **Dynamic Typing**: Optional automatic parsing of numbers and booleans (similar to PapaParse).


### Delimiters

The `Csv` class and `CsvDecoder` support:
*   **Field Delimiters**: Can be single or multi-character strings (e.g., `,`, `::`, `|`).
*   **Quote Character**: Must be a **single character**. Defaults to `"`.
*   **Escape Character**: Must be a **single character** (if provided). Defaults to the quote character.
*   **Line Delimiters**: The decoder automatically handles `\r`, `\n`, and `\r\n`. The encoder allows specifying a custom `lineDelimiter` (defaults to `\r\n`).

## ⚠️ Important: Line Endings (`\r\n` vs `\n`)

By default, the encoder uses `\r\n` (CRLF) as specified by RFC 4180.

Dart's `dart:io` file APIs (`File.writeAsString` and `File.openWrite`) write exact UTF-8 bytes without newline translation on all platforms, including Windows. However, external text-mode channels — such as `adb shell cat`, Windows PowerShell 5.1 `>` redirection, plain-text sharing/email (`Share.share`, SMTP, FTP ASCII mode), or re-saving in Python on Windows without `newline=''` — may translate `\n` to `\r\n`, turning `\r\n` into `\r\r\n` ([#30](https://github.com/close2/csv/issues/30)).

If your output passes through a text-mode channel that performs newline translation, set `lineDelimiter: '\n'`:
```dart
final codec = Csv(lineDelimiter: '\n');
final csvString = codec.encode(data);
```

## Usage

### Simple Example

```dart
import 'package:csv/csv.dart';

void main() {
  final data = [
    ['Name', 'Age', 'City'],
    ['Alice', 30, 'New York'],
    ['Bob', 25, 'London'],
  ];

  // Encode
  final String csvString = csv.encode(data);
  print(csvString);

  // Decode
  final List<List<dynamic>> decodedData = csv.decode(csvString);
  print(decodedData);
}
```

### Stream Transformation (e.g., reading a file)

The decoder and encoder are `StreamTransformer`s that emit **one row per event**,
so `stream.transform(csv.decoder).toList()` gives you a flat `List<List<dynamic>>`.

```dart
import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';

void main() async {
  final file = File('data.csv');

  // Each event in the stream is a single row (List<dynamic>).
  final List<List<dynamic>> rows = await file
      .openRead()
      .transform(utf8.decoder)
      .transform(csv.decoder)
      .toList();

  print(rows.first); // e.g. ['Name', 'Age', 'City']
}
```

### Stream Read-Modify-Write Pipeline

```dart
import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';

void main() async {
  final input = File('input.csv');
  final output = File('output.csv');

  await input.openRead()
      .transform(utf8.decoder)
      .transform(csv.decoder)
      .map((row) {
        row.add('Processed');
        return row;
      })
      .transform(csv.encoder)
      .transform(utf8.encoder)
      .pipe(output.openWrite());
}
```

### Excel Compatible CSV

Excel often requires a UTF-8 BOM and `;` as a separator to open files correctly in certain locales.

```dart
import 'package:csv/csv.dart';

void main() {
  final data = [
    ['Header1', 'Header2'],
    ['Value 1', 'Value 2'],
  ];

  // Use the built-in excel codec
  final String excelCsv = excel.encode(data);
  
  // This automatically adds the BOM and uses ';' as delimiter
}
```

### Custom Configuration

```dart
import 'package:csv/csv.dart';

void main() {
  final myCodec = Csv(
    fieldDelimiter: '\t',
    lineDelimiter: '\n',
    quoteMode: QuoteMode.strings, // Only quote strings, not numbers
    escapeCharacter: '\\',       // Use backslash for escaping
  );
  
  final encoded = myCodec.encode([['a', 1, true], ['b', 2.5, false]]);
  // Output: "a"\t1\ttrue\n"b"\t2.5\tfalse
}
```

### Empty Lines

By default (`skipEmptyLines: true`) only lines without any content are skipped.
A line made of delimiters only (e.g. `,,`) or containing a quoted empty field
(`""`) is a record of empty fields and is kept. Spreadsheet exports often
contain such rows; use `skipEmptyLinesGreedy: true` (PapaParse's `'greedy'`)
to drop every row whose fields are all empty or whitespace-only.

```dart
final input = 'a,b\n\n,\nc,d';
Csv().decode(input);                           // [[a, b], [, ], [c, d]]
Csv(skipEmptyLinesGreedy: true).decode(input); // [[a, b], [c, d]]
Csv(skipEmptyLines: false).decode(input);      // [[a, b], [], [, ], [c, d]]
```

### Dynamic Typing

Automatically convert values that look like numbers or booleans into their respective Dart types.
Integers that are too large to be represented exactly (e.g. long identifiers), hexadecimal numbers, `NaN` and `Infinity` remain strings.
Leading zeros are lost (`007` becomes `7`), so do not enable it for data with zip codes or similar identifiers.

> [!NOTE]
> Enabling `dynamicTyping` adds a small performance overhead (approx. 15% in benchmarks). For maximum performance on large files where you know the schema, using a manual `decoderTransform` or processing rows after decoding is faster.

```dart
import 'package:csv/csv.dart';

void main() {
  final input = 'Name,Age,Active\nAlice,30,true';
  
  // With dynamic typing enabled
  final codec = Csv(dynamicTyping: true);
  final rows = codec.decode(input);
  
  print(rows[0][1].runtimeType); // int (30)
  print(rows[0][2].runtimeType); // bool (true)
}
```

### Advanced: Field Transformations

You can use the `encoderTransform` and `decoderTransform` hooks to process fields based on their value, column index, or header name to for example trim text, change decimal separators or format dates.

```dart
import 'package:csv/csv.dart';

void main() {
  final customCodec = Csv(
    fieldDelimiter: ';',
    parseHeaders: true, // Required if you want 'header' name in the transform
    decoderTransform: (value, index, header) {
      // Change the 'City' column to uppercase
      if (header == 'City') return value.toUpperCase();
      
      // Convert 'Age' column to int
      if (header == 'Age') return int.tryParse(value) ?? value;
      
      return value;
    },
  );

  final input = 'Name;City;Age\nAlice;London;30';
  final decoded = customCodec.decode(input);
  
  final row = decoded[0] as CsvRow;
  print(row['Age']);   // 30 (as int)
  print(row['City']);  // LONDON
}
```

With `parseHeaders`, the header row is passed to `decoderTransform` too, with `header` being `null`. A transform that only looks at the `index` therefore also changes the header names.

### Security: Formula Injection

Spreadsheet applications may evaluate a field that starts with `=`, `+`, `-` or `@` as a formula, even if it is quoted. If you export untrusted data (e.g. user input) that is going to be opened in a spreadsheet application, an attacker can use this to leak data or run commands ([CSV Injection](https://owasp.org/www-community/attacks/CSV_Injection)).

The encoder writes fields unchanged, as the right mitigation depends on the consumer. A common one is to put a `'` in front of such strings:

```dart
final formulaStart = RegExp(r'^[=+\-@\t\r\n]');

final safeCodec = Csv(
  encoderTransform: (value, index, header) {
    if (value == null || value is num || value is bool) return value;
    final text = value.toString();
    return text.startsWith(formulaStart) ? "'$text" : text;
  },
);

safeCodec.encode([['=1+1', -5]]); // '=1+1,-5
```

This changes the data: don't use it if the file is going to be read by another program.

### Automated Delimiter Detection (including sep=;)

The library automatically detects common delimiters (`,`, `;`, `\t`, `|`). It also respects the `sep=;` header common in some Excel-exported CSV files.

```dart
final decoded = csv.decode('sep=;\r\nA;B;C');
// Result: [['A', 'B', 'C']]
```

Detection also runs if you pass one of these delimiters as `fieldDelimiter`, so a file whose fields contain many commas may be split at the commas. If you know the delimiter, turn detection off:

```dart
final codec = Csv(fieldDelimiter: ';', autoDetect: false);
```

Any other `fieldDelimiter` (e.g. `::`) cannot be detected and is always used as is. In that case a `sep=` line is treated as data.

### Map-like Row Access

If you want to access values by their header names, you can use either `decodeWithHeaders()` or the `parseHeaders` option on the codec. Both return `CsvRow` objects which behave like both a `List` and a `Map`.

```dart
import 'package:csv/csv.dart';

void main() {
  final fileContents = 'id,name\n1,Alice\n2,Bob';
  
  // Method 1: Using decodeWithHeaders (Recommended)
  // This automatically sets the parseHeaders flag and returns a properly typed List<CsvRow>.
  final rowsWithHeaders = csv.decodeWithHeaders(fileContents);
  
  // Access by header name directly
  print(rowsWithHeaders[0]['name']); // Alice
  
  // Still accessible by index
  print(rowsWithHeaders[0][1]);      // Alice
  
  
  // Method 2: Using Csv(parseHeaders: true)
  // This requires casting the returned rows to CsvRow manually.
  final codec = Csv(parseHeaders: true);
  
  final dynamicRows = codec.decode(fileContents);
  
  final row = dynamicRows[0] as CsvRow;
  // Access by header name
  print(row['name']); // Alice
  
  // The first row of the file was used for headers and is not in the list.
}
```

### Using `asCodec()` for Fusing

If you need a `dart:convert` `Codec` — for example, to use `.fuse()` — call `asCodec()`:

```dart
import 'dart:convert';
import 'package:csv/csv.dart';

// A simple converter that adds a column to every row.
class AddColumnConverter extends Converter<List<List<dynamic>>, List<List<dynamic>>> {
  @override
  List<List<dynamic>> convert(List<List<dynamic>> input) {
    return input.map((row) => [...row, 'Processed']).toList();
  }
}

void main() {
  final processor = AddColumnConverter();

  // Use asCodec() to get a dart:convert Codec, then fuse.
  final codec = csv.asCodec();
  final sanitizingCodec = codec.decoder.fuse(processor).fuse(codec.encoder);

  final inputCsv = 'Name,Age\nAlice,30';
  final outputCsv = sanitizingCodec.convert(inputCsv);

  print(outputCsv);
  // Output:
  // Name,Age,Processed
  // Alice,30,Processed
}
```

**Controlling batch size**: When the codec's decoder is used as a stream
transformer, rows from the same input chunk are emitted together in a single
batch (a `List<List<dynamic>>`). You can limit the maximum number of rows per
batch with `maxRowsPerBatch`:

```dart
// Each stream event contains at most 100 rows.
final codec = csv.asCodec(maxRowsPerBatch: 100);

// For single-row events (one row per stream event), use 1:
final singleRowCodec = csv.asCodec(maxRowsPerBatch: 1);
```

## PapaParse Features

This library incorporates many good ideas from PapaParse, such as:
- Handling misplaced quotes gracefully.
- Auto-detecting delimiters based on frequency and consistency.
- Handling various line ending styles automatically in the decoder.
- Support for `sep=` headers.
- Header Parsing: Efficiently mapping headers to row indices (similar to `header: true` in PapaParse).

## Installation

Add this to your `pubspec.yaml`:

```yaml
dependencies:
  csv: ^9.0.0
```

## The Codec Problem & `asCodec()`

This section explains why `Csv` does **not** extend `dart:convert`'s `Codec`,
and what `asCodec()` provides as an escape hatch.

### Background

Dart's `Codec<S, T>` provides two converters:

| Component | Type              |
|-----------|-------------------|
| `decoder` | `Converter<T, S>` |
| `encoder` | `Converter<S, T>` |

A `Converter<S, T>` has two roles:

1. **Batch**: `T convert(S input)` — convert an entire input at once.
2. **Stream**: `Stream<T> bind(Stream<S>)` — transform a stream, where each event is of type `T`.

The type parameter `T` must serve **both** roles. For most codecs this is fine.
For example, `utf8` is a `Codec<String, List<int>>`: batch conversion produces a
`List<int>`, and each stream event is also a `List<int>` (a chunk of bytes).
Concatenating chunks of bytes is natural.

### Why CSV breaks this

For a CSV decoder, the two roles need **different types**:

| Role                | Needs                                            |
|---------------------|--------------------------------------------------|
| Batch (`convert()`) | Returns `List<List<dynamic>>` — all rows at once |
| Stream (each event) | Should be `List<dynamic>` — one row at a time    |

There is no single type `T` that works for both. If we use
`Converter<String, List<List<dynamic>>>` (as version 7 did), then:

- `convert("a,b\nc,d")` → `[['a','b'], ['c','d']]` ✓ correct
- `stream.transform(decoder).toList()` → `List<List<List<dynamic>>>` ✗ **extra nesting!**

Each stream event is a *batch* of rows, and `.toList()` collects those batches
into yet another list — the "extra `[]`" reported in [#77](https://github.com/close2/csv/issues/77).

This is a fundamental limitation of `dart:convert`'s type system, not a bug in
this library. Versions 3.2 through 6 worked around it by not being a `Codec` at
all (see [commit 235d898](https://github.com/close2/csv/commit/235d89854b86ef9f2e2e864d138ce96ab38b4a0d)).
Version 7 reintroduced `Codec` and the problem came back.

### The solution in version 8

Version 8 takes a hybrid approach:

- **By default**, `CsvDecoder` and `CsvEncoder` are `StreamTransformerBase`
  subclasses. Stream usage works correctly — one row per event.
- **`asCodec()`** returns a real `Codec<List<List<dynamic>>, String>` adapter for
  when you need `.fuse()` or other `Codec`-specific APIs. The returned codec
  wraps the same parsing/encoding logic, but follows Dart's `Converter` type
  contract (with the inherent stream nesting trade-off).

```dart
// Default: stream works correctly
final rows = await file.openRead()
    .transform(utf8.decoder)
    .transform(csv.decoder)
    .toList();
// rows is List<List<dynamic>> ✓

// asCodec(): for fuse() and other Codec APIs
final fused = csv.asCodec().decoder.fuse(someConverter);

// asCodec() with batch size limit
final codec = csv.asCodec(maxRowsPerBatch: 100);
```

If you use `asCodec().decoder` as a stream transformer, you will get the extra
nesting — that is inherent to Dart's `Converter` type contract and cannot be
avoided. Rows from the same input chunk are grouped together into a single batch.
Use `maxRowsPerBatch` to limit the batch size, or use `csv.decoder` directly for
streams.
