import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  group('Bug 1: Custom escapeCharacter (backslash) escaping', () {
    test('CsvEncoder escapes trailing and embedded escapeCharacter', () {
      const encoder = CsvEncoder(escapeCharacter: r'\');
      expect(
        encoder.convert([
          [r'a,b\', 'c'],
        ]),
        equals(r'"a,b\\",c'),
      );
    });

    test(
      'CsvDecoder unescapes doubled escapeCharacter before closing quote',
      () {
        const decoder = CsvDecoder(fieldDelimiter: ',', escapeCharacter: r'\');
        expect(
          decoder.convert(r'"a\\",b'),
          equals([
            [r'a\', 'b'],
          ]),
        );
      },
    );

    test('Round-trip Csv with backslash escapeCharacter', () {
      for (final mode in [QuoteMode.necessary, QuoteMode.always]) {
        final codec = Csv(
          escapeCharacter: r'\',
          autoDetect: false,
          quoteMode: mode,
        );
        final rows = [
          [r'C:\temp\', r'quote " and \ slash', 'plain'],
        ];
        expect(codec.decode(codec.encode(rows)), equals(rows));
      }
    });
  });

  group('Bug 2: Chunk-boundary quote deferral', () {
    test(
      'split at every index with backslash escapeCharacter and internal quote',
      () {
        const input = 'a,"hello"world",b';
        const expected = [
          ['a', 'hello"world', 'b'],
        ];
        _verifyEveryTwoChunkSplit(
          input,
          expected,
          fieldDelimiter: ',',
          escapeCharacter: r'\',
        );
      },
    );

    test(
      'split at every index with backslash escapeCharacter and trailing backslash',
      () {
        const input = r'a,"b\\",c';
        const expected = [
          ['a', r'b\', 'c'],
        ];
        _verifyEveryTwoChunkSplit(
          input,
          expected,
          fieldDelimiter: ',',
          escapeCharacter: r'\',
        );
      },
    );

    test(
      'split at every index with multi-char delimiter and internal quote prefix',
      () {
        const input = 'a::"b":x"::c';
        const expected = [
          ['a', 'b":x', 'c'],
        ];
        _verifyEveryTwoChunkSplit(input, expected, fieldDelimiter: '::');
      },
    );
  });

  group('Bug 3: Quote-aware delimiter auto-detection and sep=\\t', () {
    test('ignores commas inside quoted fields including multiline quotes', () {
      const input = 'id;notes\n1;"a, b, c, d"\n2;"e, f, g,\nh, i, j"';
      expect(
        csv.decode(input),
        equals([
          ['id', 'notes'],
          ['1', 'a, b, c, d'],
          ['2', 'e, f, g,\nh, i, j'],
        ]),
      );
    });

    test(
      'prefers delimiter with uniform positive column count across rows',
      () {
        const input = 'id;notes\n1;a, b, c, d, e\n2;f, g, h, i, j';
        expect(
          csv.decode(input),
          equals([
            ['id', 'notes'],
            ['1', 'a, b, c, d, e'],
            ['2', 'f, g, h, i, j'],
          ]),
        );
      },
    );

    test('preserves tab in sep=\\t hint', () {
      const input = 'sep=\t\r\nA\tB\tC';
      expect(
        csv.decode(input),
        equals([
          ['A', 'B', 'C'],
        ]),
      );
    });
  });

  group('Bug 4: Quoted empty field "" preservation', () {
    test('csv.decode preserves single quoted empty field', () {
      expect(
        csv.decode('""'),
        equals([
          [''],
        ]),
      );
    });

    test('skipEmptyLines: false preserves single quoted empty field', () {
      expect(
        const CsvDecoder(skipEmptyLines: false).convert('""'),
        equals([
          [''],
        ]),
      );
    });

    test('csv.decode preserves multiple quoted empty rows', () {
      expect(
        csv.decode('""\n""'),
        equals([
          [''],
          [''],
        ]),
      );
    });

    test('QuoteMode.always round-trips single empty cell', () {
      final codec = Csv(quoteMode: QuoteMode.always);
      final rows = [
        [''],
      ];
      expect(codec.decode(codec.encode(rows)), equals(rows));
    });
  });

  group('Bug 5: Custom lineDelimiter quoting in CsvEncoder', () {
    test('quotes field containing custom multi-char lineDelimiter', () {
      const encoder = CsvEncoder(lineDelimiter: '||');
      expect(
        encoder.convert([
          ['a||b', 'c'],
        ]),
        equals('"a||b",c'),
      );
    });
  });
}

void _verifyEveryTwoChunkSplit(
  String input,
  List<List<dynamic>> expected, {
  required String fieldDelimiter,
  String? escapeCharacter,
}) {
  for (var i = 0; i <= input.length; i++) {
    final chunk1 = input.substring(0, i);
    final chunk2 = input.substring(i);
    final output = <List<dynamic>>[];
    final sink = CsvDecoder(
      fieldDelimiter: fieldDelimiter,
      escapeCharacter: escapeCharacter,
    ).startChunkedConversion(_CollectorSink(output));

    if (chunk1.isNotEmpty) sink.add(chunk1);
    if (chunk2.isNotEmpty) sink.add(chunk2);
    sink.close();

    expect(
      output,
      equals(expected),
      reason: 'Failed at split $i ("$chunk1" | "$chunk2")',
    );
  }
}

class _CollectorSink implements Sink<List<dynamic>> {
  final List<List<dynamic>> _target;
  _CollectorSink(this._target);

  @override
  void add(List<dynamic> data) => _target.add(data);

  @override
  void close() {}
}
