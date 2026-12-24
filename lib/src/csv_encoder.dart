import 'dart:async';
import 'quote_mode.dart';
import 'csv_row.dart';

/// A stream transformer and batch converter that encodes rows into CSV strings.
///
/// When used as a [StreamTransformer] (e.g., with `Stream.transform()`),
/// each incoming stream event should be a single row (`List<dynamic>`),
/// and each outgoing event is a CSV string fragment.
///
/// The [convert] method accepts all rows at once as a `List<List<dynamic>>`
/// and returns the full CSV string.
class CsvEncoder extends StreamTransformerBase<List<dynamic>, String> {
  /// The separator between fields.
  /// A delimiter that is empty or equal to [quoteCharacter] or [lineDelimiter]
  /// throws [ArgumentError] when encoding starts.
  final String fieldDelimiter;

  /// The separator between lines.
  /// An empty delimiter throws [ArgumentError] when encoding starts.
  final String lineDelimiter;

  /// The character used for quoting fields.
  final String quoteCharacter;

  /// The character used for escaping characters inside quoted fields.
  final String escapeCharacter;

  /// Defines how fields are quoted.
  final QuoteMode quoteMode;

  /// Whether to add a UTF-8 BOM at the beginning (for Excel).
  final bool addBom;

  /// The function that can be used to transform each field before encoding.
  final dynamic Function(dynamic field, int index, String? header)?
  fieldTransform;

  /// Creates a [CsvEncoder].
  ///
  /// The [fieldDelimiter] defaults to ','.
  /// The [lineDelimiter] defaults to '\r\n'.
  /// The [quoteCharacter] defaults to '"'.
  /// The [escapeCharacter] defaults to [quoteCharacter].
  /// [quoteMode] defaults to [QuoteMode.necessary].
  /// [addBom] defaults to false.
  const CsvEncoder({
    this.fieldDelimiter = ',',
    this.lineDelimiter = '\r\n',
    this.quoteCharacter = '"',
    String? escapeCharacter,
    this.quoteMode = QuoteMode.necessary,
    this.addBom = false,
    this.fieldTransform,
  }) : assert(
         quoteCharacter.length == 1,
         'quoteCharacter must be a single character',
       ),
       assert(
         escapeCharacter == null || escapeCharacter.length == 1,
         'escapeCharacter must be a single character',
       ),
       escapeCharacter = escapeCharacter ?? quoteCharacter;

  void _validateConfiguration() {
    if (fieldDelimiter.isEmpty) {
      throw ArgumentError.value(
        fieldDelimiter,
        'fieldDelimiter',
        'must not be empty',
      );
    }
    if (fieldDelimiter == quoteCharacter) {
      throw ArgumentError.value(
        fieldDelimiter,
        'fieldDelimiter',
        'must not be equal to quoteCharacter',
      );
    }
    if (lineDelimiter.isEmpty) {
      throw ArgumentError.value(
        lineDelimiter,
        'lineDelimiter',
        'must not be empty',
      );
    }
    if (fieldDelimiter == lineDelimiter) {
      throw ArgumentError.value(
        fieldDelimiter,
        'fieldDelimiter',
        'must not be equal to lineDelimiter',
      );
    }
    if (quoteCharacter.length != 1) {
      throw ArgumentError.value(
        quoteCharacter,
        'quoteCharacter',
        'must be a single character',
      );
    }
    if (escapeCharacter.length != 1) {
      throw ArgumentError.value(
        escapeCharacter,
        'escapeCharacter',
        'must be a single character',
      );
    }
  }

  /// Converts all [rows] into a CSV string.
  String convert(List<List<dynamic>> rows) {
    _validateConfiguration();
    if (rows.isEmpty) return addBom ? '\ufeff' : '';

    final buffer = StringBuffer();
    if (addBom) {
      buffer.write('\ufeff');
    }

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      _writeRow(buffer, row);
      if (i < rows.length - 1) {
        buffer.write(lineDelimiter);
      }
    }
    return buffer.toString();
  }

  /// Creates a chunked conversion sink that writes encoded rows into [sink].
  ///
  /// Each row added to the returned sink results in one string fragment.
  Sink<List<dynamic>> startChunkedConversion(Sink<String> sink) {
    return _EncoderEventSink(this, _SinkAdapter(sink));
  }

  void _writeRow(StringBuffer buffer, List<dynamic> row) {
    // Header names are only needed by [fieldTransform]. Invert the header map
    // once per row, as [CsvRow.getHeaderName] is a linear search.
    Map<int, String>? headerNames;
    if (fieldTransform != null && row is CsvRow) {
      headerNames = {};
      for (final entry in row.headerMap.entries) {
        headerNames.putIfAbsent(entry.value, () => entry.key);
      }
    }
    for (var j = 0; j < row.length; j++) {
      if (j > 0) {
        buffer.write(fieldDelimiter);
      }
      final String? header = headerNames?[j];
      final encoded = _encodeFieldUnchecked(
        row[j],
        fieldDelimiter,
        quoteCharacter,
        escapeCharacter,
        quoteMode,
        fieldTransform,
        j,
        header,
        lineDelimiter: lineDelimiter,
      );
      // A row with a single empty field would otherwise be written as an
      // empty line, which decoders skip or cannot tell apart from no record.
      // Quote it so it reads back as a row with one empty field.
      if (row.length == 1 && encoded.isEmpty) {
        buffer.write('$quoteCharacter$quoteCharacter');
      } else {
        buffer.write(encoded);
      }
    }
  }

  @override
  Stream<String> bind(Stream<List<dynamic>> stream) {
    return Stream<String>.eventTransformed(
      stream,
      (EventSink<String> sink) => _EncoderEventSink(this, sink),
    );
  }

  /// Encodes a single [field] into its CSV string representation.
  ///
  /// This method handles quoting based on the provided [quoteMode]:
  /// - [QuoteMode.always]: Every field is wrapped in quotes.
  /// - [QuoteMode.strings]: Every [String] is quoted, other types only if
  ///   necessary.
  /// - [QuoteMode.necessary]: Fields are quoted only if they contain delimiters,
  ///   newlines, quotes, or leading/trailing spaces.
  ///
  /// A `null` field is always encoded as an empty string. This method does not
  /// know the row a field belongs to: when encoding whole rows, [convert] and
  /// [bind] additionally quote an empty field that is the only one in its row.
  static String encodeField(
    dynamic field,
    String fieldDelimiter,
    String quoteCharacter,
    String escapeCharacter,
    QuoteMode quoteMode,
    dynamic Function(dynamic field, int index, String? header)? transform,
    int index,
    String? header,
  ) {
    if (fieldDelimiter.isEmpty) {
      throw ArgumentError.value(
        fieldDelimiter,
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
    if (escapeCharacter.length != 1) {
      throw ArgumentError.value(
        escapeCharacter,
        'escapeCharacter',
        'must be a single character',
      );
    }
    if (fieldDelimiter == quoteCharacter) {
      throw ArgumentError.value(
        fieldDelimiter,
        'fieldDelimiter',
        'must not be equal to quoteCharacter',
      );
    }
    return _encodeFieldUnchecked(
      field,
      fieldDelimiter,
      quoteCharacter,
      escapeCharacter,
      quoteMode,
      transform,
      index,
      header,
    );
  }

  static String _encodeFieldUnchecked(
    dynamic field,
    String fieldDelimiter,
    String quoteCharacter,
    String escapeCharacter,
    QuoteMode quoteMode,
    dynamic Function(dynamic field, int index, String? header)? transform,
    int index,
    String? header, {
    String? lineDelimiter,
  }) {
    if (transform != null) {
      field = transform(field, index, header);
    }
    if (field == null) return '';

    final String stringValue = field.toString();

    bool needsQuotes;
    switch (quoteMode) {
      case QuoteMode.always:
        needsQuotes = true;
        break;
      case QuoteMode.strings when field is String:
        needsQuotes = true;
        break;
      // Other values can contain special characters too, e.g. a Uri, a List or
      // a double when the delimiter is '.'.
      case QuoteMode.strings:
      case QuoteMode.necessary:
        // A field needs quoting if it contains special characters or whitespace.
        needsQuotes =
            // With a longer delimiter, also match a field ending in the start of
            // it (`b|` before `||`), which would otherwise be split too early.
            // The concatenation is too slow to do it for every delimiter.
            (fieldDelimiter.length == 1
                ? stringValue.contains(fieldDelimiter)
                : '$stringValue$fieldDelimiter'.indexOf(fieldDelimiter) <
                      stringValue.length) ||
            (lineDelimiter != null && stringValue.contains(lineDelimiter)) ||
            stringValue.contains('\n') ||
            stringValue.contains('\r') ||
            stringValue.contains(quoteCharacter) ||
            stringValue.startsWith(' ') ||
            stringValue.endsWith(' ');
        break;
    }

    if (needsQuotes) {
      // Escape the escape character itself (when distinct from quoteCharacter)
      // before escaping the quote character.
      var escaped = stringValue;
      if (escapeCharacter != quoteCharacter) {
        escaped = escaped.replaceAll(
          escapeCharacter,
          '$escapeCharacter$escapeCharacter',
        );
      }
      escaped = escaped.replaceAll(
        quoteCharacter,
        '$escapeCharacter$quoteCharacter',
      );
      return '$quoteCharacter$escaped$quoteCharacter';
    }

    return stringValue;
  }
}

/// An [EventSink] adapter for the encoder that accepts individual rows
/// and outputs CSV string fragments.
class _EncoderEventSink implements EventSink<List<dynamic>> {
  final CsvEncoder _encoder;
  final EventSink<String> _eventSink;
  bool _isFirstRow = true;

  _EncoderEventSink(this._encoder, this._eventSink) {
    _encoder._validateConfiguration();
  }

  @override
  void add(List<dynamic> row) {
    final buffer = StringBuffer();
    if (_isFirstRow) {
      if (_encoder.addBom) {
        buffer.write('\ufeff');
      }
    } else {
      buffer.write(_encoder.lineDelimiter);
    }
    _encoder._writeRow(buffer, row);
    // Only now, as a fieldTransform may throw and nothing is written then.
    _isFirstRow = false;
    _eventSink.add(buffer.toString());
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _eventSink.addError(error, stackTrace);
  }

  @override
  void close() {
    _eventSink.close();
  }
}

/// Allows [_EncoderEventSink] to write into a plain [Sink].
class _SinkAdapter implements EventSink<String> {
  final Sink<String> _sink;

  _SinkAdapter(this._sink);

  @override
  void add(String event) => _sink.add(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      Error.throwWithStackTrace(error, stackTrace ?? StackTrace.current);

  @override
  void close() => _sink.close();
}
