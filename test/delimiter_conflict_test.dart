import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  Matcher rejects(String delimiter) => throwsA(
    isA<ArgumentError>()
        .having((error) => error.name, 'name', 'fieldDelimiter')
        .having((error) => error.invalidValue, 'invalidValue', delimiter),
  );

  group('a fieldDelimiter equal to the quoteCharacter is rejected by', () {
    test('Csv', () {
      expect(() => Csv(fieldDelimiter: '"'), rejects('"'));
      expect(() => Csv(fieldDelimiter: '"', autoDetect: false), rejects('"'));
      expect(() => Csv(fieldDelimiter: ';', quoteCharacter: ';'), rejects(';'));
      // The default delimiter.
      expect(() => Csv(quoteCharacter: ','), rejects(','));
    });

    test('CsvEncoder', () async {
      const encoder = CsvEncoder(fieldDelimiter: "'", quoteCharacter: "'");
      expect(() => encoder.convert([]), rejects("'"));
      await expectLater(
        () => Stream<List<dynamic>>.value(['a']).transform(encoder).toList(),
        rejects("'"),
      );
      expect(
        () => CsvEncoder.encodeField(
          'a',
          "'",
          "'",
          "'",
          QuoteMode.necessary,
          null,
          0,
          null,
        ),
        rejects("'"),
      );
    });

    test('CsvDecoder', () async {
      const decoder = CsvDecoder(fieldDelimiter: '"');
      expect(() => decoder.convert(''), rejects('"'));
      await expectLater(
        () => Stream.value('a').transform(decoder).toList(),
        rejects('"'),
      );
    });
  });

  test('a quote is a valid delimiter if another character is the quote', () {
    final csv = Csv(fieldDelimiter: '"', quoteCharacter: "'");
    final rows = [
      ['a', '', 'b"c'],
      ["d'e", 'f', ''],
    ];
    expect(csv.decode(csv.encode(rows)), rows);
  });

  test('auto-detection does not choose the quoteCharacter', () {
    expect(const CsvDecoder(quoteCharacter: '|').convert('x|y\nz|w'), [
      ['x|y'],
      ['z|w'],
    ]);
    expect(const CsvDecoder(quoteCharacter: ';').convert('a,;b;\nc,d;e'), [
      ['a', 'b'],
      ['c', 'd;e'],
    ]);
    // Neither when falling back to the default.
    expect(const CsvDecoder(quoteCharacter: ',').convert('a\nb,c'), [
      ['a'],
      ['b,c'],
    ]);
  });

  test('a sep= line naming the quoteCharacter is treated as data', () {
    expect(const CsvDecoder().convert('sep="\na,"b"'), [
      ['sep="'],
      ['a', 'b'],
    ]);
  });

  group('a fieldDelimiter equal to the lineDelimiter is rejected by', () {
    test('Csv', () {
      // The default line delimiter.
      expect(() => Csv(fieldDelimiter: '\r\n'), rejects('\r\n'));
      expect(
        () => Csv(fieldDelimiter: '\n', lineDelimiter: '\n'),
        rejects('\n'),
      );
      expect(() => Csv(fieldDelimiter: ';', lineDelimiter: ';'), rejects(';'));
    });

    test('CsvEncoder', () async {
      const encoder = CsvEncoder(fieldDelimiter: '\n', lineDelimiter: '\n');
      expect(() => encoder.convert([]), rejects('\n'));
      await expectLater(
        () => Stream<List<dynamic>>.value(['a']).transform(encoder).toList(),
        rejects('\n'),
      );
    });
  });

  test('a newline is a valid delimiter if lines end differently', () {
    final rows = [
      ['a', '', 'b\nc'],
      ['d\r', 'e', ''],
    ];
    for (final (field, line) in [('\n', '\r\n'), ('\r', '\n')]) {
      final csv = Csv(fieldDelimiter: field, lineDelimiter: line);
      expect(csv.decode(csv.encode(rows)), rows);
    }
  });
}
