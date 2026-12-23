import 'package:csv/csv.dart';
import 'package:test/test.dart';

class _RowSink implements Sink<List<dynamic>> {
  final rows = <List<dynamic>>[];
  var closeCount = 0;

  @override
  void add(List<dynamic> row) => rows.add(row);

  @override
  void close() => closeCount++;
}

void main() {
  // Decoding must not depend on how the input is split. Try every way to cut
  // each input into up to three chunks.
  const inputs = {
    ',': ['"a"\r\nb,c\r\n', 'a\r\r\n"b\r\n"\r\n', '"a""\r\n",""\r\n\r\nb'],
    '::': ['a::b\r\n"c"::"d::"\r\n', '::"":::a:\r\n', '"a"::\r\n:b::c'],
    'aab': ['aabaab', 'xaab"y"aabaa\r\naaab'],
  };

  for (final MapEntry(key: delimiter, value: samples) in inputs.entries) {
    for (final input in samples) {
      final decoder = CsvDecoder(
        fieldDelimiter: delimiter,
        skipEmptyLines: false,
      );
      final name = '"$delimiter" ${input.codeUnits}';

      test('add() is independent of chunk boundaries: $name', () {
        final expected = decoder.convert(input);
        for (var i = 0; i <= input.length; i++) {
          for (var j = i; j <= input.length; j++) {
            final sink = _RowSink();
            decoder.startChunkedConversion(sink)
              ..add(input.substring(0, i))
              ..add(input.substring(i, j))
              ..add(input.substring(j))
              ..close();
            expect(sink.rows, expected, reason: 'split at $i and $j');
            expect(sink.closeCount, 1);
          }
        }
      });

      test('addSlice() is independent of chunk boundaries: $name', () {
        final expected = decoder.convert(input);
        for (var i = 0; i <= input.length; i++) {
          for (var j = i; j <= input.length; j++) {
            final sink = _RowSink();
            decoder.startChunkedConversion(sink)
              ..addSlice(input, 0, i, false)
              ..addSlice(input, i, j, false)
              ..addSlice(input, j, input.length, true);
            expect(sink.rows, expected, reason: 'split at $i and $j');
            expect(sink.closeCount, 1);
          }
        }
      });
    }
  }

  group('a last slice without any data closes the output sink', () {
    for (final (delimiter, input) in [
      (',', '\ufeff'),
      (null, '\ufeff'),
      (null, 'sep=;\n'),
    ]) {
      test('$delimiter ${input.codeUnits}', () {
        final sink = _RowSink();
        CsvDecoder(
          fieldDelimiter: delimiter,
        ).startChunkedConversion(sink).addSlice(input, 0, input.length, true);
        expect(sink.rows, isEmpty);
        expect(sink.closeCount, 1);
      });
    }
  });
}
