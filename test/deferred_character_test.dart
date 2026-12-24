import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  group('Deferred input at end of CSV', () {
    for (final delimiter in ['::', ':::']) {
      test(
        'batch preserves an incomplete $delimiter delimiter as field data',
        () {
          final prefix = delimiter.substring(1);
          final decoder = CsvDecoder(fieldDelimiter: delimiter);

          expect(decoder.convert('a${delimiter}tail$prefix'), [
            ['a', 'tail$prefix'],
          ]);
        },
      );
    }

    test(
      'stream preserves a final delimiter prefix across empty chunks',
      () async {
        final rows = await Stream.fromIterable([
          'a::tail',
          ':',
          '',
          '',
        ]).transform(CsvDecoder(fieldDelimiter: '::')).toList();

        expect(rows, [
          ['a', 'tail:'],
        ]);
      },
    );

    test('a deferred CR preserves an empty final record when requested', () {
      final decoder = CsvDecoder(fieldDelimiter: ',', skipEmptyLines: false);

      expect(decoder.convert('a\r\r'), [
        ['a'],
        [''],
      ]);
    });

    test('a deferred closing quote closes the output once', () {
      final output = _RecordingSink();
      final sink = CsvDecoder(
        fieldDelimiter: '::',
      ).startChunkedConversion(output);

      sink.add('a::"tail"');
      sink.close();

      expect(output.rows, [
        ['a', 'tail'],
      ]);
      expect(output.closeCount, 1);
    });

    test('a final slice consumes pending input and closes the output once', () {
      final output = _RecordingSink();
      final sink = CsvDecoder(
        fieldDelimiter: '::',
      ).startChunkedConversion(output);

      sink.add('a::tail:');
      sink.addSlice('beforeZafter', 6, 7, true);

      expect(output.rows, [
        ['a', 'tail:Z'],
      ]);
      expect(output.closeCount, 1);
    });

    test('batch preserves stacked delimiter prefix and trailing quote', () {
      const decoder = CsvDecoder(fieldDelimiter: '::');

      expect(decoder.convert('a::b:"'), [
        ['a', 'b:"'],
      ]);
    });

    test(
      'stream preserves stacked delimiter prefix and trailing quote',
      () async {
        final rows = await Stream.fromIterable([
          'a::b:"',
          'c',
        ]).transform(const CsvDecoder(fieldDelimiter: '::')).toList();

        expect(rows, [
          ['a', 'b:"c'],
        ]);
      },
    );

    test(
      'stream preserves stacked quote and delimiter prefix in quoted field',
      () async {
        final rows = await Stream.fromIterable([
          'a::":"',
          '::c',
        ]).transform(const CsvDecoder(fieldDelimiter: '::')).toList();

        expect(rows, [
          ['a', ':', 'c'],
        ]);
      },
    );

    test(
      'stream preserves stacked delimiter prefix inside quoted field',
      () async {
        final rows = await Stream.fromIterable([
          '"a',
          '":"',
          '"b"::c',
        ]).transform(const CsvDecoder(fieldDelimiter: '::')).toList();

        expect(rows, [
          ['a":"b', 'c'],
        ]);
      },
    );
  });
}

class _RecordingSink implements Sink<List<dynamic>> {
  final rows = <List<dynamic>>[];
  var closeCount = 0;

  @override
  void add(List<dynamic> row) => rows.add(row);

  @override
  void close() => closeCount++;
}
