import 'dart:async';
import 'dart:convert';
import 'csv_row.dart';

/// A stream transformer and batch converter that decodes CSV strings
/// into rows of `List<dynamic>`.
///
/// When used as a [StreamTransformer] (e.g., with `Stream.transform()`),
/// each stream event is a single row (`List<dynamic>`). If [fieldTransform]
/// throws, the error is added to the stream in place of the affected row and
/// decoding continues with the next row.
///
/// The [convert] method accepts a full CSV string and returns all rows
/// as a `List<List<dynamic>>`.
class CsvDecoder extends StreamTransformerBase<String, List<dynamic>> {
  /// The separator between fields. If null, it will be auto-detected.
  /// A delimiter that is empty or equal to [quoteCharacter] throws
  /// [ArgumentError] when conversion starts.
  final String? fieldDelimiter;

  /// The character used for quoting fields.
  final String quoteCharacter;

  /// The character used for escaping characters inside quoted fields.
  /// If null, it defaults to the [quoteCharacter].
  final String? escapeCharacter;

  /// Whether to skip empty lines.
  ///
  /// Only lines without any content are skipped: a blank line decodes to a
  /// single empty field and is dropped. Lines that contain delimiters (e.g.
  /// `,,`) or a quoted empty field (`""`) are records and are kept.
  /// See [skipEmptyLinesGreedy] to also drop those.
  final bool skipEmptyLines;

  /// Whether to skip every row that has no content (PapaParse's `'greedy'`).
  ///
  /// When true, any row whose fields are all empty or whitespace-only is
  /// skipped, including delimiter-only lines such as `,,` (often produced by
  /// spreadsheet exports) and quoted empty fields such as `"",""`.
  /// Takes precedence over [skipEmptyLines]. Defaults to false.
  final bool skipEmptyLinesGreedy;

  /// A function that can be used to transform each field after decoding.
  final dynamic Function(dynamic field, int index, String? header)?
  fieldTransform;

  /// Whether to parse the first row as headers and return [CsvRow]s.
  /// Header names are not affected by [dynamicTyping].
  final bool parseHeaders;

  /// Whether to automatically parse numbers and booleans.
  ///
  /// Fields are converted only if they are exactly `true` or `false`, or a
  /// finite decimal number. Integers that are too large to be represented
  /// exactly, hexadecimal numbers, `NaN` and `Infinity` remain strings.
  /// Leading zeros are not preserved: `007` becomes `7`.
  final bool dynamicTyping;

  /// Creates a [CsvDecoder].
  ///
  /// [fieldDelimiter] can be null for auto-detection.
  /// [quoteCharacter] defaults to '"'.
  /// [skipEmptyLines] defaults to true.
  /// [skipEmptyLinesGreedy] defaults to false.
  /// [parseHeaders] defaults to false.
  const CsvDecoder({
    this.fieldDelimiter,
    this.quoteCharacter = '"',
    this.escapeCharacter,
    this.skipEmptyLines = true,
    this.skipEmptyLinesGreedy = false,
    this.fieldTransform,
    this.parseHeaders = false,
    this.dynamicTyping = false,
  }) : assert(
         quoteCharacter.length == 1,
         'quoteCharacter must be a single character',
       ),
       assert(
         escapeCharacter == null || escapeCharacter.length == 1,
         'escapeCharacter must be a single character',
       );

  /// Converts a CSV [input] string into a list of rows.
  ///
  /// Each row is a `List<dynamic>`. If [parseHeaders] is true,
  /// each row (except the header) is a [CsvRow].
  List<List<dynamic>> convert(String input) {
    _validateConfiguration();
    if (input.isEmpty) return [];

    final output = <List<dynamic>>[];
    final outSink = _CollectorSink<List<dynamic>>(output);
    final sink = _createSink(outSink);
    sink.add(input);
    sink.close();
    return output;
  }

  /// Creates a chunked conversion sink that writes decoded rows
  /// into [sink].
  ///
  /// Each row added to [sink] is a single `List<dynamic>`.
  /// This is used internally by [bind] for stream transformation.
  StringConversionSink startChunkedConversion(Sink<List<dynamic>> sink) {
    return _createSink(sink);
  }

  void _validateConfiguration() {
    final delimiter = fieldDelimiter;
    if (delimiter != null && delimiter.isEmpty) {
      throw ArgumentError.value(
        delimiter,
        'fieldDelimiter',
        'must not be empty',
      );
    }
    if (quoteCharacter.length != 1) {
      throw ArgumentError.value(
        quoteCharacter,
        'quoteCharacter',
        'must be a single character',
      );
    }
    if (delimiter == quoteCharacter) {
      throw ArgumentError.value(
        delimiter,
        'fieldDelimiter',
        'must not be equal to quoteCharacter',
      );
    }
    final escape = escapeCharacter;
    if (escape != null && escape.length != 1) {
      throw ArgumentError.value(
        escape,
        'escapeCharacter',
        'must be a single character',
      );
    }
  }

  StringConversionSink _createSink(
    Sink<List<dynamic>> sink, {
    void Function(Object error, StackTrace stackTrace)? onTransformError,
  }) {
    _validateConfiguration();
    return _CsvDecoderSink(
      sink,
      fieldDelimiter,
      quoteCharacter,
      escapeCharacter,
      skipEmptyLines,
      skipEmptyLinesGreedy,
      fieldTransform,
      parseHeaders,
      dynamicTyping,
      onTransformError,
    );
  }

  @override
  Stream<List<dynamic>> bind(Stream<String> stream) {
    return Stream<List<dynamic>>.eventTransformed(
      stream,
      (EventSink<List<dynamic>> sink) => _DecoderEventSink(this, sink),
    );
  }
}

/// An [EventSink] adapter that bridges [CsvDecoder]'s chunked conversion
/// to the stream event model, emitting individual rows.
class _DecoderEventSink implements EventSink<String> {
  final EventSink<List<dynamic>> _eventSink;
  final StringConversionSink _chunkedSink;

  _DecoderEventSink(CsvDecoder decoder, EventSink<List<dynamic>> sink)
    : _eventSink = sink,
      _chunkedSink = decoder._createSink(sink, onTransformError: sink.addError);

  @override
  void add(String event) {
    _chunkedSink.add(event);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _eventSink.addError(error, stackTrace);
  }

  @override
  void close() {
    _chunkedSink.close();
  }
}

/// A simple sink that collects items into a list.
class _CollectorSink<T> implements Sink<T> {
  final List<T> _target;
  _CollectorSink(this._target);

  @override
  void add(T data) => _target.add(data);

  @override
  void close() {}
}

class _CsvDecoderSink extends StringConversionSink {
  final Sink<List<dynamic>> _outSink;
  final String? _presetDelimiter;
  final String _quoteCharacter;
  final String? _escapeCharacter;
  final bool _skipEmptyLines;
  final bool _skipEmptyLinesGreedy;
  final dynamic Function(dynamic field, int index, String? header)?
  _fieldTransform;
  final bool _parseHeaders;
  final bool _dynamicTyping;

  /// Receives errors thrown by [_fieldTransform]. The affected row is dropped
  /// and decoding continues. If null, the errors are thrown to the caller.
  final void Function(Object error, StackTrace stackTrace)? _onTransformError;

  String? _delimiter;
  bool _inQuotes = false;
  bool _fieldWasQuoted = false;
  bool _rowHasQuotedField = false;
  final _buffer = StringBuffer();
  StringBuffer? _headerBuffer;
  var _currentRow = <dynamic>[];
  bool _isFirstChunk = true;
  Map<String, int>? _headers;
  String? _deferredCharacter;

  _CsvDecoderSink(
    this._outSink,
    this._presetDelimiter,
    this._quoteCharacter,
    this._escapeCharacter,
    this._skipEmptyLines,
    this._skipEmptyLinesGreedy,
    this._fieldTransform,
    this._parseHeaders,
    this._dynamicTyping,
    this._onTransformError,
  ) {
    _delimiter = _presetDelimiter;
    if (_delimiter == null) {
      _headerBuffer = StringBuffer();
    }
  }

  List<String>? _indexToHeader;

  @override
  void add(String chunk) {
    if (_deferredCharacter != null) {
      chunk = _deferredCharacter! + chunk;
      _deferredCharacter = null;
    }
    _processChunk(chunk, 0, chunk.length, false);
  }

  @override
  void addSlice(String chunk, int start, int end, bool isLast) {
    if (_deferredCharacter != null) {
      // We have to allocate a new string to satisfy the contiguous requirement
      // for the deferred character + new chunk.
      // This is rare (only happens if split exactly after escape).
      var slice = chunk.substring(start, end);
      chunk = _deferredCharacter! + slice;
      _deferredCharacter = null;
      _processChunk(chunk, 0, chunk.length, isLast);
    } else {
      _processChunk(chunk, start, end, isLast);
    }
  }

  void _processChunk(String chunk, int start, int end, bool isLast) {
    if (end - start <= 0) {
      if (isLast) close();
      return;
    }

    if (_isFirstChunk) {
      if (_delimiter == null) {
        // Only copy into the buffer if this chunk is not enough on its own.
        final headerBuffer = _headerBuffer!;
        final part = chunk.substring(start, end);
        final String combined;
        if (headerBuffer.isEmpty) {
          combined = part;
        } else {
          headerBuffer.write(part);
          combined = headerBuffer.toString();
        }

        // Count newlines to see if we have enough lines for detection (10 lines).
        // Also have a fallback byte limit (e.g., 2KB) to avoid buffering too much if lines are huge.
        // And ensure we have at least a few chars or a newline for safety.
        int newlineCount = 0;
        for (int j = 0; j < combined.length && newlineCount < 10; j++) {
          if (combined.codeUnitAt(j) == 10) newlineCount++;
        }

        bool hasEnoughData = newlineCount >= 10 || combined.length >= 2048;
        // Minimum safety check for "sep=" or BOM
        bool hasMinimumData =
            combined.length >= 32 ||
            combined.contains('\n') ||
            combined.contains('\r');

        if (!isLast && (!hasMinimumData || !hasEnoughData)) {
          if (headerBuffer.isEmpty) headerBuffer.write(part);
          return;
        }

        final bufStart = _checkBOMAndSep(combined);
        _delimiter ??= _detectDelimiter(combined.substring(bufStart));

        // Use the combined buffer as the chunk to process
        chunk = combined;
        start = bufStart;
        end = chunk.length;
        // _headerBuffer is no longer needed
        _headerBuffer = null;
      } else {
        // Even if delimiter is known, we must check for BOM.
        if (chunk.startsWith('\ufeff', start)) {
          start += 1;
        }
      }
      _isFirstChunk = false;
    }

    if (!isLast && end > start) {
      final actualEscapeChar = _escapeCharacter ?? _quoteCharacter;
      final escapeCode = actualEscapeChar.codeUnitAt(0);

      var trailingEscapes = 0;
      // Check trailing characters, but stop if we hit start
      for (var i = end - 1; i >= start; i--) {
        if (chunk.codeUnitAt(i) == escapeCode) {
          trailingEscapes++;
        } else {
          break;
        }
      }

      if (trailingEscapes % 2 == 1) {
        _deferredCharacter = actualEscapeChar;
        end--;
      }
    }

    if (end <= start) {
      if (isLast) close();
      return;
    }

    final actualEscapeChar = _escapeCharacter ?? _quoteCharacter;
    final delim = _delimiter!;

    // We use code units for much faster indexing than String[i].
    final int quoteCode = _quoteCharacter.codeUnitAt(0);
    final int escapeCode = actualEscapeChar.codeUnitAt(0);
    final int? delimCode = delim.length == 1 ? delim.codeUnitAt(0) : null;
    final int nlCode = 10; // \n
    final int crCode = 13; // \r

    int i = start;
    // anchor points to the start of the current "unprocessed" block of text.
    int anchor = start;

    while (i < end) {
      final charCode = chunk.codeUnitAt(i);

      if (_inQuotes) {
        // --- QUOTED STATE ---
        if (charCode == escapeCode &&
            i + 1 < end &&
            (chunk.codeUnitAt(i + 1) == quoteCode ||
                (escapeCode != quoteCode &&
                    chunk.codeUnitAt(i + 1) == escapeCode))) {
          // Handle escaped quote (e.g., "" or \") or escaped escape (e.g., \\)
          if (i > anchor) _buffer.write(chunk.substring(anchor, i));
          _buffer.write(
            chunk.codeUnitAt(i + 1) == quoteCode
                ? _quoteCharacter
                : actualEscapeChar,
          );
          i++;
          anchor = i + 1;
        } else if (charCode == quoteCode) {
          // Check if this is truly the end of the quoted field.
          // A closing quote must be followed by a delimiter, a newline, or EOF.
          var isClosingQuote = false;
          if (i + 1 == end) {
            if (isLast) {
              isClosingQuote = true;
            } else {
              if (i > anchor) _buffer.write(chunk.substring(anchor, i));
              _deferredCharacter = _quoteCharacter + (_deferredCharacter ?? '');
              anchor = end;
              break;
            }
          } else {
            // Fast path for single-character delimiters
            if (delimCode != null) {
              final nextCode = chunk.codeUnitAt(i + 1);
              if (nextCode == delimCode ||
                  nextCode == nlCode ||
                  nextCode == crCode) {
                isClosingQuote = true;
              }
            } else {
              // Check for partial delimiter match at the end of the chunk
              if (!isLast &&
                  i + 1 < end &&
                  delimCode == null &&
                  delim.length > 1) {
                // Check if the remaining suffix is a prefix of the delimiter
                // remaining suffix is chunk[i+1...end]
                int suffixLen = end - (i + 1);
                if (suffixLen < delim.length) {
                  var match = true;
                  for (var j = 0; j < suffixLen; j++) {
                    if (chunk.codeUnitAt(i + 1 + j) != delim.codeUnitAt(j)) {
                      match = false;
                      break;
                    }
                  }
                  if (match) {
                    // Partial match found! Defer the whole thing from 'i'.
                    // i is the quote.
                    _deferredCharacter =
                        chunk.substring(i, end) + (_deferredCharacter ?? '');
                    end = i;
                    // Break the loop by setting i = end?
                    // The loop condition is i < end.
                    // We just reduced end.
                    break;
                  }
                }
              }

              if ((i + 1 + delim.length <= end &&
                      chunk.startsWith(delim, i + 1)) ||
                  chunk.startsWith('\n', i + 1) ||
                  chunk.startsWith('\r', i + 1)) {
                isClosingQuote = true;
              }
            }
          }

          if (isClosingQuote) {
            if (i > anchor) _buffer.write(chunk.substring(anchor, i));
            _inQuotes = false;
            anchor = i + 1;
          }
        }
      } else {
        // --- NORMAL STATE ---
        if (charCode == quoteCode && _buffer.isEmpty && i == anchor) {
          // Start of a quoted field.
          _inQuotes = true;
          _fieldWasQuoted = true;
          _rowHasQuotedField = true;
          anchor = i + 1;
        } else if (delimCode != null
            ? charCode == delimCode
            : i + delim.length <= end && chunk.startsWith(delim, i)) {
          // End of a field.
          _currentRow.add(_takeField(chunk, anchor, i));
          _fieldWasQuoted = false;
          if (delimCode == null) i += delim.length - 1;
          anchor = i + 1;
        } else if (charCode == crCode &&
            i + 1 == end &&
            !isLast &&
            _deferredCharacter == null) {
          // The chunk ends with \r. Defer it, as the next chunk may start with
          // the \n of a split \r\n.
          if (i > anchor) _buffer.write(chunk.substring(anchor, i));
          _deferredCharacter = '\r';
          anchor = end;
        } else if (charCode == crCode || charCode == nlCode) {
          // Handle \r or \r\n line endings.
          _currentRow.add(_takeField(chunk, anchor, i));
          _fieldWasQuoted = false;
          _finalizeRow();
          if (i + 1 < end &&
              charCode == crCode &&
              chunk.codeUnitAt(i + 1) == nlCode) {
            i++;
          }
          anchor = i + 1;
        }
      }
      i++;
    }

    // Capture any remaining text in the chunk, deferring any trailing partial
    // multi-character delimiter in Normal State until the next chunk.
    if (anchor < end) {
      if (!isLast && !_inQuotes && delimCode == null) {
        var limit = delim.length - 1;
        if (limit > end - anchor) limit = end - anchor;
        for (var len = limit; len > 0; len--) {
          var match = true;
          for (var j = 0; j < len; j++) {
            if (chunk.codeUnitAt(end - len + j) != delim.codeUnitAt(j)) {
              match = false;
              break;
            }
          }
          if (match) {
            _deferredCharacter =
                chunk.substring(end - len, end) + (_deferredCharacter ?? '');
            end -= len;
            break;
          }
        }
      }
      if (anchor < end) {
        _buffer.write(chunk.substring(anchor, end));
      }
    }

    if (isLast) close();
  }

  /// Returns the field that ends with `chunk[start, end)` and clears [_buffer].
  ///
  /// Most fields lie entirely within one chunk, so the buffer is empty and the
  /// substring can be used directly instead of being copied through it.
  String _takeField(String chunk, int start, int end) {
    if (_buffer.isEmpty) return chunk.substring(start, end);
    if (end > start) _buffer.write(chunk.substring(start, end));
    final field = _buffer.toString();
    _buffer.clear();
    return field;
  }

  /// Checks for a Byte Order Mark (BOM) or an Excel-style `sep=` delimiter hint.
  ///
  /// Returns the index where the actual CSV data starts.
  int _checkBOMAndSep(String chunk) {
    var offset = 0;
    // Check for UTF-8 BOM
    if (chunk.startsWith('\ufeff')) {
      offset = 1;
    }

    final head = chunk.substring(offset);
    // Check for "sep=;" style delimiter hint often used by Excel.
    if (head.startsWith('sep=')) {
      final newlineIndex = head.indexOf(RegExp(r'\r\n|\r|\n'));
      if (newlineIndex != -1) {
        final sepLine = head.substring(0, newlineIndex);
        final potentialSep = sepLine.substring(4);
        // An unusable hint is treated as data, it must not fail the decoding.
        if (potentialSep.isNotEmpty && potentialSep != _quoteCharacter) {
          _delimiter = potentialSep;
          offset += newlineIndex;
          // Skip the newline as well
          if (head.substring(newlineIndex).startsWith('\r\n')) {
            offset += 2;
          } else {
            offset += 1;
          }
        }
      }
    }
    return offset;
  }

  /// Finalizes the current row, emits it to the output sink, and resets state.
  /// Handles header parsing and [CsvRow] conversion if enabled.
  void _finalizeRow() {
    // [_currentRow] holds the raw field strings here. They are transformed
    // only for rows that are emitted, so skipped rows never reach
    // [_fieldTransform] and a transform cannot change what counts as empty.
    if (!_isSkippedEmptyLine()) {
      final row = _currentRow;
      if (_dynamicTyping || _fieldTransform != null) {
        try {
          for (var i = 0; i < row.length; i++) {
            row[i] = _transform(row[i] as String, i);
          }
        } catch (error, stackTrace) {
          final onTransformError = _onTransformError;
          if (onTransformError == null) rethrow;
          onTransformError(error, stackTrace);
          // Without its header row the remaining input cannot be interpreted:
          // keep the names (transformed up to the failure) and carry on.
          if (!_parseHeaders || _headers != null) {
            _resetRow();
            return;
          }
        }
      }
      if (_parseHeaders && _headers == null) {
        // First row is the header row.
        _headers = {for (var i = 0; i < row.length; i++) row[i].toString(): i};
        _indexToHeader = row.map((e) => e.toString()).toList();
      } else {
        final rowToAdd = _headers != null ? CsvRow(row, _headers!) : row;
        _outSink.add(rowToAdd);
      }
    }
    _resetRow();
  }

  void _resetRow() {
    _currentRow = [];
    _rowHasQuotedField = false;
  }

  /// Whether the current (raw, untransformed) row should be dropped.
  ///
  /// - [_skipEmptyLinesGreedy]: drop rows whose fields are all empty or
  ///   whitespace-only, quoted or not (e.g. `  `, `,,`, `"",""`).
  /// - [_skipEmptyLines]: drop only truly empty lines, i.e. a single empty,
  ///   unquoted field. A line containing delimiters (e.g. `,` or `,,`) is a
  ///   real record of empty fields and is kept, as is a quoted `""`.
  bool _isSkippedEmptyLine() {
    if (_skipEmptyLinesGreedy) {
      return _currentRow.every((e) => (e as String).trim().isEmpty);
    }
    return _skipEmptyLines &&
        !_rowHasQuotedField &&
        _currentRow.length == 1 &&
        _currentRow.first == '';
  }

  dynamic _transform(String field, int index) {
    dynamic value = field;
    // Header names are not typed: '007' or '1.50' must not become '7' or '1.5'.
    final isHeaderRow = _parseHeaders && _headers == null;
    if (_dynamicTyping && !isHeaderRow) {
      if (field == 'true') {
        value = true;
      } else if (field == 'false') {
        value = false;
      } else {
        value = _tryParseNumber(field) ?? field;
      }
    }

    final transform = _fieldTransform;
    if (transform == null) return value;

    // Safely gets the header or null if index is out of bounds or list is null
    final header = _indexToHeader?.elementAtOrNull(index);

    return transform(value, index, header);
  }

  /// Parses decimal numbers, or returns null if [field] is not one or cannot
  /// be represented without losing digits.
  static num? _tryParseNumber(String field) {
    // Fast path: most text starts with a letter, which no number does.
    if (field.isEmpty) return null;
    final first = field.codeUnitAt(0) | 0x20; // ASCII lower case
    if (first >= 0x61 && first <= 0x7a) return null;

    // An explicit radix rejects hexadecimal literals such as `0x1F`.
    final asInt = int.tryParse(field, radix: 10);
    if (asInt != null) {
      // When compiled to JavaScript, integers are exact only up to 2^53 - 1.
      const intsAreDoubles = identical(0, 0.0);
      const maxSafeInteger = 9007199254740991;
      if (intsAreDoubles && asInt.abs() > maxSafeInteger) return null;
      return asInt;
    }

    final asDouble = double.tryParse(field);
    // Rejects `-Infinity` and numbers that overflow, such as `1e999`.
    if (asDouble == null || !asDouble.isFinite) return null;
    // An integer that does not fit into an int, typically a long identifier.
    if (!field.contains(_decimalPointOrExponent)) return null;
    return asDouble;
  }

  static final _decimalPointOrExponent = RegExp('[.eE]');

  @override
  void close() {
    final deferred = _deferredCharacter;
    if (deferred != null) {
      _deferredCharacter = null;
      // At EOF, a delimiter prefix may be literal field data. Finish parsing
      // pending input before finalizing the row and closing the output sink.
      _processChunk(deferred, 0, deferred.length, true);
      return;
    }

    if (_isFirstChunk && _headerBuffer != null && _headerBuffer!.isNotEmpty) {
      final combined = _headerBuffer.toString();
      final start = _checkBOMAndSep(combined);
      _delimiter ??= _detectDelimiter(combined.substring(start));
      _isFirstChunk = false;
      _headerBuffer = null;
      _processChunk(
        combined.substring(start),
        0,
        combined.length - start,
        true,
      );
      return;
    }

    if (!_isFirstChunk ||
        _buffer.isNotEmpty ||
        _currentRow.isNotEmpty ||
        _fieldWasQuoted) {
      if (_currentRow.isNotEmpty || _buffer.isNotEmpty || _fieldWasQuoted) {
        _currentRow.add(_buffer.toString());
        _fieldWasQuoted = false;
        _finalizeRow();
        _buffer.clear();
      }
    }
    _outSink.close();
  }

  /// Automatically detects the delimiter by analyzing the first few lines of the input.
  ///
  /// It scores possible delimiters based on:
  /// 1. Frequency: Total number of occurrences outside quoted fields.
  /// 2. Consistency: Uniform delimiter count across non-empty rows.
  String _detectDelimiter(String input) {
    final fallback = _quoteCharacter == ',' ? ';' : ',';
    if (input.isEmpty) return fallback;
    const possibleDelimiters = [',', ';', '\t', '|'];
    final int quoteCode = _quoteCharacter.codeUnitAt(0);
    final int escapeCode = (_escapeCharacter ?? _quoteCharacter).codeUnitAt(0);

    bool isCandidateCode(int code) =>
        code == 44 || code == 59 || code == 9 || code == 124;

    String? bestDelimiter;
    var bestIsUniform = false;
    var maxScore = -1;

    for (final delimiter in possibleDelimiters) {
      if (delimiter == _quoteCharacter || !input.contains(delimiter)) continue;
      final int delimCode = delimiter.codeUnitAt(0);

      var inQuotes = false;
      var canOpenQuote = true;
      var currentRowDelims = 0;
      var rowHasContent = false;
      var rowsSeen = 0;
      var totalFields = 0;
      var lastFieldCount = -1;
      var consistencyBonus = 0;
      var isUniform = true;

      for (var i = 0; i < input.length && rowsSeen < 10; i++) {
        final c = input.codeUnitAt(i);
        if (inQuotes) {
          if (c == escapeCode &&
              i + 1 < input.length &&
              (input.codeUnitAt(i + 1) == quoteCode ||
                  (escapeCode != quoteCode &&
                      input.codeUnitAt(i + 1) == escapeCode))) {
            i++;
          } else if (c == quoteCode) {
            final nextIndex = i + 1;
            if (nextIndex == input.length) {
              inQuotes = false;
              canOpenQuote = false;
            } else {
              final nextCode = input.codeUnitAt(nextIndex);
              if (nextCode == 10 ||
                  nextCode == 13 ||
                  isCandidateCode(nextCode)) {
                inQuotes = false;
                canOpenQuote = false;
              }
            }
          }
        } else {
          if (c == quoteCode && canOpenQuote) {
            inQuotes = true;
            rowHasContent = true;
            canOpenQuote = false;
          } else if (c == delimCode) {
            currentRowDelims++;
            rowHasContent = true;
            canOpenQuote = true;
          } else if (c == 13 || c == 10) {
            if (c == 13 &&
                i + 1 < input.length &&
                input.codeUnitAt(i + 1) == 10) {
              i++;
            }
            if (rowHasContent) {
              rowsSeen++;
              totalFields += currentRowDelims;
              if (currentRowDelims == 0) {
                isUniform = false;
              } else if (lastFieldCount != -1 &&
                  currentRowDelims == lastFieldCount) {
                consistencyBonus += 2;
              }
              if (lastFieldCount != -1 && currentRowDelims != lastFieldCount) {
                isUniform = false;
              }
              lastFieldCount = currentRowDelims;
              currentRowDelims = 0;
              rowHasContent = false;
            }
            canOpenQuote = true;
          } else {
            rowHasContent = true;
            canOpenQuote = isCandidateCode(c);
          }
        }
      }

      if (rowsSeen < 10 && rowHasContent) {
        rowsSeen++;
        totalFields += currentRowDelims;
        if (currentRowDelims == 0) {
          isUniform = false;
        } else if (lastFieldCount != -1 && currentRowDelims == lastFieldCount) {
          consistencyBonus += 2;
        }
        if (lastFieldCount != -1 && currentRowDelims != lastFieldCount) {
          isUniform = false;
        }
      }

      if (totalFields == 0) continue;

      final uniform = rowsSeen > 0 && isUniform;
      final score = totalFields + consistencyBonus;
      if ((uniform && !bestIsUniform) ||
          (uniform == bestIsUniform && score > maxScore)) {
        bestIsUniform = uniform;
        maxScore = score;
        bestDelimiter = delimiter;
      }
    }
    return bestDelimiter ?? fallback;
  }
}
